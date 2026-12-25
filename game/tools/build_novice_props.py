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
from gothic import Arch, add_face, finish, grid, rubble, stone_block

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


# ---------------------------------------------------------------- утварь ризницы на полках камеры
def shelf(d, w, t):
    """Точка у левой стены камеры: d — вглубь (как Z в NoviceNiche.tscn, минус — от игрока), w — вверх, t — от стены."""
    return Vector((-OPENING.curve()[-1][0] + t, -d, w))


def plank(bm, a, b, depth, thick, rng):
    """Старая доска: край щербатый, концы расколоты, середина просела."""
    steps = 7
    rows = []
    for k in range(steps + 1):
        f = k / steps
        d, w = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f - 0.012 * math.sin(math.pi * f)
        edge = depth - (rng.uniform(0.0, 0.035) if 0 < k < steps else rng.uniform(0.03, 0.08))
        jag = rng.uniform(-0.02, 0.02) if k in (0, steps) else 0.0
        rows.append([shelf(d, w - thick, 0.0), shelf(d + jag, w - thick * 0.8, edge), shelf(d - jag, w, edge - 0.012), shelf(d, w, 0.0)])
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    for p, q in zip(verts, verts[1:]):
        for k in range(4):
            bm.faces.new((p[k], p[(k + 1) % 4], q[(k + 1) % 4], q[k]))
    bm.faces.new(verts[0])
    bm.faces.new(verts[-1])


def tome(cover, pages, iron, matrix, size):
    """Фолиант: x — от корешка к обрезу, y — по высоте страницы, z — толщина. Корешок с бинтами, кованые углы и застёжки."""
    width, height, thick = size
    board = thick * 0.13
    put = lambda bm, x0, x1, y0, y1, z0, z1: bmesh.ops.create_cube(
        bm, size=1.0, matrix=matrix @ Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)) @ Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0)))
    put(cover, 0.0, width, -height / 2, height / 2, 0.0, board)
    put(cover, 0.0, width, -height / 2, height / 2, thick - board, thick)
    put(pages, 0.012, width - 0.014, -height / 2 + 0.010, height / 2 - 0.010, board, thick - board)
    # Выпуклый корешок
    arc = [(-0.016 * math.sin(math.pi * k / 5), thick * k / 5) for k in range(6)]
    rows = [[cover.verts.new(matrix @ Vector((x, y, z))) for x, z in arc + [(0.012, thick), (0.012, 0.0)]] for y in (-height / 2, height / 2)]
    for k in range(8):
        cover.faces.new((rows[0][k], rows[0][(k + 1) % 8], rows[1][(k + 1) % 8], rows[1][k]))
    cover.faces.new(rows[0])
    cover.faces.new(rows[1])
    for y in (-0.32, 0.0, 0.32):
        put(cover, -0.024, 0.004, y * height - 0.007, y * height + 0.007, thick * 0.12, thick * 0.88)
    for sy in (-1, 1):
        y0, y1 = sorted((sy * (height / 2 + 0.003), sy * (height / 2 - 0.045)))
        put(iron, width - 0.045, width + 0.003, y0, y1, thick - board - 0.002, thick + 0.004)
        put(iron, width - 0.045, width + 0.003, y0, y1, -0.003, board + 0.002)
        # Застёжка перекинута через обрез
        put(iron, width - 0.012, width + 0.006, sy * height * 0.22 - 0.009, sy * height * 0.22 + 0.009, -0.002, thick + 0.002)
    lathe(iron, matrix @ Matrix.Translation((width * 0.5, 0, thick)), [(0.024, 0.0), (0.020, 0.005), (0.007, 0.012)], 8)


