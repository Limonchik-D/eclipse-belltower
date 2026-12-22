#!/usr/bin/env python3
"""Generate gothic 3D .glb assets for Eclipse Belltower using Blender."""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_DIR = "/workspace/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color=(0.78, 0.78, 0.78, 1.0), roughness=0.85, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_lights=False,
        export_cameras=False,
        export_apply=True,
    )
    print(f"Exported {path}")


def add_box(bm, center, size, rot=(0.0, 0.0, 0.0)):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_cylinder(bm, center, radius_bottom, radius_top, depth, segments=12, rot=(0.0, 0.0, 0.0)):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
    )
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=depth,
        matrix=mat,
    )


def create_mesh_object(name, bm, mat):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# 1. Hanging Gothic Iron Lantern (FPS Viewmodel, no arm/hand)
# ---------------------------------------------------------------------------
def build_gothic_lantern():
    clear_scene()
    mat_iron = make_material("LanternIron", (0.08, 0.08, 0.09, 1.0), 0.55, 0.6)
    mat_core = make_material("LanternCore", (1.0, 1.0, 1.0, 1.0), 0.1, 0.0)

    # Root empty at the iron hanging bail grip
    # Note: Blender (X, Y, Z) -> Godot (X, Z, -Y), so +Y is forward (-Z in Godot), -Y is toward camera (+Z in Godot)
    root = bpy.data.objects.new("LanternRoot", None)
    bpy.context.collection.objects.link(root)

    # ------------------------------------------------------------------
    # Short Wrought-Iron Suspension Chain extending upward from the bail
    # ------------------------------------------------------------------
    bm_chain = bmesh.new()
    num_links = 6
    link_step = 0.036
    link_start_z = 0.056
    for i in range(num_links):
        lz = link_start_z + i * link_step
        rot_z = math.pi * 0.5 if (i % 2 == 1) else 0.0
        # Two vertical side bars of the forged rectangular link
        for sx in (-0.011, 0.011):
            px = sx * math.cos(rot_z)
            py = sx * math.sin(rot_z)
            add_box(bm_chain, (px, py, lz), (0.0075, 0.0075, 0.044), rot=(0.0, 0.0, rot_z))
        # Top and bottom crossbars of the link
        add_box(bm_chain, (0.0, 0.0, lz + 0.019), (0.028, 0.0075, 0.0075), rot=(0.0, 0.0, rot_z))
        add_box(bm_chain, (0.0, 0.0, lz - 0.019), (0.028, 0.0075, 0.0075), rot=(0.0, 0.0, rot_z))
    chain_obj = create_mesh_object("LanternChain", bm_chain, mat_iron)
    chain_obj.parent = root

    # ------------------------------------------------------------------
    # Wrought-Iron Gothic Censer / Lantern Body (suspended from chain)
    # ------------------------------------------------------------------
    bm_body = bmesh.new()

    # Forged top hanging bail ring (horizontal torus-like ring built from segments)
    ring_r = 0.032
    ring_segs = 12
    for i in range(ring_segs):
        a0 = i * (2.0 * math.pi / ring_segs)
        a1 = (i + 1) * (2.0 * math.pi / ring_segs)
        am = 0.5 * (a0 + a1)
        seg_len = 2.0 * ring_r * math.sin(math.pi / ring_segs) + 0.006
        add_box(
            bm_body,
            (math.cos(am) * ring_r, 0.0, 0.015 + math.sin(am) * ring_r),
            (0.011, 0.011, seg_len),
            rot=(0.0, am, 0.0),
        )

    # Heavy forged chain link connecting bail to spire finial
    add_box(bm_body, (-0.009, 0.0, -0.026), (0.007, 0.009, 0.032))
    add_box(bm_body, (0.009, 0.0, -0.026), (0.007, 0.009, 0.032))
    add_box(bm_body, (0.0, 0.0, -0.012), (0.024, 0.009, 0.007))
    add_box(bm_body, (0.0, 0.0, -0.040), (0.024, 0.009, 0.007))

    # Pointed Gothic spire finial & cross-crocket cap
    add_cylinder(bm_body, (0.0, 0.0, -0.062), 0.016, 0.003, 0.048, 6)
    add_box(bm_body, (0.0, 0.0, -0.066), (0.036, 0.008, 0.008))
    # Steep hexagonal Gothic cathedral roof hood
    add_cylinder(bm_body, (0.0, 0.0, -0.104), 0.088, 0.018, 0.068, 6, rot=(0.0, 0.0, math.pi / 6.0))
    # Ornate stepped hexagonal crown eaves
    add_cylinder(bm_body, (0.0, 0.0, -0.142), 0.098, 0.094, 0.018, 6, rot=(0.0, 0.0, math.pi / 6.0))

    # 6 vertical wrought-iron Gothic cage struts (offset by 30 deg so -Y camera-facing side is wide open!)
    cage_r = 0.078
    cage_top = -0.148
    cage_bot = -0.302
    cage_mid = 0.5 * (cage_top + cage_bot)
    cage_h = cage_top - cage_bot
    for i in range(6):
        ang = i * (math.pi / 3.0) + math.pi / 6.0
        x = math.cos(ang) * cage_r
        y = math.sin(ang) * cage_r
        # Main vertical iron corner bar
        add_cylinder(bm_body, (x, y, cage_mid), 0.0085, 0.0085, cage_h, 6)
        # Small decorative mid-collar bead on each bar
        add_cylinder(bm_body, (x, y, cage_mid), 0.012, 0.012, 0.014, 6)
        # Sharp upturned Gothic corner pinnacle spike on eaves
        add_cylinder(bm_body, (x * 1.18, y * 1.18, -0.125), 0.010, 0.002, 0.036, 4)

        # Pointed Gothic lancet arch tracery bars spanning to the next strut
        ang_next = (i + 1) * (math.pi / 3.0) + math.pi / 6.0
        x2 = math.cos(ang_next) * cage_r
        y2 = math.sin(ang_next) * cage_r
        mx = 0.5 * (x + x2)
        my = 0.5 * (y + y2)
        face_ang = math.atan2(y2 - y, x2 - x)
        # Left & right angled Gothic arch ribs near top of each window
        q1x = 0.75 * x + 0.25 * x2
        q1y = 0.75 * y + 0.25 * y2
        q2x = 0.25 * x + 0.75 * x2
        q2y = 0.25 * y + 0.75 * y2
        add_box(bm_body, (q1x, q1y, -0.168), (0.044, 0.008, 0.009), rot=(0.0, math.radians(-30), face_ang))
        add_box(bm_body, (q2x, q2y, -0.168), (0.044, 0.008, 0.009), rot=(0.0, math.radians(30), face_ang))
        # Subtle lower gallery iron rail bar
        add_box(bm_body, (mx, my, -0.284), (0.076, 0.008, 0.010), rot=(0.0, 0.0, face_ang))

    # Inner dark iron candle cup & wick holder at bottom center of cage
    add_cylinder(bm_body, (0.0, 0.0, -0.292), 0.030, 0.026, 0.022, 8)
    add_cylinder(bm_body, (0.0, 0.0, -0.275), 0.012, 0.012, 0.016, 8)

    # Lower hexagonal Gothic censer dish, ribbed bowl & hanging drop finial
    add_cylinder(bm_body, (0.0, 0.0, -0.310), 0.094, 0.098, 0.022, 6, rot=(0.0, 0.0, math.pi / 6.0))
    add_cylinder(bm_body, (0.0, 0.0, -0.342), 0.046, 0.088, 0.044, 6, rot=(0.0, 0.0, math.pi / 6.0))
    add_cylinder(bm_body, (0.0, 0.0, -0.382), 0.004, 0.024, 0.048, 6, rot=(0.0, 0.0, math.pi / 6.0))

    body_obj = create_mesh_object("LanternBody", bm_body, mat_iron)
    body_obj.parent = root

    # ------------------------------------------------------------------
    # Glowing White Flame / Core inside the open iron cage
    # ------------------------------------------------------------------
    bm_core = bmesh.new()
    # Rounded luminous flame base sitting cleanly above candle cup
    add_cylinder(bm_core, (0.0, 0.0, -0.246), 0.018, 0.033, 0.030, 12)
    # Full teardrop flame body
    add_cylinder(bm_core, (0.0, 0.0, -0.210), 0.033, 0.018, 0.046, 12)
    # Tapered flickering flame tongue reaching toward the crown
    add_cylinder(bm_core, (0.0, 0.0, -0.168), 0.018, 0.002, 0.044, 12)
    core_obj = create_mesh_object("LanternCore", bm_core, mat_core)
    core_obj.parent = root

    # ------------------------------------------------------------------
    # Hinged Front/Camera-Side Wrought-Iron Shutter Door
    # Pivots on the front-left cage strut (-0.068, -0.039, -0.225)
    # When closed (rot=0): wraps across the camera-facing (-Y) & front-right openings
    # When open (rot=-1.85 in Godot Y): swings outward to the left, clearly exposing the flame
    # ------------------------------------------------------------------
    shutter_pivot = bpy.data.objects.new("ShutterPivot", None)
    shutter_pivot.location = (-0.068, -0.039, -0.225)
    bpy.context.collection.objects.link(shutter_pivot)
    shutter_pivot.parent = root

    bm_shutter = bmesh.new()
    # Main wrought-iron shutter door spanning across the camera-facing (-Y) window
    add_box(bm_shutter, (0.068, -0.034, 0.0), (0.088, 0.012, 0.148), rot=(0.0, 0.0, 0.0))
    # Side angled wing covering the adjacent right-front opening when closed
    add_box(bm_shutter, (0.126, -0.004, 0.0), (0.068, 0.012, 0.148), rot=(0.0, 0.0, math.radians(52)))
    # Horizontal riveted iron reinforcement straps on the shutter
    add_box(bm_shutter, (0.068, -0.042, 0.042), (0.092, 0.012, 0.016))
    add_box(bm_shutter, (0.068, -0.042, -0.042), (0.092, 0.012, 0.016))
    shutter_obj = create_mesh_object("LanternShutter", bm_shutter, mat_iron)
    shutter_obj.parent = shutter_pivot

    export_glb("gothic_lantern.glb")



