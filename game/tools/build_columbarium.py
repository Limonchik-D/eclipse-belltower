"""Боковое крыло Крипты: колумбарий в три травеи со сводами ранней готики, потолочная решётка-продух и клин лебёдки.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_columbarium.py
Сохраняет assets_raw/models/columbarium.blend и game/assets/models/: crypt_columbarium.glb, crypt_ceiling_grate.glb, winch_pin.glb.
Крыло тянется вдоль +X, ноль — внутренняя грань стены Крипты, у пола, на оси прохода. В Godot Z = -Y.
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
from forge import block, circle, hoop, lathe, rect, sweep
from gothic import Arch, add_face, bar, blind_lancet, capital, chamfered, finish, grid, moulding, rubble, shaft, slab
from skull import skull

ROOT = TOOLS.parents[1]
UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))

WALL = 0.6                      # толщина стены Крипты
BAY, BAYS, HALF = 4.2, 3, 2.0
SPRING, RISE = 1.6, 2.1
APEX = SPRING + RISE
END = WALL + BAY * BAYS
# Проём в стене Крипты и кусок стены, который его окружает
DOOR = Arch(1.10, 1.45, 1.75, 8, base=0.0)
FILL_HALF, FILL_TOP = 2.2, 7.6
# Продух в средней травее: длинная сторона вдоль крыла. Дальний от Крипты край скошен: из глубины видно, кто стоит на решётке
SHAFT_X, SHAFT_Y, SLOPE = 1.5, 0.85, 0.32
GRATE_Z = 3.95
MIDDLE = WALL + BAY * 1.5
# Ниши: столбцы и ряды
PITCH = 0.68
ROWS = (0.42, 1.10, 1.78, 2.46)
NICHE_HALF, NICHE_DEPTH = 0.25, 0.46
# Ниши с номерами: травея, сторона, ряд, столбец. Их тексты — CarvedSign в Act1_Crypt.tscn. Последняя пуста и открыта, её число — на табличке у порога
NUMBERED = {(0, -1, 1, 1): "XXXI", (0, -1, 1, 2): "XXXII", (1, -1, 1, 2): "XXXIII", (2, -1, 1, 2): "XXXIV"}
EMPTY = "XXXIV"

SHIFT_Y = (RISE ** 2 - HALF ** 2) / (2 * HALF)


def over_y(y):
    """Высота свода поперёк крыла: стрельчатая дуга от стены до стены."""
    return SPRING + math.sqrt(max(0.0, (HALF + SHIFT_Y) ** 2 - (SHIFT_Y + abs(y)) ** 2))


def over_x(x):
    """Высота распалубки над стеной: x от середины травеи."""
    return SPRING + math.sqrt(max(0.0, (BAY / 2) ** 2 - x ** 2))


def web(x, y):
    return max(over_y(y), over_x(x))


def side_wall(side):
    """Стена вдоль крыла. side = 1 — у +Y, лицом к -Y. u идёт по X."""
    return lambda center: lambda u, w, t: Vector((center + u, side * (HALF - t), w))


def across_wall(x, facing):
    """Стена поперёк крыла: лицо смотрит по X в сторону facing, u идёт по Y."""
    return lambda u, w, t: Vector((x + facing * t, u, w))


# ---------------------------------------------------------------- стены и ниши
def niche_cell(walls, recess, trim, place, u, w, is_open):
    """Клетка стены с арочной нишей. Закрытая ниша мелкая: дальше плита."""
    arch = Arch(NICHE_HALF, 0.27, w + 0.36, 3, base=w + 0.07)
    front = place(0, 0, 1) - place(0, 0, 0)
    half, top = PITCH / 2, w + PITCH
    points = arch.curve()
    for u0, u1, w0, w1 in ((-half, -NICHE_HALF, w, top), (NICHE_HALF, half, w, top), (-NICHE_HALF, NICHE_HALF, w, w + 0.07)):
        add_face(walls, [place(u + a, b, 0) for a, b in ((u0, w0), (u1, w0), (u1, w1), (u0, w1))], front, 0)
    for a, b in zip(points[1:-1], points[2:-1]):
        add_face(walls, [place(u + a[0], a[1], 0), place(u + b[0], b[1], 0), place(u + b[0], top, 0), place(u + a[0], top, 0)], front, 0)
    depth = NICHE_DEPTH if is_open else 0.07
    ring = points + [points[0]]
    middle = place(u, w + 0.33, -depth / 2)
    for a, b in zip(ring, ring[1:]):
        quad = [place(u + a[0], a[1], 0), place(u + b[0], b[1], 0), place(u + b[0], b[1], -depth), place(u + a[0], a[1], -depth)]
        if (quad[0] - quad[1]).length > 1e-6:
            add_face(recess, quad, middle - sum(quad, Vector()) / 4, 0 if is_open else 1)
    add_face(recess, [place(u + a, b, -depth) for a, b in points], front, 0 if is_open else 1)
    bar(trim, [(u + a, b) for a, b in arch.curve(0.020)], 0.052, -0.004, 0.034, place, 0)
    # Полочка под нишей
    grid(trim, [[place(u + s * (NICHE_HALF + 0.05), w + h, t) for t, h in ((-0.01, 0.0), (0.045, 0.022), (0.055, 0.062), (-0.01, 0.072))] for s in (-1, 1)],
         0, lambda c: front, smooth=False)


def sealed_plate(content, place, u, w, rng):
    """Знак на плите: крест в круге, трилистник ромбов или узкий крест. Часть плит расколота."""
    kind = rng.randrange(3)
    c = w + 0.33
    front = lambda path, width: bar(content, [(u + a, c + b) for a, b in path], width, -0.075, -0.045, place, 0)
    if kind == 0:
        ring = [(0.13 * math.cos(math.tau * k / 10), 0.13 * math.sin(math.tau * k / 10)) for k in range(10)]
        bar(content, [(u + a, c + b) for a, b in ring], 0.026, -0.075, -0.045, place, 0, closed=True)
        front([(0, -0.17), (0, 0.17)], 0.028)
        front([(-0.13, 0), (0.13, 0)], 0.028)
    elif kind == 1:
        front([(0, -0.20), (0, 0.17)], 0.032)
        front([(-0.09, 0.06), (0.09, 0.06)], 0.032)
    else:
        for a, b in ((0, 0.09), (-0.09, -0.06), (0.09, -0.06)):
            bar(content, [(u + a, c + b + 0.055), (u + a + 0.055, c + b), (u + a, c + b - 0.055), (u + a - 0.055, c + b)], 0.020, -0.075, -0.045, place, 0, closed=True)
    if rng.random() < 0.35:
        crack = [(rng.uniform(-0.12, 0.0), 0.24)]
        for k in range(1, 5):
            crack.append((crack[-1][0] + rng.uniform(-0.05, 0.09), 0.24 - 0.125 * k))
        bar(content, [(u + a, c + b) for a, b in crack], 0.012, -0.072, -0.0685, place, 1)


def numeral(content, place, u, w, text, depth, mat):
    """Римское число: прямые борозды зубилом. Знаки симметричны, поэтому на стене с обратным ходом u строку достаточно перевернуть."""
    size, cursor = 0.075, 0.0
    widths = {"X": 0.095, "I": 0.045, "V": 0.095}
    cursor = u - sum(widths[c] for c in text) / 2
    for char in text:
        middle, half = cursor + widths[char] / 2, 0.032
        strokes = {"X": [(-half, -1, half, 1), (-half, 1, half, -1)], "I": [(0, -1, 0, 1)], "V": [(-half, 1, 0, -1), (half, 1, 0, -1)]}[char]
        for a, b, c, d in strokes:
            bar(content, [(middle + a, w + b * size), (middle + c, w + d * size)], 0.016, depth - 0.004, depth, place, mat)
        cursor += widths[char]


def name_tablet(recess, content, place, u, w, text):
    """Каменная табличка на пороге открытой ниши: лицо скошено назад, число вырезано на камне, над ней пустота."""
    base, height, half = w + 0.07, 0.215, 0.225
    foot, lean = -0.012, 0.075
    tilted = lambda a, b, t: place(a, base + b, foot - lean * b / height + t)
    front = place(0, 0, 1) - place(0, 0, 0)
    outline = [(-half, 0.0), (half, 0.0), (half, height - 0.035), (half - 0.035, height), (-half + 0.035, height), (-half, height - 0.035)]
    middle = sum((tilted(u + a, b, -0.03) for a, b in outline), Vector()) / len(outline)
    add_face(recess, [tilted(u + a, b, 0) for a, b in outline], front, 1)
    add_face(recess, [tilted(u + a, b, -0.06) for a, b in outline], -front, 1)
    for a, b in zip(outline, outline[1:] + outline[:1]):
        quad = [tilted(u + a[0], a[1], 0), tilted(u + b[0], b[1], 0), tilted(u + b[0], b[1], -0.06), tilted(u + a[0], a[1], -0.06)]
        add_face(recess, quad, sum(quad, Vector()) / 4 - middle, 1)
    numeral(content, tilted, u, height / 2, text, 0.004, 1)


def broken_plate(content, place, u, w, rng):
    """Плита расколота: в нише стоит только нижний обломок."""
    front = place(0, 0, 1) - place(0, 0, 0)
    edge = [(-0.24, rng.uniform(0.10, 0.34)), (-0.10, rng.uniform(0.08, 0.30)), (0.03, rng.uniform(0.14, 0.36)), (0.14, rng.uniform(0.06, 0.24)), (0.24, rng.uniform(0.10, 0.36))]
    base = w + 0.07
    for a, b in zip(edge, edge[1:]):
        add_face(content, [place(u + a[0], base, -0.05), place(u + b[0], base, -0.05), place(u + b[0], base + b[1], -0.05), place(u + a[0], base + a[1], -0.05)], front, 0)
        add_face(content, [place(u + a[0], base + a[1], -0.05), place(u + b[0], base + b[1], -0.05), place(u + b[0], base + b[1], -0.10), place(u + a[0], base + a[1], -0.10)], UP, 0)


def urn(content, spot, rng):
    size = rng.uniform(0.88, 1.08)
    profile = [(0.055, 0.0), (0.060, 0.02), (0.034, 0.05), (0.085, 0.13), (0.100, 0.20), (0.078, 0.27), (0.046, 0.30), (0.066, 0.32), (0.040, 0.36), (0.012, 0.40)]
    turn = Matrix.Translation(spot) @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "X")
    lathe(content, turn, [(r * size, z * size) for r, z in profile], 9)


def bones(content, spot, along, rng):
    """Сложенные стопкой кости: концы смотрят из ниши."""
    side = UP.cross(along).normalized()
    for k, (s, z) in enumerate(((-0.10, 0.03), (0.0, 0.03), (0.10, 0.03), (-0.05, 0.085), (0.055, 0.085), (0.0, 0.14))):
        axis = (along + side * rng.uniform(-0.08, 0.08)).normalized()
        start = spot + side * s + UP * z + along * rng.uniform(-0.03, 0.05)
        turn = Matrix.Translation(start) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
        lathe(content, turn, [(0.012, 0.0), (0.031, 0.012), (0.028, 0.035), (0.016, 0.065), (0.015, 0.26)], 6)


def lunette(meshes, bay, side, rng):
    walls, recess, trim, content = meshes
    center = WALL + BAY * (bay + 0.5)
    place = side_wall(side)(center)
    front = place(0, 0, 1) - place(0, 0, 0)
    for row, w in enumerate(ROWS):
        for column in range(5) if row < 3 else (1, 2, 3):
            u = (column - 2) * PITCH
            fate = rng.random()
            number = NUMBERED.get((bay, side, row, column))
            is_sealed = fate < 0.46 if number is None else number != EMPTY
            niche_cell(walls, recess, trim, place, u, w, not is_sealed)
            floor = place(u, w + 0.072, -0.20)
            if number is not None:
                carved = number if side > 0 else number[::-1]
                if is_sealed:
                    numeral(content, place, u, w + 0.30, carved, -0.069, 1)
                else:
                    name_tablet(recess, content, place, u, w, carved)
            elif is_sealed:
                sealed_plate(content, place, u, w, rng)
            elif fate < 0.60:
                broken_plate(content, place, u, w, rng)
            elif fate < 0.76:
                urn(content, floor, rng)
            elif fate < 0.86:
                skull(content, Matrix.Translation(floor) @ Matrix.Rotation(math.atan2(front.x, -front.y) + rng.uniform(-0.4, 0.4), 4, "Z"))
            elif fate < 0.93:
                bones(content, place(u, w + 0.072, -0.08), -front, rng)
    # Стена вокруг ниш: цоколь, поля по бокам и верх до дуги распалубки
    add_face(walls, [place(u, w, 0) for u, w in ((-BAY / 2, 0), (BAY / 2, 0), (BAY / 2, ROWS[0]), (-BAY / 2, ROWS[0]))], front, 0)
    stops = [-BAY / 2, -1.95, -1.7, -1.36, -1.02, -0.68, -0.34, 0.0, 0.34, 0.68, 1.02, 1.36, 1.7, 1.95, BAY / 2]
    for a, b in zip(stops, stops[1:]):
        middle = abs(a + b) / 2
        low = ROWS[0] if middle > 2.5 * PITCH else ROWS[3] if middle > 1.5 * PITCH else ROWS[3] + PITCH
        add_face(walls, [place(a, low, 0), place(b, low, 0), place(b, over_x(b) + 0.06, 0), place(a, over_x(a) + 0.06, 0)], front, 0)
    # Профиль цоколя
    grid(trim, [[place(s * BAY / 2, w, t) for t, w in ((0.10, 0.0), (0.10, 0.24), (0.045, 0.32), (-0.01, 0.35))] for s in (-1, 1)], 0, lambda c: front, smooth=False)


def end_walls(walls, trim, portal):
    """Стена с проёмом с двух сторон и глухой торец крыла."""
    for place, half, top in ((across_wall(0.0, -1), FILL_HALF, None), (across_wall(WALL, 1), HALF, over_y)):
        front = place(0, 0, 1) - place(0, 0, 0)
        edge = DOOR.curve()
        roof = (lambda u: FILL_TOP) if top is None else (lambda u: over_y(u) + 0.06)
        for s in (-1, 1):
            spots = [DOOR.curve()[0][0], -1.5, -1.8, -half] if top else [DOOR.curve()[0][0], -half]
            for a, b in zip(spots, spots[1:]):
                add_face(walls, [place(s * a, 0, 0), place(s * b, 0, 0), place(s * b, roof(b), 0), place(s * a, roof(a), 0)], front, 0)
        for a, b in zip(edge[1:-1], edge[2:-1]):
            add_face(walls, [place(*a, 0), place(*b, 0), place(b[0], roof(b[0]), 0), place(a[0], roof(a[0]), 0)], front, 0)
    ring = DOOR.curve()
    grid(walls, [[Vector((x, u, w)) for u, w in ring] for x in (0.0, WALL)], 0, lambda c: Vector((0, -c.y, 1.8 - c.z)), smooth=False)
    # Архивольты: к залу богаче, к колумбарию один валик
    place = across_wall(0.0, -1)
    moulding(portal, DOOR, [(-0.02, 0.0), (-0.02, 0.07), (0.05, 0.11), (0.11, 0.07), (0.15, 0.07), (0.20, 0.15), (0.29, 0.15), (0.34, 0.07), (0.34, -0.01)], place, 0, (0, 0, 1))
    moulding(portal, DOOR, [(-0.02, 0.0), (-0.02, 0.06), (0.05, 0.10), (0.12, 0.05), (0.16, -0.01)], across_wall(WALL, 1), 0, (0, 0, 1))
    for s in (-1, 1):
        spot = place(s * 1.33, 0, 0.10)
        shaft(portal, spot.x, spot.y, 180.0, [(0.17, 0.0), (0.17, 0.20), (0.125, 0.27), (0.145, 0.33), (0.095, 0.40)] + capital(0.095, 1.42, 0.34, 0.08), 0, 7, 240.0)
    # Замковый камень
    block(portal, place(0, DOOR.spring + 1.45 + 0.17, 0.10), (0.24, 0.30, 0.42), 0.03)

    place = across_wall(END, -1)
    front = place(0, 0, 1) - place(0, 0, 0)
    spots = [-HALF + HALF * 2 * k / 12 for k in range(13)]
    for a, b in zip(spots, spots[1:]):
        add_face(walls, [place(a, 0, 0), place(b, 0, 0), place(b, over_y(b) + 0.06, 0), place(a, over_y(a) + 0.06, 0)], front, 0)
    for u, spring in ((-1.12, 1.55), (0.0, 1.95), (1.12, 1.55)):
        blind_lancet(trim, u, 0.44, 0.50, spring, 0.82, place, 0.12, 0.10, trefoil=True)
    grid(trim, [[place(s * HALF, w, t) for t, w in ((0.10, 0.0), (0.10, 0.24), (0.045, 0.32), (-0.01, 0.35))] for s in (-1, 1)], 0, lambda c: front, smooth=False)


# ---------------------------------------------------------------- своды
def vault(webs, ribs, responds):
    steps = 14
    for bay in range(BAYS):
        center = WALL + BAY * (bay + 0.5)
        xs = [BAY * (k / steps - 0.5) for k in range(steps + 1)]
        ys = [2 * HALF * (k / steps - 0.5) for k in range(steps + 1)]
        hole = bay == 1
        if hole:
            # Линии сетки ложатся точно на края продуха
            xs = snap(xs, -SHAFT_X, SHAFT_X + SLOPE)
            ys = snap(ys, -SHAFT_Y, SHAFT_Y)
        for x0, x1 in zip(xs, xs[1:]):
            for y0, y1 in zip(ys, ys[1:]):
                if hole and -SHAFT_X < (x0 + x1) / 2 < SHAFT_X + SLOPE and abs(y0 + y1) / 2 < SHAFT_Y:
                    continue
                a, b, c, d = (Vector((center + x, y, web(x, y))) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)))
                # Перегиб распалубок идёт по диагонали травеи
                split = ((a, b, c), (a, c, d)) if (x0 + x1) * (y0 + y1) > 0 else ((a, b, d), (b, c, d))
                for face in split:
                    add_face(webs, face, DOWN, 0, True)
        # Диагональные рёбра. В средней травее они упираются в обойму продуха
        for sx in (-1, 1):
            for sy in (-1, 1):
                last = (SHAFT_X + (SLOPE if sx > 0 else 0.0)) / (BAY / 2) + 0.02 if hole else 0.0
                spots = [1.0 - (1.0 - last) * k / 8 for k in range(9)]
                rib(ribs, [Vector((center + sx * s * BAY / 2, sy * s * HALF, web(s * BAY / 2, s * HALF))) for s in spots], 0.085, 0.17)
        if not hole:
            lathe(ribs, Matrix.Translation((center, 0, APEX - 0.27)), [(0.05, 0.0), (0.13, 0.02), (0.21, 0.08), (0.23, 0.16), (0.19, 0.26)], 10)
        for side in (-1, 1):
            rib(ribs, [Vector((center + BAY / 2 * math.sin(a), side * (HALF - 0.03), SPRING + BAY / 2 * math.cos(a) - 0.01)) for a in (math.pi * (k / 14 - 0.5) for k in range(15))],
                0.07, 0.10)
    for k in range(BAYS + 1):
        x = WALL + BAY * k + (0.10 if k == 0 else -0.10 if k == BAYS else 0.0)
        curve = Arch(HALF, RISE, SPRING, 9).curve()
        rib(ribs, [Vector((x, u, w)) for u, w in curve], 0.17, 0.24)
        for side in (-1, 1):
            facing = -90.0 * side
            y = side * (HALF - 0.02)
            shaft(responds, x, y, facing, [(0.30, 0.0), (0.30, 0.20), (0.24, 0.28), (0.26, 0.34), (0.185, 0.42)] + capital(0.185, SPRING - 0.40, 0.36, 0.10), 0, 8, 200.0)
            slab(responds, [(x - 0.31, y - 0.31), (x + 0.31, y - 0.31), (x + 0.31, y + 0.31), (x - 0.31, y + 0.31)],
                 [(-0.02, SPRING - 0.05), (0.0, SPRING - 0.02), (0.0, SPRING + 0.05)], 0)


def snap(values, *targets):
    result = list(values)
    for target in targets:
        nearest = min(range(len(result)), key=lambda k: abs(result[k] - target))
        result[nearest] = target
    return result


def rib(bm, points, half, depth):
    """Гранёное ребро под сводом: полка, скос, узкая нижняя грань. Точки лежат на распалубке."""
    rows = []
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        flat = tangent.cross(UP)
        across = flat.normalized() if flat.length > 0.05 else rows_across
        rows_across = across
        inward = across.cross(tangent).normalized()
        if inward.z > 0.0:
            inward = -inward
        rows.append([point + across * a + inward * d for a, d in
                     ((-half, -0.05), (-half, depth * 0.45), (-half * 0.55, depth * 0.62), (-half * 0.4, depth), (half * 0.4, depth), (half * 0.55, depth * 0.62), (half, depth * 0.45), (half, -0.05))])
    grid(bm, rows, 0, lambda c: DOWN, smooth=False)


def light_shaft(webs, ribs):
    """Продух: каменная обойма по краю распалубок и колодец до решётки, чуть расширенный книзу."""
    far = SHAFT_X + SLOPE
    corners = [(-SHAFT_X, -SHAFT_Y), (far, -SHAFT_Y), (far, SHAFT_Y), (-SHAFT_X, SHAFT_Y)]
    path = []
    for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):
        path += [(x0 + (x1 - x0) * k / 6, y0 + (y1 - y0) * k / 6) for k in range(6)]
    rows = []
    for x, y in path + path[:1]:
        z = web(x, y)
        ox, oy = math.copysign(1, x) if min(abs(x + SHAFT_X), abs(x - far)) < 1e-6 else 0, math.copysign(1, y) if abs(abs(y) - SHAFT_Y) < 1e-6 else 0
        rows.append([Vector((MIDDLE + x + ox * a, y + oy * a, h)) for a, h in
                     ((0.22, z - 0.02 - 0.30 * abs(oy)), (0.22, z - 0.16), (0.14, z - 0.22), (0.04, z - 0.22), (0.0, z - 0.14), (0.0, z + 0.04))])
    grid(ribs, rows, 0, lambda c: DOWN, smooth=False)
    narrow = lambda x: -SHAFT_X + (x + SHAFT_X) * 2 * SHAFT_X / (2 * SHAFT_X + SLOPE)
    walls = [[Vector((MIDDLE + x, y, web(x, y) - 0.10)) for x, y in path + path[:1]], [Vector((MIDDLE + narrow(x), y, GRATE_Z + 0.02)) for x, y in path + path[:1]]]
    grid(webs, walls, 0, lambda c: Vector((MIDDLE - c.x, -c.y, 0)), smooth=False)
    # Толща перекрытия над решёткой: пол нефа
    rows = [[Vector((MIDDLE + narrow(x), y, h)) for x, y in path + path[:1]] for h in (GRATE_Z, GRATE_Z + 0.24)]
    grid(webs, rows, 0, lambda c: Vector((MIDDLE - c.x, -c.y, 0)), smooth=False)


# ---------------------------------------------------------------- эпитафия
def epitaph(collection):
    """Плита выпала из ниши и прислонена к пилястре второй травеи. Ноль узла — середина лица, лицо смотрит в сторону Крипты."""
    rng = random.Random(9)
    bm = bmesh.new()
    outline = [(-0.42, -0.98), (0.42, -0.98), (0.43, 0.20), (0.40, 0.44), (0.31, 0.62), (0.17, 0.70), (0.08, 0.55), (-0.04, 0.60), (-0.16, 0.74), (-0.30, 0.64), (-0.40, 0.44), (-0.43, 0.20)]
    front, inner, back = ([bm.verts.new((d, -u * k, w * k2)) for u, w in outline] for d, k, k2 in ((0.03, 1.0, 1.0), (0.0, 0.93, 0.955), (0.14, 1.0, 1.0)))
    for a, b in ((front, inner), (back, front)):
        for k in range(len(outline)):
            j = (k + 1) % len(outline)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(inner)
    bm.faces.new(back)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, "EpitaphSlab", bm, [MOULD])
    slab_object = collection.objects["EpitaphSlab"]
    slab_object.rotation_euler = (0.0, math.radians(9.0), math.radians(8.0))
    slab_object.location = (WALL + BAY - 0.50, 1.22, 0.98)


# ---------------------------------------------------------------- пол
def floor(slabs, dark, rng):
    """Могильные плиты вдоль прохода: кромка приподнята, часть треснула и осела."""
    x = WALL + 0.55
    while x < END - 2.4:
        length, half = rng.uniform(1.75, 2.0), rng.uniform(0.42, 0.50)
        y = rng.choice((-1, 1)) * rng.uniform(0.28, 0.62)
        tilt = rng.uniform(-0.007, 0.007)
        split = rng.uniform(0.35, 0.65) if rng.random() < 0.7 else None
        parts = [(0.0, 1.0)] if split is None else [(0.0, split - 0.008), (split + 0.008, 1.0)]
        for number, (a, b) in enumerate(parts):
            jag = 0.0 if split is None else rng.uniform(-0.09, 0.09)
            left, right = x + length * a, x + length * b
            outline = [(left + (jag if number else 0), y - half), (right + (0 if number else jag), y - half), (right - (0 if number else jag), y + half), (left - (jag if number else 0), y + half)]
            lift = 0.022 + (tilt if number else -tilt)
            top = [Vector((px, py, lift)) for px, py in outline]
            add_face(slabs, top, UP, 0)
            for k in range(4):
                p, q = top[k], top[(k + 1) % 4]
                out = (p + q) / 2 - sum(top, Vector()) / 4
                add_face(slabs, [p, q, Vector((q.x, q.y, 0)), Vector((p.x, p.y, 0))], Vector((out.x, out.y, 0)), 0)
        # Врезанный крест во всю плиту: тёмный паз
        lift = 0.030
        for px, py, sx, sy in ((x + length * 0.5, y, length * 0.36, 0.018), (x + length * 0.68, y, 0.018, half * 0.52)):
            add_face(dark, [Vector((px + a * sx, py + b * sy, lift)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], UP, 0)
        x += length + rng.uniform(0.25, 0.5)


# ---------------------------------------------------------------- решётка и клин
def build_grate(collection):
    """Кованая решётка продуха. Ноль — середина, прутья в плоскости Z = 0. Поперечин мало: они закрыли бы того, кто стоит над решёткой."""
    rng = random.Random(23)
    bars, knots = bmesh.new(), bmesh.new()
    lx, ly = SHAFT_X - 0.03, SHAFT_Y - 0.03
    normal = Vector((0, 0, 1))
    frame = [Vector((x, y, 0)) for x, y in ((-lx, -ly), (lx, -ly), (lx, ly), (-lx, ly))]
    sweep(bars, frame, rect(0.075, 0.055), normal, closed=True)
    across = [-lx * 0.42, lx * 0.42]
    along = [-ly + 2 * ly * k / 8 for k in range(1, 8)]
    for x in across:
        sweep(bars, [Vector((x + 0.004 * math.sin(k * 2.1), -ly + 2 * ly * k / 6, -0.030)) for k in range(7)], circle(0.0185, 8), Vector((1, 0, 0)), smooth=True)
    for number, y in enumerate(along):
        rod = [Vector((-lx + 2 * lx * k / 12, y + 0.004 * math.sin(k * 1.7 + number), 0.0)) for k in range(13)]
        if number == 2:
            # Погнут внутрь продуха
            rod = [p + Vector((0, 0.045, -0.070)) * math.sin(math.pi * k / 12) ** 2 for k, p in enumerate(rod)]
        if number == 5:
            # Перержавел: дальний конец отломан
            rod = rod[:10]
            rod[-1] += Vector((-0.03, 0.03, -0.075))
        sweep(bars, rod, circle(0.0165, 8), Vector((0, 1, 0)), smooth=True)
        # Хомуты на поперечинах
        for x in across:
            if number != 2:
                lathe(knots, Matrix.Translation((x, y, -0.014)) @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "Z"), [(0.020, -0.042), (0.037, -0.030), (0.037, 0.022), (0.020, 0.034)], 6, False)
    # Четырёхлистник в середине
    for a in range(4):
        spot = Vector((0.085 * math.cos(math.pi / 2 * a), 0.085 * math.sin(math.pi / 2 * a), -0.012))
        sweep(bars, [spot + Vector((0.075 * math.cos(b), 0.075 * math.sin(b), 0)) for b in (math.tau * k / 12 for k in range(12))], rect(0.014, 0.022), Vector((0, 0, 1)), closed=True)
    # Проушины и крюки, которыми рама держится в камне
    for sx in (-1, 1):
        for k in (-0.5, 0.5):
            center = Vector((sx * (lx - 0.02), k * ly, -0.030))
            hoop(knots, Matrix.Translation(center) @ Matrix.Rotation(math.pi / 2, 4, "X"), [(0.030, -0.009), (0.050, -0.009), (0.050, 0.009), (0.030, 0.009)], 8)
    for sy in (-1, 1):
        for k in (-0.6, 0.0, 0.6):
            lathe(knots, Matrix.Translation((k * lx, sy * ly, -0.045)), [(0.006, -0.014), (0.024, -0.002), (0.026, 0.020)], 6, False)
    for name, bm in (("GrateBars", bars), ("GrateKnots", knots)):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        finish(collection, name, bm, [IRON])


def build_pin(collection):
    """Клин храповика: сужается к концу, на голове кольцо-рукоять с обрывком цепи. Лежит вдоль X, голова на +X, ноль — под головой."""
    rng = random.Random(4)
    bm = bmesh.new()
    rings = []
    for x, h, w in ((-0.265, 0.012, 0.013), (-0.255, 0.018, 0.017), (-0.14, 0.026, 0.021), (-0.012, 0.034, 0.024), (0.0, 0.034, 0.024)):
        rings.append([bm.verts.new((x, sy * w * rng.uniform(0.95, 1.05), sz * h * rng.uniform(0.95, 1.05))) for sy, sz in ((-1, -0.7), (-0.7, -1), (0.7, -1), (1, -0.7), (1, 0.7), (0.7, 1), (-0.7, 1), (-1, 0.7))])
    for a, b in zip(rings, rings[1:]):
        for k in range(8):
            bm.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    # Расплющенная ударами голова
    lathe(bm, Matrix.Translation((0.0, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), [(0.044, -0.004), (0.054, 0.006), (0.052, 0.022), (0.040, 0.032)], 8, False)
    lathe(bm, Matrix.Translation((0.03, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), [(0.016, 0.0), (0.020, 0.012), (0.012, 0.026)], 6, False)
    path = [Vector((0.094 + 0.044 * math.cos(a), 0, 0.044 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))]
    sweep(bm, path, circle(0.0085, 5), Vector((0, 1, 0)), closed=True, smooth=True)
    # Одно звено оборванной цепи
    path = [Vector((0.158 + 0.034 * math.cos(a), 0.020 * math.sin(a), -0.012 - 0.018 * math.cos(a))) for a in (math.tau * k / 8 for k in range(8))]
    sweep(bm, path, circle(0.006, 4), Vector((0.45, 0, 0.89)), closed=True, smooth=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, "WinchPin", bm, [IRON])


forge.clear()
STONE, SHADE, MOULD, IRON, BONE = (forge.material(n, t) for n, t in (("Stone", 0.7), ("StoneShade", 0.15), ("Moulding", 0.6), ("Iron", 0.3), ("Bone", 0.8)))
rng = random.Random(41)
parts = {name: bmesh.new() for name in ("Walls", "VaultWebs", "VaultRibs", "Responds", "Portal", "NicheTrim", "NicheRecess", "NicheContent", "FloorSlabs", "FloorCuts")}
for bay_index in range(BAYS):
    for side_sign in (-1, 1):
        lunette((parts["Walls"], parts["NicheRecess"], parts["NicheTrim"], parts["NicheContent"]), bay_index, side_sign, rng)
end_walls(parts["Walls"], parts["NicheTrim"], parts["Portal"])
vault(parts["VaultWebs"], parts["VaultRibs"], parts["Responds"])
light_shaft(parts["VaultWebs"], parts["VaultRibs"])
floor(parts["FloorSlabs"], parts["FloorCuts"], rng)
rubble(parts["FloorSlabs"], [(Vector(p), s) for p, s in (((1.5, -1.55, 0), 0.26), ((1.85, -1.68, 0), 0.17), ((7.9, 1.60, 0), 0.24), ((8.2, 1.35, 0), 0.13), ((9.8, -1.6, 0), 0.30), ((10.15, -1.4, 0), 0.16), ((12.6, 1.5, 0), 0.30))], 8)
MATERIALS = {"Walls": [STONE, SHADE, MOULD], "VaultWebs": [STONE], "NicheRecess": [SHADE, MOULD], "NicheContent": [BONE, SHADE], "FloorCuts": [SHADE]}
columbarium = forge.new_collection("crypt_columbarium")
for name, bm in parts.items():
    finish(columbarium, name, bm, MATERIALS.get(name, [MOULD]), 80.0 if name == "VaultWebs" else 38.0)
epitaph(columbarium)
report = {"crypt_columbarium": forge.export(columbarium, ROOT / "game/assets/models/crypt_columbarium.glb")}
for name, build in (("crypt_ceiling_grate", build_grate), ("winch_pin", build_pin)):
    group = forge.new_collection(name)
    build(group)
    report[name] = forge.export(group, ROOT / f"game/assets/models/{name}.glb")
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/columbarium.blend"))
for name, counts in report.items():
    print("BUILT", name, sum(counts.values()), counts)