def scroll(pages, dark, matrix, length, radius):
    """Свёрнутый пергамент: на торцах виден завиток, посередине перевязь."""
    turns = [(radius * (1 - 0.055 * k), math.radians(40 * k)) for k in range(13)]
    rows = [[matrix @ Vector((x, r * math.cos(a), r * math.sin(a))) for r, a in turns] for x in (-length / 2, length / 2)]
    grid(pages, rows, 0, lambda c: c - matrix.translation)
    for x, out in ((-length / 2 + 0.004, -1), (length / 2 - 0.004, 1)):
        add_face(dark, [matrix @ Vector((x, radius * 0.93 * math.cos(a), radius * 0.93 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))], matrix.to_3x3() @ Vector((out, 0, 0)), 0)
    hoop(dark, matrix @ Matrix.Rotation(math.radians(90), 4, "Y"), [(radius * 1.05, -0.012), (radius * 1.05, 0.012), (radius * 0.96, 0.012), (radius * 0.96, -0.012)], 10)


def censer(iron, matrix):
    """Кадило лежит на боку: чаша на ножке, прорезная крышка со щипцами-башенками, три цепочки съехали на доску."""
    lathe(iron, matrix, [(0.040, -0.085), (0.044, -0.076), (0.016, -0.062), (0.030, -0.048), (0.058, -0.022), (0.066, 0.0), (0.071, 0.004), (0.071, 0.012), (0.060, 0.016)], 10)
    lathe(iron, matrix, [(0.060, 0.018), (0.056, 0.050), (0.030, 0.066), (0.028, 0.094), (0.036, 0.098), (0.008, 0.150), (0.014, 0.158), (0.0, 0.172)], 6, smooth=False)
    for k in range(6):
        a = math.radians(60 * k + 30)
        turn = matrix @ Matrix.Translation((0.052 * math.cos(a), 0.052 * math.sin(a), 0.018)) @ Matrix.Rotation(a, 4, "Z")
        lathe(iron, turn, [(0.013, 0.0), (0.011, 0.034), (0.016, 0.037), (0.0, 0.064)], 4, smooth=False)


def candlestick(iron, matrix):
    """Обломок готического подсвечника: кованая розетка, витой ствол с узлом, конец сломан."""
    for k in range(3):
        a = math.tau * k / 3
        out = Vector((math.cos(a), math.sin(a), 0))
        foot = [out * r + Vector((0, 0, z)) for r, z in ((0.012, 0.040), (0.045, 0.050), (0.075, 0.025), (0.092, 0.0), (0.108, 0.008), (0.102, 0.022))]
        sweep(iron, [matrix @ p for p in foot], circle(0.009, 6), matrix.to_3x3() @ Vector((-out.y, out.x, 0)), taper=0.6, smooth=True)
    lathe(iron, matrix, [(0.024, 0.020), (0.012, 0.045)] + [(0.013, 0.050 + 0.022 * k) for k in range(6)] + [(0.013, 0.165)], 4, smooth=False, twist=math.radians(200))
    lathe(iron, matrix, [(0.013, 0.160), (0.030, 0.175), (0.030, 0.185), (0.012, 0.200), (0.014, 0.236), (0.004, 0.262)], 8)


def rag(cloth, rows, rng):
    """Истлевшая ткань в крупных складках. rows: точки (d, w, t) верхней кромки и свисающего края."""
    top, bottom = rows
    columns = []
    n = 15
    for k in range(n):
        f = k / (n - 1)
        a = Vector(top[0]).lerp(Vector(top[1]), f)
        b = Vector(bottom[0]).lerp(Vector(bottom[1]), f)
        fold = 0.020 * math.sin(k * 1.9) + 0.008 * math.sin(k * 4.1)
        hem = rng.uniform(-0.05, 0.04)
        column = []
        for j in range(5):
            g = j / 4
            p = a.lerp(b, g)
            column.append(shelf(p.x, p.y - (hem if j == 4 else 0.0) - 0.012 * (j == 0), p.z + fold * g + 0.004))
        columns.append(column)
    grid(cloth, columns, 0, lambda c: Vector((1, 0, 0.3)))
    grid(cloth, [[p - Vector((0.004, 0, 0)) for p in column] for column in columns], 0, lambda c: Vector((-1, 0, -0.3)))


