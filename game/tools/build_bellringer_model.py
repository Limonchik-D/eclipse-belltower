"""Скелетная модель Безликого Звонаря: пальцы, пустота капюшона, Normal Map и пять клипов в одном .glb.

Офлайн-инструмент, в рантайм не входит. Запуск в открытом Blender (через MCP) или в фоне:
    blender --background --python game/tools/build_bellringer_model.py [-- --no-bake]
Исходники: assets_raw/models/bellringer_raw.fbx (1.96 млн) и assets_raw/animations/bellringer/*.fbx (Mixamo).
Сначала собрать колокол: build_handbell.py. Оси — как в forge.py: лицо в -Y, верх +Z, рост 2.8 м.
"""
import importlib
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import bake_normals
import bellringer_clips as clips
import bellringer_hands as hands
import build_handbell
import forge

for module in (bake_normals, clips, hands, build_handbell, forge):
    importlib.reload(module)

ROOT = TOOLS.parents[1]
RAW = ROOT / "assets_raw/models/bellringer_raw.fbx"
ANIMATIONS = ROOT / "assets_raw/animations/bellringer"
BLEND = ROOT / "assets_raw/models/bellringer_model.blend"
HANDBELL_BLEND = ROOT / "assets_raw/models/bellringer_handbell.blend"
GLB = ROOT / "game/assets/models/bellringer.glb"
NORMAL_MAP = ROOT / "game/assets/textures/bellringer_normal.png"
P = clips.PREFIX

# Как high-poly ложится на зариганный меш: найдено подбором при подготовке к Mixamo
RAW_SCALE, RAW_SHIFT = 279.9415, (0.00098, -0.00178, 1.39907)
SOCKET = "BellSocket"
# Глубже этой плоскости внутри капюшона всё пустота, даже то, что смотрит вперёд: заглушка горла
VOID_DEPTH = -0.09
# Полочка между кромкой капюшона и шарфом (полуширина, низ, верх, передний край): под фонарём светилась, как глаза
VOID_SHELF = (0.135, 2.155, 2.23, -0.17)

# Монтаж удара: (секунда в игре, кадр Mixamo). Левая рука у горла к 0.36 с, колокол над головой к 0.80, удар в 1.02
STRIKE_TIME = 1.02
STRIKE_KEYS = [(0.0, 2), (0.36, 11), (0.80, 20), (STRIKE_TIME, 24.4), (1.14, 27), (1.60, 34)]
STRIKE_LENGTH = 1.60
# Запястье левой руки, пока она держит игрока за ворот
THROAT = (0.10, -0.98, 1.66)
# Камера игрока в миг удара (KillSequence: 1.40 м перед Звонарём) и откуда в неё приходит раструб: сверху вниз
CAMERA = Vector((0.0, -1.40, 1.79))
STRIKE_DIRECTION = Vector((0.10, -0.74, -0.66)).normalized()
# От середины рукояти до камеры: раструб кончается в 0.475 м от неё
STRIKE_REACH = 0.50


def import_base(collection):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(ANIMATIONS / "bellringer_base.fbx"))
    new = [o for o in bpy.data.objects if o not in before]
    armature = next(o for o in new if o.type == "ARMATURE")
    mesh = next(o for o in new if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    for obj in new:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    armature.name = armature.data.name = "Armature"
    mesh.name = mesh.data.name = "Bellringer"
    for obj in new:
        for owner in list(obj.users_collection):
            owner.objects.unlink(obj)
        collection.objects.link(obj)
    if mesh.data.has_custom_normals:
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    mesh.data.polygons.foreach_set("use_smooth", [True] * len(mesh.data.polygons))
    return armature, mesh


def import_high(collection):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(RAW))
    high = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    bpy.context.view_layer.update()
    high.matrix_world = Matrix.Translation(RAW_SHIFT) @ Matrix.Scale(RAW_SCALE, 4) @ high.matrix_world
    high.data.polygons.foreach_set("use_smooth", [True] * len(high.data.polygons))
    high.name = "Bellringer_high"
    for owner in list(high.users_collection):
        owner.objects.unlink(high)
    collection.objects.link(high)
    return high


