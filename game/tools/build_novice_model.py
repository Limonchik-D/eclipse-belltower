"""Скелетная модель Искалеченного Послушника: отдельная повязка, лицо под ней и пять клипов в одном .glb.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_novice_model.py
Исходники: assets_raw/animations/novice/*.fbx (авториг Mixamo поверх prepare_novice_mixamo.py). Карта novice_normal.png уже запечена
под развёртку этих файлов: тело здесь не разворачивается заново. Оси — как в forge.py: лицо в -Y, верх +Z.
Всё собирается в росте исходника, 1.72 м, и только в конце увеличивается до HEIGHT: числа ниже даны для 1.72 м.
"""
import importlib
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import bellringer_clips as clips
import forge

for module in (clips, forge):
    importlib.reload(module)
# Клипы Послушника скачаны в 60 к/с, у Звонаря — в 30
clips.FPS = 60

ROOT = TOOLS.parents[1]
ANIMATIONS = ROOT / "assets_raw/animations/novice"
BLEND = ROOT / "assets_raw/models/novice_model.blend"
GLB = ROOT / "game/assets/models/novice.glb"
FACE_NORMAL = ROOT / "game/assets/textures/novice_face_normal.png"
P = clips.PREFIX
SIDES = ("Left", "Right")
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")

# Рост исходника и рост в игре: Послушник вровень со взрослым игроком
SOURCE_HEIGHT, HEIGHT = 1.72, 1.83
# Согнутый шаг для лаза высотой 1.40 м: на сколько опущен таз, наклон спины и подъём головы, градусы
STOOP_DROP, STOOP_BACK, STOOP_BEND, STOOP_HEAD = 0.20, 0.10, (30.0, 20.0, 12.0), 32.0
# Куда смотрят колени согнутого, градусы от направления хода: минус — вправо от него. Правая стопа хромого вывернута на 50°, колено идёт за ней
STOOP_KNEES = {"Left": 5.0, "Right": -34.0}

# Ряса на столько треугольников, остальное до 18 000 — лицо под повязкой и глаза
BODY_BUDGET = 16350
# Повязка: пояс вокруг головы, м от пола. Чуть шире самой ткани: граница уходит под неё
BAND = (1.541, 1.611)
# Ось головы, вокруг которой развёрнуто лицо под повязкой
HEAD_AXIS = Vector((0.0, 0.004, 0.0))
SECTORS, CLOTH = 72, 0.004
FACE_MAP = (512, 256)
EYE_X, EYE_Z = 0.030, 1.5735

# Подъём: (секунда в игре, кадр Mixamo с нуля). До FREE_AT руки снимают повязку, потом он встаёт
RISE_KEYS = [(0.0, 205), (1.45, 240), (2.6, 312), (3.6, 362), (4.4, 408)]
RISE_LENGTH = 4.4
UNBIND = (0.55, 0.95, 1.45)  # рука у повязки, рывок вниз, рука отпущена


def import_base(collection):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(ANIMATIONS / "Kneeling Idle.fbx"))
    new = [o for o in bpy.data.objects if o not in before]
    armature = next(o for o in new if o.type == "ARMATURE")
    mesh = next(o for o in new if o.type == "MESH")
    armature.animation_data_clear()
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in new:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    armature.name = armature.data.name = "Armature"
    mesh.name = mesh.data.name = "Novice"
    for obj in new:
        for owner in list(obj.users_collection):
            owner.objects.unlink(obj)
        collection.objects.link(obj)
    mesh.data.materials.clear()
    mesh.data.materials.append(forge.material("Novice", 0.6))
    mesh.data.polygons.foreach_set("use_smooth", [True] * len(mesh.data.polygons))
    return armature, mesh


# ---------------------------------------------------------------- веса авторига
def read_weights(mesh_object):
    table = np.zeros((len(mesh_object.data.vertices), len(mesh_object.vertex_groups)))
    for v in mesh_object.data.vertices:
        for g in v.groups:
            table[v.index, g.group] = g.weight
    return table