# ---------------------------------------------------------------------------
# 2. Massive Gothic Stone Column (height = 6.0m)
# ---------------------------------------------------------------------------
def build_gothic_column():
    clear_scene()
    mat_stone = make_material("CryptStone", (0.72, 0.72, 0.72, 1.0), 0.92, 0.0)
    bm = bmesh.new()

    # Stepped octagonal plinth base
    add_box(bm, (0, 0, 0.22), (1.35, 1.35, 0.44))
    add_cylinder(bm, (0, 0, 0.58), 0.68, 0.56, 0.30, 8)
    add_cylinder(bm, (0, 0, 0.80), 0.54, 0.48, 0.18, 12)

    # Main central shaft
    add_cylinder(bm, (0, 0, 3.0), 0.44, 0.42, 4.3, 12)

    # 8 attached Gothic colonnettes (clustered shafts) around the main column
    for i in range(8):
        ang = i * (math.pi / 4.0)
        x = math.cos(ang) * 0.43
        y = math.sin(ang) * 0.43
        add_cylinder(bm, (x, y, 3.0), 0.11, 0.105, 4.3, 8)

    # Mid-shaft stone binding ring
    add_cylinder(bm, (0, 0, 2.95), 0.56, 0.56, 0.18, 12)

    # Carved capital & abacus
    add_cylinder(bm, (0, 0, 5.25), 0.48, 0.72, 0.42, 8)
    add_box(bm, (0, 0, 5.62), (1.42, 1.42, 0.34))
    add_box(bm, (0, 0, 5.88), (1.58, 1.58, 0.22))

    create_mesh_object("GothicColumn", bm, mat_stone)
    export_glb("gothic_column.glb")