def mark_void(mesh_object):
    """Всё, что видно изнутри капюшона глубже кромки, получает отдельный материал: чёрную пустоту."""
    mesh = mesh_object.data
    mesh.materials.clear()
    mesh.materials.append(forge.material("BellringerRobe", 0.6))
    mesh.materials.append(forge.material("BellringerVoid", 0.0))
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    marked = set()
    for origin in (Vector((0, 0.0, 2.36)), Vector((0, 0.01, 2.44)), Vector((0, -0.02, 2.30))):
        for i in range(120):
            for k in range(240):
                polar, turn = math.pi * (i + 0.5) / 120, math.tau * k / 240
                ray = Vector((math.sin(polar) * math.cos(turn), math.sin(polar) * math.sin(turn), math.cos(polar)))
                hit, normal, index, _ = tree.ray_cast(origin, ray, 0.6)
                if index is not None and normal.dot(ray) < 0.0:
                    marked.add(index)
    void = set()
    for index in marked:
        face = bm.faces[index]
        c = face.calc_center_median()
        # Кромка капюшона и валик шарфа смотрят вперёд: они остаются тканью и ловят белый контур
        shelf = abs(c.x) < VOID_SHELF[0] and VOID_SHELF[1] < c.z < VOID_SHELF[2] and c.y > VOID_SHELF[3]
        if c.z > 2.10 and (c.y > VOID_DEPTH or face.normal.y > -0.30 or shelf):
            void.add(index)
    # Зубцы по границе сглаживаем: грань уходит туда, куда смотрит большинство её соседей
    for _ in range(4):
        votes = {f.index: [other.index in void for e in f.edges for other in e.link_faces if other is not f] for f in bm.faces if f.calc_center_median().z > 2.05}
        void = {i for i, near in votes.items() if sum(near) * 2 > len(near)}
    for index in void:
        bm.faces[index].material_index = 1
    count = len(void)
    bm.to_mesh(mesh)
    bm.free()
    return count


def drape_skirt(armature, mesh_object):
    """Подол висит на бёдрах, а не на голенях: авториг сгибал его в коленях, как штанину.

    По бокам ткань идёт за своей ногой, посередине — за обеими сразу, книзу чуть подтягивается голенью.
    """
    mesh, bones, groups = mesh_object.data, armature.data.bones, mesh_object.vertex_groups
    knees = {side: bones[f"{P}{side}Leg"] for side in ("Left", "Right")}
    names = [P + "Hips"] + [f"{P}{side}{part}" for side in knees for part in ("UpLeg", "Leg", "Foot", "ToeBase")]
    owned = {groups[n].index for n in names}

    def is_leg(v):
        bone = knees["Left" if v.co.x > 0 else "Right"]
        t = (v.co.z - bone.tail_local.z) / (bone.head_local.z - bone.tail_local.z)
        out = v.co - bone.tail_local.lerp(bone.head_local, t)
        out.z = 0.0
        return v.co.z < 0.26 or out.length < 0.135 and v.normal.dot(out.normalized()) > 0.1

    # Нога под тканью — связный кусок от подошвы вверх. Близкая к голени кромка подола с ней не соединена
    near = [[] for _ in mesh.vertices]
    for a, b in (e.vertices for e in mesh.edges):
        near[a].append(b)
        near[b].append(a)
    stack = [v.index for v in mesh.vertices if v.co.z < 0.20]
    legs = set(stack)
    while stack:
        for other in near[stack.pop()]:
            if other not in legs and mesh.vertices[other].co.z < 1.0 and is_leg(mesh.vertices[other]):
                legs.add(other)
                stack.append(other)
    # Одиночные вершины внутри голени, не прошедшие отбор, иначе торчали бы из неё шипами
    for _ in range(4):
        legs |= {v.index for v in mesh.vertices if v.co.z < 0.75 and sum(o in legs for o in near[v.index]) * 2 > len(near[v.index])}

    count = 0
    for v in mesh.vertices:
        if v.index in legs or v.co.z > 1.34 or sum(g.weight for g in v.groups if g.group in owned) < 0.98:
            continue
        z = v.co.z
        thigh = float(hands.smooth(1.34, 0.95, np.array(z)))
        shin = SKIRT_SHIN * float(hands.smooth(0.72, 0.36, np.array(z)))
        left = float(hands.smooth(-0.26, 0.26, np.array(v.co.x)))
        weights = {P + "Hips": 1.0 - thigh}
        for side, share in (("Left", left), ("Right", 1.0 - left)):
            weights[f"{P}{side}UpLeg"] = thigh * share * (1.0 - shin)
            weights[f"{P}{side}Leg"] = thigh * share * shin
        for group in owned:
            groups[group].remove([v.index])
        for name, weight in weights.items():
            if weight > 0.004:
                groups[name].add([v.index], weight, "REPLACE")
        count += 1
    return count