def write_weights(mesh_object, table):
    """Не больше четырёх костей на вершину, сумма весов 1."""
    order = np.argsort(-table, axis=1)
    for rank in range(4, table.shape[1]):
        table[np.arange(len(table)), order[:, rank]] = 0.0
    table /= table.sum(axis=1, keepdims=True)
    everything = list(range(len(table)))
    for index, group in enumerate(mesh_object.vertex_groups):
        group.remove(everything)
        for i in np.flatnonzero(table[:, index] > 0.002):
            group.add([int(i)], float(table[i, index]), "REPLACE")


def repair_weights(armature, mesh_object):
    """Авториг цепляет соседние пальцы друг за друга и рвёт ткань на плечах ступенькой. Палец получает только свои кости, плечо сглаживается."""
    table = read_weights(mesh_object)
    before = table.copy()
    co = np.array([v.co for v in mesh_object.data.vertices])
    groups = {g.name: g.index for g in mesh_object.vertex_groups}
    bones = armature.data.bones
    near = [[] for _ in co]
    for a, b in (e.vertices for e in mesh_object.data.edges):
        near[a].append(b)
        near[b].append(a)

    def distance(name):
        a, b = np.array(bones[name].head_local), np.array(bones[name].tail_local)
        t = np.clip(((co - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None]
        return np.linalg.norm(co - a - (b - a) * t, axis=1)

    moved = 0
    for side in SIDES:
        chain = {f: [f"{P}{side}Hand{f}{k}" for k in (1, 2, 3)] for f in FINGERS}
        reach = np.stack([np.min([distance(n) for n in chain[f]], axis=0) for f in FINGERS], axis=1)
        own = reach.argmin(axis=1)
        for i, f in enumerate(FINGERS):
            for k, name in enumerate(chain[f]):
                column = groups[name]
                wrong = np.flatnonzero((table[:, column] > 0.01) & (own != i) & (reach[np.arange(len(co)), own] < reach[:, i] * 0.7))
                for v in wrong:
                    table[v, groups[chain[FINGERS[own[v]]][k]]] += table[v, column]
                    table[v, column] = 0.0
                moved += len(wrong)
    for side in SIDES:
        joint = np.array(bones[f"{P}{side}Arm"].head_local)
        fade = np.clip(1.5 - np.linalg.norm(co - joint, axis=1) / 0.10, 0, 1)
        ring = np.flatnonzero(fade > 0)
        for _ in range(6):
            mean = np.array([table[near[v]].mean(axis=0) for v in ring])
            table[ring] += (mean - table[ring]) * (0.5 * fade[ring])[:, None]
    write_weights(mesh_object, table)
    return {"finger_links": moved, "shoulder_shift_max": round(float(np.abs(table - before).max()), 2)}


# ---------------------------------------------------------------- повязка и лицо
def lighten(mesh_object):
    """Облегчение только по ткани рясы: голова, кисти и бинт остаются как есть, развёртка сохраняется."""
    mesh = mesh_object.data
    group = mesh_object.vertex_groups.new(name="keep")
    for v in mesh.vertices:
        x, z = abs(v.co.x), v.co.z
        if z > 1.36 or z < 0.42 or (x > 0.33 and z < 1.0):
            group.add([v.index], 1.0, "REPLACE")
    modifier = mesh_object.modifiers.new("Lighten", "DECIMATE")
    modifier.ratio = BODY_BUDGET / len(mesh.polygons)
    modifier.vertex_group = "keep"
    modifier.invert_vertex_group = True
    modifier.vertex_group_factor = 10.0
    modifier.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = mesh_object
    bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    mesh_object.vertex_groups.remove(mesh_object.vertex_groups["keep"])


def split_band(mesh_object):
    """Грани повязки — отдельный меш BlindfoldMesh. Его копия становится лицом под ней."""
    bpy.context.view_layer.objects.active = mesh_object
    bpy.ops.object.select_all(action="DESELECT")
    mesh_object.select_set(True)
    for polygon in mesh_object.data.polygons:
        polygon.select = BAND[0] < polygon.center.z < BAND[1]
    for item in (*mesh_object.data.edges, *mesh_object.data.vertices):
        item.select = False
    before = set(bpy.data.objects)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    band = next(o for o in bpy.data.objects if o not in before)
    band.name = band.data.name = "BlindfoldMesh"
    face = band.copy()
    face.data = band.data.copy()
    face.name = face.data.name = "FaceMesh"
    mesh_object.users_collection[0].objects.link(face)
    band.data.materials.clear()
    band.data.materials.append(forge.material("NoviceBlindfold", 0.8))
    face.data.materials.clear()
    face.data.materials.append(forge.material("NoviceFace", 0.6))
    return band, face


def shape_face(face):
    """Лицо под тканью: обхват повязки минус её толщина, переносица и глазницы. Край меша остаётся на месте, иначе по нему пойдёт щель."""
    bm = bmesh.new()
    bm.from_mesh(face.data)
    edge = np.array([v.co for v in {v for e in bm.edges if e.is_boundary for v in e.verts}])
    rim = {v for e in bm.edges if e.is_boundary for v in e.verts}
    verts = list(bm.verts)
    co = np.array([v.co for v in verts])
    turn = np.arctan2(co[:, 0], -(co[:, 1] - HEAD_AXIS.y))
    radius = np.hypot(co[:, 0], co[:, 1] - HEAD_AXIS.y)
    # Обхват головы: медиана по секторам, сглаженная по кругу
    sector = ((turn / math.tau + 0.5) * SECTORS).astype(int) % SECTORS
    girth = np.array([np.median(radius[sector == k]) for k in range(SECTORS)])
    spread = np.exp(-0.5 * (np.minimum(np.arange(SECTORS), SECTORS - np.arange(SECTORS)) / 1.6) ** 2)
    girth = np.array([(np.roll(spread, k) * girth).sum() for k in range(SECTORS)]) / spread.sum()
    around = (turn / math.tau + 0.5) * SECTORS - 0.5
    skin = np.interp(around, np.arange(-1, SECTORS + 1), np.concatenate([girth[-1:], girth, girth[:1]])) - CLOTH
    for i, v in enumerate(verts):
        if v in rim:
            continue
        x, z = v.co.x, v.co.z
        # У висков повязка лежит поверх волос: кожа под ними глубже
        r = skin[i] - 0.006 * math.exp(-((abs(turn[i]) - 1.05) / 0.35) ** 2)
        if v.co.y < 0.0:
            up = min(max((z - BAND[0]) / 0.045, 0.0), 1.0)
            r += 0.021 * (1.0 - up) ** 1.4 * math.exp(-(x / (0.0095 - 0.002 * up)) ** 2)
            for side in (-1, 1):
                d = math.hypot((x - side * EYE_X) / 0.019, (z - EYE_Z - 0.003) / 0.012)
                r -= 0.0085 * math.exp(-d * d)
        near = min(float(np.linalg.norm(edge - co[i], axis=1).min()) / 0.010, 1.0)
        near = near * near * (3 - 2 * near)
        r = radius[i] + (r - radius[i]) * near
        v.co.x, v.co.y = math.sin(turn[i]) * r, HEAD_AXIS.y - math.cos(turn[i]) * r
    # Складки ткани у края ещё видны: сглаживаем вдоль лица
    free = [v for v in verts if v not in rim]
    for _ in range(9):
        bmesh.ops.smooth_vert(bm, verts=free, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
    # Развёртка цилиндром: u — по кругу от затылка, v — по высоте. Под неё рисуется novice_face_normal.png
    uv = bm.loops.layers.uv.active
    for f in bm.faces:
        turns = [math.atan2(l.vert.co.x - HEAD_AXIS.x, -(l.vert.co.y - HEAD_AXIS.y)) / math.tau + 0.5 for l in f.loops]
        if max(turns) - min(turns) > 0.5:
            turns = [t + 1.0 if t < 0.5 else t for t in turns]
        for l, u in zip(f.loops, turns):
            l[uv].uv = (u, (l.vert.co.z - BAND[0]) / (BAND[1] - BAND[0]) * 0.8 + 0.1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.dot(f.calc_center_median() - Vector((0, 0, f.calc_center_median().z))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(face.data)
    bm.free()


def paint_face():
    """Карта нормалей лица под повязкой: веки, брови и пряди на висках и затылке. Высота в метрах, 3 отсчёта на пиксель не нужны."""
    width, height = FACE_MAP
    turn = (np.arange(width) + 0.5) / width
    level = (np.arange(height) + 0.5) / height
    u, v = np.meshgrid(turn, level)
    radius = 0.085
    x = np.sin((u - 0.5) * math.tau) * radius
    z = BAND[0] + (v - 0.1) / 0.8 * (BAND[1] - BAND[0])
    front = np.abs(u - 0.5) < 0.2
    h = np.zeros_like(x)
    for side in (-1, 1):
        ex, ez = (x - side * EYE_X) / 0.0155, (z - EYE_Z) / 0.0065
        # Глазное яблоко под веком, складка века над ним и мешок под глазом
        h += front * 0.0022 * np.exp(-(ex ** 2 + ez ** 2))
        lid = z - (EYE_Z + 0.0085 - 0.004 * ex ** 2)
        h -= front * 0.0011 * np.exp(-(lid / 0.0012) ** 2) * (np.abs(ex) < 1.25)
        bag = z - (EYE_Z - 0.0085 + 0.004 * ex ** 2)
        h -= front * 0.0007 * np.exp(-(bag / 0.0013) ** 2) * (np.abs(ex) < 1.1)
        # Бровь: короткие косые волоски по дуге
        arc = EYE_Z + 0.0175 - 0.0035 * ((x - side * EYE_X) / 0.02) ** 2
        brow = np.exp(-((z - arc) / 0.0028) ** 2) * (np.abs(x - side * EYE_X) < 0.021)
        h += front * brow * 0.0009 * (1.0 + 0.45 * np.sin((x * side + z * 1.3) * 2300 + 2.0 * np.sin(x * 610)))
    # Волосы: пряди сверху вниз, начинаются за висками
    hair = np.clip((np.abs(u - 0.5) - 0.24) / 0.03, 0, 1)
    wave = u * math.tau * radius + 0.004 * np.sin(z * 95 + 9 * u * math.tau)
    h += hair * (0.0011 * np.sin(wave * 610 + 2.2 * np.sin(wave * 170)) + 0.0006 * np.sin(wave * 1390 + 1.7 * np.sin(wave * 260)))
    du = np.gradient(h, axis=1) / (math.tau * radius / width)
    dv = np.gradient(h, axis=0) / ((BAND[1] - BAND[0]) / 0.8 / height)
    normal = np.stack([-du, -dv, np.ones_like(h)], axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    pixels = np.ones((height, width, 4), np.float32)
    pixels[:, :, :3] = normal * 0.5 + 0.5
    image = bpy.data.images.new("novice_face_normal", width, height)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(FACE_NORMAL)
    image.file_format = "PNG"
    image.save()


def add_eyes(face, armature, collection):
    """Глаза тушью: линия верхнего века и радужка. Лежат на поверхности лица и видны, только когда повязка снята."""
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(face.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()

    def on_face(x, z):
        hit = tree.ray_cast(Vector((x, -0.3, z)), Vector((0, 1, 0)), 0.4)[0]
        return hit + Vector((0, -0.0012, 0))

    eyes = bmesh.new()
    for side in (-1, 1):
        # Верхнее веко: дуга, толще к виску
        top, low = [], []
        for k in range(9):
            t = k / 8 * 2 - 1
            z = EYE_Z + 0.0052 * (1 - t * t) + 0.0008 * t
            thick = 0.0010 + 0.0016 * (1 - t * t) + 0.0006 * (t + 1)
            top.append(eyes.verts.new(on_face(side * (EYE_X + 0.0148 * t), z + thick)))
            low.append(eyes.verts.new(on_face(side * (EYE_X + 0.0148 * t), z)))
        for a, b, c, d in zip(low, low[1:], top[1:], top):
            eyes.faces.new((a, b, c, d))
        # Нижнее веко: тонкая короткая черта
        rows = [[eyes.verts.new(on_face(side * (EYE_X + 0.0105 * t), EYE_Z - 0.0040 * (1 - t * t) - lift)) for t in (-0.7, -0.2, 0.3, 0.8)] for lift in (0.0, 0.0009)]
        for k in range(3):
            eyes.faces.new((rows[1][k], rows[1][k + 1], rows[0][k + 1], rows[0][k]))
        # Радужка, срезанная веком сверху
        rim = [eyes.verts.new(on_face(side * EYE_X + 0.0046 * math.cos(math.tau * k / 10), min(EYE_Z + 0.0006 + 0.0046 * math.sin(math.tau * k / 10), EYE_Z + 0.0050))) for k in range(10)]
        eyes.faces.new(rim)
    bmesh.ops.triangulate(eyes, faces=eyes.faces)
    for f in eyes.faces:
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
    data = bpy.data.meshes.new("EyesMesh")
    eyes.to_mesh(data)
    eyes.free()
    data.materials.append(forge.material("NoviceEyes", 0.0))
    obj = bpy.data.objects.new("EyesMesh", data)
    collection.objects.link(obj)
    obj.parent, obj.matrix_parent_inverse = armature, face.matrix_parent_inverse.copy()
    group = obj.vertex_groups.new(name=P + "Head")
    group.add(list(range(len(data.vertices))), 1.0, "REPLACE")
    obj.modifiers.new("Armature", "ARMATURE").object = armature
    return obj


# ---------------------------------------------------------------- клипы
def shift(clip, solver, offset):
    """Сдвигает весь клип в осях арматуры: колени всех клипов встают в одну точку."""
    turn = solver.bones[P + "Hips"].matrix_local.to_3x3().inverted()
    clip.hips = clip.hips + np.array(turn @ Vector(offset))


def knees(clip, solver, frame):
    return sum((solver.matrix(clip, frame, f"{P}{side}Leg").translation for side in SIDES), Vector()) / 2


def unbind(clip, solver):
    """Правая рука берёт повязку у переносицы и срывает её вниз."""
    fps = clips.FPS
    up, pull, off = (int(t * fps) for t in UNBIND)
    source = [solver.matrix(clip, f, P + "Head") for f in range(clip.length)]
    for frame in range(off + 1):
        head = source[frame].translation
        at_cloth = head + Vector((-0.035, -0.165, 0.045))
        down = head + Vector((-0.10, -0.24, -0.26))
        rest = solver.matrix(clip, frame, P + "RightHand").translation
        ease = lambda a, b: (lambda s: s * s * (3 - 2 * s))(min(max((frame - a) / max(b - a, 1), 0.0), 1.0))
        target = rest.lerp(at_cloth, ease(0, up)).lerp(down, ease(up + 3, pull)).lerp(rest, ease(pull, off))
        solver.reach(clip, frame, "Right", target, 1.0)
        # Ладонь к лицу, пальцы вверх
        weight = ease(0, up) * (1 - ease(pull, off))
        if weight > 0:
            bone = solver.bones[P + "RightHand"]
            fingers = (Vector((0.35, -0.10, 0.93))).normalized()
            now = solver.matrix(clip, frame, P + "RightHand").to_3x3()
            swing = now.col[1].normalized().rotation_difference(fingers)
            solver.face(clip, frame, P + "RightHand", swing @ now.to_quaternion(), weight)
        # Голова наклоняется навстречу руке
        nod = Quaternion((1, 0, 0), math.radians(10.0) * weight)
        clip.rotations[P + "Head"][frame] = Quaternion(clip.rotations[P + "Head"][frame]) @ nod
    for name in ("RightArm", "RightForeArm", "RightHand", "Head"):
        clips.continuous(clip.rotations[P + name])


def frame_of(along, hinge):
    """Поворот, у которого ось Y идёт вдоль кости, а X — ось сгиба колена."""
    y = along.normalized()
    x = (hinge - y * hinge.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_quaternion()


def knee_hinges(clip, solver, side):
    """Ось сгиба колена в осях бедра и голени: среднее по клипу. Почти прямая нога оси не показывает, поэтому вес — синус сгиба."""
    names = [f"{P}{side}{part}" for part in ("UpLeg", "Leg", "Foot")]
    total = {name: Vector() for name in names[:2]}
    for frame in range(clip.length):
        hip, knee, ankle = (solver.matrix(clip, frame, n).translation for n in names)
        normal = (knee - hip).normalized().cross((ankle - knee).normalized())
        for name in total:
            total[name] += solver.matrix(clip, frame, name).to_quaternion().inverted() @ normal
    return {name: axis.normalized() for name, axis in total.items()}


def plant(clip, solver, frame, side, target, facing, hinges):
    """Ставит стопу в target. Колено сгибается вперёд, в сторону STOOP_KNEES, а бедро и голень доворачиваются вокруг себя вслед за ним."""
    thigh, shin, foot = (f"{P}{side}{part}" for part in ("UpLeg", "Leg", "Foot"))
    hip, knee, ankle = (solver.matrix(clip, frame, n).translation for n in (thigh, shin, foot))
    upper, lower = (knee - hip).length, (ankle - knee).length
    along = target - hip
    distance = min(along.length, upper + lower - 0.01)
    along.normalize()
    yaw = math.radians(STOOP_KNEES[side])
    pole = Vector((math.sin(yaw), -math.cos(yaw), 0.0))
    pole = (pole - along * pole.dot(along)).normalized()
    cosine = (upper * upper + distance * distance - lower * lower) / (2 * upper * distance)
    bent = hip + along * upper * cosine + pole * upper * math.sqrt(max(0.0, 1 - cosine * cosine))
    normal = (bent - hip).cross(hip + along * distance - bent)
    for name, direction in ((thigh, bent - hip), (shin, hip + along * distance - bent)):
        # Кость и её ось сгиба сейчас → кость и ось там, где они должны быть
        world = solver.matrix(clip, frame, name).to_quaternion()
        now = frame_of(world @ Vector((0, 1, 0)), world @ hinges[name])
        solver._aim(clip, frame, name, frame_of(direction, normal) @ now.inverted())
    solver._aim(clip, frame, foot, facing @ solver.matrix(clip, frame, foot).to_quaternion().inverted())


def knee_yaw(clip, solver, side):
    """Куда смотрит колено, градусы от направления хода: от и до за клип. За ±90 нога вывернута назад."""
    turns = []
    for frame in range(clip.length):
        hip, knee, ankle = (solver.matrix(clip, frame, f"{P}{side}{part}").translation for part in ("UpLeg", "Leg", "Foot"))
        axis = (ankle - hip).normalized()
        pole = (knee - hip) - axis * (knee - hip).dot(axis)
        turns.append(math.degrees(math.atan2(pole.x, -pole.y)))
    return [round(min(turns)), round(max(turns))]


def stoop(clip, solver):
    """Тот же хромой шаг, но согнувшись: таз ниже, спина вперёд, стопы остаются на своих местах."""
    feet = {side: [solver.matrix(clip, f, f"{P}{side}Foot") for f in range(clip.length)] for side in SIDES}
    hinges = {side: knee_hinges(clip, solver, side) for side in SIDES}
    bent = clips.Clip({name: q.copy() for name, q in clip.rotations.items()}, clip.hips.copy())
    shift(bent, solver, (0.0, STOOP_BACK, -STOOP_DROP))
    forward = lambda degrees: Quaternion((1, 0, 0), math.radians(degrees))
    for frame in range(bent.length):
        for name, degrees in zip(("Spine", "Spine1", "Spine2"), STOOP_BEND):
            solver._aim(bent, frame, P + name, forward(degrees))
        solver._aim(bent, frame, P + "Head", forward(-STOOP_HEAD))
        for side in SIDES:
            planted = feet[side][frame]
            plant(bent, solver, frame, side, planted.translation, planted.to_quaternion(), hinges[side])
    for name in [f"{P}{side}{part}" for side in SIDES for part in ("UpLeg", "Leg", "Foot")] + [P + n for n in ("Spine", "Spine1", "Spine2", "Head")]:
        clips.continuous(bent.rotations[name])
    yaws = {side: knee_yaw(bent, solver, side) for side in SIDES}
    print("NOVICE stoop knees", yaws)
    assert all(abs(value) < 80 for yaw in yaws.values() for value in yaw), "колено вывернуто"
    return bent


def build_clips(armature):
    names = [b.name for b in armature.data.bones]
    solver = clips.Solver(armature)
    read = lambda file: clips.read(ANIMATIONS / file, names)
    idle, praying, rising, limp = read("Kneeling Idle.fbx"), read("Praying.fbx"), read("prayer, rising from one's knees.fbx"), read("Walking.fbx")
    home = knees(idle, solver, 0)
    for clip in (praying, rising):
        offset = home - knees(clip, solver, 0)
        shift(clip, solver, (offset.x, offset.y, 0.0))
    rise = clips.retime(rising, RISE_KEYS, RISE_LENGTH)
    unbind(rise, solver)
    end = solver.matrix(rise, rise.length - 1, P + "Hips").translation
    print("NOVICE rise ends at", [round(v, 3) for v in end], "knees home", [round(v, 3) for v in home])
    return {"kneeling_idle": idle, "praying": praying, "rise": rise, "limp_walk": limp, "stoop_walk": stoop(limp, solver)}


def stretch(armature, objects, frames):
    """Во сколько раз вытягиваются рёбра меша в позах клипов: 99.9-й процентиль. Ошибки весов видны здесь раньше, чем глазом."""
    worst = 0.0
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in objects:
        edges = np.array([e.vertices for e in obj.data.edges])
        rest = np.array([v.co for v in obj.data.vertices])
        base = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1)
        for track, frame in frames:
            armature.animation_data.action = bpy.data.actions[track]
            armature.animation_data.action_slot = armature.animation_data.action.slots[0]
            bpy.context.scene.frame_set(frame)
            graph.update()
            co = np.array([v.co for v in obj.evaluated_get(graph).data.vertices])
            ratio = np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1)[base > 0.004] / base[base > 0.004]
            worst = max(worst, float(np.percentile(ratio, 99.9)))
    armature.animation_data.action = None
    return round(worst, 2)


def enlarge(armature, objects):
    """Рост SOURCE_HEIGHT → HEIGHT: меши, кости и сдвиг таза в клипах. Повороты костей от роста не зависят."""
    factor = HEIGHT / SOURCE_HEIGHT
    grow = Matrix.Scale(factor, 4)
    for obj in objects:
        obj.data.transform(grow)
    armature.data.transform(grow)
    for action in bpy.data.actions:
        for curve in action.layers[0].strips[0].channelbag(action.slots[0]).fcurves:
            if curve.data_path.endswith("location"):
                for key in curve.keyframe_points:
                    key.co.y *= factor
                curve.update()


def extent(armature, objects, track):
    """Низ и верх модели за весь клип, м: стопы и колени обязаны стоять на полу, согнутый — помещаться в лаз."""
    graph = bpy.context.evaluated_depsgraph_get()
    action = bpy.data.actions[track]
    armature.animation_data.action, armature.animation_data.action_slot = action, action.slots[0]
    low, high = [], []
    for frame in range(0, int(action.frame_range[1]) + 1, 6):
        bpy.context.scene.frame_set(frame)
        graph.update()
        z = np.concatenate([[v.co.z for v in o.evaluated_get(graph).data.vertices] for o in objects])
        low.append(z.min())
        high.append(z.max())
    armature.animation_data.action = None
    return [round(float(v), 3) for v in (min(low), max(low), max(high))]


def export(collection, armature):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = armature
    armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix()
    bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=True, export_yup=True, export_apply=False, export_tangents=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False,
                              export_optimize_animation_size=True, export_def_bones=False, export_influence_nb=4, export_cameras=False, export_lights=False)


def main():
    scene = bpy.context.scene
    forge.clear()
    scene.render.fps = clips.FPS
    game = forge.new_collection("game")
    armature, mesh = import_base(game)
    report = {"scale": [round(v, 4) for v in armature.matrix_world.to_scale()]}
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
    built = build_clips(armature)
    for name, clip in built.items():
        clips.write(armature, name, clip)
        report[name] = round((clip.length - 1) / clips.FPS, 3)
    poses = [("praying", 0), ("rise", int(UNBIND[0] * clips.FPS)), ("rise", 160), ("limp_walk", 0), ("limp_walk", 50)]
    report["stretch_before"] = stretch(armature, [mesh], poses)
    report["weights"] = repair_weights(armature, mesh)
    report["stretch_after"] = stretch(armature, [mesh], poses)
    lighten(mesh)
    band, face = split_band(mesh)
    shape_face(face)
    paint_face()
    eyes = add_eyes(face, armature, game)
    enlarge(armature, (mesh, band, face, eyes))
    report["low_min_low_max_top"] = {name: extent(armature, (mesh, band), name) for name in built}
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    export(game, armature)
    count = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
    report["triangles"] = {o.name: count(o) for o in (mesh, band, face, eyes)}
    report["total"] = sum(report["triangles"].values())
    report["bones"] = len(armature.data.bones)
    print("NOVICE", report)
    return report


if __name__ == "__main__":
    main()