# ---------------------------------------------------------------------------
# 3. Pointed Gothic Ribbed Arch / Vault Bay (span 9.6m X, depth 4.8m Y, height 6.8m Z)
# ---------------------------------------------------------------------------
def build_vault_rib_arch():
    clear_scene()
    mat_stone = make_material("VaultStone", (0.68, 0.68, 0.68, 1.0), 0.92, 0.0)
    bm = bmesh.new()

    # Build a grand pointed Gothic arch rib spanning X from -4.8 to +4.8, springing at Z=4.0 to apex Z=7.2
    half_span = 4.8
    spring_z = 4.0
    apex_z = 7.2
    steps = 10

    for side in (-1.0, 1.0):
        prev_pt = None
        for i in range(steps + 1):
            t = i / float(steps)
            # Pointed ogival arch curve
            x = side * half_span * (1.0 - t) ** 0.85
            z = spring_z + (apex_z - spring_z) * math.sin(t * math.pi * 0.5) ** 0.78
            pt = Vector((x, 0.0, z))
            if prev_pt is not None:
                mid = (prev_pt + pt) * 0.5
                delta = pt - prev_pt
                length = delta.length + 0.12
                angle_y = math.atan2(delta.z, delta.x)
                # Main transverse rib
                add_box(bm, (mid.x, 0.0, mid.z), (length, 0.58, 0.48), rot=(0.0, -angle_y, 0.0))
                # Inner molding rib
                add_box(bm, (mid.x, 0.0, mid.z - 0.16), (length, 0.34, 0.22), rot=(0.0, -angle_y, 0.0))
            prev_pt = pt

    # Keystone boss at apex
    add_box(bm, (0.0, 0.0, apex_z - 0.05), (0.65, 0.78, 0.65))
    add_cylinder(bm, (0.0, 0.0, apex_z - 0.38), 0.24, 0.10, 0.28, 6)

    create_mesh_object("GothicRibArch", bm, mat_stone)
    export_glb("vault_rib_arch.glb")