def pack_uv(mesh_object):
    """Кистям, поясу и горловине отдаём больше текселей, подолу меньше, пустоте почти ничего. Потом укладка без наложений."""
    bpy.context.view_layer.objects.active = mesh_object
    bpy.ops.object.select_all(action="DESELECT")
    mesh_object.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(mesh_object.data)
    uv = bm.loops.layers.uv.active
    bm.faces.ensure_lookup_table()
    seen = set()
    for start in bm.faces:
        if start.index in seen:
            continue
        island, stack = [], [start]
        seen.add(start.index)
        while stack:
            face = stack.pop()
            island.append(face)
            for loop in face.loops:
                for other in loop.edge.link_loops:
                    if other.face.index in seen:
                        continue
                    if (loop[uv].uv - other.link_loop_next[uv].uv).length < 1e-5 and (loop.link_loop_next[uv].uv - other[uv].uv).length < 1e-5:
                        seen.add(other.face.index)
                        stack.append(other.face)
        center = sum((f.calc_center_median() for f in island), Vector()) / len(island)
        if sum(f.material_index for f in island) > len(island) * 0.9:
            scale = 0.25
        elif abs(center.x) > 0.52 and center.z < 1.50:
            scale = 2.0
        elif 1.25 < center.z < 1.70:
            scale = 1.35
        else:
            scale = 1.0
        for face in island:
            for loop in face.loops:
                loop[uv].uv = loop[uv].uv * scale
    bmesh.update_edit_mesh(mesh_object.data)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True, margin_method="FRACTION", margin=0.003, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def handle_radius(s):
    """Радиус рукояти на расстоянии s от её середины в сторону раструба, м. Запас 1 мм на витки обруча."""
    z = build_handbell.GRIP_Z - s / build_handbell.HEIGHT
    profile = [p for p in build_handbell.HANDLE if p[1] >= 0.174]
    r = np.interp(z, [p[1] for p in profile], [p[0] for p in profile])
    return float(r) * build_handbell.HEIGHT + 0.001


def add_socket(armature, right, grip):
    """Кость-гнездо в кулаке: Y вдоль рукояти от раструба, начало — середина рукояти. К ней крепится BoneAttachment3D."""
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bone = armature.data.edit_bones.new(SOCKET)
    bone.head = right.world(grip.center)
    bone.tail = bone.head - right.direction(grip.axis) * 0.10
    bone.align_roll(right.direction((0.0, 0.0, 1.0)))
    bone.parent = armature.data.edit_bones[P + "RightHand"]
    bone.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")


# Левая кисть: углы сгиба фаланг, градусы
RELAXED = {"Thumb": hands.bend(6, 8, 10), "Index": hands.bend(6, 10, 8), "Middle": hands.bend(10, 14, 10), "Ring": hands.bend(13, 17, 12), "Pinky": hands.bend(15, 18, 12)}
CLAW = {"Thumb": hands.bend(-6, 14, 22), "Index": hands.bend(-2, 32, 24, spread=-5), "Middle": hands.bend(2, 36, 26, spread=-1), "Ring": hands.bend(4, 38, 26, spread=3), "Pinky": hands.bend(4, 36, 24, spread=8)}
REACH = {"Thumb": hands.bend(-14, 4, 8), "Index": hands.bend(-12, 14, 10, spread=-7), "Middle": hands.bend(-8, 16, 12, spread=-2), "Ring": hands.bend(-6, 18, 12, spread=4), "Pinky": hands.bend(-6, 18, 12, spread=10)}
CLENCH = {"Thumb": hands.bend(16, 24, 34), "Index": hands.bend(38, 58, 34), "Middle": hands.bend(42, 60, 36), "Ring": hands.bend(45, 60, 36), "Pinky": hands.bend(46, 58, 34)}


