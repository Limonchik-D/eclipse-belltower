"""Предметы сцены Послушника, которые движутся или ломаются: решётка камеры, рухнувшая балка, замок и ножная окова.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/novice_props.blend и game/assets/models/: novice_cell_grille.glb, novice_beam.glb, novice_lock.glb, novice_shackle.glb.
Решётка: x — вправо, если стоять к ней лицом, -Y — к игроку, ноль — внутренняя грань стены у пола, как в NoviceNiche.tscn. Её бюджет — 2 000 треугольников.
Балка лежит вдоль X, начало координат в её середине: места «придавила» и «соскользнула» заданы Marker3D в NoviceNiche.tscn.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import circle, clear, export, hoop, lathe, material, new_collection, prism, rect, sweep
from gothic import Arch, finish, rubble, stone_block

LENGTH, SIZE = 2.40, 0.28
UP = Vector((0, 0, 1))


def solid(collection, name, bm, materials):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, name, bm, materials)


def build_beam(collection):
    """Тёсаный дуб с расщеплёнными концами и двумя железными хомутами: за нижний держалась цепь."""
    rng = random.Random(11)
    wood, iron = bmesh.new(), bmesh.new()
    half = SIZE / 2
    section = [(-half, -half * 0.8), (-half * 0.8, -half), (half * 0.8, -half), (half, -half * 0.8), (half, half * 0.8), (half * 0.8, half), (-half * 0.8, half), (-half, half * 0.8)]
    stops = [(-0.5, 0.92), (-0.2, 1.0), (0.15, 0.97), (0.5, 0.94)]
    rings = [[wood.verts.new((d * LENGTH, y * k, z * k)) for y, z in section] for d, k in stops]
    for p, q in zip(rings, rings[1:]):
        for k in range(8):
            wood.faces.new((p[k], p[(k + 1) % 8], q[(k + 1) % 8], q[k]))
    for ring, out in ((rings[0], Vector((-1, 0, 0))), (rings[-1], Vector((1, 0, 0)))):
        middle = sum((v.co for v in ring), Vector()) / 8
        hub = wood.verts.new(middle - out * 0.05)
        for k in range(0, 8, 2):
            tip = wood.verts.new((ring[k].co + ring[(k + 1) % 8].co) / 2 * 0.8 + middle * 0.2 + out * rng.uniform(0.06, 0.18))
            for v0, v1 in ((ring[k], ring[(k + 1) % 8]), (ring[(k + 1) % 8], hub), (hub, ring[k])):
                wood.faces.new((v0, v1, tip))
            wood.faces.new((ring[(k + 1) % 8], ring[(k + 2) % 8], hub))
    for x in (-0.86, 0.10, 0.82):
        band = [Vector((x, y * 1.05, z * 1.05)) for y, z in section]
        sweep(iron, band, [(-0.009, -0.035), (0.009, -0.035), (0.009, 0.035), (-0.009, 0.035)], Vector((1, 0, 0)), closed=True)
        lathe(iron, Matrix.Translation((x, 0, half * 1.02)), [(0.030, 0.0), (0.030, 0.012), (0.012, 0.026)], 8)
    # Стяжка: полоса вдоль бруса под хомутами, один конец отогнут при обрушении
    strap = [Vector((x, 0, z)) for x, z in ((-0.98, half * 1.03), (0.95, half * 1.03), (1.10, half * 1.03 + 0.05), (1.20, half * 1.03 + 0.17))]
    sweep(iron, strap, rect(0.012, 0.075), Vector((0, 1, 0)))
    solid(collection, "Beam", wood, [OAK])
    solid(collection, "BeamIron", iron, [IRON])


def build_shackle(collection):
    """Окова: два полукольца на заклёпках и ушко под цепь. Ось кольца — вдоль голени, X."""
    iron = bmesh.new()
    turn = Matrix.Rotation(math.radians(90), 4, "Y")
    hoop(iron, turn, [(0.066, -0.030), (0.078, -0.030), (0.080, 0.0), (0.078, 0.030), (0.066, 0.030)], 12)
    for side in (-1, 1):
        lathe(iron, Matrix.Translation((0, side * 0.082, 0)) @ Matrix.Rotation(math.radians(-90 * side), 4, "X"), [(0.020, -0.012), (0.020, 0.012), (0.008, 0.022)], 8)
    sweep(iron, [Vector((0.030 * math.cos(a), 0, 0.103 + 0.030 * math.sin(a))) for a in (math.tau * k / 8 for k in range(8))], circle(0.009, 6), Vector((0, 1, 0)), closed=True, smooth=True)
    solid(collection, "Shackle", iron, [IRON])


def build_lock(collection):
    """Навесной замок в ладонь: 15 см вместе с дужкой. Начало координат — верх дужки, там он висит на кольце."""
    iron, hole = bmesh.new(), bmesh.new()
    body = [(-0.047, -0.058), (-0.036, -0.050), (0.036, -0.050), (0.047, -0.058), (0.047, -0.100), (0.030, -0.134), (0.0, -0.150), (-0.030, -0.134), (-0.047, -0.100)]
    prism(iron, body, -0.021, 0.021, 0.005)
    # Накладка с замочной скважиной и заклёпки
    prism(iron, [(-0.019, -0.066), (0.019, -0.066), (0.019, -0.112), (0.0, -0.128), (-0.019, -0.112)], -0.026, -0.018, 0.002)
    for x, z in ((-0.035, -0.070), (0.035, -0.070), (-0.030, -0.112), (0.030, -0.112)):
        lathe(iron, Matrix.Translation((x, -0.020, z)) @ Matrix.Rotation(math.radians(90), 4, "X"), [(0.0055, 0.0), (0.0055, 0.003), (0.002, 0.006)], 8)
    bow = [Vector((-0.030, 0, -0.056))] + [Vector((-0.030 * math.cos(math.pi * k / 8), 0, -0.036 + 0.030 * math.sin(math.pi * k / 8))) for k in range(9)] + [Vector((0.030, 0, -0.056))]
    sweep(iron, bow, circle(0.0065, 8), Vector((0, 1, 0)), smooth=True)
    keyhole = [(0.0065 * math.sin(a), -0.083 + 0.0065 * math.cos(a)) for a in (math.radians(-150 + 300 * k / 8) for k in range(9))] + [(0.0055, -0.106), (-0.0055, -0.106)]
    face = hole.faces.new([hole.verts.new((x, -0.0265, z)) for x, z in keyhole])
    face.normal_update()
    if face.normal.y > 0:
        face.normal_flip()
    solid(collection, "Lock", iron, [STEEL])
    finish(collection, "LockKeyhole", hole, [IRON])


# ---------------------------------------------------------------- решётка камеры
# Проём камеры: те же числа, что NOVICE_* в build_nave_gallery.py
OPENING = Arch(1.45, 1.95, 1.75, 9, base=0.0)
GRILLE_T, STEP, ROD = -0.32, 0.19, 0.0125
# Створка между двумя стойками. В выломанном виде в этот проём проходит игрок: просвет не меньше 1.4 м
POST_L, POST_R, LEAF_TOP, TRANSOM = -0.305, 1.215, 2.66, 2.72
# Разогнутые прутья: ось проёма под руку, середина и полувысота изгиба, отход каждого прута
HAND_U, HAND_W, HAND_REACH, HAND_BEND = -1.16, 1.19, 0.36, 0.078
ACROSS = Vector((0, 1, 0))


def spot(u, w, t=GRILLE_T):
    return Vector((u, -t, w))


def arch_top(u):
    """Высота проёма над точкой u."""
    return OPENING.spring + math.sqrt(OPENING.radius ** 2 - (abs(u) + OPENING.shift) ** 2)


def rod(bm, points, radius=ROD):
    sweep(bm, points, circle(radius, 8), ACROSS, smooth=True)


def flat(bm, u0, u1, w, height=0.05, depth=0.022, steps=1):
    """Полоса поперёк прутьев."""
    sweep(bm, [spot(u0 + (u1 - u0) * k / steps, w) for k in range(steps + 1)], rect(height, depth), ACROSS)


def lancets(bm, bars, w):
    """Стрельчатые дужки между соседними прутьями."""
    for a, b in zip(bars, bars[1:]):
        half = (b - a) / 2
        curve = Arch(half, half * 1.25, w, 2).curve()
        sweep(bm, [spot(a + half + u, z) for u, z in curve], rect(0.016, 0.014), ACROSS)


def build_frame(bm):
    """Неподвижная часть: обвод по арке, стойки, перекладина, прутья над ней и глухое звено слева с проёмом под руку."""
    sweep(bm, [spot(u, w) for u, w in OPENING.curve(-0.022)], rect(0.044, 0.034), ACROSS)
    for u in (POST_L, POST_R):
        sweep(bm, [spot(u, 0.0), spot(u, arch_top(u) - 0.01)], rect(0.046, 0.046), ACROSS)
    reach = math.sqrt(OPENING.radius ** 2 - (TRANSOM - OPENING.spring) ** 2) - OPENING.shift
    flat(bm, -reach, reach, TRANSOM, 0.06, 0.036)
    fixed = [POST_L - STEP * k for k in range(5, 0, -1)]
    for u in fixed:
        side = -1 if u < HAND_U else 1
        top = arch_top(u) - 0.01
        if abs(u - HAND_U) > STEP * 0.6:
            rod(bm, [spot(u, 0.0), spot(u, top)])
            continue
        # Прут отогнут плавно: косинусная волна вокруг высоты замка
        path = [spot(u, 0.0)]
        for k in range(9):
            d = k / 4 - 1
            path.append(spot(u + side * HAND_BEND * (0.5 + 0.5 * math.cos(math.pi * d)) ** 0.8, HAND_W + d * HAND_REACH))
        rod(bm, path + [spot(u, top)])
    for w in (0.12, 0.72, 1.72):
        flat(bm, -1.43, POST_L, w)
    lancets(bm, [-1.43] + fixed + [POST_L], 2.10)
    for k in range(1, 8):
        u = POST_L + STEP * k
        rod(bm, [spot(u, TRANSOM), spot(u, arch_top(u) - 0.01)])
    # Петли на правой стойке
    for w in (0.42, 1.42, 2.36):
        lathe(bm, Matrix.Translation(spot(POST_R - 0.034, w - 0.05)), [(0.020, 0.0), (0.020, 0.10)], 8)


def build_leaf(bm, steps=1):
    """Створка. steps — на сколько частей поделены прутья: выломанной нужны изгибы."""
    left, right = POST_L + 0.045, POST_R - 0.055
    bars = [POST_L + STEP * k for k in range(1, 8)]
    climb = lambda u, top: [spot(u, 0.03 + (top - 0.03) * k / steps) for k in range(steps + 1)]
    for u in (left, right):
        sweep(bm, climb(u, LEAF_TOP), rect(0.036, 0.030), ACROSS)
    for u in bars:
        rod(bm, climb(u, LEAF_TOP))
    for w in (0.09, 0.72, 1.72, LEAF_TOP - 0.02):
        flat(bm, left, right, w, steps=2 * steps)
    if steps == 1:
        lancets(bm, [left] + bars + [right], 2.38)


def tear(p):
    """Створку вдавило внутрь: она висит на нижней петле, скручена и выгнута дугой вдоль правой стены камеры."""
    along = (POST_R - 0.055) - p.x
    height = p.z / LEAF_TOP
    u, t = POST_R - 0.055, GRILLE_T
    for k in range(12):
        heading = math.radians(76 + 44 * (along * (k + 0.5) / 12) / 1.4 + 15 * (height - 0.35))
        u -= math.cos(heading) * along / 12
        t -= math.sin(heading) * along / 12
    # Прутья пошли волной, верх завалился в камеру
    ripple = 0.045 * math.sin(p.z * 2.6 + p.x * 9.0) * min(along / 0.4, 1.0)
    thick = p.y + GRILLE_T
    return Vector((u + ripple + thick, -(t - 0.16 * height ** 2), max(0.012, p.z - 0.11 * along * height)))


def build_grille(collection):
    """Решётка камеры: рама, целая створка с клином из обломков и она же, выломанная внутрь. Видна либо целая, либо выломанная."""
    frame, leaf, torn, wedge, pushed = (bmesh.new() for _ in range(5))
    build_frame(frame)
    build_leaf(leaf)
    build_leaf(torn, 3)
    for v in torn.verts:
        v.co = tear(v.co)
    # Клин: глыба свода села изнутри на нижнюю полосу створки, вторая подпирает её снаружи
    rng = random.Random(5)
    block = lambda bm, u, t, size, turn, tilt: stone_block(bm, Matrix.Translation(spot(u, size[2] * 0.47, t)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "Y"), size, rng)
    block(wedge, 0.50, -0.68, (0.92, 0.60, 0.52), 9, 5)
    block(wedge, 0.86, -0.08, (0.56, 0.34, 0.36), -14, -8)
    rubble(wedge, [(spot(0.02, 0, -0.10), 0.20), (spot(0.40, 0, -0.10), 0.16), (spot(-0.12, 0, -0.62), 0.18), (spot(1.16, 0, -0.62), 0.20)], 17)
    # Удар расколол глыбу: половины отбросило к стенам, проход между створкой и ними свободен
    block(pushed, -1.00, -2.30, (0.46, 0.44, 0.42), 24, 11)
    block(pushed, 0.35, -2.58, (0.50, 0.46, 0.44), -31, -9)
    rubble(pushed, [(spot(1.30, 0, 0.10), 0.24), (spot(-0.62, 0, -0.66), 0.13), (spot(-0.98, 0, -1.72), 0.15), (spot(0.02, 0, -2.36), 0.12)], 18)
    solid(collection, "GrilleFrame", frame, [IRON])
    solid(collection, "GrilleLeaf", leaf, [IRON])
    solid(collection, "GrilleLeafTorn", torn, [IRON])
    solid(collection, "Wedge", wedge, [STONE])
    solid(collection, "WedgePushed", pushed, [STONE])


clear()
OAK, IRON, STEEL, STONE = material("Oak", 0.4), material("Iron", 0.1), material("Steel", 0.6), material("Stone", 0.7)
result = {}
for index, (name, build) in enumerate({"novice_beam": build_beam, "novice_shackle": build_shackle, "novice_lock": build_lock, "novice_cell_grille": build_grille}.items()):
    models = new_collection(name)
    build(models)
    result[name] = export(models, Path(ROOT) / f"game/assets/models/{name}.glb")
    for obj in models.objects:
        obj.location.y += index * 1.0
print("PROPS", result)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/novice_props.blend"))