# ---------------------------------------------------------------------------
# 4. Ruined Stone Sarcophagus / Tomb
# ---------------------------------------------------------------------------
def build_stone_tomb():
    clear_scene()
    mat_stone = make_material("TombStone", (0.74, 0.74, 0.74, 1.0), 0.9, 0.0)
    bm = bmesh.new()

    # Stepped base
    add_box(bm, (0, 0, 0.12), (2.4, 1.28, 0.24))
    add_box(bm, (0, 0, 0.56), (2.15, 1.05, 0.68))

    # Carved gothic relief pilasters along sides
    for sx in (-0.85, -0.3, 0.3, 0.85):
        for sy in (-0.54, 0.54):
            add_box(bm, (sx, sy, 0.56), (0.14, 0.08, 0.62))
    # Slightly shifted/cracked heavy stone slab lid
    add_box(bm, (0.08, 0.06, 0.98), (2.28, 1.16, 0.18), rot=(0.0, 0.0, 0.06))
    # Cross / effigy ridge on lid
    add_box(bm, (0.08, 0.06, 1.11), (1.7, 0.24, 0.10), rot=(0.0, 0.0, 0.06))
    add_box(bm, (-0.35, 0.04, 1.11), (0.24, 0.78, 0.10), rot=(0.0, 0.0, 0.06))

    create_mesh_object("StoneTomb", bm, mat_stone)
    export_glb("stone_tomb.glb")


# ---------------------------------------------------------------------------
# 5. Gothic Iron Candle Stand (Unlit)
# ---------------------------------------------------------------------------
def build_candle_stand():
    clear_scene()
    mat_iron = make_material("StandIron", (0.30, 0.30, 0.32, 1.0), 0.6, 0.5)
    mat_wax = make_material("WaxStub", (0.86, 0.86, 0.84, 1.0), 0.8, 0.0)

    bm = bmesh.new()
    # Tripod feet
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0)
        x = math.cos(ang) * 0.22
        y = math.sin(ang) * 0.22
        add_box(bm, (x, y, 0.10), (0.42, 0.045, 0.055), rot=(0, 0.32, ang))
    # Central iron stem + decorative rings
    add_cylinder(bm, (0, 0, 0.78), 0.032, 0.024, 1.42, 8)
    for z in (0.38, 0.85, 1.28):
        add_cylinder(bm, (0, 0, z), 0.068, 0.068, 0.045, 8)
    # Wide drip pan
    add_cylinder(bm, (0, 0, 1.50), 0.22, 0.26, 0.05, 10)
    # Iron spikes
    for ang, rad in [(0, 0), (0, 0.14), (2.1, 0.14), (4.2, 0.14)]:
        x = math.cos(ang) * rad
        y = math.sin(ang) * rad
        add_cylinder(bm, (x, y, 1.56), 0.012, 0.004, 0.08, 6)
    create_mesh_object("CandleStandIron", bm, mat_iron)

    # Melted unlit wax stubs
    bm_wax = bmesh.new()
    for ang, rad, h in [(0, 0, 0.22), (0, 0.14, 0.14), (2.1, 0.14, 0.18), (4.2, 0.14, 0.11)]:
        x = math.cos(ang) * rad
        y = math.sin(ang) * rad
        add_cylinder(bm_wax, (x, y, 1.52 + h * 0.5), 0.032, 0.028, h, 8)
    create_mesh_object("CandleWax", bm_wax, mat_wax)

    export_glb("candle_stand.glb")


