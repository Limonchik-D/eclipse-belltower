"""Скелет паломника у низкого надгробия и само надгробие с гладким полем под надпись. Место, где игрок находит фонарь.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_crypt_skeleton.py
Сохраняет assets_raw/models/crypt_skeleton.blend и game/assets/models/: crypt_skeleton.glb, crypt_memorial.glb.
Лицом к игроку -Y (в Godot +Z), ноль — у пола, на передней грани надгробия. Кисть с фонарём — справа.
Скелет временный по происхождению: если появится скульпт Hi3D, он встаёт на то же место под тем же именем файла.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge
from forge import circle, lathe, sweep
from gothic import bar, blind_lancet, chamfered, finish, rubble, slab
from skull import skull

ROOT = TOOLS.parents[1]
UP = Vector((0, 0, 1))
V = lambda *p: Vector(p)

SHOULDER_R, ELBOW_R, WRIST_R = V(-0.24, -0.22, 0.53), V(-0.07, -0.36, 0.28), V(0.13, -0.50, 0.055)
SHOULDER_L, ELBOW_L, WRIST_L = V(-0.62, -0.18, 0.57), V(-0.79, -0.22, 0.31), V(-0.64, -0.42, 0.24)
HIP_R, KNEE_R, ANKLE_R = V(-0.39, -0.22, 0.11), V(-0.27, -0.65, 0.09), V(-0.20, -1.03, 0.055)
HIP_L, KNEE_L, ANKLE_L = V(-0.59, -0.22, 0.11), V(-0.73, -0.60, 0.40), V(-0.64, -0.87, 0.06)


def bone(bm, a, b, shaft, ends, sides=7):
    """Трубчатая кость: тонкий стержень, два расширенных конца."""
    axis = b - a
    n = axis.length
    turn = Matrix.Translation(a) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
    e0, e1 = ends
    if sides < 6:
        # Мелкие кости кистей и стоп
        lathe(bm, turn, [(e0, -e0 * 0.4), (e0 * 0.9, e0 * 0.8), (shaft, n * 0.4), (e1, n + e1 * 0.2)], sides)
        return
    lathe(bm, turn, [(e0 * 0.45, -e0 * 0.7), (e0, -e0 * 0.15), (e0 * 0.92, e0 * 0.7), (shaft * 1.12, e0 * 2.2), (shaft, n * 0.5),
                     (shaft * 1.10, n - e1 * 2.2), (e1 * 0.92, n - e1 * 0.7), (e1, n + e1 * 0.15), (e1 * 0.45, n + e1 * 0.7)], sides)


def pair(bm, a, b, side, shaft, ends):
    """Две кости предплечья или голени."""
    bone(bm, a + side * shaft * 1.3, b + side * shaft * 1.2, shaft, ends)
    bone(bm, a - side * shaft * 1.6, b - side * shaft * 1.5, shaft * 0.72, (ends[0] * 0.7, ends[1] * 0.72), 6)


def hand(bm, wrist, forward, across, curl, spread):
    """Кисть: запястье, пясть и фаланги. curl — насколько пальцы согнуты вниз, рад на сустав."""
    forward, across = forward.normalized(), across.normalized()
    down = forward.cross(across).normalized()
    if down.z > 0:
        down = -down
    for k in range(6):
        spot = wrist + forward * (0.010 + 0.014 * (k // 3)) + across * (0.016 * (k % 3 - 1))
        lathe(bm, Matrix.Translation(spot), [(0.004, -0.008), (0.0098, 0.0), (0.004, 0.009)], 5)
    for finger in range(5):
        thumb = finger == 0
        s = (finger - 2.5) * 0.2
        direction = (forward * (0.55 if thumb else 1.0) + across * (-0.85 if thumb else s * spread)).normalized()
        start = wrist + forward * (0.014 if thumb else 0.032) + across * (-0.026 if thumb else (finger - 2.5) * 0.0165)
        lengths = (0.040, 0.032, 0.024) if thumb else [(0.060, 0.040, 0.026, 0.019), (0.062, 0.045, 0.029, 0.020), (0.058, 0.042, 0.027, 0.019), (0.053, 0.033, 0.021, 0.017)][finger - 1]
        for k, length in enumerate(lengths):
            bend = curl * k if k else -0.06
            axis = (direction * math.cos(bend) + down * math.sin(bend)).normalized()
            bone(bm, start, start + axis * length * 0.94, 0.0042 - 0.0005 * k, (0.0066 - 0.0006 * k, 0.0060 - 0.0007 * k), 5)
            start = start + axis * length
            start.z = max(start.z, 0.007)


def foot(bm, ankle, toe):
    forward = (toe - ankle)
    forward.z = 0
    forward.normalize()
    across = V(-forward.y, forward.x, 0)
    bone(bm, ankle - forward * 0.055 - UP * 0.028, ankle + forward * 0.03 - UP * 0.008, 0.022, (0.026, 0.020), 6)
    for k in range(5):
        s = (k - 2) * 0.017
        a = ankle + forward * 0.045 + across * s * 0.8 - UP * 0.018
        b = a + forward * (0.085 - abs(k - 1) * 0.008) + across * s * 0.35 - UP * 0.018
        b.z = max(b.z, 0.010)
        bone(bm, a, b, 0.0050, (0.0085, 0.0075), 5)
        bone(bm, b, b + forward * 0.030, 0.0042, (0.0065, 0.0050), 5)


def torso(bm):
    """Позвоночник дугой, рёбра, ключицы, лопатки и таз."""
    spine = forge.bezier(V(-0.49, -0.12, 0.14), V(-0.50, -0.07, 0.30), V(-0.47, -0.09, 0.50), V(-0.39, -0.19, 0.655), 17)
    for i in range(17):
        a, b = spine[i], spine[i + 1]
        axis = (b - a).normalized()
        turn = Matrix.Translation(a) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
        r = 0.023 - 0.0055 * i / 17
        lathe(bm, turn, [(r, 0.002), (r * 0.80, 0.012), (r, 0.026)], 7)
        # Остистый отросток смотрит назад
        back = (V(0.05, 1, 0) - axis * V(0.05, 1, 0).dot(axis)).normalized()
        sweep(bm, [a + axis * 0.012 + back * 0.014, a + axis * 0.004 + back * 0.045], circle(0.0050, 4), axis.cross(back), 0.5)
    for i in range(9):
        at = spine[5 + i] if i < 9 else spine[-1]
        axis = (spine[6 + i] - spine[4 + i]).normalized()
        front = (V(0.10, -1, 0) - axis * V(0.10, -1, 0).dot(axis)).normalized()
        side = axis.cross(front)
        size = math.sin(math.pi * (0.30 + 0.62 * (8 - i) / 8))
        wide, deep = 0.060 + 0.085 * size, 0.055 + 0.060 * size
        reach = math.pi * (0.62 if i == 0 else 0.86)
        for s in (-1, 1):
            if (i, s) in ((3, 1), (6, -1)):
                reach_now = reach * 0.5    # сломанные
            else:
                reach_now = reach
            path = []
            for k in range(9):
                t = reach_now * k / 8
                path.append(at + side * s * wide * math.sin(t) + front * deep * (1 - math.cos(t)) - axis * 0.075 * (t / math.pi) ** 1.2)
            plane = (path[4] - path[0]).cross(path[8] - path[4]).normalized()
            sweep(bm, path, circle(0.0068, 5), plane, 0.8, smooth=True)
    # Грудина
    top, low = spine[13] + V(0.01, -0.105, -0.045), spine[7] + V(0.02, -0.150, -0.02)
    sweep(bm, [top, top.lerp(low, 0.3), low], forge.rect(0.010, 0.034), V(1, 0.1, 0), 0.6)
    for shoulder in (SHOULDER_R, SHOULDER_L):
        bone(bm, top + (shoulder - top).normalized() * 0.02, shoulder + V(0, 0.01, 0.022), 0.0065, (0.011, 0.012), 5)
        # Лопатка
        inner = spine[11].lerp(shoulder, 0.42) + V(0, 0.030, 0.0)
        points = [shoulder + V(0, 0.025, 0.018), inner + V(0, 0, 0.035), inner + V(0, 0.004, -0.095)]
        plates = [[bm.verts.new(p + V(0, d, 0)) for p in points] for d in (0.0, 0.009)]
        bm.faces.new(plates[0])
        bm.faces.new(plates[1][::-1])
        for k in range(3):
            j = (k + 1) % 3
            bm.faces.new((plates[0][j], plates[0][k], plates[1][k], plates[1][j]))
    # Таз: крестец и две подвздошные чаши
    for s in (-1, 1):
        rim = [V(-0.49 + s * x, y, z) for x, y, z in ((0.018, -0.085, 0.165), (0.070, -0.070, 0.225), (0.125, -0.105, 0.215), (0.140, -0.165, 0.165), (0.105, -0.205, 0.120), (0.055, -0.235, 0.070), (0.020, -0.235, 0.085))]
        hub = V(-0.49 + s * 0.080, -0.125, 0.140)
        rings = [[bm.verts.new(p + V(0, d, 0)) for p in rim] + [bm.verts.new(hub + V(0, d + 0.012, 0))] for d in (0.0, 0.014)]
        for k in range(len(rim) - 1):
            bm.faces.new((rings[0][k], rings[0][k + 1], rings[0][-1])).smooth = True
            bm.faces.new((rings[1][k + 1], rings[1][k], rings[1][-1])).smooth = True
            bm.faces.new((rings[0][k + 1], rings[0][k], rings[1][k], rings[1][k + 1]))
    return spine[-1]


def build_bones():
    bm = bmesh.new()
    neck = torso(bm)
    # Череп упал на грудь и повёрнут к фонарю
    skull(bm, Matrix.Translation(neck + V(0.030, -0.030, -0.012)) @ Matrix.Rotation(math.radians(36), 4, "Z") @ Matrix.Rotation(math.radians(24), 4, "X") @ Matrix.Rotation(math.radians(14), 4, "Y"), 620)
    bone(bm, SHOULDER_R, ELBOW_R, 0.0120, (0.023, 0.021))
    pair(bm, ELBOW_R, WRIST_R, V(0.35, 0.6, 0.35).normalized(), 0.0078, (0.0155, 0.0135))
    hand(bm, WRIST_R, V(0.95, -0.28, -0.14), V(0.28, 0.95, 0), 0.30, 0.9)
    bone(bm, SHOULDER_L, ELBOW_L, 0.0120, (0.023, 0.021))
    pair(bm, ELBOW_L, WRIST_L, V(0.5, 0.2, 0.6).normalized(), 0.0078, (0.0155, 0.0135))
    hand(bm, WRIST_L, V(0.55, -0.70, -0.25), V(0.75, 0.6, 0), 0.42, 0.6)
    bone(bm, HIP_R, KNEE_R, 0.0150, (0.030, 0.034), 8)
    pair(bm, KNEE_R + V(0.01, -0.035, 0), ANKLE_R, V(1, 0.2, 0.2).normalized(), 0.0115, (0.026, 0.017))
    foot(bm, ANKLE_R, ANKLE_R + V(0.10, -0.12, 0))
    bone(bm, HIP_L, KNEE_L, 0.0150, (0.030, 0.034), 8)
    pair(bm, KNEE_L + V(0.01, -0.025, -0.030), ANKLE_L, V(1, 0.2, 0).normalized(), 0.0115, (0.026, 0.017))
    foot(bm, ANKLE_L, ANKLE_L + V(-0.03, -0.12, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def drape(collection, name, center, size, turn, height, hole_seed, target):
    """Истлевшая ткань: рваный лист падает на кости симуляцией Cloth и застывает."""
    rng = random.Random(hole_seed)
    steps = 46
    bm = bmesh.new()
    rows = [[bm.verts.new((size[0] * (i / steps - 0.5), size[1] * (j / steps - 0.5), 0)) for i in range(steps + 1)] for j in range(steps + 1)]
    holes = [(rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42), rng.uniform(0.02, 0.055)) for _ in range(9)]
    edge = [rng.uniform(0.0, 0.11) for _ in range(40)]
    for j in range(steps):
        for i in range(steps):
            u, v = (i + 0.5) / steps - 0.5, (j + 0.5) / steps - 0.5
            border = 0.5 - max(abs(u), abs(v))
            along = (u if abs(v) > abs(u) else v) + 0.5
            side = 0 if abs(v) > abs(u) else 20
            if border < edge[int(along * 19.99) + side] or any((u - a) ** 2 + (v - b) ** 2 < r * r for a, b, r in holes):
                continue
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    cloth = bpy.data.objects.new(name, mesh)
    cloth.matrix_world = Matrix.Translation(center + UP * height) @ Matrix.Rotation(turn, 4, "Z")
    bpy.context.scene.collection.objects.link(cloth)
    modifier = cloth.modifiers.new("Cloth", "CLOTH")
    modifier.settings.quality = 8
    modifier.settings.mass = 0.25
    modifier.settings.bending_stiffness = 0.15
    modifier.collision_settings.distance_min = 0.006
    modifier.collision_settings.use_self_collision = True
    modifier.collision_settings.self_distance_min = 0.004
    modifier.point_cache.frame_end = 70
    for frame in range(1, 71):
        bpy.context.scene.frame_set(frame)
    evaluated = cloth.evaluated_get(bpy.context.evaluated_depsgraph_get())
    result = bpy.data.meshes.new_from_object(evaluated)
    result.transform(cloth.matrix_world)
    # Обрывки, отлетевшие от полотна, не нужны
    bm = bmesh.new()
    bm.from_mesh(result)
    left, islands = set(bm.verts), []
    while left:
        stack, island = [left.pop()], []
        while stack:
            vert = stack.pop()
            island.append(vert)
            for edge_ in vert.link_edges:
                other = edge_.other_vert(vert)
                if other in left:
                    left.remove(other)
                    stack.append(other)
        islands.append(island)
    islands.sort(key=len)
    bmesh.ops.delete(bm, geom=[v for island in islands[:-1] for v in island], context="VERTS")
    bm.to_mesh(result)
    bm.free()
    bpy.data.objects.remove(cloth)
    obj = bpy.data.objects.new(name, result)
    collection.objects.link(obj)
    result.materials.append(CLOTH)
    for polygon in result.polygons:
        polygon.use_smooth = True
    for kind, settings in (("DECIMATE", {"ratio": target / (2 * len(result.polygons)) / 2}), ("SOLIDIFY", {"thickness": 0.005, "offset": 0.0})):
        step = obj.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(step, key, value)


def build_memorial(collection):
    """Низкое надгробие: слева глухая аркатура за спиной скелета, справа гладкое поле под надпись. Угол сколот."""
    stone, trim = bmesh.new(), bmesh.new()
    slab(stone, [(-0.95, 0.0), (0.95, 0.0), (0.95, 0.46), (-0.95, 0.46)], [(0.07, 0.0), (0.07, 0.10), (0.02, 0.15), (0.0, 0.17), (0.0, 0.70)], 0, top=False, bottom=False)
    slab(stone, chamfered(-0.95, 0.95, 0.23, 0.05), [(-0.02, 0.70), (0.05, 0.75), (0.07, 0.79), (0.07, 0.85), (0.03, 0.89)], 0, bottom=False)
    # Верхняя плита собрана вокруг нуля по Y: сдвигаем её на короб
    for vert in stone.verts:
        if vert.co.z > 0.695 and vert.co.y < 0.32 and any(abs(vert.co.y - y) < 0.12 for y in (-0.23, 0.23, -0.18, 0.18)) and not (vert.co.z < 0.701 and abs(vert.co.y - 0.0) < 1e-6):
            vert.co.y += 0.23
    place = lambda u, w, t: Vector((u, -t, w))
    for k in range(4):
        blind_lancet(trim, -0.77 + 0.28 * k, 0.115, 0.22, 0.44, 0.17, place, 0.045, 0.035)
    # Рама гладкого поля
    bar(trim, [(0.27, 0.215), (0.90, 0.215), (0.90, 0.655), (0.27, 0.655)], 0.035, -0.004, 0.024, place, 0, closed=True)
    rubble(stone, [(V(0.98, -0.16, 0), 0.13), (V(1.10, -0.02, 0), 0.20), (V(-1.08, -0.08, 0), 0.17)], 5)
    bmesh.ops.recalc_face_normals(stone, faces=stone.faces)
    finish(collection, "MemorialStone", stone, [MOULD])
    finish(collection, "MemorialTrim", trim, [MOULD, SHADE])


forge.clear()
SHADE, MOULD, BONE, CLOTH = (forge.material(n, t) for n, t in (("StoneShade", 0.15), ("Moulding", 0.6), ("Bone", 0.8), ("Cloth", 0.25)))
memorial = forge.new_collection("crypt_memorial")
build_memorial(memorial)
skeleton = forge.new_collection("crypt_skeleton")
finish(skeleton, "Bones", build_bones(), [BONE], 50.0)
# Опоры для ткани: кости, надгробие и пол
bpy.ops.mesh.primitive_plane_add(size=6.0)
ground = bpy.context.active_object
solids = [skeleton.objects["Bones"], memorial.objects["MemorialStone"], ground]
for solid in solids:
    solid.modifiers.new("Collision", "COLLISION")
    solid.collision.thickness_outer = 0.006
drape(skeleton, "Shroud", V(-0.52, -0.16, 0.62), (0.80, 0.66), 0.25, 0.10, 3, 1200)
drape(skeleton, "Rags", V(-0.48, -0.46, 0.40), (0.72, 0.78), -0.35, 0.08, 12, 1200)
for solid in solids:
    solid.modifiers.clear()
bpy.data.objects.remove(ground)
report = {name: forge.export(group, ROOT / f"game/assets/models/{name}.glb") for name, group in (("crypt_skeleton", skeleton), ("crypt_memorial", memorial))}
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/crypt_skeleton.blend"))
for name, counts in report.items():
    print("BUILT", name, sum(counts.values()), counts)
