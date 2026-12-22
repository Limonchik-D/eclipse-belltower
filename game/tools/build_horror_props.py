#!/usr/bin/env python3
"""Build atmospheric cathedral horror props (.glb) for Eclipse Belltower:
1. cobweb_corner.glb: Sculpted 3D radial & sagging spiral cobweb for arch corners,
   pillar capitals, and alcove ceilings (pure 3D thin strands so they render crisply
   in monochrome manga Sobel/hatching without alpha-sorting artifacts).
2. slumped_skeleton.glb: Atmospheric slumped skeletal remains leaning against crypt
   niches, ruined tombs, and cathedral alcoves (skull with hollow sockets, spine,
   curved ribcage, pelvis, and slumped limb bones).
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_DIR = "/workspace/assets/models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color=(0.85, 0.85, 0.85, 1.0), roughness=0.9):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def create_mesh_object(name, bm, mat, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def add_tube_path(bm, points, radius_start, radius_end=None, segs=5):
    """Extrude a closed-end thin tube along a 3D polyline."""
    if radius_end is None:
        radius_end = radius_start
    if len(points) < 2:
        return
    vecs = [Vector(p) for p in points]
    rings = []
    n_pts = len(vecs)
    for idx, pt in enumerate(vecs):
        t = idx / max(1, n_pts - 1)
        rad = radius_start + (radius_end - radius_start) * t
        if idx == 0:
            tangent = (vecs[1] - vecs[0]).normalized()
        elif idx == n_pts - 1:
            tangent = (vecs[-1] - vecs[-2]).normalized()
        else:
            tangent = (vecs[idx + 1] - vecs[idx - 1]).normalized()
        if tangent.length_squared < 1e-6:
            tangent = Vector((0.0, 0.0, 1.0))
        ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.85 else Vector((1.0, 0.0, 0.0))
        u = tangent.cross(ref).normalized()
        v = tangent.cross(u).normalized()
        ring = []
        for s in range(segs):
            ang = s * (2.0 * math.pi / segs)
            vtx = bm.verts.new(pt + (u * math.cos(ang) + v * math.sin(ang)) * rad)
            ring.append(vtx)
        rings.append(ring)

    for r in range(len(rings) - 1):
        r0, r1 = rings[r], rings[r + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            except ValueError:
                pass
    try:
        bm.faces.new(list(reversed(rings[0])))
    except ValueError:
        pass
    try:
        bm.faces.new(rings[-1])
    except ValueError:
        pass


def add_uv_sphere(bm, center, radii, u_segs=12, v_segs=8, rot=(0.0, 0.0, 0.0)):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
        @ Matrix.Diagonal((radii[0], radii[1], radii[2], 1.0))
    )
    bmesh.ops.create_uvsphere(bm, u_segments=u_segs, v_segments=v_segs, radius=1.0, matrix=mat)


def build_cobweb_corner():
    """Build a 3D gothic cobweb spanning a high corner:
    Origin (0, 0, 0) is the upper-corner anchor.
    Web spreads along +X (0..1.5m) and -Z (0..-1.5m) with slight depth wobble in Y,
    so it fits neatly into wall-ceiling corners, arch spandrels, and pillar capitals.
    """
    clear_scene()
    mat_web = make_material("CobwebSilk", (0.94, 0.94, 0.94, 1.0), 0.95)
    bm = bmesh.new()

    # Radial spokes from corner (0, 0, 0) fanning across the quadrant X >= 0, Z <= 0
    num_spokes = 9
    spoke_tips = []
    for i in range(num_spokes):
        t = i / (num_spokes - 1)
        ang = t * (math.pi * 0.5)  # 0 = +X horizontal, pi/2 = -Z vertical
        # Slightly ragged outer perimeter
        length = 1.48 - 0.22 * math.sin(t * math.pi) + 0.08 * math.sin(i * 2.7)
        tx = math.cos(ang) * length
        tz = -math.sin(ang) * length
        # Subtle organic 3D bow along Y
        ty = 0.08 * math.sin(t * math.pi)
        spoke_tips.append(Vector((tx, ty, tz)))

        # Build spoke with gentle gravity sag
        pts = []
        steps = 6
        for k in range(steps + 1):
            u = k / steps
            sag = -0.05 * math.sin(u * math.pi) * (1.0 - t * 0.6)
            pts.append(Vector((tx * u, ty * u, tz * u + sag)))
        add_tube_path(bm, pts, 0.011, 0.008, segs=4)

    # Concentric sagging spiral rings connecting adjacent spokes
    ring_fracs = [0.18, 0.30, 0.43, 0.57, 0.72, 0.87, 0.98]
    for r_idx, frac in enumerate(ring_fracs):
        for i in range(num_spokes - 1):
            # Leave a couple tattered gaps on outer rings for horror authenticity
            if r_idx >= 4 and (i + r_idx) % 5 == 0:
                continue
            p_a = spoke_tips[i] * frac
            p_b = spoke_tips[i + 1] * frac
            # Sag downward/inward between spokes like a real catenary web strand
            mid = (p_a + p_b) * 0.5
            mid_dir = mid.normalized() if mid.length > 0.01 else Vector((0.7, 0.0, -0.7))
            sag_amt = 0.065 * frac
            p_mid = mid - mid_dir * (sag_amt * 0.65) + Vector((0.0, 0.015 * math.sin(i + r_idx), -sag_amt * 0.55))
            pts = [p_a, (p_a + p_mid) * 0.5, p_mid, (p_mid + p_b) * 0.5, p_b]
            add_tube_path(bm, pts, 0.0075, 0.0075, segs=4)

    # Hanging tattered cobweb tendrils drooping from outer rings
    for idx in (1, 3, 5, 7):
        anchor = spoke_tips[idx] * 0.78
        drop = 0.35 + 0.18 * (idx % 3)
        tendril = [
            anchor,
            anchor + Vector((0.02, 0.02, -drop * 0.35)),
            anchor + Vector((-0.02, -0.01, -drop * 0.72)),
            anchor + Vector((0.01, 0.02, -drop)),
        ]
        add_tube_path(bm, tendril, 0.008, 0.0035, segs=4)

    create_mesh_object("CobwebMesh", bm, mat_web, smooth=False)
    out_path = os.path.join(OUT_DIR, "cobweb_corner.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_lights=False,
        export_cameras=False,
        export_apply=False,
    )
    print(f"Exported cobweb to {out_path}")


def build_slumped_skeleton():
    """Build an atmospheric slumped human skeleton seated on the floor (Z=0),
    leaning back slightly against -Y wall, facing +Y (forward in Blender -> -Z in Godot).
    """
    clear_scene()
    mat_bone = make_material("SkeletonBone", (0.90, 0.89, 0.86, 1.0), 0.88)
    mat_void = make_material("SkullSocketVoid", (0.0, 0.0, 0.0, 1.0), 1.0)

    bm = bmesh.new()
    bm_void = bmesh.new()

    # --- Pelvis resting on stone floor (z ~ 0.09, y ~ -0.10) ---
    add_uv_sphere(bm, (0.0, -0.10, 0.10), (0.145, 0.085, 0.085), u_segs=12, v_segs=8)
    add_uv_sphere(bm, (-0.11, -0.09, 0.13), (0.068, 0.075, 0.070), u_segs=10, v_segs=8, rot=(0.0, 0.35, 0.2))
    add_uv_sphere(bm, (0.11, -0.09, 0.13), (0.068, 0.075, 0.070), u_segs=10, v_segs=8, rot=(0.0, -0.35, -0.2))

    # --- Slumped spine curving slightly backward/sideways from pelvis to neck ---
    spine_pts = [
        Vector((0.00, -0.12, 0.14)),
        Vector((-0.01, -0.15, 0.25)),
        Vector((-0.02, -0.17, 0.38)),
        Vector((-0.03, -0.17, 0.51)),
        Vector((-0.03, -0.14, 0.63)),
        Vector((-0.04, -0.09, 0.73)),  # Neck leaning slightly forward/left
    ]
    add_tube_path(bm, spine_pts, 0.032, 0.026, segs=7)
    # Distinct vertebrae bumps
    for pt in spine_pts[1:-1]:
        add_uv_sphere(bm, pt + Vector((0.0, -0.015, 0.0)), (0.028, 0.026, 0.024), u_segs=8, v_segs=6)

    # --- Curved Ribcage (6 pairs of sculpted ribs + sternum) ---
    sternum_pts = [
        Vector((-0.02, 0.03, 0.61)),
        Vector((-0.02, 0.05, 0.50)),
        Vector((-0.01, 0.03, 0.39)),
    ]
    add_tube_path(bm, sternum_pts, 0.026, 0.018, segs=6)

    rib_levels = [
        (0.60, 0.135, 0.105, -0.14),
        (0.54, 0.155, 0.115, -0.15),
        (0.48, 0.165, 0.120, -0.16),
        (0.42, 0.160, 0.115, -0.16),
        (0.36, 0.145, 0.100, -0.15),
        (0.30, 0.120, 0.080, -0.14),
    ]
    for rz, rx, ry, back_y in rib_levels:
        for side in (-1.0, 1.0):
            rib_pts = []
            for k in range(7):
                u = k / 6.0
                ang = u * math.pi * 0.92
                px = -0.02 + side * math.sin(ang) * rx
                py = back_y + (1.0 - math.cos(ang)) * ry
                pz = rz - 0.025 * math.sin(u * math.pi)
                rib_pts.append(Vector((px, py, pz)))
            add_tube_path(bm, rib_pts, 0.013, 0.010, segs=5)

    # --- Clavicles ---
    add_tube_path(bm, [Vector((-0.02, 0.02, 0.63)), Vector((-0.17, -0.08, 0.61))], 0.015, 0.014, segs=6)
    add_tube_path(bm, [Vector((-0.02, 0.02, 0.63)), Vector((0.14, -0.09, 0.60))], 0.015, 0.014, segs=6)

    # --- Skull slumped slightly forward and tilted to the left ---
    skull_c = Vector((-0.05, -0.02, 0.80))
    # Cranium
    add_uv_sphere(bm, skull_c + Vector((0.0, -0.01, 0.03)), (0.092, 0.105, 0.100), u_segs=14, v_segs=10, rot=(0.25, 0.22, -0.15))
    # Cheekbones / maxilla
    add_uv_sphere(bm, skull_c + Vector((0.0, 0.055, -0.025)), (0.068, 0.058, 0.048), u_segs=10, v_segs=8, rot=(0.25, 0.22, -0.15))
    # Lower jawbone slightly agape
    add_uv_sphere(bm, skull_c + Vector((0.005, 0.055, -0.072)), (0.056, 0.052, 0.032), u_segs=10, v_segs=6, rot=(0.40, 0.22, -0.15))
    # Pitch-black hollow eye sockets & nasal cavity on front of skull
    add_uv_sphere(bm_void, skull_c + Vector((-0.034, 0.088, -0.005)), (0.024, 0.024, 0.022), u_segs=8, v_segs=6)
    add_uv_sphere(bm_void, skull_c + Vector((0.032, 0.086, -0.012)), (0.024, 0.024, 0.022), u_segs=8, v_segs=6)
    add_uv_sphere(bm_void, skull_c + Vector((-0.001, 0.098, -0.038)), (0.014, 0.018, 0.020), u_segs=8, v_segs=6)

    # --- Left Arm slumped down onto stone floor ---
    l_shoulder = Vector((-0.18, -0.09, 0.60))
    l_elbow = Vector((-0.27, -0.04, 0.32))
    l_wrist = Vector((-0.31, 0.14, 0.06))
    add_uv_sphere(bm, l_shoulder, (0.030, 0.030, 0.030), u_segs=8, v_segs=6)
    add_tube_path(bm, [l_shoulder, l_elbow], 0.022, 0.019, segs=6)
    add_uv_sphere(bm, l_elbow, (0.024, 0.024, 0.024), u_segs=8, v_segs=6)
    add_tube_path(bm, [l_elbow, l_wrist], 0.018, 0.015, segs=6)
    # Bony left hand resting on floor
    add_uv_sphere(bm, l_wrist + Vector((-0.01, 0.04, -0.01)), (0.030, 0.038, 0.014), u_segs=8, v_segs=6)
    for fx in (-0.022, -0.007, 0.008, 0.022):
        add_tube_path(bm, [l_wrist + Vector((fx, 0.06, -0.01)), l_wrist + Vector((fx * 1.2, 0.12, -0.02))], 0.006, 0.004, segs=4)

    # --- Right Arm draped across lap/thigh ---
    r_shoulder = Vector((0.15, -0.09, 0.59))
    r_elbow = Vector((0.24, -0.03, 0.32))
    r_wrist = Vector((0.08, 0.14, 0.19))
    add_uv_sphere(bm, r_shoulder, (0.030, 0.030, 0.030), u_segs=8, v_segs=6)
    add_tube_path(bm, [r_shoulder, r_elbow], 0.022, 0.019, segs=6)
    add_uv_sphere(bm, r_elbow, (0.024, 0.024, 0.024), u_segs=8, v_segs=6)
    add_tube_path(bm, [r_elbow, r_wrist], 0.018, 0.015, segs=6)
    add_uv_sphere(bm, r_wrist + Vector((-0.03, 0.03, -0.01)), (0.028, 0.034, 0.015), u_segs=8, v_segs=6)

    # --- Legs splayed forward on the floor ---
    # Left leg (knee slightly bent up, shin resting out to the left)
    l_hip = Vector((-0.11, -0.06, 0.10))
    l_knee = Vector((-0.20, 0.30, 0.18))
    l_ankle = Vector((-0.26, 0.64, 0.05))
    add_tube_path(bm, [l_hip, l_knee], 0.028, 0.024, segs=7)
    add_uv_sphere(bm, l_knee, (0.032, 0.032, 0.030), u_segs=8, v_segs=6)
    add_tube_path(bm, [l_knee, l_ankle], 0.023, 0.018, segs=6)
    add_tube_path(bm, [l_ankle, l_ankle + Vector((-0.04, 0.12, -0.01))], 0.018, 0.012, segs=5)

    # Right leg (extended flatter along the floor)
    r_hip = Vector((0.11, -0.06, 0.10))
    r_knee = Vector((0.22, 0.32, 0.09))
    r_ankle = Vector((0.30, 0.70, 0.04))
    add_tube_path(bm, [r_hip, r_knee], 0.028, 0.024, segs=7)
    add_uv_sphere(bm, r_knee, (0.032, 0.032, 0.030), u_segs=8, v_segs=6)
    add_tube_path(bm, [r_knee, r_ankle], 0.023, 0.018, segs=6)
    add_tube_path(bm, [r_ankle, r_ankle + Vector((0.05, 0.12, -0.01))], 0.018, 0.012, segs=5)

    create_mesh_object("SkeletonBones", bm, mat_bone, smooth=True)
    create_mesh_object("SkullVoidSockets", bm_void, mat_void, smooth=True)

    out_path = os.path.join(OUT_DIR, "slumped_skeleton.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_lights=False,
        export_cameras=False,
        export_apply=False,
    )
    print(f"Exported slumped skeleton to {out_path}")


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_cobweb_corner()
    build_slumped_skeleton()