# ---------------------------------------------------------------------------
# 6. Interactive Chain Winch & Lever (with separate LeverPivot node)
# ---------------------------------------------------------------------------
def build_winch_lever():
    clear_scene()
    mat_stone = make_material("WinchStone", (0.68, 0.68, 0.68, 1.0), 0.9, 0.0)
    mat_iron = make_material("WinchIron", (0.26, 0.26, 0.28, 1.0), 0.55, 0.6)

    root = bpy.data.objects.new("WinchRoot", None)
    bpy.context.collection.objects.link(root)

    # Stone pedestal + iron ratchet housing
    bm_base = bmesh.new()
    add_box(bm_base, (0, 0, 0.42), (0.76, 0.62, 0.84))
    add_box(bm_base, (0, 0, 0.88), (0.86, 0.72, 0.10))
    base_obj = create_mesh_object("WinchPedestal", bm_base, mat_stone)
    base_obj.parent = root

    bm_mech = bmesh.new()
    # Two iron cheek plates
    add_box(bm_mech, (-0.18, 0, 1.15), (0.06, 0.38, 0.48))
    add_box(bm_mech, (0.18, 0, 1.15), (0.06, 0.38, 0.48))
    # Horizontal axle & chain drum
    add_cylinder(bm_mech, (0, 0, 1.18), 0.11, 0.11, 0.48, 10, rot=(0, math.radians(90), 0))
    # Toothed ratchet gear on side
    add_cylinder(bm_mech, (0.23, 0, 1.18), 0.20, 0.20, 0.05, 12, rot=(0, math.radians(90), 0))
    for i in range(8):
        ang = i * (math.pi / 4.0)
        add_box(bm_mech, (0.23, math.cos(ang) * 0.21, 1.18 + math.sin(ang) * 0.21), (0.05, 0.05, 0.05), rot=(ang, 0, 0))
    mech_obj = create_mesh_object("WinchMechanism", bm_mech, mat_iron)
    mech_obj.parent = root

    # Animated lever arm pivot
    lever_pivot = bpy.data.objects.new("LeverPivot", None)
    lever_pivot.location = (0.0, 0.0, 1.18)
    bpy.context.collection.objects.link(lever_pivot)
    lever_pivot.parent = root

    bm_lever = bmesh.new()
    add_cylinder(bm_lever, (0, 0, 0.42), 0.028, 0.022, 0.86, 8)
    add_cylinder(bm_lever, (0, 0, 0.88), 0.058, 0.058, 0.12, 10)
    add_box(bm_lever, (0, 0, 0.88), (0.26, 0.045, 0.045))
    lever_obj = create_mesh_object("LeverArm", bm_lever, mat_iron)
    lever_obj.parent = lever_pivot

    export_glb("winch_lever.glb")


# ---------------------------------------------------------------------------
# 7. Heavy Iron Portcullis Gate (width 4.0m, height 4.2m)
# ---------------------------------------------------------------------------
def build_portcullis_gate():
    clear_scene()
    mat_iron = make_material("GateIron", (0.24, 0.24, 0.26, 1.0), 0.55, 0.65)
    bm = bmesh.new()

    width = 4.0
    height = 4.2
    # Vertical iron bars with sharp forged spikes at bottom
    num_bars = 9
    for i in range(num_bars):
        x = -width * 0.5 + (width / (num_bars - 1)) * i
        add_box(bm, (x, 0, height * 0.5 + 0.18), (0.09, 0.09, height - 0.18))
        # Bottom spike
        add_cylinder(bm, (x, 0, 0.08), 0.005, 0.065, 0.26, 4)

    # Horizontal riveted crossbars
    for z in (0.45, 1.35, 2.25, 3.15, 4.05):
        add_box(bm, (0, 0, z), (width + 0.18, 0.13, 0.11))
        # Rivet studs at intersections
        for i in range(num_bars):
            x = -width * 0.5 + (width / (num_bars - 1)) * i
            add_box(bm, (x, 0, z), (0.14, 0.17, 0.15))

    create_mesh_object("PortcullisGate", bm, mat_iron)
    export_glb("portcullis_gate.glb")


