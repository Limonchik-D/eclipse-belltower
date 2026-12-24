#!/usr/bin/env python3
"""Build an atmospheric cathedral horror prop (.glb) for Eclipse Belltower:
cobweb_corner.glb: Sculpted 3D radial & sagging spiral cobweb for arch corners,
   pillar capitals, and alcove ceilings (pure 3D thin strands so they render crisply
   in monochrome manga Sobel/hatching without alpha-sorting artifacts).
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


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_cobweb_corner()