def set_fingers(clip, side, poses):
    """poses — ключи (кадр, поза). Между ключами плавный переход."""
    frames = [f for f, _ in poses]
    table = [hands.pose_quaternions(side, pose) for _, pose in poses]
    for name in table[0]:
        q = np.empty((clip.length, 4))
        for frame in range(clip.length):
            i = max(0, min(int(np.searchsorted(frames, frame, "right")) - 1, len(frames) - 2)) if len(frames) > 1 else 0
            if len(frames) == 1:
                q[frame] = table[0][name]
                continue
            s = float(hands.smooth(frames[i], frames[i + 1], np.array(float(frame))))
            q[frame] = table[i][name].slerp(table[i + 1][name], s)
        clip.rotations[name] = clips.continuous(q)


def build_clips(armature, grip):
    # Пальцы и гнездо колокола в клипах Mixamo не ищем: они свои
    names = [b.name for b in armature.data.bones if b.name != SOCKET and not any("Hand" + finger in b.name for finger in hands.FINGERS)]
    solver = clips.Solver(armature)
    result = {}
    for name, file in (("idle", "Idle"), ("search", "search"), ("patrol", "patrol"), ("chase", "chase"), ("kill_strike", "kill_strike")):
        clip = clips.read(ANIMATIONS / f"{file}.fbx", names)
        if name == "kill_strike":
            clip = strike(clips.retime(clip, STRIKE_KEYS, STRIKE_LENGTH), solver)
        else:
            carry(clip, name)
            set_fingers(clip, "Left", [(0, CLAW if name == "chase" else RELAXED)])
        set_fingers(clip, "Right", [(0, grip.pose)])
        result[name] = clip
    return result


# Какую долю движения голени перенимает кромка подола
SKIRT_SHIN = 0.35
# Насколько рука с колоколом сохраняет размах Mixamo и как отведена от тела: (размах, отведение плеча, сгиб локтя, наклон кисти), градусы
CARRY = {"idle": (1.0, 9, 0, 24), "search": (0.7, 9, 0, 24), "patrol": (0.42, 14, 0, 22), "chase": (0.55, 6, 0, 18)}


def carry(clip, name):
    """Тяжёлый колокол: правая рука качается меньше, отведена от подола, раструб опущен вперёд и вниз."""
    keep, away, elbow, wrist = CARRY[name]
    for bone in ("RightShoulder", "RightArm", "RightForeArm", "RightHand"):
        clips.calm(clip, P + bone, keep)
    clips.turn(clip, P + "RightArm", Quaternion(AWAY_AXIS, math.radians(away)))
    clips.turn(clip, P + "RightForeArm", Quaternion(ELBOW_AXIS, math.radians(elbow)))
    clips.turn(clip, P + "RightHand", Quaternion(WRIST_AXIS, math.radians(wrist)))


def strike(clip, solver):
    fps = clips.FPS
    for frame in range(clip.length):
        t = frame / fps
        hold = float(hands.smooth(0.16, 0.38, np.array(t)) * (1.0 - hands.smooth(1.04, 1.30, np.array(t))))
        if hold > 0.0:
            solver.reach(clip, frame, "Left", THROAT, hold)
        # Перед ударом кисть выхлёстывает колокол вперёд, раструбом в камеру
        snap = float(hands.smooth(0.82, STRIKE_TIME - 0.01, np.array(t)) * (1.0 - hands.smooth(1.06, 1.30, np.array(t))))
        if snap > 0.0:
            hand = solver.matrix(clip, frame, P + "RightHand")
            socket = solver.local_rest(SOCKET)
            now = (hand @ socket).to_3x3() @ Vector((0, -1, 0))
            rotation = now.rotation_difference(STRIKE_DIRECTION) @ hand.to_quaternion()
            solver.face(clip, frame, P + "RightHand", rotation, snap)
            hand = solver.matrix(clip, frame, P + "RightHand")
            grip = CAMERA - STRIKE_DIRECTION * STRIKE_REACH
            solver.reach(clip, frame, "Right", grip - hand.to_3x3() @ socket.translation, snap)
    for name in ("LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"):
        clips.continuous(clip.rotations[P + name])
    set_fingers(clip, "Left", [(0, REACH), (int(0.30 * fps), REACH), (int(0.42 * fps), CLENCH), (int(1.10 * fps), CLENCH), (clip.length - 1, CLAW)])
    return clip


