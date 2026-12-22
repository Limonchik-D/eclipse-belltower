#!/usr/bin/env python3
"""Build the refined Faceless Bellringer 3D model (.glb) for Eclipse Belltower.

Improvements over the previous silhouette:
- Naturally draped hood/cowl flowing downward over the back and broad hunched shoulders
  (instead of a stiff tall hollow arch).
- Articulated LeftArmPivot and RightArmPivot at the shoulders so first-person kill
  animations (throat grab, bell raise overhead, bell strike) animate smoothly.
- Cleaner, distinct flared gothic sleeves and gaunt hands.
- Cleaner, more distinct heavy gothic iron hand-bell with sculpted bell profile,
  raised iron rib bands, beveled lip rim, and clapper hanging from HandBellPivot.
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_PATH = "/workspace/assets/models/faceless_bellringer.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color=(0.1, 0.1, 0.1, 1.0), roughness=0.85, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def create_mesh_object(name, bm, mat, parent=None, smooth=True):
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
    if parent is not None:
        obj.parent = parent
    return obj


def add_loft(bm, rings, close_loop=True, cap_start=False, cap_end=False):
    """Connect a list of vertex rings (each a list of 3D tuples/Vectors) into quad strips."""
    vert_rings = []
    for ring in rings:
        vring = [bm.verts.new(Vector(p)) for p in ring]
        vert_rings.append(vring)
    bm.verts.ensure_lookup_table()

    n_rings = len(vert_rings)
    n_seg = len(vert_rings[0])
    for r in range(n_rings - 1):
        r0 = vert_rings[r]
        r1 = vert_rings[r + 1]
        seg_count = n_seg if close_loop else n_seg - 1
        for i in range(seg_count):
            j = (i + 1) % n_seg
            try:
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            except ValueError:
                pass

    if cap_start and len(vert_rings[0]) >= 3:
        try:
            bm.faces.new(list(reversed(vert_rings[0])))
        except ValueError:
            pass
    if cap_end and len(vert_rings[-1]) >= 3:
        try:
            bm.faces.new(vert_rings[-1])
        except ValueError:
            pass
    return vert_rings


def add_box(bm, center, size, rot=(0.0, 0.0, 0.0)):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_cylinder(bm, center, r_bot, r_top, depth, segments=12, rot=(0.0, 0.0, 0.0), cap_ends=True):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
    )
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r_bot,
        radius2=r_top,
        depth=depth,
        matrix=mat,
    )


def add_uv_sphere(bm, center, radii, u_segs=14, v_segs=10):
    mat = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((radii[0], radii[1], radii[2], 1.0))
    bmesh.ops.create_uvsphere(bm, u_segments=u_segs, v_segments=v_segs, radius=1.0, matrix=mat)


def build_robe_body(root, mat_robe):
    """Tall, hunched monk robe with deep vertical drapery folds."""
    bm = bmesh.new()
    segs = 28
    # Profile slices: (z, rx, ry, y_offset, fold_amp)
    slices = [
        (0.02, 0.56, 0.52, -0.04, 0.055),
        (0.32, 0.50, 0.46, -0.02, 0.045),
        (0.75, 0.43, 0.40, 0.00, 0.036),
        (1.20, 0.39, 0.36, 0.02, 0.028),
        (1.58, 0.44, 0.38, 0.05, 0.022),
        (1.88, 0.54, 0.40, 0.08, 0.018),  # Broad hunched chest/shoulders
        (2.08, 0.50, 0.36, 0.09, 0.014),
        (2.20, 0.32, 0.28, 0.11, 0.008),  # Neck collar base
    ]
    rings = []
    for z, rx, ry, y_off, f_amp in slices:
        ring = []
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            # Sculpted drapery folds + slight back hunch bulge at upper torso
            fold = f_amp * (math.sin(ang * 7.0 + z * 0.6) * 0.65 + math.cos(ang * 11.0 - z * 0.4) * 0.35)
            back_hunch = 0.0
            if 1.65 <= z <= 2.15 and math.sin(ang) < 0.0:
                back_hunch = -math.sin(ang) * 0.09 * math.sin((z - 1.65) / 0.50 * math.pi)
            x = math.cos(ang) * (rx + fold)
            y = y_off + math.sin(ang) * (ry + fold) - back_hunch
            # Jagged tattered hem modulation on bottom ring
            dz = 0.0
            if z < 0.10:
                dz = max(0.0, 0.05 * math.sin(ang * 9.0) + 0.03 * math.cos(ang * 5.0))
            ring.append((x, y, z + dz))
        rings.append(ring)

    add_loft(bm, rings, close_loop=True, cap_start=True, cap_end=True)
    return create_mesh_object("RobeBody", bm, mat_robe, parent=root, smooth=True)


def build_tattered_mantle(root, mat_robe):
    """Broad, heavy hunched shoulder mantle/shawl draping down the back and chest."""
    bm = bmesh.new()
    segs = 28
    # Broad hunched shoulders tapering down into a tattered cape/mantle
    slices = [
        (2.26, 0.27, 0.24, 0.09, 0.006, 0.00),  # Neckline tucked under hood
        (2.16, 0.56, 0.38, 0.06, 0.016, 0.06),  # High hunched shoulder ridge
        (2.00, 0.68, 0.44, 0.03, 0.024, 0.10),  # Broadest hunched shoulders
        (1.78, 0.64, 0.45, 0.00, 0.032, 0.12),  # Upper cloak drape
        (1.50, 0.59, 0.46, -0.04, 0.042, 0.12), # Mid cape flowing backward
        (1.18, 0.56, 0.47, -0.09, 0.052, 0.10), # Lower tattered hem (longer in back)
    ]
    rings = []
    for idx, (z, rx, ry, y_off, f_amp, back_bulge) in enumerate(slices):
        ring = []
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            ca = math.cos(ang)
            sa = math.sin(ang)
            fold = f_amp * (math.sin(ang * 8.0 + 0.4) * 0.6 + math.cos(ang * 13.0) * 0.4)
            # Back hangs lower and fuller; front is shorter like a monastic scapular/mantle
            extra_back = (-sa * back_bulge) if sa < 0.0 else 0.0
            x = ca * (rx + fold)
            y = y_off + sa * (ry + fold) - extra_back
            # Droop lower in the back, rise slightly over front chest
            z_mod = z
            if idx >= 3:
                t = (idx - 2) / 3.0
                if sa < 0.0:
                    z_mod -= (-sa) * 0.28 * t  # Long back cape drape
                else:
                    z_mod += sa * 0.16 * t     # Shorter front mantle
            if idx == len(slices) - 1:
                z_mod += 0.075 * math.sin(ang * 9.0) + 0.045 * math.cos(ang * 15.0)
            ring.append((x, y, z_mod))
        rings.append(ring)

    add_loft(bm, rings, close_loop=True, cap_start=False, cap_end=False)

    # Add sculpted hood-drape tail / cowl folds flowing down the upper back
    bm_tail = bmesh.new()
    tail_slices = [
        (2.38, 0.24, -0.14, 0.06),
        (2.20, 0.28, -0.26, 0.07),
        (1.98, 0.22, -0.36, 0.06),
        (1.76, 0.13, -0.41, 0.04),
        (1.58, 0.04, -0.43, 0.02),
    ]
    t_segs = 12
    t_rings = []
    for z, w, y_c, thick in tail_slices:
        ring = []
        for i in range(t_segs):
            ang = i * (2.0 * math.pi / t_segs)
            x = math.cos(ang) * w
            y = y_c + math.sin(ang) * thick
            ring.append((x, y, z))
        t_rings.append(ring)
    add_loft(bm, t_rings, close_loop=True, cap_start=True, cap_end=True)

    return create_mesh_object("TatteredMantle", bm, mat_robe, parent=root, smooth=True)


def build_hood(root, mat_robe, mat_void):
    """Naturally draped monastic hood/cowl flowing over the brow and down the back/shoulders.

    Replaces the stiff hollow arch with an organic, weighted heavy cloth cowl:
    - Rounded, slightly hunched crown (~Z=2.76m max, not 3.14m).
    - Natural overhanging front rim framing the deep faceless void.
    - Back of hood sweeps gracefully downward over the nape into the hunched shoulders.
    """
    bm = bmesh.new()
    # Build the cowl as a series of cross-sectional loops running from the front face rim
    # back over the skull and curving downward into the nape/shoulders.
    # Each profile station: (y_center, z_center, rx, rz, tilt_pitch_rad, top_peak)
    # Note: +Y is forward, -Y is back, +Z is up.
    stations = [
        # Front cowl opening rim (slightly overhanging forward brow, tucked under chin)
        (0.38, 2.40, 0.21, 0.23, 0.14, 0.035),
        # Slightly thicker folded lip just behind the front edge
        (0.33, 2.43, 0.245, 0.255, 0.10, 0.045),
        # Mid-brow / temples (full heavy cloth volume)
        (0.19, 2.48, 0.285, 0.280, 0.02, 0.040),
        # Crown / back of head (rounded, sloping naturally down—not sticking up!)
        (0.03, 2.47, 0.295, 0.275, -0.18, 0.025),
        # Upper back drape curving downward over the hunched nape
        (-0.14, 2.38, 0.305, 0.245, -0.45, 0.015),
        # Lower cowl collar blending smoothly into the broad hunched shoulders
        (-0.26, 2.22, 0.330, 0.190, -0.75, 0.005),
        # Tucked back base meeting the mantle
        (-0.30, 2.04, 0.290, 0.120, -1.05, 0.000),
    ]

    segs = 24
    rings = []
    for s_idx, (yc, zc, rx, rz, pitch, peak) in enumerate(stations):
        ring = []
        cp = math.cos(pitch)
        sp = math.sin(pitch)
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            # ang = 0 is +X (right), pi/2 is +Z (top), pi is -X (left), 3pi/2 is -Z (chin/neck)
            ca = math.cos(ang)
            sa = math.sin(ang)
            # Soft gothic pointed crest at top (sa > 0), fuller drape at bottom sides (sa < 0)
            lx = ca * rx
            lz = sa * rz
            if sa > 0.0:
                lz += (sa ** 3) * peak
            else:
                # Wider draped cowl folds around the jaw/collar
                lx *= 1.0 + (-sa) * 0.16
            # Subtle cloth crease ripples along sides
            fold = 0.012 * math.sin(ang * 6.0 + s_idx * 0.7) * (1.0 - abs(sa) * 0.4)
            lx += ca * fold
            # Rotate local (0, lz) in Y-Z plane by pitch
            y = yc - lz * sp
            z = zc + lz * cp
            ring.append((lx, y, z))
        rings.append(ring)

    # Also add an inner folded rim returning slightly inward at the face opening so the
    # hood has real heavy cloth thickness rather than paper-thin edges.
    inner_rim = []
    yc0, zc0, rx0, rz0, pitch0, peak0 = stations[0]
    cp0, sp0 = math.cos(pitch0), math.sin(pitch0)
    for i in range(segs):
        ang = i * (2.0 * math.pi / segs)
        ca, sa = math.cos(ang), math.sin(ang)
        lx = ca * (rx0 * 0.80)
        lz = sa * (rz0 * 0.82)
        if sa > 0.0:
            lz += (sa ** 3) * (peak0 * 0.5)
        y = (yc0 - 0.08) - lz * sp0
        z = zc0 + lz * cp0
        inner_rim.append((lx, y, z))
    rings.insert(0, inner_rim)

    add_loft(bm, rings, close_loop=True, cap_start=False, cap_end=True)

    # Draped collar shawl under the chin connecting the front of the hood to the chest
    collar_rings = []
    for k, (z, rx, ry, yc) in enumerate([
        (2.22, 0.25, 0.22, 0.16),
        (2.12, 0.34, 0.27, 0.15),
        (2.00, 0.40, 0.30, 0.13),
    ]):
        c_ring = []
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            fold = 0.012 * math.sin(ang * 7.0)
            c_ring.append((math.cos(ang) * (rx + fold), yc + math.sin(ang) * (ry + fold), z))
        collar_rings.append(c_ring)
    add_loft(bm, collar_rings, close_loop=True, cap_start=True, cap_end=True)

    hood_outer = create_mesh_object("HoodOuter", bm, mat_robe, parent=root, smooth=True)

    # Pitch-black unshaded faceless void recessed inside the hood opening
    bm_void = bmesh.new()
    add_uv_sphere(bm_void, (0.0, 0.22, 2.41), (0.165, 0.155, 0.215), u_segs=16, v_segs=12)
    hood_void = create_mesh_object("HoodVoid", bm_void, mat_void, parent=root, smooth=True)
    return hood_outer, hood_void


def build_left_arm(root, mat_robe):
    """Articulated Left Arm with clean flared gothic sleeve and cohesive grasping claw hand.

    Pivots at left shoulder (-0.52, 0.10, 2.02) so rotating around +X in Godot
    reaches the arm straight forward toward the player's camera/throat.
    """
    pivot = bpy.data.objects.new("LeftArmPivot", None)
    pivot.location = (-0.52, 0.10, 2.02)
    bpy.context.collection.objects.link(pivot)
    pivot.parent = root

    bm = bmesh.new()
    segs = 16

    # Clean, distinct hanging monastic sleeve descending from shoulder (0,0,0) down to wrist (-0.05, 0.22, -0.78)
    # With a dramatic flared sleeve cuff draping beneath the forearm
    arm_slices = [
        # (center_x, center_y, center_z, rx, ry_front, ry_back)
        (0.02, 0.00, 0.02, 0.13, 0.14, 0.14),   # Shoulder cap
        (-0.04, 0.04, -0.18, 0.12, 0.13, 0.14), # Upper arm
        (-0.07, 0.09, -0.40, 0.13, 0.14, 0.17), # Elbow
        (-0.06, 0.16, -0.60, 0.15, 0.15, 0.24), # Flared sleeve mid
        (-0.05, 0.23, -0.76, 0.17, 0.16, 0.30), # Wide gothic bell-sleeve cuff
    ]
    rings = []
    for idx, (cx, cy, cz, rx, ry_f, ry_b) in enumerate(arm_slices):
        ring = []
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            ca, sa = math.cos(ang), math.sin(ang)
            ry = ry_f if sa >= 0.0 else ry_b
            fold = 0.012 * math.sin(ang * 5.0 + idx * 0.6)
            # Trailing point at bottom-back of wide gothic sleeve
            z_drop = -0.14 * (-sa) if (idx == len(arm_slices) - 1 and sa < 0.0) else 0.0
            ring.append((cx + ca * (rx + fold), cy + sa * (ry + fold), cz + z_drop))
        rings.append(ring)
    add_loft(bm, rings, close_loop=True, cap_start=True, cap_end=True)

    # --- Cohesive sculpted gaunt wrist & palm emerging cleanly from sleeve cuff ---
    # Local orientation when hanging down: -Z is toward fingertips, +Y is palm-inside (front),
    # +X is medial (thumb side, toward body center). When rotated +X (~80-90 deg) in Godot,
    # -Z points straight toward the camera/throat, +Y points upward/inward, and curled fingers
    # hook around the player's throat.
    palm_slices = [
        # (cx, cy, cz, rx, ry)
        (-0.050, 0.225, -0.74, 0.040, 0.034),  # Forearm/wrist inside cuff
        (-0.050, 0.236, -0.81, 0.038, 0.030),  # Narrow bony wrist
        (-0.050, 0.252, -0.87, 0.052, 0.028),  # Mid palm
        (-0.050, 0.266, -0.93, 0.056, 0.024),  # Knuckle ridge (wide, flattened)
    ]
    p_segs = 12
    p_rings = []
    for cx, cy, cz, rx, ry in palm_slices:
        ring = []
        for i in range(p_segs):
            ang = i * (2.0 * math.pi / p_segs)
            ring.append((cx + math.cos(ang) * rx, cy + math.sin(ang) * ry, cz))
        p_rings.append(ring)
    add_loft(bm, p_rings, close_loop=True, cap_start=True, cap_end=True)

    def add_articulated_finger(base_pos, dir1, len1, dir2, len2, r_base, r_mid, r_tip):
        """Build a single continuous lofted 2-segment curved finger with zero gaps."""
        p0 = Vector(base_pos)
        d1 = Vector(dir1).normalized()
        p1 = p0 + d1 * len1
        d2 = Vector(dir2).normalized()
        p2 = p1 + d2 * len2

        def _frame(d):
            ref = Vector((1.0, 0.0, 0.0)) if abs(d.x) < 0.85 else Vector((0.0, 1.0, 0.0))
            u = d.cross(ref).normalized()
            v = d.cross(u).normalized()
            return u, v

        f_segs = 8
        pts = [
            (p0 - d1 * 0.014, d1, r_base * 1.08),
            (p0, d1, r_base),
            (p0 + d1 * (len1 * 0.52), d1, r_base * 0.92),
            (p1, (d1 + d2).normalized(), r_mid),
            (p1 + d2 * (len2 * 0.55), d2, r_mid * 0.82),
            (p2, d2, r_tip),
        ]
        f_rings = []
        for pt, tangent, rad in pts:
            u, v = _frame(tangent)
            ring = []
            for i in range(f_segs):
                ang = i * (2.0 * math.pi / f_segs)
                pos = pt + (u * math.cos(ang) + v * math.sin(ang)) * rad
                ring.append((pos.x, pos.y, pos.z))
            f_rings.append(ring)
        add_loft(bm, f_rings, close_loop=True, cap_start=True, cap_end=True)

    # 4 elongated, cleanly aligned curved grasping fingers rooted directly in the knuckle ridge
    # Slight outward splay in X + curling inward toward +Y (gripping claw)
    knuckle_z = -0.925
    knuckle_y = 0.266
    finger_specs = [
        # (x_offset, y_offset, z_offset, splay_x, len1, len2, r_base)
        (-0.044, -0.002, 0.006, -0.22, 0.068, 0.056, 0.0115),  # Pinky (outer -X)
        (-0.016,  0.002, 0.000, -0.07, 0.080, 0.066, 0.0125),  # Ring
        ( 0.014,  0.004, -0.002, 0.06, 0.086, 0.070, 0.0130),  # Middle (longest)
        ( 0.042,  0.001, 0.004,  0.20, 0.076, 0.062, 0.0125),  # Index (inner +X)
    ]
    for fx, fy, fz, splay_x, l1, l2, rb in finger_specs:
        base = (-0.050 + fx, knuckle_y + fy, knuckle_z + fz)
        # Proximal phalanx extends down/forward (-Z, slight +Y)
        d1 = (splay_x * 0.65, 0.34, -0.94)
        # Distal phalanx hooks inward (+Y) into a tense throat-gripping claw
        d2 = (splay_x * 0.25, 0.78, -0.62)
        add_articulated_finger(base, d1, l1, d2, l2, rb, rb * 0.84, rb * 0.45)

    # Opposable thumb rooted directly on the medial (+X) palm edge, hooking inward to oppose fingers
    thumb_base = (-0.050 + 0.048, 0.254, -0.865)
    add_articulated_finger(
        thumb_base,
        (0.58, 0.48, -0.66),
        0.058,
        (0.18, 0.86, -0.48),
        0.050,
        0.0145,
        0.0118,
        0.0065,
    )

    create_mesh_object("LeftArm", bm, mat_robe, parent=pivot, smooth=True)
    return pivot


def build_right_arm_and_bell(root, mat_robe, mat_iron):
    """Articulated Right Arm holding the clean, distinct heavy iron hand-bell.

    Pivots at right shoulder (0.52, 0.10, 2.02).
    HandBellPivot is parented to RightArmPivot so raising/swinging RightArmPivot
    smoothly raises the bell overhead and violently slams it down into the camera!
    """
    pivot = bpy.data.objects.new("RightArmPivot", None)
    pivot.location = (0.52, 0.10, 2.02)
    bpy.context.collection.objects.link(pivot)
    pivot.parent = root

    bm_arm = bmesh.new()
    segs = 16

    # Right arm bent forward holding the heavy iron bell out in front of the right side.
    # Path from shoulder (0, 0, 0) -> elbow (0.06, 0.16, -0.34) -> wrist/grip (0.02, 0.64, -0.44)
    # Build clean tubular/flared sleeve along this path with crisp hanging gothic drapery under forearm.
    arm_stations = [
        # (pos, tangent_pitch_x, rx, r_top, r_bot)
        (Vector((0.00, 0.00, 0.02)), 0.15, 0.13, 0.13, 0.14),
        (Vector((0.05, 0.08, -0.18)), 0.35, 0.125, 0.12, 0.14),
        (Vector((0.06, 0.22, -0.36)), 0.85, 0.135, 0.125, 0.18),  # Elbow bend
        (Vector((0.04, 0.42, -0.42)), 1.32, 0.145, 0.12, 0.28),   # Forearm with hanging gothic sleeve
        (Vector((0.02, 0.58, -0.44)), 1.48, 0.155, 0.115, 0.34),  # Wide flared cuff
    ]
    rings = []
    for idx, (pos, pitch, rx, r_top, r_bot) in enumerate(arm_stations):
        ring = []
        cp, sp = math.cos(pitch), math.sin(pitch)
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            ca, sa = math.cos(ang), math.sin(ang)
            r_vert = r_top if sa >= 0.0 else r_bot
            fold = 0.010 * math.sin(ang * 5.0 + idx * 0.5)
            lx = ca * (rx + fold)
            # Local cross-section axis perpendicular to arm direction
            lz = sa * (r_vert + fold)
            # Transform (lx, 0, lz) by pitch around X (0 = straight down, pi/2 = straight forward +Y)
            # Wait: when pitch=0 (vertical), cross section is in X-Y; when pitch=pi/2 (forward +Y), cross section is in X-Z.
            y = pos.y + lz * cp
            z = pos.z + lz * sp
            # Make the bottom of the flared cuff droop naturally straight down (-Z)
            if idx >= 3 and sa < 0.0:
                z -= (-sa) * (0.08 if idx == 3 else 0.14)
            ring.append((pos.x + lx, y, z))
        rings.append(ring)
    add_loft(bm_arm, rings, close_loop=True, cap_start=True, cap_end=True)

    # Clenched gaunt hand gripping the iron bell handle at local (0.02, 0.65, -0.45)
    grip_local = Vector((0.02, 0.65, -0.45))
    add_uv_sphere(bm_arm, grip_local, (0.068, 0.082, 0.062), u_segs=10, v_segs=8)
    create_mesh_object("RightArm", bm_arm, mat_robe, parent=pivot, smooth=True)

    # HandBellPivot parented to RightArmPivot at the hand grip
    bell_pivot = bpy.data.objects.new("HandBellPivot", None)
    bell_pivot.location = grip_local
    bpy.context.collection.objects.link(bell_pivot)
    bell_pivot.parent = pivot

    # Short heavy iron grip ring + forged chain links descending to the bell crown
    bm_chain = bmesh.new()
    # Forged top handle bar gripped by the hand
    add_cylinder(bm_chain, (0.0, 0.0, 0.0), 0.024, 0.024, 0.14, 8, rot=(0.0, math.pi * 0.5, 0.0))
    # Forged iron loop & 3 chunky chain links down to Z = -0.22
    for i in range(3):
        lz = -0.055 - i * 0.068
        rz = math.pi * 0.5 if (i % 2 == 1) else 0.0
        for sx in (-0.022, 0.022):
            px = sx * math.cos(rz)
            py = sx * math.sin(rz)
            add_box(bm_chain, (px, py, lz), (0.016, 0.016, 0.072), rot=(0.0, 0.0, rz))
        add_box(bm_chain, (0.0, 0.0, lz + 0.032), (0.058, 0.016, 0.016), rot=(0.0, 0.0, rz))
        add_box(bm_chain, (0.0, 0.0, lz - 0.032), (0.058, 0.016, 0.016), rot=(0.0, 0.0, rz))
    create_mesh_object("BellChain", bm_chain, mat_iron, parent=bell_pivot, smooth=False)

    # Clean, distinct heavy gothic iron hand-bell (sculpted lathe profile)
    bm_bell = bmesh.new()
    bell_segs = 20
    # Bell top crown at z = -0.22 down to flared lip at z = -0.66
    bell_profile = [
        (-0.21, 0.038),  # Crown shackle neck
        (-0.24, 0.078),  # Crown cap
        (-0.27, 0.108),  # Upper shoulder
        (-0.31, 0.122),  # Upper rib band
        (-0.33, 0.114),  # Waist inset
        (-0.42, 0.130),  # Mid waist
        (-0.50, 0.158),  # Sound bow flare
        (-0.57, 0.198),  # Wide gothic bell flare
        (-0.61, 0.228),  # Heavy outer sound lip
        (-0.64, 0.236),  # Beveled bottom rim
        (-0.65, 0.205),  # Inner lip thickness
        (-0.58, 0.168),  # Inner bell cavity wall
        (-0.36, 0.095),  # Inner bell vault
    ]
    b_rings = []
    for bz, br in bell_profile:
        ring = []
        for i in range(bell_segs):
            ang = i * (2.0 * math.pi / bell_segs)
            ring.append((math.cos(ang) * br, math.sin(ang) * br, bz))
        b_rings.append(ring)
    add_loft(bm_bell, b_rings, close_loop=True, cap_start=True, cap_end=True)

    # Raised gothic decorative iron bands around the bell for crisp white rim highlights
    for band_z, band_r, band_h in [(-0.305, 0.128, 0.020), (-0.545, 0.192, 0.022), (-0.618, 0.240, 0.024)]:
        add_cylinder(bm_bell, (0.0, 0.0, band_z), band_r, band_r, band_h, bell_segs, cap_ends=True)

    # Heavy iron clapper rod & bulbous striker hanging below the bell mouth
    add_cylinder(bm_bell, (0.0, 0.0, -0.54), 0.018, 0.014, 0.30, 8)
    add_uv_sphere(bm_bell, (0.0, 0.0, -0.69), (0.056, 0.056, 0.064), u_segs=12, v_segs=8)

    create_mesh_object("IronHandBell", bm_bell, mat_iron, parent=bell_pivot, smooth=True)
    return pivot, bell_pivot


def build_bellringer():
    clear_scene()
    mat_robe = make_material("BellringerRobe", (0.06, 0.06, 0.06, 1.0), 0.92, 0.0)
    mat_iron = make_material("BellringerIron", (0.28, 0.28, 0.30, 1.0), 0.50, 0.72)
    mat_void = make_material("BellringerVoid", (0.0, 0.0, 0.0, 1.0), 1.0, 0.0)

    root = bpy.data.objects.new("FacelessBellringerRoot", None)
    bpy.context.collection.objects.link(root)

    build_robe_body(root, mat_robe)
    build_tattered_mantle(root, mat_robe)
    build_hood(root, mat_robe, mat_void)
    build_left_arm(root, mat_robe)
    build_right_arm_and_bell(root, mat_robe, mat_iron)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        use_selection=False,
        export_lights=False,
        export_cameras=False,
        export_apply=False,
    )
    print(f"Exported refined Bellringer to {OUT_PATH}")


if __name__ == "__main__":
    build_bellringer()