def build_relics(collection):
    """Утварь ризницы на покосившихся полках у левой стены: фолианты, свитки, опрокинутое кадило, обломок подсвечника, тряпьё и осколки свода."""
    rng = random.Random(77)
    wood, cover, pages, iron, cloth, stone = (bmesh.new() for _ in range(6))
    # Верхняя доска сорвалась с дальней консоли и легла углом, нижняя прогнулась
    low = lambda d: 1.17 - 0.030 * (d + 2.3)
    high = lambda d: 1.66 + 0.085 * (d + 2.3)
    plank(wood, (-2.98, low(-2.98)), (-1.56, low(-1.56)), 0.29, 0.045, rng)
    plank(wood, (-3.05, high(-3.05)), (-1.50, high(-1.50)), 0.27, 0.042, rng)
    for d, top in ((-2.80, low), (-1.74, low), (-2.86, high), (-1.68, high)):
        w = top(d) - 0.044
        # Каменная консоль с резным клювом и кованая скоба поверх доски
        prism_points = [(0.0, w), (0.215, w), (0.205, w - 0.035), (0.130, w - 0.060), (0.105, w - 0.115), (0.045, w - 0.150), (0.0, w - 0.215)]
        for s in (-1, 1):
            add_face(stone, [shelf(d + s * 0.045, z, t) for t, z in prism_points], Vector((0, -s, 0)), 0)
        for (t0, z0), (t1, z1) in zip(prism_points[1:], prism_points[2:]):
            add_face(stone, [shelf(d - 0.045, z0, t0), shelf(d + 0.045, z0, t0), shelf(d + 0.045, z1, t1), shelf(d - 0.045, z1, t1)], Vector((1, 0, -0.4)), 0)
        sweep(iron, [shelf(d + 0.075, z, t) for t, z in ((0.0, w + 0.054), (0.262, w + 0.052), (0.272, w - 0.030))], rect(0.007, 0.026), Vector((0, 1, 0)))
    # Место предмета на доске: d, отступ от стены, поворот вокруг отвеса
    def on(level, d, t, turn=0.0, lift=0.0):
        slope = math.atan(0.030 if level is low else -0.085)
        return Matrix.Translation(shelf(d, level(d) + lift, t)) @ Matrix.Rotation(-slope, 4, "X") @ Matrix.Rotation(math.radians(turn), 4, "Z")

    # Нижняя полка: стопка фолиантов лёжа, корешками к проходу
    height = 0.0
    for size, turn, shift in (((0.200, 0.300, 0.075), 184, 0.0), ((0.185, 0.270, 0.062), 171, 0.01), ((0.170, 0.250, 0.052), 192, -0.02)):
        tome(cover, pages, iron, on(low, -2.62 + shift, 0.232, turn, height + 0.001), size)
        height += size[2] + 0.002
    # Стоят, привалившись друг к другу
    for d, lean, size in ((-2.33, 0, (0.180, 0.275, 0.062)), (-2.262, -5, (0.170, 0.250, 0.052)), (-2.192, -13, (0.185, 0.290, 0.058))):
        stand = on(low, d, 0.226, 0) @ Matrix.Rotation(math.radians(lean), 4, "X") @ Matrix.Translation((0, 0, size[1] / 2)) @ Matrix(((-1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        tome(cover, pages, iron, stand @ Matrix.Rotation(math.radians(180), 4, "X"), size)
    censer(iron, on(low, -1.86, 0.140, 25, 0.066) @ Matrix.Rotation(math.radians(98), 4, "X"))
    drop = [shelf(-1.90, low(-1.90) + 0.016, 0.19), shelf(-1.95, low(-1.95) + 0.012, 0.255), shelf(-1.96, low(-1.96) - 0.04, 0.300), shelf(-1.965, low(-1.96) - 0.20, 0.302)]
    for shift in (0.0, 0.028):
        links(iron, [p + Vector((0, shift, 0)) for p in drop])
    # Верхняя полка: свитки пирамидой, раскрытый упавший том, подсвечник, тряпьё через край
    for d, lift, r in ((-2.90, 0.034, 0.033), (-2.825, 0.031, 0.030), (-2.755, 0.034, 0.033), (-2.862, 0.090, 0.031), (-2.790, 0.088, 0.028)):
        scroll(pages, cloth, on(high, d, 0.135, rng.uniform(-7, 7), lift), 0.235 + rng.uniform(-0.02, 0.02), r)
    height = 0.0
    for size, turn, d in (((0.195, 0.310, 0.082), 176, -2.36), ((0.175, 0.255, 0.060), 197, -2.34)):
        tome(cover, pages, iron, on(high, d, 0.222, turn, height + 0.001), size)
        height += size[2] + 0.002
    candlestick(iron, on(high, -2.00, 0.105, 40, 0.060) @ Matrix.Rotation(math.radians(76), 4, "Y"))
    rag(cloth, [((-1.82, high(-1.82) + 0.022, 0.05), (-1.56, high(-1.56) + 0.022, 0.05)), ((-1.84, high(-1.84) - 0.34, 0.268), (-1.60, high(-1.60) - 0.27, 0.268))], rng)
    rag(cloth, [((-3.00, low(-3.00) + 0.015, 0.08), (-2.80, low(-2.80) + 0.015, 0.08)), ((-3.01, low(-3.0) - 0.22, 0.292), (-2.83, low(-2.83) - 0.30, 0.292))], rng)
    rubble(stone, [(shelf(-2.10, high(-2.10), 0.15), 0.055), (shelf(-1.64, low(-1.64), 0.12), 0.050), (shelf(-2.05, low(-2.05), 0.10), 0.040), (shelf(-2.56, high(-2.56), 0.20), 0.035)], 15)
    for name, bm, mats, is_solid in (("ShelfPlanks", wood, [OAK], True), ("Tomes", cover, [LEATHER], True), ("Parchment", pages, [PARCHMENT], False), ("ReliquaryIron", iron, [IRON], True),
                                     ("Rags", cloth, [CLOTH], False), ("ShelfStone", stone, [STONE], False)):
        (solid if is_solid else finish)(collection, name, bm, mats)


def links(bm, path, link=0.030, wire=0.0035):
    """Тонкая цепочка: звенья через одно повёрнуты накрест."""
    for a, b in zip(path, path[1:]):
        count = max(1, round((b - a).length / (link * 0.75)))
        for k in range(count):
            turn = Matrix.Translation(a.lerp(b, (k + 0.5) / count)) @ (b - a).to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(90 * (k % 2)), 4, "X")
            oval = [turn @ Vector((link * 0.5 * math.cos(t), link * 0.27 * math.sin(t), 0)) for t in (math.tau * j / 8 for j in range(8))]
            sweep(bm, oval, circle(wire, 5), (turn.to_3x3() @ UP).normalized(), closed=True, smooth=True)


clear()
OAK, IRON, STEEL, STONE = material("Oak", 0.4), material("Iron", 0.1), material("Steel", 0.6), material("Stone", 0.7)
LEATHER, PARCHMENT, CLOTH = material("Leather", 0.12), material("Parchment", 0.55), material("Cloth", 0.2)
result = {}
for index, (name, build) in enumerate({"novice_beam": build_beam, "novice_shackle": build_shackle, "novice_lock": build_lock, "novice_cell_grille": build_grille, "novice_cell_relics": build_relics}.items()):
    models = new_collection(name)
    build(models)
    result[name] = export(models, Path(ROOT) / f"game/assets/models/{name}.glb")
    for obj in models.objects:
        obj.location.y += index * 1.0
print("PROPS", result)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/novice_props.blend"))