# Локальные оси костей правой руки, подставляются в main по арматуре
AWAY_AXIS = ELBOW_AXIS = WRIST_AXIS = (1.0, 0.0, 0.0)


def find_axes(armature, right):
    """Оси поворотов руки в локальных осях костей: отведение от тела, сгиб локтя, наклон кисти к мизинцу."""
    global AWAY_AXIS, ELBOW_AXIS, WRIST_AXIS
    local = lambda bone, axis: (armature.data.bones[P + bone].matrix_local.to_3x3().inverted() @ Vector(axis)).normalized()
    AWAY_AXIS = local("RightArm", (0.0, 1.0, 0.0))
    ELBOW_AXIS = local("RightForeArm", (-1.0, 0.0, 0.0))
    # Наклон в плоскости ладони: большой палец уходит вниз, к кончикам остальных
    WRIST_AXIS = local("RightHand", right.direction((0.0, 0.0, 1.0)))


def main(bake=True):
    scene = bpy.context.scene
    forge.clear()
    scene.render.fps = clips.FPS
    game, raw = forge.new_collection("game"), forge.new_collection("high")
    armature, mesh = import_base(game)
    report = {"void_faces": mark_void(mesh)}
    fingers = hands.rebuild(armature, mesh)
    report["skirt_vertices"] = drape_skirt(armature, mesh)
    right = fingers["Right"]
    grip = hands.Grip(right, handle_radius, tilt_deg=18, center_a=0.176, center_x=0.004)
    report["grip_mm"] = grip.report()
    add_socket(armature, right, grip)
    pack_uv(mesh)
    if bake:
        high = import_high(raw)
        bpy.context.view_layer.update()
        report["bake"] = bake_normals.bake(high, mesh, NORMAL_MAP, 2048, extrusion=0.012, max_distance=0.030, margin=6)
        bpy.data.objects.remove(high)

    find_axes(armature, right)
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
    for name, clip in build_clips(armature, grip).items():
        clips.write(armature, name, clip)
        report[name] = round((clip.length - 1) / clips.FPS, 3)
    add_preview_bell(armature)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    export(armature, mesh)
    report["triangles"] = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    report["bones"] = len(armature.data.bones)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("BELLRINGER", report)
    return report


def add_preview_bell(armature):
    """Колокол в руке — только для просмотра в .blend: в игре он отдельный .glb на BoneAttachment3D."""
    with bpy.data.libraries.load(str(HANDBELL_BLEND)) as (source, target):
        target.objects = ["Handbell"]
    bell = target.objects[0]
    collection = forge.new_collection("preview")
    collection.objects.link(bell)
    bell.parent, bell.parent_type, bell.parent_bone = armature, "BONE", SOCKET
    # Начало у дочернего объекта — хвост кости; оси как у .glb: верх модели по Y кости
    bell.matrix_parent_inverse = Matrix()
    bell.matrix_basis = Matrix.Translation((0, -armature.data.bones[SOCKET].length, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "X")


def export(armature, mesh):
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = armature
    armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix()
    bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=True, export_yup=True, export_apply=False, export_tangents=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False,
                              export_optimize_animation_size=True, export_def_bones=False, export_influence_nb=4, export_cameras=False, export_lights=False)


if __name__ == "__main__":
    main(bake="--no-bake" not in sys.argv)