# ---------------------------------------------------------------------------
# 8. Hanging Iron Chain (length ~3.2m)
# ---------------------------------------------------------------------------
def build_hanging_chain():
    clear_scene()
    mat_iron = make_material("ChainIron", (0.26, 0.26, 0.28, 1.0), 0.6, 0.6)
    bm = bmesh.new()

    num_links = 14
    link_step = 0.22
    for i in range(num_links):
        z = -i * link_step
        rot_z = math.pi * 0.5 if (i % 2 == 1) else 0.0
        # Build chunky rectangular chain link
        for sx in (-0.055, 0.055):
            px = sx * math.cos(rot_z)
            py = sx * math.sin(rot_z)
            add_box(bm, (px, py, z), (0.032, 0.032, 0.24), rot=(0, 0, rot_z))
        add_box(bm, (0, 0, z + 0.105), (0.14, 0.032, 0.032), rot=(0, 0, rot_z))
        add_box(bm, (0, 0, z - 0.105), (0.14, 0.032, 0.032), rot=(0, 0, rot_z))

    # Heavy iron hook / shackle at the bottom
    add_cylinder(bm, (0, 0, -num_links * link_step - 0.08), 0.075, 0.055, 0.18, 8)
    create_mesh_object("HangingChain", bm, mat_iron)
    export_glb("hanging_chain.glb")


# ---------------------------------------------------------------------------
# 9. Scattered Gothic Stone Debris Cluster
# ---------------------------------------------------------------------------
def build_stone_debris():
    clear_scene()
    mat_stone = make_material("DebrisStone", (0.72, 0.72, 0.72, 1.0), 0.92, 0.0)
    bm = bmesh.new()

    chunks = [
        ((0.0, 0.0, 0.20), (0.75, 0.48, 0.38), (0.12, -0.08, 0.35)),
        ((0.55, 0.25, 0.14), (0.45, 0.38, 0.28), (-0.18, 0.22, 1.1)),
        ((-0.48, 0.32, 0.12), (0.52, 0.32, 0.24), (0.08, 0.15, -0.6)),
        ((0.18, -0.42, 0.10), (0.36, 0.34, 0.20), (0.25, -0.14, 0.8)),
        ((-0.25, -0.35, 0.08), (0.28, 0.24, 0.16), (-0.1, 0.3, 2.1)),
    ]
    for pos, size, rot in chunks:
        add_box(bm, pos, size, rot=rot)

    create_mesh_object("StoneDebris", bm, mat_stone)
    export_glb("stone_debris.glb")


# ---------------------------------------------------------------------------
# 10. Colossal Eclipse Cathedral Bell (for Act I Nave Finale)
# ---------------------------------------------------------------------------
def build_cathedral_bell():
    clear_scene()
    mat_bell = make_material("CathedralBell", (0.36, 0.36, 0.38, 1.0), 0.5, 0.7)
    bm = bmesh.new()

    # Bell wooden headstock beam
    add_box(bm, (0, 0, 2.35), (3.4, 0.55, 0.48))
    # Bell crown & waist & flared sound bow
    add_cylinder(bm, (0, 0, 1.85), 0.65, 0.48, 0.55, 16)
    add_cylinder(bm, (0, 0, 1.20), 0.92, 0.65, 0.85, 16)
    add_cylinder(bm, (0, 0, 0.45), 1.38, 0.92, 0.72, 16)
    # Heavy bell lip rim
    add_cylinder(bm, (0, 0, 0.04), 1.48, 1.38, 0.18, 16)
    # Clapper hanging underneath
    add_cylinder(bm, (0, 0, -0.10), 0.22, 0.10, 0.55, 10)

    create_mesh_object("CathedralBell", bm, mat_bell)
    export_glb("cathedral_bell.glb")


if __name__ == "__main__":
    build_gothic_lantern()
    build_gothic_column()
    build_vault_rib_arch()
    build_stone_tomb()
    build_candle_stand()
    build_winch_lever()
    build_portcullis_gate()
    build_hanging_chain()
    build_stone_debris()
    build_cathedral_bell()
    print("All gothic models built successfully.")
