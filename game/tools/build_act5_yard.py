"""Акт V: ограда двора, дренажная арка с решёткой, заваленные ворота, брешь, склеп, сторожка, колодец и надгробия.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act5_yard.py                          всё
    blender --background --factory-startup --python game/tools/build_act5_yard.py -- act5_lodge act5_lodge_door    только названное
Сохраняет assets_raw/models/act5_yard.blend и game/assets/models/act5_*.glb. Места ограды, арки, склепа и сторожки — те же, что в act4_yard.glb.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import engaged_shaft
from act4_plan import board, box, box_at, timber
from act5_plan import (ARCH_SILL, DOWN, GATE_HALF, GATE_PIER, GATE_RISE, GATE_SPRING, IRON_START, IRON_TOP, PITCH, PLINTH_TOP, THICK, UP, WALL, YARD_EAST, AISLE_X, planks, plinth)
from build_act4_beats import ARCH_HALF, ARCH_SPRING
from build_act4_roof import M, ROOF_LEAD, slope_sheet
from build_act4_tower import pinnacle
from forge import bezier, circle, hoop, lathe, rect, sweep
from gothic import (Arch, add_face, bar, beam, blind_lancet, circle_path, foil_path, grid, moulding, panel, pierced_panel, reveal, slab, stone_block, string_course, turned_wall)

ROOT = TOOLS.parents[1]
DRAIN = Arch(ARCH_HALF, 0.86, ARCH_SPRING, 7, base=0.0)
WEST, EAST = IRON_START - ARCH_SILL[1], YARD_EAST - ARCH_SILL[1]   # глухая южная ограда от порога арки
NORTH = AISLE_X - ARCH_SILL[0]
COPING = [(-0.14, WALL - 0.10), (-0.14, WALL + 0.04), (THICK / 2, WALL + 0.55), (THICK + 0.14, WALL + 0.04), (THICK + 0.14, WALL - 0.10)]


def voussoirs(bm, arch, place, center=0.0, depth=0.30, out=0.09, t=-0.02):
    """Клинчатые камни арки: каждый отдельный, чередуются по длине."""
    inner, outer = arch.curve(0.0)[1:-1], arch.curve(depth)[1:-1]
    for k in range(len(inner) - 1):
        a, b, c, d = Vector(inner[k]), Vector(inner[k + 1]), Vector(outer[k + 1]), Vector(outer[k])
        long = 0.08 if k % 2 else 0.0
        c, d = c + (c - b).normalized() * long, d + (d - a).normalized() * long
        middle = (a + b + c + d) / 4
        quad = [middle + (p - middle) * 0.96 for p in (a, b, c, d)]
        rows = [[place(center + p.x, p.y, h) for p in quad] for h in (t, out + long * 0.3)]
        core = place(center + middle.x, middle.y, out / 2)
        axis = place(0, 0, 1) - place(0, 0, 0)
        grid(bm, rows, 0, lambda q: (q - core) - axis * (q - core).dot(axis), closed=True, smooth=False)
        add_face(bm, rows[1], axis, 0)
    for s in (-1, 1):
        # Косяк из трёх камней вперевязку
        foot = arch.base or 0.0
        step = (arch.spring - foot) / 3
        for k in range(3):
            wide = depth + (0.12 if k % 2 else 0.0)
            box_at(bm, place, center + s * (inner[0][0] * -1 + wide / 2), foot + step * (k + 0.5), (t + out) / 2, (wide - 0.02, step - 0.03, out - t))


def fence_wall(stone, trim, dark):
    """Глухая ограда: южная стена с дренажной аркой и восточная до бокового нефа. Начало — порог арки, +X — наружу, на юг."""
    inner, outer = turned_wall(0.0, 0.0, 180.0), turned_wall(THICK, 0.0, 0.0)
    for face, sign in ((inner, -1), (outer, 1)):
        pierced_panel(stone, -3.0, 3.0, -0.2, WALL, [(0.0, DRAIN, 0.0)], face)
        voussoirs(trim, DRAIN, face)
        for y0, y1 in ((WEST, -3.0), (3.0, EAST + (THICK if sign > 0 else 0.0))):
            u0, u1 = sorted((sign * y0, sign * y1))
            panel(stone, u0, u1, -0.2, WALL, face)
        for y0, y1 in ((WEST, -ARCH_HALF - 0.45), (ARCH_HALF + 0.45, EAST + (THICK if sign > 0 else 0.0))):
            u0, u1 = sorted((sign * y0, sign * y1))
            beam(trim, u0, u1, [(0.14, -0.2), (0.14, 0.42), (0.0, 0.56)], face, 0)
    reveal(stone, DRAIN, inner, -THICK, 0.0)
    # Каменный лоток в ходе: вода со двора уходит наружу
    grid(trim, [[Vector((x, y, z)) for y, z in ((-ARCH_HALF, 0.05), (-0.28, 0.04), (-0.18, 0.01), (0.18, 0.01), (0.28, 0.04), (ARCH_HALF, 0.05))] for x in (-0.35, THICK + 0.35)], 0, lambda c: UP, smooth=False)
    # Восточная стена и общий скатный верх
    back_in, back_out = turned_wall(0.0, EAST, -90.0), turned_wall(0.0, EAST + THICK, 90.0)
    panel(stone, NORTH, 0.0, -0.2, WALL, back_in)
    panel(stone, -THICK, -NORTH, -0.2, WALL, back_out)
    beam(trim, NORTH, 0.0, [(0.14, -0.2), (0.14, 0.42), (0.0, 0.56)], back_in, 0)
    grid(trim, [[Vector((x, y, z)) for x, z in COPING] for y in (WEST, EAST + THICK)], 0, lambda c: Vector((c.x - THICK / 2, 0, 0.6)), smooth=False)
    add_face(trim, [Vector((x, EAST + THICK, z)) for x, z in COPING], Vector((0, 1, 0)), 0)
    # Западный торец: здесь к глухой стене примыкает первый столб кованой ограды
    add_face(trim, [Vector((x, WEST, z)) for x, z in COPING], Vector((0, -1, 0)), 0)
    add_face(stone, [Vector((x, WEST, z)) for x, z in ((0.0, -0.2), (THICK, -0.2), (THICK, WALL), (0.0, WALL))], Vector((0, -1, 0)), 0)
    for x0, x1 in ((-0.14, 0.0), (THICK, THICK + 0.14)):
        add_face(trim, [Vector((x, y, WALL - 0.10)) for x, y in ((x0, WEST), (x1, WEST), (x1, EAST + THICK), (x0, EAST + THICK))], DOWN, 0)
        add_face(trim, [Vector((x, WEST, z)) for x, z in ((x0, -0.2), (x1, -0.2), (x1, 0.42), (x0, 0.42))], Vector((0, -1, 0)), 0)
    grid(trim, [[Vector((x, EAST + t, z)) for t, z in COPING] for x in (NORTH, THICK / 2)], 0, lambda c: Vector((0, c.y - EAST - THICK / 2, 0.6)), smooth=False)
    # Стыки камней покрытия
    joints = [WEST + 1.45 * k for k in range(1, int((EAST - WEST) / 1.45) + 1)]
    # Нижние губы стыка загнуты под свес: снизу, с дороги, иначе видна щель
    lipped = [(0.0, COPING[0][1])] + COPING + [(THICK, COPING[-1][1])]
    for y in joints:
        rows = [[Vector((x + (x - THICK / 2) * wide, y + d, z + lift)) for x, z in lipped] for d, lift, wide in ((-0.045, -0.02, -0.02), (-0.035, 0.015, 0.03), (0.035, 0.015, 0.03), (0.045, -0.02, -0.02))]
        grid(trim, rows, 0, lambda c: Vector((c.x - THICK / 2, 0, 0.6)) if c.z > WALL - 0.075 else DOWN, smooth=False)
    # Контрфорсы с теми же осями, что в Акте IV
    for k in range(-7, 6):
        y = 6.0 * k + (2.6 if k >= 0 else 2.2)
        if abs(y) > 2.0 and WEST + 0.6 < y < EAST - 0.6:
            counterfort(stone, trim, lambda u, w, t, c=y: Vector((-t, c + u, w)))
    for k in range(5):
        counterfort(stone, trim, lambda u, w, t, c=NORTH + 5.6 + 6.0 * k: Vector((c + u, EAST - t, w)))


def counterfort(stone, trim, place):
    """Контрфорс ограды: призма с цоколем и крутым скатом. place: t — внутрь двора."""
    half, deep, top = 0.42, 0.55, WALL - 0.75
    corners = [(-half, 0.0), (-half, deep), (half, deep), (half, 0.0)]
    middle = place(0, 0, 0)
    side = lambda c: Vector((c.x - middle.x, c.y - middle.y, 0))
    grid(stone, [[place(u, w, t) for u, t in corners] for w in (-0.2, top)], 0, side, smooth=False)
    wide = [(-half - 0.09, 0.0), (-half - 0.09, deep + 0.09), (half + 0.09, deep + 0.09), (half + 0.09, 0.0)]
    grid(trim, [[place(u, w, t) for u, t in wide] for w in (-0.2, 0.46)], 0, side, smooth=False)
    add_face(trim, [place(u, 0.46, t) for u, t in wide], UP, 0)
    add_face(trim, [place(u, top - 0.06, t) for u, t in wide], DOWN, 0)
    grid(trim, [[place(u, w, t) for u, t in wide] for w in (top - 0.06, top + 0.08)], 0, side, smooth=False)
    a, b = [place(-half - 0.09, top + 0.08, deep + 0.09), place(half + 0.09, top + 0.08, deep + 0.09)], [place(half + 0.09, top + 0.62, 0.0), place(-half - 0.09, top + 0.62, 0.0)]
    add_face(trim, a + b, UP, 0)
    for k, s in ((0, -1), (1, 1)):
        add_face(trim, [a[k], b[1 - k], place(s * (half + 0.09), top + 0.08, 0.0)], place(s, 0, 0) - place(0, 0, 0), 0)


# ---------------------------------------------------------------- решётка дренажной арки
def arch_top(u):
    curve = DRAIN.curve()
    for (u0, w0), (u1, w1) in zip(curve, curve[1:]):
        if u0 != u1 and min(u0, u1) <= u <= max(u0, u1):
            return w0 + (w1 - w0) * (u - u0) / (u1 - u0)
    return ARCH_SPRING


def grille_bars(iron, bend=lambda p: p, foot=0.02):
    """Прутья и перекладины решётки в плоскости x = 0, ход — поперёк. bend гнёт готовые точки."""
    line = lambda a, b, n: [bend(a.lerp(b, k / n)) for k in range(n + 1)]
    for k in range(-3, 4):
        u = 0.24 * k
        points = line(Vector((0, u, foot)), Vector((0, u, arch_top(u) - 0.03)), 5)
        sweep(iron, points, circle(0.021, 8), Vector((1, 0, 0)), smooth=True)
    for w in (0.30, 0.86, 1.30):
        half = max(i * 0.01 for i in range(86) if arch_top(i * 0.01) >= w) - 0.01
        sweep(iron, line(Vector((-0.035, -half, w)), Vector((-0.035, half, w)), 6), rect(0.016, 0.065), Vector((1, 0, 0)))
        for k in range(-3, 4):
            if abs(0.24 * k) < half - 0.02:
                p = bend(Vector((-0.045, 0.24 * k, w)))
                lathe(iron, Matrix.Translation(p) @ Matrix.Rotation(math.radians(-90), 4, "Y"), [(0.020, 0.0), (0.015, 0.012), (0.004, 0.018)], 8)


def padlock(iron, steel, at):
    """Навесной замок с дужкой и скважиной."""
    forge.block(iron, tuple(at), (0.075, 0.17, 0.19), 0.018)
    sweep(iron, [at + Vector((0, 0.055 * math.cos(a), 0.09 + 0.10 * math.sin(a))) for a in (math.pi * i / 10 for i in range(11))], circle(0.014, 8), Vector((1, 0, 0)), smooth=True)
    lathe(steel, Matrix.Translation(at + Vector((-0.037, 0, 0.0))) @ Matrix.Rotation(math.radians(-90), 4, "Y"), [(0.034, 0.0), (0.034, 0.008), (0.012, 0.010), (0.010, 0.002)], 10)


def arch_grille(iron, steel):
    """Решётка на месте: ход закрыт, замок на средней перекладине. Начало — порог арки, лицо к двору (-X)."""
    grille_bars(iron)
    for s in (-1, 1):
        # Рама заходит в камень косяка
        sweep(iron, [Vector((0.0, s * (ARCH_HALF - 0.02), 0.0)), Vector((0.0, s * (ARCH_HALF - 0.02), ARCH_SPRING))], rect(0.05, 0.05), Vector((1, 0, 0)))
    links = [Vector((-0.055, 0.12 + 0.05 * math.cos(a), 0.86 + 0.09 * math.sin(a))) for a in (math.tau * i / 10 for i in range(10))]
    sweep(iron, links, circle(0.011, 8), Vector((1, 0, 0)), closed=True, smooth=True)
    padlock(iron, steel, Vector((-0.085, 0.12, 0.66)))


def arch_grille_pried(stone, iron, steel):
    """Та же решётка, выдернутая из косяка в сторону двора: распахнута вбок, свободный угол приподнят и подпёрт ломом. Начало — порог арки.

    Ход полностью свободен. Замок так и висит на перекладине, прутья у вывернутого угла погнуты: видно, что её отжимали изнутри.
    """
    def bend(p):
        k = max(0.0, (p.y + 0.2) / 1.05) ** 2 * max(0.0, 1.1 - p.z) * 0.36
        return p + Vector((-k, -k * 0.35, k * 0.25))
    grille_bars(iron, bend)
    padlock(iron, steel, bend(Vector((-0.085, 0.12, 0.62))) + Vector((0, 0.03, -0.02)))
    # Петля — восточный косяк. Полотно уходит во двор, верх заклинен о камень, свободный угол выше петли на 27 см
    along, out = Vector((-0.985, 0.174, 0.0)), Vector((0.174, 0.985, 0.0))
    turn = Matrix((out, along, UP)).transposed().to_4x4()
    place = Matrix.Translation((-0.06, ARCH_HALF, 0.02)) @ turn @ Matrix.Rotation(math.radians(9.0), 4, "X") @ Matrix.Translation((0, ARCH_HALF, 0))
    for bm in (iron, steel):
        bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
    # Лом: нижний конец упёрт в землю за решёткой, расплющенный верхний держит среднюю перекладину
    rail = place @ Vector((0.0, 0.62, 0.84))
    foot = Vector((rail.x - 0.66, rail.y + 0.13, 0.0))
    lift = (rail - foot).normalized()
    points = [foot - lift * 0.10, foot.lerp(rail, 0.5), rail + lift * 0.02, rail + lift * 0.13 + Vector((0.035, 0, 0))]
    sweep(iron, points, circle(0.024, 8), out, smooth=True)
    sweep(iron, [points[-1] - lift * 0.02, points[-1] + lift * 0.10 + Vector((0.05, 0, 0))], rect(0.018, 0.062), out)
    # Обломок косяка под вывернутым углом и камень, в который упёрт лом
    rng = random.Random(44)
    corner = place @ Vector((0.0, 0.80, 0.0))
    stone_block(stone, Matrix.Translation((corner.x + 0.05, corner.y, corner.z / 2 - 0.02)) @ Matrix.Rotation(0.35, 4, "Z"), (0.34, 0.26, corner.z + 0.02), rng)
    stone_block(stone, Matrix.Translation((foot.x - 0.13, foot.y + 0.02, 0.05)) @ Matrix.Rotation(-0.5, 4, "Z"), (0.24, 0.30, 0.20), rng)
    stone_block(stone, Matrix.Translation((-0.24, ARCH_HALF + 0.24, 0.04)) @ Matrix.Rotation(0.9, 4, "Z"), (0.22, 0.17, 0.15), rng)


SPAN = PITCH - 0.80


def fence_pillar(stone, trim):
    """Каменный столб ограды под гранёной шапкой."""
    square = [(-0.40, -0.40), (0.40, -0.40), (0.40, 0.40), (-0.40, 0.40)]
    slab(trim, square, [(0.10, -0.2), (0.10, 0.52), (0.0, 0.64)], 0, top=False, bottom=False)
    slab(stone, square, [(0.0, 0.6), (0.0, 2.95)], 0, top=False, bottom=False)
    slab(trim, square, [(0.0, 2.72), (0.07, 2.80), (0.07, 2.90), (0.15, 3.02), (0.15, 3.16), (-0.39, 3.62)], 0, bottom=False)
    for angle in (0, 180):
        blind_lancet(trim, 0.0, 0.17, 1.10, 2.05, 0.34, turned_wall(0.40 if angle == 0 else -0.40, 0.0, angle), 0.07, 0.05, steps=4)


def fence_plinth(stone, trim, line=None):
    """Цоколь пролёта вдоль Y. line — ломаный верх [(y, высота)] у бреши."""
    half = SPAN / 2 + 0.02
    line = line or [(-half, PLINTH_TOP - 0.16), (half, PLINTH_TOP - 0.16)]
    for x, out in ((-0.27, -1), (0.27, 1)):
        for (y0, h0), (y1, h1) in zip(line, line[1:]):
            if y1 - y0 > 1e-4:
                add_face(stone, [Vector((x, y0, -0.2)), Vector((x, y1, -0.2)), Vector((x, y1, h1)), Vector((x, y0, h0))], Vector((out, 0, 0)), 0)
    return half


def fence_span(stone, trim, iron):
    """Пролёт между столбами: каменный цоколь и кованые пики на двух тягах с кольцами. Начало — середина пролёта, вдоль Y."""
    half = fence_plinth(stone, trim)
    profile = [(-0.27, PLINTH_TOP - 0.20), (-0.35, PLINTH_TOP - 0.14), (-0.35, PLINTH_TOP - 0.05), (-0.10, PLINTH_TOP + 0.04), (0.10, PLINTH_TOP + 0.04), (0.35, PLINTH_TOP - 0.05), (0.35, PLINTH_TOP - 0.14), (0.27, PLINTH_TOP - 0.20)]
    grid(trim, [[Vector((x, y, z)) for x, z in profile] for y in (-half, half)], 0, lambda c: Vector((c.x, 0, c.z - PLINTH_TOP + 0.1)), smooth=False)
    pikes(iron, [(-SPAN / 2 + 0.1 + 0.2 * k, None) for k in range(16)])
    for z in (PLINTH_TOP + 0.22, IRON_TOP - 0.62, IRON_TOP - 0.40):
        timber(iron, (0, -half, z), (0, half, z), 0.022, 0.045, caps=False)
    for k in range(15):
        y = -SPAN / 2 + 0.2 + 0.2 * k
        ring = [(0.066 + 0.009 * math.cos(a), 0.009 * math.sin(a)) for a in (math.tau * i / 3 for i in range(3))]
        hoop(iron, Matrix.Translation((0, y, IRON_TOP - 0.51)) @ Matrix.Rotation(math.radians(90), 4, "Y"), ring, 10)


def pikes(iron, spots):
    """Пики: круглый прут и кованое острие. spots — (y, изгиб): изгиб — ломаная точек вместо прямого прута."""
    for y, path in spots:
        points = path or [Vector((0, y, PLINTH_TOP - 0.02)), Vector((0, y, IRON_TOP - 0.24))]
        rows = []
        for i, p in enumerate(points):
            along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            side = along.cross(Vector((0.02, 1, 0))).normalized()
            other = along.cross(side)
            rows.append([p + (side * math.cos(a) + other * math.sin(a)) * 0.015 for a in (math.tau * k / 8 for k in range(8))])
        middle = sum(points, Vector()) / len(points)
        axis = (points[-1] - points[0]).normalized()
        grid(iron, rows, 0, lambda c: (c - middle) - axis * (c - middle).dot(axis), closed=True)
        end = (points[-1] - points[-2]).normalized()
        turn = Matrix.Translation(points[-1]) @ end.to_track_quat("Z", "Y").to_matrix().to_4x4()
        lathe(iron, turn, [(0.015, -0.01), (0.034, 0.03), (0.020, 0.06), (0.038, 0.11), (0.003, 0.26)], 8)


# Обломанные пеньки пик в бреши: номер прута и насколько он выше метра
STUMPS = {4: 0.03, 6: -0.04, 9: 0.08, 11: 0.0}


def stump_path(k):
    y = -SPAN / 2 + 0.1 + 0.2 * k
    return [Vector((0, y, 0.55)), Vector((0.02, y, 0.86)), Vector((0.10, y + 0.03, 1.02 + STUMPS[k]))]


def bent_path(k, out, slip):
    y = -SPAN / 2 + 0.1 + 0.2 * k
    return bezier((0, y, 0.70), (0, y, 1.5), (out * 0.4, y + slip * 0.5, 2.2), (out, y + slip, 2.35), 7)


def fence_breach(stone, trim, iron):
    """Брешь: верх цоколя обвалился, пики выбиты и погнуты наружу. Середина ниже краёв, но с земли её не взять: 1.05 м. Начало — середина пролёта."""
    rng = random.Random(31)
    half = SPAN / 2 + 0.02
    line = [(-half, 0.93), (-1.22, 0.93), (-1.20, 0.80), (-0.86, 0.78), (-0.84, 0.66), (-0.30, 0.68), (-0.28, 0.58), (0.36, 0.60), (0.38, 0.70), (0.80, 0.68), (0.82, 0.84), (1.18, 0.86), (1.20, 0.93), (half, 0.93)]
    fence_plinth(stone, trim, line)
    rows = [[Vector((x, y, h)) for y, h in line] for x in (-0.27, 0.27)]
    grid(stone, rows, 0, lambda c: UP, smooth=False)
    # Уцелевшие камни покрытия по краям
    for y0, y1 in ((-half, -1.24), (1.22, half)):
        box(trim, (-0.35, y0, 0.90), (0.35, y1, 1.02), 0)
    for y, x, size, tilt in ((-0.62, 0.02, (0.44, 0.40, 0.22), 0.2), (0.60, -0.05, (0.40, 0.36, 0.20), -0.25), (0.05, 0.08, (0.36, 0.30, 0.16), 0.1)):
        stone_block(stone, Matrix.Translation((x, y, 0.72 + size[2] * 0.3)) @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "Z"), size, rng)
    straight = [(-SPAN / 2 + 0.1 + 0.2 * k, None) for k in (0, 1, 14, 15)]
    bent = []
    for k, out, slip in ((2, 0.55, 0.10), (3, 0.95, 0.30), (12, 1.05, -0.32), (13, 0.42, -0.08)):
        bent.append((-SPAN / 2 + 0.1 + 0.2 * k, bent_path(k, out, slip)))
    pikes(iron, straight + bent)
    # Обломанные пеньки и порванные тяги
    for k in STUMPS:
        sweep(iron, stump_path(k), circle(0.015, 8), Vector((0, 1, 0)), taper=0.8, smooth=True)
    for z, curl in ((PLINTH_TOP + 0.22, 0.10), (IRON_TOP - 0.62, 0.55), (IRON_TOP - 0.40, 0.42)):
        for s in (-1, 1):
            start = Vector((0, s * half, z))
            tip = Vector((curl, s * (0.72 if s < 0 else 0.86), z - curl * 0.65))
            sweep(iron, bezier(start, start + Vector((0, -s * 0.35, 0)), tip + Vector((-curl * 0.6, s * 0.2, curl * 0.3)), tip, 7), rect(0.045, 0.022), Vector((1, 0, 0)))


def breach_blood(plinth, pikes_part):
    """Кровь после перелаза: мазок поверх сколотого цоколя, потёки по его лицу и окровавленные пики. Снята лучами с самой бреши, поэтому лежит на камне, а не висит над ним."""
    stone, trim, iron = bmesh.new(), bmesh.new(), bmesh.new()
    fence_breach(stone, trim, iron)
    for part in (trim, iron):
        part.free()
    stone.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(stone)

    def cover(origin, u, v, down, count_u, count_v, size, blood):
        """Сетка size м, спроецированная вдоль down. blood(u, v) > 0 — здесь кровь; крайние точки сдвинуты ровно на границу, иначе край шёл бы лесенкой."""
        def on_edge(a, b):
            for _ in range(4):
                value, e = blood(a, b), size * 0.1
                slope = Vector(((blood(a + e, b) - value) / e, (blood(a, b + e) - value) / e))
                if value >= 0 or slope.length < 1e-3:
                    break
                step = slope * (-value / slope.length_squared)
                step *= min(1.0, size * 1.5 / max(step.length, 1e-9))
                a, b = a + step.x, b + step.y
            return a, b
        points, flat = {}, {}
        for i in range(count_u + 1):
            for j in range(count_v + 1):
                a, b = flat[i, j] = on_edge(i * size, j * size)
                at, normal, _, _ = tree.ray_cast(origin + u * a + v * b, down, 0.8)
                if at is not None and normal.dot(down) < -0.25:
                    points[i, j] = at + normal * 0.006
        verts = {}
        for i in range(count_u):
            for j in range(count_v):
                keys = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
                if all(blood(p * size, q * size) <= 0 for p, q in keys) or any(k not in points for k in keys):
                    continue
                depth = [points[k].dot(down) for k in keys]
                if max(depth) - min(depth) > size * 1.6:
                    continue
                # Сдвинутые углы могли сложить клетку: такие половинки не нужны
                for three in ((keys[0], keys[1], keys[2]), (keys[0], keys[2], keys[3])):
                    p, q, s = (Vector(flat[k]) for k in three)
                    if (q - p).cross(s - p) < 0.05 * size * size:
                        continue
                    for k in three:
                        if k not in verts:
                            verts[k] = plinth.verts.new(points[k])
                    plinth.faces.new([verts[k] for k in (three if u.cross(v).dot(down) < 0 else reversed(three))])

    ragged = lambda a, b, seed: noise.noise(Vector((a * 9.0, b * 9.0, seed))) + 0.5 * noise.noise(Vector((a * 27.0, b * 27.0, seed)))
    # Сверху: герой перевалился грудью и проехал вперёд
    top = lambda a, b: 0.15 - abs(b - 0.36 - 0.10 * math.sin(a * 6.0)) - 0.13 * ragged(a, b, 3.0)
    cover(Vector((-0.27, -0.42, 1.2)), Vector((1, 0, 0)), Vector((0, 1, 0)), DOWN, 27, 38, 0.02, top)
    # Потёки по обоим лицам цоколя: у каждого своя ширина и длина
    runs = [(0.18, 0.035, 0.30), (0.27, 0.020, 0.17), (0.36, 0.050, 0.42), (0.47, 0.018, 0.24), (0.55, 0.030, 0.13)]
    drip = lambda a, b: max(min(wide * (1.0 - 0.55 * b / long) - abs(a - at - 0.010 * math.sin(b * 23.0)), (long - b) * 0.5) for at, wide, long in runs)
    for x, way in ((-0.8, 1), (0.8, -1)):
        cover(Vector((x, -0.40, 0.66)), Vector((0, 1, 0)), DOWN, Vector((way, 0, 0)), 78, 48, 0.010, drip)
    stone.free()
    # Пики: обломанные пеньки, за которые он хватался, и погнутая рядом
    for path in (stump_path(6), stump_path(9)):
        sweep(pikes_part, [path[0].lerp(path[1], 0.55), path[1], path[2]], circle(0.0185, 8), Vector((0, 1, 0)), taper=0.86, smooth=True)
    tip = bent_path(12, 1.05, -0.32)
    sweep(pikes_part, tip[4:], circle(0.0185, 8), Vector((0, 1, 0)), smooth=True)


def breach_debris(stone, trim, iron):
    """Камни и пики, выбитые из ограды. Место под плиту перед брешью и место, куда герой падает за ней, чистые."""
    rng = random.Random(8)
    for x, y, size in ((0.9, -0.7, 0.40), (2.55, -0.35, 0.30), (0.75, 0.75, 0.34), (1.7, -0.3, 0.22), (-0.62, 1.50, 0.30), (-0.75, -1.1, 0.26), (1.5, 1.1, 0.20), (2.1, 0.6, 0.18)):
        turn = Matrix.Translation((x, y, size * 0.22)) @ Matrix.Rotation(rng.uniform(0, 6), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X")
        stone_block(stone, turn, (size * 1.3, size, size * 0.7), rng)
    for a, b in (((1.0, -1.3, 0.05), (2.5, -0.9, 0.04)), ((0.6, 1.5, 0.04), (2.0, 1.9, 0.06)), ((2.6, -0.70, 0.30), (3.7, -0.05, 0.04))):
        a, b = Vector(a), Vector(b)
        sweep(iron, [a, a.lerp(b, 0.6) + UP * 0.03, b], circle(0.015, 8), UP, smooth=True)
        turn = Matrix.Translation(b) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
        lathe(iron, turn, [(0.015, -0.01), (0.034, 0.03), (0.020, 0.06), (0.038, 0.11), (0.003, 0.26)], 8)


SLAB_LONG, SLAB_WIDE, SLAB_THICK = 1.50, 0.72, 0.13


def gravestone_slab(stone, trim):
    """Расколотая надгробная плита с крестом: раненый игрок подтащит её к бреши. Начало — середина низа, длина вдоль X, скол со стороны +X."""
    a, b = SLAB_LONG / 2, SLAB_WIDE / 2
    outline = [(-a, -b + 0.05), (-a + 0.05, -b), (a - 0.20, -b), (a - 0.13, -0.16), (a, -0.10), (a - 0.08, 0.10), (a - 0.02, 0.20), (a - 0.14, b), (-a + 0.05, b), (-a, b - 0.05)]
    rows = [[Vector((x * k, y * k, z)) for x, y in outline] for k, z in ((0.98, 0.0), (1.0, 0.02), (1.0, SLAB_THICK - 0.03), (0.95, SLAB_THICK))]
    grid(stone, rows, 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    add_face(stone, rows[0], DOWN, 0)
    add_face(stone, rows[-1], UP, 0)
    flat = lambda u, w, t: Vector((w, u, SLAB_THICK + t))
    bar(trim, [(0, -0.60), (0, 0.46)], 0.075, -0.01, 0.018, flat, 0)
    bar(trim, [(-0.20, 0.16), (0.20, 0.16)], 0.075, -0.01, 0.019, flat, 0)
    bar(trim, circle_path((0, 0.16), 0.13, 12), 0.035, -0.01, 0.016, flat, 0, closed=True)
    for w, half in ((-0.68, 0.22), (0.56, 0.12)):
        bar(trim, [(-half, w), (half, w)], 0.022, -0.01, 0.010, flat, 0)


def gravestone_stump(stone, trim, earth):
    """Пень того же надгробия: на него опирается расколотый край плиты. Лицом вдоль X, скол рваный."""
    line = [(-0.36, 0.42), (-0.24, 0.52), (-0.13, 0.48), (0.02, 0.57), (0.15, 0.53), (0.26, 0.58), (0.36, 0.47)]
    outline = [(-0.36, -0.15)] + line + [(0.36, -0.15)]
    rows = [[Vector((x, y, z)) for y, z in outline] for x in (-0.07, 0.07)]
    middle = Vector((0, 0, 0.1))
    grid(stone, rows, 0, lambda c: c - middle, closed=True, smooth=False)
    for row, s in zip(rows, (-1, 1)):
        add_face(stone, row, Vector((s, 0, 0)), 0)
    slab(trim, [(-0.17, -0.46), (0.17, -0.46), (0.17, 0.46), (-0.17, 0.46)], [(0.03, -0.12), (0.03, 0.05), (0.0, 0.09)], 0, bottom=False)
    lump(earth, 0.62, 0.42, 0.05, 9)


def novice_note(cloth, ink):
    """Лоскут холста Послушника, привязанный двумя обрывками верёвки к верхней перекладине выдернутой решётки. Начало — середина лоскута, лицо по -X, перекладина за ним."""
    rng = random.Random(77)
    # Холст висит на верёвках складками, свободный нижний угол завернулся
    lift = lambda u, v: 0.022 + 0.010 * math.sin(u * 21.0 + 1.0) * math.cos(v * 9.0) + 0.55 * max(0.0, u - v - 0.27) ** 1.5
    sag = lambda u: 0.030 * (1.0 - (u / 0.18) ** 2)
    at = lambda u, v, d=0.0: Vector((-lift(u, v) - d, -u, v - sag(u)))
    us, vs = [-0.18 + 0.36 * k / 8 for k in range(9)], [-0.22 + 0.44 * k / 9 for k in range(10)]
    torn = {(i, j): (rng.uniform(-0.013, 0.013), rng.uniform(-0.013, 0.013)) if i in (0, 8) or j == 0 else (0.0, 0.0) for i in range(9) for j in range(10)}
    rows = [[at(u + torn[i, j][0], v + torn[i, j][1]) for i, u in enumerate(us)] for j, v in enumerate(vs)]
    grid(cloth, rows, 0, lambda c: Vector((-1, 0, 0)))
    grid(cloth, [[p + Vector((0.004, 0, 0)) for p in row] for row in rows], 0, lambda c: Vector((1, 0, 0)))
    for v, a, b in ((0.085, -0.11, 0.12), (0.005, -0.14, 0.13), (-0.075, -0.12, 0.08), (-0.150, -0.13, 0.10)):
        x = a
        while x < b:
            step, lean = rng.uniform(0.018, 0.030), rng.uniform(-0.008, 0.008)
            add_face(ink, [at(q, w, 0.005) for q, w in ((x, v - 0.026), (x + 0.009, v - 0.026), (x + 0.009 + lean, v + 0.026), (x + lean, v + 0.026))], Vector((-1, 0, 0)), 0)
            x += step
    for u in (-0.145, 0.140):
        # Верёвка обходит перекладину, узел спереди, два хвоста вниз
        front = at(u, 0.120)
        loop = [(front.x - 0.008, 0.045), (front.x - 0.008, -0.045), (0.010, -0.058), (0.048, -0.040), (0.048, 0.040), (0.010, 0.058)]
        sweep(cloth, [Vector((x, -u, 0.105 + z)) for x, z in loop], circle(0.008, 5), Vector((0, 1, 0)), closed=True)
        forge.block(cloth, (front.x - 0.014, -u, 0.105), (0.026, 0.034, 0.030), 0.008)
        for s in (-1, 1):
            sweep(cloth, [Vector((front.x - 0.016, -u, 0.100)), Vector((front.x - 0.026, -u + s * 0.022, 0.055)), Vector((front.x - 0.024, -u + s * 0.030, 0.010))], circle(0.006, 4), Vector((1, 0, 0)), taper=0.6)


WELL_SIDES = 8


def well(stone, trim, oak, iron, dark):
    """Старый колодец двора: восьмигранный сруб под сбитыми плитами, просевший деревянный ворот с обрывком цепи. Шахта глухая: ниже верхнего ряда камня — чернота. Начало — середина на земле."""
    rng = random.Random(53)
    ring = lambda r, z: [Vector((r * math.cos(a), r * math.sin(a), z)) for a in (math.tau * (k + 0.5) / WELL_SIDES for k in range(WELL_SIDES))]
    outward = lambda c: Vector((c.x, c.y, 0.1))
    inward = lambda c: Vector((-c.x, -c.y, 0))
    grid(trim, [ring(r, z) for r, z in ((1.02, -0.30), (1.02, 0.12), (0.88, 0.22))], 0, outward, closed=True, smooth=False)
    grid(stone, [ring(0.88, 0.20), ring(0.86, 0.72)], 0, outward, closed=True, smooth=False)
    grid(stone, [ring(0.86, 0.72), ring(0.55, 0.72)], 0, lambda c: UP, closed=True, smooth=False)
    grid(stone, [ring(0.55, 0.72), ring(0.55, 0.50)], 0, inward, closed=True, smooth=False)
    grid(dark, [ring(0.55, 0.50), ring(0.55, 0.14)], 0, inward, closed=True, smooth=False)
    add_face(dark, ring(0.55, 0.14), UP, 0)
    # Верхний ряд: плиты разошлись, одна упала рядом
    for k in range(WELL_SIDES):
        turn = Matrix.Rotation(math.tau * k / WELL_SIDES + rng.uniform(-0.04, 0.04), 4, "Z")
        spot = Matrix.Translation((0.70 + rng.uniform(-0.02, 0.03), 0, 0.785)) @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Y")
        if k == 3:
            turn, spot = Matrix.Rotation(math.tau * 3.3 / WELL_SIDES, 4, "Z"), Matrix.Translation((1.30, 0, 0.05)) @ Matrix.Rotation(0.30, 4, "Y") @ Matrix.Rotation(0.5, 4, "Z")
        stone_block(trim, turn @ spot, (0.42, 0.56, 0.16), rng)
    # Два столба в земле, ворот просел одним концом, рукоять погнута
    for s, lean, top in ((-1, 0.05, 1.86), (1, -0.02, 1.70)):
        timber(oak, (0, s * 1.00, -0.3), (lean, s * 0.98, top), 0.15, 0.13, up=(1, 0, 0))
        timber(oak, (0.42 * s, s * 1.02, -0.1), (0.05 * s, s * 1.00, 0.95), 0.09, 0.09, up=(0, 1, 0))
    a, b = Vector((0.045, -1.16, 1.52)), Vector((-0.015, 1.12, 1.40))
    axle = Matrix.Translation(a) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    long = (b - a).length
    lathe(oak, axle, [(0.055, 0.0), (0.055, 0.26), (0.095, 0.28), (0.090, long - 0.28), (0.055, long - 0.26), (0.055, long)], 10)
    crank = [Vector((0, 0, long - 0.02)), Vector((0, 0, long + 0.10)), Vector((0.27, 0.05, long + 0.13)), Vector((0.30, 0.05, long + 0.36))]
    sweep(iron, [axle @ p for p in crank], circle(0.020, 6), axle.to_3x3() @ Vector((0, 1, 0)))
    # Цепь: три витка на вороте и обрывок, последнее звено разогнуто
    for z in (0.98, 1.03, 1.08):
        hoop(iron, axle @ Matrix.Translation((0, 0, z)), [(0.090, -0.020), (0.124, 0.0), (0.090, 0.020)], 10)
    hang = axle @ Vector((0, 0, 1.03)) + Vector((0.112, 0, 0))
    for k in range(5):
        center = hang - UP * (0.05 + 0.092 * k)
        wide = Vector((0, 1, 0)) if k % 2 else Vector((1, 0, 0))
        points = [center + wide * (0.032 * math.cos(t)) + UP * (0.062 * math.sin(t)) for t in (math.tau * i / 6 + math.pi / 2 for i in range(6))]
        if k == 4:
            points = points[:5]
        sweep(iron, points, rect(0.015, 0.015), wide.cross(UP), closed=k < 4)


# ---------------------------------------------------------------- главные ворота
def broken_top(u):
    """Рваный верх стены над воротами: уступы по рядам кладки."""
    steps = [(-2.75, 5.2), (-2.2, 6.0), (-1.6, 6.7), (-1.0, 7.2), (-0.35, 7.45), (0.25, 7.1), (0.75, 6.45), (1.2, 6.2), (1.7, 5.6), (2.25, 5.0)]
    height = steps[0][1]
    for start, level in steps:
        if u >= start:
            height = level
    return height


def gate(stone, trim, tracery):
    """Главные ворота в западной ограде: стрельчатая арка между двумя пилонами, верх обрушен. Начало — ось проёма на земле, запад — -Y."""
    arch = Arch(GATE_HALF, GATE_RISE, GATE_SPRING, 10, base=-0.2)
    # Кромка стены — под валиком налечника: внутрь проёма уходит уже его скос
    edge = 0.09
    curve = arch.curve(edge)
    lower = lambda u: next((w0 + (w1 - w0) * (u - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(curve[1:-1], curve[2:-1]) if u0 - 1e-6 <= u <= u1 + 1e-6 and u1 > u0), -0.2)
    marks = sorted({round(u, 5) for u, _ in curve} | {-2.75, -2.2, -1.6, -1.0, -0.35, 0.25, 0.75, 1.2, 1.7, 2.25, 2.75})
    deep = 0.62
    for angle, y in ((-90.0, -deep), (90.0, deep)):
        face = turned_wall(0.0, y, angle)
        s = 1 if angle < 0 else -1
        out = Vector((0, math.copysign(1, y), 0))
        for a, b in zip(marks, marks[1:]):
            top = broken_top((a + b) / 2)
            inside = abs((a + b) / 2) < GATE_HALF + edge
            foot = (lower(a), lower(b)) if inside else (-0.2, -0.2)
            add_face(stone, [Vector((a, y, foot[0])), Vector((b, y, foot[1])), Vector((b, y, top)), Vector((a, y, top))], out, 0)
        moulding(trim, arch, [(0.52, 0.0), (0.48, 0.10), (0.36, 0.10), (0.33, 0.02), (0.27, 0.02), (0.24, 0.12), (0.12, 0.12), (0.09, 0.0), (0.0, -0.16)], face, 0, (0, -1, 0.5))
        for side in (-1, 1):
            engaged_shaft(trim, face(side * (GATE_HALF + 0.30), 0.0, 0.10), angle, 0.12, GATE_SPRING, 0.0, 0.42, 0.10, 8)
    # Откос начинается там, где кончается скос налечника: выступая из-под него, он открывал бы свою изнанку
    reveal(stone, arch, turned_wall(0.0, 0.0, -90.0), -deep + 0.16, deep - 0.16)
    for a, b in zip(marks, marks[1:]):
        top = broken_top((a + b) / 2)
        add_face(stone, [Vector((x, y, top)) for x, y in ((a, -deep), (b, -deep), (b, deep), (a, deep))], UP, 0)
    for u in marks[1:-1]:
        h0, h1 = broken_top(u - 1e-3), broken_top(u + 1e-3)
        if abs(h0 - h1) > 1e-4:
            low, high = sorted((h0, h1))
            add_face(stone, [Vector((u, y, z)) for y, z in ((-deep, low), (deep, low), (deep, high), (-deep, high))], Vector((math.copysign(1, h0 - h1), 0, 0)), 0)
    # Расшатанные камни на рваном верхе
    rng = random.Random(6)
    for u in (-2.4, -1.85, -1.3, -0.7, -0.1, 0.5, 0.95, 1.45, 2.0, 2.5):
        size = (rng.uniform(0.38, 0.55), rng.uniform(0.7, 1.05), rng.uniform(0.24, 0.36))
        stone_block(stone, Matrix.Translation((u, rng.uniform(-0.08, 0.08), broken_top(u) + size[2] * 0.42)) @ Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "Z"), size, rng)
    # Пилоны: уступы, ниши и шатровые шапки. Южный пилон обломан
    for side in (-1, 1):
        x0, x1 = sorted((side * 2.75, side * GATE_PIER))
        square = [(x0, -0.85), (x1, -0.85), (x1, 0.85), (x0, 0.85)]
        slab(trim, square, [(0.18, -0.2), (0.18, 0.66), (0.08, 0.80), (0.08, 0.94), (0.0, 1.05)], 0, top=False, bottom=False)
        top = 5.5 if side < 0 else 4.7
        slab(stone, square, [(0.0, 0.9), (0.0, top)], 0, top=False, bottom=False)
        slab(trim, square, [(0.0, 3.1), (0.10, 3.2), (0.10, 3.34), (0.0, 3.46)], 0, top=False, bottom=False)
        for angle, y in ((-90.0, -0.85), (90.0, 0.85)):
            face = turned_wall((x0 + x1) / 2, y, angle)
            blind_lancet(trim, 0.0, 0.40, 1.45, 2.35, 0.55, face, 0.13, 0.10, trefoil=True)
            blind_lancet(trim, 0.0, 0.34, 3.75, 4.10 if side > 0 else 4.5, 0.42, face, 0.11, 0.09, trefoil=True)
        if side < 0:
            slab(trim, square, [(0.0, top - 0.10), (0.16, top + 0.04), (0.16, top + 0.20), (-0.30, top + 0.62)], 0, bottom=False)
            pinnacle(trim, tracery, (x0 + x1) / 2, 0.0, top + 0.5, 0.62, 2.7)
        else:
            add_face(stone, [Vector((x, y, top)) for x, y in square], UP, 0)
            for i in range(4):
                for j in range(4):
                    size = (0.44, 0.48, rng.uniform(0.2, 0.62) * (1.5 - 0.3 * i))
                    stone_block(stone, Matrix.Translation((x0 + 0.2 + 0.39 * i, -0.63 + 0.42 * j, top + size[2] * 0.40)), size, rng)


def gate_leaves(iron):
    """Кованые створки, выгнутые завалом во двор (+Y): прутья с пиками, две тяги, верх обломан."""
    arch = Arch(GATE_HALF - 0.05, GATE_RISE, GATE_SPRING, 24, base=0.0)
    curve = arch.half_curve()
    top_at = lambda a: next((w0 + (w1 - w0) * (a - GATE_HALF - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(curve, curve[1:]) if u0 <= a - GATE_HALF <= u1), GATE_SPRING)
    rng = random.Random(14)
    for side, swing, crush in ((-1, 0.62, 0.55), (1, 0.95, 0.85)):
        def place(a, w, side=side, swing=swing, crush=crush):
            # a — от петли к середине. Створка распахнута на swing и смята: низ ушёл дальше верха
            low = max(0.0, 1.0 - w / 4.2)
            angle = swing + crush * low * (a / 1.8)
            x = side * (GATE_HALF - 0.08 - a * math.cos(angle))
            return Vector((x, 0.10 + a * math.sin(angle) + 0.10 * math.sin(w * 1.7 + a) * (a / 1.8), w - 0.16 * a * low))
        for k in range(9):
            a = 0.05 + 0.215 * k
            tall = min(top_at(a) - 0.25, 4.7) - (rng.uniform(0.6, 1.8) if k in (5, 7) else 0.0)
            points = [place(a, 0.05 + (tall - 0.05) * i / 7) for i in range(8)]
            sweep(iron, points, circle(0.021 if k else 0.035, 8), Vector((0.3, 1, 0)).normalized(), smooth=True)
            if k not in (5, 7):
                end = (points[-1] - points[-2]).normalized()
                lathe(iron, Matrix.Translation(points[-1]) @ end.to_track_quat("Z", "Y").to_matrix().to_4x4(), [(0.021, -0.01), (0.046, 0.04), (0.026, 0.08), (0.050, 0.15), (0.003, 0.34)], 8)
        for w in (0.42, 1.65, 2.95):
            points = [place(0.03 + 1.78 * i / 8, w) for i in range(9)]
            sweep(iron, points, rect(0.028, 0.07), Vector((0, 0, 1)))
        for w in (2.1, 2.55):
            for k in range(8):
                p, q = place(0.05 + 0.215 * k, w), place(0.05 + 0.215 * (k + 1), w)
                middle, along = (p + q) / 2, (q - p).normalized()
                ring = [middle + along * (0.085 * math.cos(b)) + UP * (0.085 * math.sin(b)) for b in (math.tau * i / 10 for i in range(10))]
                sweep(iron, ring, rect(0.014, 0.014), along.cross(UP), closed=True)


def rubble_height(x, y):
    """Гора завала: вершина в проёме, пологий язык во двор (+Y)."""
    along = 1.0 - (abs(x) / (3.7 if x < 0 else 4.4)) ** 1.7
    reach = 4.6 if y > 0 else 4.0
    across = 1.0 - (abs(y + 0.1) / reach) ** 1.25
    return 3.7 * max(0.0, min(along, 1.0)) ** 0.85 * max(0.0, across)


def gate_rubble(stone, trim, tracery, col):
    """Завал в воротах: кладка и обломки обвалившегося контрфорса юго-западной башни. Начало — как у ворот."""
    rng = random.Random(77)
    # Под камнями — сплошное тело осыпи: насквозь ничего не видно
    xs, ys = [-4.0 + 0.5 * i for i in range(18)], [-4.2 + 0.5 * j for j in range(19)]
    core = [[Vector((x, y, max(rubble_height(x, y) - 0.42, -0.25) + rng.uniform(-0.12, 0.12))) for x in xs] for y in ys]
    grid(stone, core, 0, lambda c: UP, smooth=False)
    placed = 0
    while placed < 170:
        x, y = rng.uniform(-3.9, 4.4), rng.uniform(-4.0, 4.6)
        height = rubble_height(x, y)
        # Камни не заходят в пилоны
        if height < 0.12 or (abs(x) > 1.75 and abs(y) < 1.3 and height > 0):
            continue
        size = rng.uniform(0.30, 0.62) if placed > 26 else rng.uniform(0.75, 1.15)
        turn = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 4, "X") @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 4, "Y")
        dims = (size * rng.uniform(1.1, 1.7), size * rng.uniform(0.7, 1.0), size * rng.uniform(0.55, 0.8))
        stone_block(stone if placed % 4 else trim, Matrix.Translation((x, y, height - 0.10)) @ turn, dims, rng)
        placed += 1
    # Россыпь у подножия
    for _ in range(46):
        a = rng.uniform(-0.2, math.pi + 0.2)
        r = rng.uniform(4.2, 6.4)
        size = rng.uniform(0.10, 0.34)
        stone_block(stone, Matrix.Translation((r * math.cos(a) * 0.95, r * math.sin(a), size * 0.2)) @ Matrix.Rotation(rng.uniform(0, 6), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"), (size * 1.4, size, size * 0.8), rng)
    # Коллизия — отвесная стенка по подошве осыпи: на камни не забраться ни с одной стороны
    edge = []
    for k in range(28):
        a = math.tau * k / 28
        r = next(r * 0.1 for r in range(60, 0, -1) if rubble_height(r * 0.1 * math.cos(a), r * 0.1 * math.sin(a)) > 0.45)
        edge.append((r * math.cos(a), r * math.sin(a)))
    grid(col, [[Vector((x, y, z)) for x, y in edge] for z in (-0.3, 3.2)], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    add_face(col, [Vector((x, y, 3.2)) for x, y in edge], UP, 0)
    # Узнаваемые части башни: пинакль, барабаны колонок и кусок тяги
    scrap = bmesh.new()
    pinnacle(scrap, scrap, 0.0, 0.0, 0.0, 0.85, 4.0)
    copy_turned(trim, scrap, Matrix.Translation((0.9, 3.2, 1.15)) @ Matrix.Rotation(math.radians(62), 4, "Z") @ Matrix.Rotation(math.radians(107), 4, "Y"))
    for x, y, z, yaw, pitch in ((-1.7, 2.9, 0.95, 20, 78), (2.7, 2.6, 0.62, -50, 95), (-0.5, 4.3, 0.34, 100, 88)):
        turn = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(pitch), 4, "Y")
        lathe(trim, turn, [(0.27, -0.62), (0.30, -0.56), (0.24, -0.50), (0.24, 0.48), (0.31, 0.56), (0.28, 0.62)], 10, smooth=True)


def copy_turned(bm, source, matrix):
    """Переносит готовую деталь в другое место и освобождает её."""
    verts = {v: bm.verts.new(matrix @ v.co) for v in source.verts}
    for face in source.faces:
        copy = bm.faces.new([verts[v] for v in face.verts])
        copy.smooth, copy.material_index = face.smooth, 0
    source.free()


# ---------------------------------------------------------------- склеп и сторожка
# Комната сторожки внутри тех же стен: половины по X и Y, пол и потолок. Стены толстые, окно — в глубокой амбразуре
ROOM_X, ROOM_Y, FLOOR, CEILING = 1.78, 2.10, 0.10, 2.50
LODGE_DOOR = Arch(0.75, 0.76, 1.32, 6, base=0.0)
LODGE_WINDOW = Arch(0.30, 0.42, 1.72, 5, base=1.18)


def lodge_window(stone, trim, iron, place, wall, half_x, rise, depth):
    """Щипец с живым окном к дренажной арке: амбразура во всю толщину стены и кованая решётка."""
    edge = [u for u, _ in LODGE_WINDOW.curve()]
    pierced_panel(stone, -half_x, half_x, 0.0, wall, [(0.0, LODGE_WINDOW, 0.0)], place)
    top = sorted({round(u, 6) for u in edge})
    out = place(0, 0, 1) - place(0, 0, 0)
    add_face(stone, [place(u, wall, 0) for u in (-half_x, *top, half_x)] + [place(0, wall + rise, 0)], out, 0)
    reveal(stone, LODGE_WINDOW, place, -depth, 0.0)
    half = edge[-1]
    add_face(stone, [place(-half, 1.18, 0), place(half, 1.18, 0), place(half, 1.18, -depth), place(-half, 1.18, -depth)], UP, 0)
    bar(trim, LODGE_WINDOW.curve(0.07), 0.16, -0.01, 0.10, place, 0)
    beam(trim, -half - 0.18, half + 0.18, [(0.0, 1.02), (0.14, 1.06), (0.14, 1.15), (0.0, 1.18)], place, 0)
    for u, top_at in ((-0.15, 1.98), (0.0, 2.12), (0.15, 1.98)):
        sweep(iron, [place(u, 1.17, -0.24), place(u, top_at, -0.24)], circle(0.012, 8), out, smooth=True)
    for w in (1.42, 1.74):
        bar(iron, [(-0.31, w), (0.31, w)], 0.034, -0.262, -0.222, place, 0, back=True)


def lodge_room(room, boards, depth_x, depth_y, half_x, half_y):
    """Изнанка сторожки: стены, каменный пол, дощатый потолок на балках."""
    rng = random.Random(505)
    for s in (-1, 1):
        side = turned_wall(s * half_x, 0.0, 0.0 if s > 0 else 180.0)
        gable = turned_wall(0.0, s * half_y, 90.0 * s)
        openings = [(0.0, LODGE_DOOR, 0.0)] if s < 0 else []
        pierced_panel(room, -ROOM_Y, ROOM_Y, FLOOR - 0.03, CEILING, openings, side, 0, -depth_x, back=True)
        openings = [(0.0, LODGE_WINDOW, 0.0)] if s < 0 else []
        pierced_panel(room, -ROOM_X, ROOM_X, FLOOR - 0.03, CEILING, openings, gable, 0, -depth_y, back=True)
    # Пол: плиты разной ширины по рядам, швы тёмные
    half = LODGE_DOOR.curve()[-1][0]
    add_face(room, [Vector((x, y, FLOOR - 0.03)) for x, y in ((-ROOM_X, -ROOM_Y), (ROOM_X, -ROOM_Y), (ROOM_X, ROOM_Y), (-ROOM_X, ROOM_Y))], UP, 0)
    box(room, (-half_x, -half, FLOOR - 0.03), (-ROOM_X, half, FLOOR), 0, skip=((0, 1, 0), (0, -1, 0), (0, 0, -1), (-1, 0, 0)))
    rows = 5
    for k in range(rows):
        x0, x1 = -ROOM_X + 2 * ROOM_X * k / rows, -ROOM_X + 2 * ROOM_X * (k + 1) / rows
        cuts = [-ROOM_Y] + sorted(-ROOM_Y + 2 * ROOM_Y * (j + rng.uniform(0.32, 0.68)) / 5 for j in range(5)) + [ROOM_Y]
        for a, b in zip(cuts, cuts[1:]):
            box(room, (x0 + 0.012, a + 0.012, FLOOR - 0.03), (x1 - 0.012, b - 0.012, FLOOR - rng.uniform(0.0, 0.008)), 0, skip=((0, 0, -1),))
    # Потолок
    add_face(boards, [Vector((x, y, CEILING)) for x, y in ((-ROOM_X, -ROOM_Y), (ROOM_X, -ROOM_Y), (ROOM_X, ROOM_Y), (-ROOM_X, ROOM_Y))], DOWN, 0)
    count = 14
    for k in range(count):
        x0, x1 = -ROOM_X + 2 * ROOM_X * k / count, -ROOM_X + 2 * ROOM_X * (k + 1) / count
        box(boards, (x0 + 0.006, -ROOM_Y, CEILING - 0.03 - rng.uniform(0, 0.008)), (x1 - 0.006, ROOM_Y, CEILING), 0, skip=((0, 0, 1), (0, 1, 0), (0, -1, 0)))
    for y in (-1.35, 0.0, 1.35):
        timber(boards, (-ROOM_X - 0.02, y, CEILING - 0.12), (ROOM_X + 0.02, y, CEILING - 0.12), 0.17, 0.19, caps=False)


def house(half_x, half_y, wall, rise, is_crypt):
    """Постройка под двускатной кровлей с коньком вдоль Y, размеры — из act4_yard.glb. Дверь в стене -X, к собору.
    Склеп глухой, в сторожку можно войти: её створка — отдельная модель act5_lodge_door."""
    def build(stone, trim, tracery, lead, dark, oak, iron, *inside):
        thick_x, thick_y = half_x - ROOM_X, half_y - ROOM_Y
        for s in (-1, 1):
            side = turned_wall(s * half_x, 0.0, 0.0 if s > 0 else 180.0)
            gable = turned_wall(0.0, s * half_y, 90.0 * s)
            openings = []
            if s < 0:
                arch = Arch(0.50, 0.55, 1.35, 6, base=0.0) if is_crypt else LODGE_DOOR
                jamb = 0.85 if is_crypt else 1.02
                # Кромка стены — там, где её плоскость пересекает скос налечника: иначе изнутри видна её изнанка
                openings = [(0.0, arch, 0.025)]
                moulding(trim, arch, [(0.24, 0.0), (0.22, 0.09), (0.12, 0.09), (0.09, 0.0), (0.05, 0.05), (0.0, -0.05)], side, 0, (0, -1, 0.5))
                if is_crypt:
                    reveal(stone, arch, side, -0.42, -0.05)
                    add_face(dark, [side(u, w, -0.41) for u, w in arch.curve(0.01)], Vector((-1, 0, 0)), 0)
                    crypt_gate(iron, side, arch)
                else:
                    # Откос начинается ровно там, где кончается наличник: заходя вперёд, он показывает изнанку
                    reveal(stone, arch, side, -thick_x, -0.05)
                box(trim, (-half_x - 0.55, -jamb, -0.2), (-half_x, jamb, 0.10), 0, skip=((1, 0, 0), (0, 0, -1)))
            pierced_panel(stone, -half_y, half_y, 0.0, wall, openings, side)
            if s < 0:
                for u0, u1 in ((-half_y, -jamb), (jamb, half_y)):
                    plinth(trim, u0, u1, side, 0.0, 0.62)
            else:
                plinth(trim, -half_y, half_y, side, 0.0, 0.62)
            out = gable(0, 0, 1) - gable(0, 0, 0)
            is_window = not is_crypt and s < 0
            if is_window:
                lodge_window(stone, trim, iron, gable, wall, half_x, rise, thick_y)
            else:
                add_face(stone, [gable(u, w, 0) for u, w in ((-half_x, 0), (half_x, 0), (half_x, wall), (0, wall + rise), (-half_x, wall))], out, 0)
            plinth(trim, -half_x, half_x, gable, 0.0, 0.62)
            beam(trim, -half_y, half_y, [(0.0, wall - 0.34), (0.10, wall - 0.22), (0.14, wall - 0.08), (0.0, wall - 0.02)], side, 0)
            # Ниши на глухих стенах, розетка в щипце
            if is_crypt:
                for u in ((-1.35, 1.35) if s < 0 else (-1.2, 0.0, 1.2)):
                    blind_lancet(trim, u, 0.34, 0.85, 1.45, 0.42, side, 0.10, 0.08, trefoil=True)
                for u in (-0.7, 0.7):
                    blind_lancet(trim, u, 0.36, 0.85, 1.50, 0.45, gable, 0.10, 0.08, trefoil=True)
            elif s > 0:
                shuttered(trim, oak, iron, dark, gable, 0.0, 0.42, 1.05, 1.75)
                shuttered(trim, oak, iron, dark, side, 0.0, 0.42, 1.05, 1.75)
            add_face(dark, [gable(u, w, 0.01) for u, w in circle_path((0, wall + rise * 0.28), 0.26, 14)], out, 0)
            bar(tracery, circle_path((0, wall + rise * 0.28), 0.28, 14), 0.09, -0.01, 0.10, gable, 0, closed=True)
            bar(tracery, foil_path((0, wall + rise * 0.28), 0.125, 0.105, [0, 90, 180, 270], 4), 0.045, -0.01, 0.06, gable, 0, closed=True)
        if not is_crypt:
            lodge_room(*inside, thick_x, thick_y, half_x, half_y)
        # Кровля: свинцовые листы сверху, плита свеса снизу
        eave = 0.28
        drop = rise * eave / half_x
        for s in (-1, 1):
            low, high = (s * (half_x + eave), wall - drop + 0.05), (0.0, wall + rise + 0.06)
            slope_sheet(lead, low[0], low[1], high[0], high[1], -half_y - 0.2, half_y + 0.2, 7 if is_crypt else 9, is_last=True)
            under = [(low[0], low[1] - 0.09), (0.0, high[1] - 0.09)]
            add_face(lead, [Vector((x, y, z)) for (x, z), y in ((under[0], -half_y - 0.2), (under[1], -half_y - 0.2), (under[1], half_y + 0.2), (under[0], half_y + 0.2))], DOWN, 0)
            add_face(lead, [Vector((low[0], y, z)) for y, z in ((-half_y - 0.2, low[1] - 0.09), (half_y + 0.2, low[1] - 0.09), (half_y + 0.2, low[1]), (-half_y - 0.2, low[1]))], Vector((s, 0, 0)), 0)
            for end in (-1, 1):
                y = end * (half_y + 0.2)
                add_face(lead, [Vector((low[0], y, low[1] - 0.09)), Vector((low[0], y, low[1])), Vector((0, y, high[1])), Vector((0, y, high[1] - 0.09))], Vector((0, end, 0)), 0)
                # Каменный гребень щипца
                timber(trim, (low[0] * 0.99, end * (half_y + 0.04), low[1] + 0.08), (0.0, end * (half_y + 0.04), high[1] + 0.10), 0.34, 0.16, up=(0, 0, 1))
        timber(trim, (0, -half_y - 0.25, wall + rise + 0.09), (0, half_y + 0.25, wall + rise + 0.09), 0.18, 0.16)
        if is_crypt:
            for s in (-1, 1):
                foot = Vector((0, s * (half_y + 0.02), wall + rise + 0.12))
                lathe(trim, Matrix.Translation(foot), [(0.13, 0.0), (0.15, 0.08), (0.07, 0.16), (0.09, 0.22)], 8, smooth=False)
                stone_cross(trim, Matrix.Translation(foot + UP * 0.18), 0.78, 0.095)
            for x in (-1, 1):
                for y in (-1, 1):
                    cx, cy = x * (half_x + 0.05), y * (half_y + 0.05)
                    slab(trim, [(cx - 0.19, cy - 0.19), (cx + 0.19, cy - 0.19), (cx + 0.19, cy + 0.19), (cx - 0.19, cy + 0.19)],
                         [(0.07, -0.2), (0.07, 0.62), (0.0, 0.72), (0.0, wall - 0.50), (0.06, wall - 0.42), (0.06, wall - 0.34), (-0.16, wall - 0.12)], 0, bottom=False)
    return build


def lodge_door(oak, iron):
    """Створка сторожки, видна с обеих сторон. Начало — петли у порога, створка вдоль +Y, лицо наружу (-X)."""
    width, count, half = 1.46, 6, 0.75
    top = LODGE_DOOR.half_curve()
    def height(y):
        u = -abs(y + 0.02 - half)
        return next((w0 + (w1 - w0) * (u - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(top, top[1:]) if u0 <= u <= u1), LODGE_DOOR.spring) - 0.02
    rng = random.Random(31)
    place = lambda u, w, t: Vector((-t, -u, w))
    foot = FLOOR + 0.02
    for k in range(count):
        a, b = width * k / count + (0.004 if k else 0), width * (k + 1) / count - (0.004 if k < count - 1 else 0)
        face = 0.026 + rng.uniform(-0.004, 0.004)
        line = [(a, foot), (b, foot), (b, height(b)), (a, height(a))]
        middle = Vector((0, (a + b) / 2, 1.0))
        rows = [[Vector((x, y, z)) for y, z in line] for x in (-face, 0.026)]
        grid(oak, rows, 0, lambda c, m=middle: Vector((0, c.y - m.y, (c.z - m.z) * 0.2)), closed=True, smooth=False)
        add_face(oak, rows[0], Vector((-1, 0, 0)), 0)
        add_face(oak, rows[1], Vector((1, 0, 0)), 0)
    # Изнутри две поперечины и укосина, снаружи кованые полосы, кольцо и щеколда
    for z in (0.42, 1.22):
        board(oak, (0.043, 0.06, z), (0.043, width - 0.06, z), 0.13, 0.034, up=(1, 0, 0))
        bar(iron, [(-0.0, z), (-width * 0.55, z), (-width * 0.86, z)], 0.075, 0.024, 0.046, place, 0)
        lathe(iron, Matrix.Translation((-0.036, 0.0, z - 0.06)), [(0.0, 0.0), (0.020, 0.0), (0.020, 0.12), (0.0, 0.12)], 8, smooth=False)
    board(oak, (0.043, 0.12, 0.50), (0.043, width - 0.12, 1.14), 0.12, 0.030, up=(1, 0, 0))
    ring = Matrix.Translation((-0.052, width - 0.17, 0.98)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    hoop(iron, ring, [(0.052, -0.006), (0.064, -0.006), (0.064, 0.006), (0.052, 0.006)], 12, smooth=False)
    box(iron, (-0.052, width - 0.20, 1.02), (-0.026, width - 0.14, 1.09))
    box(iron, (0.027, width - 0.34, 1.045), (0.050, width - 0.02, 1.085))


def lodge_furniture(oak, iron, clay, sack):
    """Скудное хозяйство сторожа: стол под окном, табурет, полка с крюками, лежак, скоба для инструмента в углу. Начало — как у сторожки, пол на высоте FLOOR."""
    rng = random.Random(61)
    def leg(x, y, z, thick):
        timber(oak, (x, y, FLOOR - 0.01), (x, y, z), thick, thick, up=(1, 0, 0), caps=False)
    # Стол: четыре доски, край обколот
    cx, cy, high = 0.35, -1.70, FLOOR + 0.76
    for k in range(4):
        y = cy - 0.255 + 0.17 * k
        board(oak, (cx - 0.66 + rng.uniform(-0.02, 0.02), y, high - 0.02), (cx + 0.66 + rng.uniform(-0.02, 0.02), y, high - 0.02), 0.166, 0.04)
    for x in (-0.54, 0.54):
        for y in (-0.25, 0.25):
            leg(cx + x, cy + y, high - 0.04, 0.085)
        timber(oak, (cx + x, cy - 0.25, high - 0.09), (cx + x, cy + 0.25, high - 0.09), 0.05, 0.09, caps=False)
        timber(oak, (cx + x, cy - 0.25, FLOOR + 0.16), (cx + x, cy + 0.25, FLOOR + 0.16), 0.05, 0.07, caps=False)
    timber(oak, (cx - 0.54, cy, FLOOR + 0.16), (cx + 0.54, cy, FLOOR + 0.16), 0.07, 0.05, caps=False)
    # Табурет
    sx, sy = 0.78, -0.94
    lathe(oak, Matrix.Translation((sx, sy, FLOOR + 0.42)), [(0.0, 0.0), (0.16, 0.0), (0.18, 0.012), (0.18, 0.038), (0.0, 0.045)], 10, smooth=False)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        sweep(oak, [Vector((sx + 0.19 * math.cos(a), sy + 0.19 * math.sin(a), FLOOR - 0.01)), Vector((sx + 0.11 * math.cos(a), sy + 0.11 * math.sin(a), FLOOR + 0.43))], circle(0.021, 8), Vector((-math.sin(a), math.cos(a), 0)))
    # Полка на восточной стене и доска с крюками под ней
    wall = ROOM_X
    board(oak, (wall - 0.13, -0.55, 1.62), (wall - 0.13, 1.05, 1.62), 0.25, 0.035)
    for y in (-0.35, 0.85):
        timber(oak, (wall - 0.02, y, 1.36), (wall - 0.02, y, 1.60), 0.05, 0.05, up=(1, 0, 0))
        timber(oak, (wall - 0.03, y, 1.40), (wall - 0.21, y, 1.59), 0.04, 0.045, up=(0, 0, 1))
    board(oak, (wall - 0.015, -0.60, 1.20), (wall - 0.015, 1.10, 1.20), 0.13, 0.03, up=(1, 0, 0))
    for y in (-0.42, -0.08, 0.26, 0.60, 0.94):
        points = [Vector((wall - 0.02, y, 1.22)), Vector((wall - 0.075, y, 1.20)), Vector((wall - 0.095, y, 1.16)), Vector((wall - 0.115, y, 1.21))]
        sweep(iron, points, circle(0.008, 8), Vector((0, 1, 0)), taper=0.6)
    # Кувшин, миски, огарок. На крюке моток верёвки, остальные пусты: ключа нет
    lathe(clay, Matrix.Translation((wall - 0.13, -0.30, 1.6375)), [(0.0, 0.0), (0.055, 0.0), (0.085, 0.07), (0.080, 0.13), (0.045, 0.18), (0.052, 0.215), (0.040, 0.21), (0.0, 0.17)], 12)
    for k, y in enumerate((0.10, 0.12)):
        lathe(clay, Matrix.Translation((wall - 0.13, y, 1.6375 + 0.030 * k)), [(0.0, 0.0), (0.045, 0.0), (0.095, 0.045), (0.088, 0.048), (0.0, 0.012)], 12)
    lathe(clay, Matrix.Translation((wall - 0.12, 0.52, 1.6375)), [(0.0, 0.0), (0.055, 0.0), (0.058, 0.012), (0.022, 0.014), (0.021, 0.055), (0.0, 0.062)], 10)
    for k in range(3):
        coil = Matrix.Translation((wall - 0.085 - 0.016 * k, 0.26, 1.00 - 0.008 * k)) @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Diagonal((1.0, 0.72, 1.0, 1.0))
        hoop(sack, coil, [(0.17, -0.009), (0.186, -0.009), (0.186, 0.009), (0.17, 0.009)], 16)
    # Лежак с соломенным тюфяком
    x0, x1, y0, y1, lie = -1.68, 0.22, 1.40, 2.06, FLOOR + 0.36
    for k in range(4):
        y = y0 + 0.08 + 0.166 * k
        board(oak, (x0, y, lie), (x1, y, lie), 0.155, 0.035)
    for x in (x0 + 0.08, x1 - 0.08):
        timber(oak, (x, y0 + 0.02, lie - 0.06), (x, y1 - 0.01, lie - 0.06), 0.07, 0.085)
        for y in (y0 + 0.07, y1 - 0.06):
            leg(x, y, lie - 0.02, 0.08)
    nx, ny = 14, 5
    puff = lambda i, j: Vector((x0 + 0.06 + (x1 - x0 - 0.14) * i / nx, y0 + 0.05 + (y1 - y0 - 0.09) * j / ny, lie + 0.02 + (0.0 if i in (0, nx) or j in (0, ny) else 0.075 + 0.035 * math.sin(i * 1.3 + j) + 0.030 * noise.noise(Vector((i * 0.7, j * 0.9, 3.0))) - 0.045 * (i in (5, 6)))))
    grid(sack, [[puff(i, j) for i in range(nx + 1)] for j in range(ny + 1)], 0, lambda c: UP)
    # Скоба для инструмента в дальнем углу
    for z in (0.62, 1.12):
        y = ROOM_Y
        sweep(iron, [Vector((1.30, y + 0.02, z)), Vector((1.30, y - 0.085, z)), Vector((1.44, y - 0.085, z)), Vector((1.44, y + 0.02, z))], rect(0.014, 0.034), UP)
        for x in (1.30, 1.44):
            box(iron, (x - 0.028, y - 0.010, z - 0.028), (x + 0.028, y, z + 0.028), 0, skip=((0, 1, 0),))


def lodge_crowbar(iron):
    """Тяжёлый железный лом: гранёный стержень, плоское жало внизу и раздвоенная лапа наверху. Начало — жало, вдоль +Z, лапа отогнута к -X."""
    flat = Vector((0, 1, 0))
    sweep(iron, [Vector((0, 0, 0.09)), Vector((0, 0, 0.70)), Vector((0, 0, 1.22)), Vector((-0.022, 0, 1.29)), Vector((-0.062, 0, 1.335))], circle(0.021, 8), flat, smooth=True)
    grid(iron, [[Vector((x, y, z)) for x, y in ((-a, -b), (a, -b), (a, b), (-a, b))] for z, a, b in ((0.0, 0.004, 0.028), (0.05, 0.012, 0.025), (0.11, 0.0215, 0.020))], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    add_face(iron, [Vector((x, y, 0.0)) for x, y in ((-0.004, -0.028), (0.004, -0.028), (0.004, 0.028), (-0.004, 0.028))], DOWN, 0)
    for s in (-1, 1):
        sweep(iron, [Vector((-0.050, s * 0.010, 1.322)), Vector((-0.095, s * 0.019, 1.350)), Vector((-0.140, s * 0.024, 1.352))], rect(0.016, 0.016), flat, taper=0.5)


def lodge_blindfold(cloth, dirt):
    """Ритуальная повязка Послушника: грязная льняная полоса, брошена на край стола, узел и два конца свисают. Начало — край столешницы, свес вдоль +Y."""
    def path(t):
        # Полоса лежит петлёй на досках и переваливает через край
        if t < 0.62:
            a = t / 0.62
            return Vector((0.17 * math.cos(a * 4.6 + 0.6) + 0.05 * a, -0.20 + 0.13 * math.sin(a * 4.6 + 0.6), 0.006 + 0.022 * abs(math.sin(a * 7.0)) + 0.018 * a))
        a = (t - 0.62) / 0.38
        start = path(0.6199)
        over = start.lerp(Vector((start.x + 0.03, 0.022, 0.012)), min(a / 0.35, 1.0))
        return over if a <= 0.35 else Vector((over.x + 0.03 * (a - 0.35), 0.028 + 0.010 * math.sin(a * 9.0), 0.012 - 0.30 * (a - 0.35)))
    def ribbon(bm, make, wide, steps, gap):
        spine = [make(k / steps) for k in range(steps + 1)]
        rows = []
        for k, p in enumerate(spine):
            ahead = (spine[min(k + 1, steps)] - spine[max(k - 1, 0)]).normalized()
            across = ahead.cross(UP) if abs(ahead.z) < 0.75 else Vector((1, 0, 0))
            across.normalize()
            up = across.cross(ahead).normalized()
            up = up if up.z > 0 or abs(ahead.z) >= 0.75 and up.y > 0 else -up
            rows.append([p + across * wide * q + up * (gap + 0.007 * math.sin(q * 7 + k * 0.8)) for q in (-0.5, -0.17, 0.17, 0.5)])
        verts = [[bm.verts.new(p) for p in row] for row in rows]
        back = [[bm.verts.new(p - Vector((0, 0.003, 0.003))) for p in row] for row in rows]
        for k in range(steps):
            for q in range(3):
                a = bm.faces.new((verts[k][q], verts[k][q + 1], verts[k + 1][q + 1], verts[k + 1][q]))
                b = bm.faces.new((back[k][q + 1], back[k][q], back[k + 1][q], back[k + 1][q + 1]))
                a.normal_update()
                facing = Vector((0, 0.5, 1))
                if a.normal.dot(facing) < 0:
                    a.normal_flip()
                    b.normal_flip()
                a.smooth = b.smooth = True
    ribbon(cloth, path, 0.075, 34, 0.004)
    ribbon(cloth, lambda t: Vector((-0.02 + 0.10 * t, -0.12 - 0.17 * t, 0.040 - 0.030 * t)), 0.050, 7, 0.004)
    knot = Matrix.Translation((-0.03, -0.11, 0.035)) @ Matrix.Diagonal((1.0, 0.8, 0.62, 1.0))
    lathe(cloth, knot, [(0.0, -0.030), (0.026, -0.022), (0.036, 0.0), (0.024, 0.024), (0.0, 0.032)], 9)
    # Следы глаз и пальцев: тёмные пятна поверх ткани
    for t, wide in ((0.10, 0.030), (0.24, 0.036), (0.40, 0.024), (0.84, 0.028)):
        ribbon(dirt, lambda q, t=t: path(t + (q - 0.5) * 0.07), wide, 4, 0.0075)


def lodge_record(cloth, ink, oak):
    """Раскрытая запись сторожа: тетрадь в доске, два листа, строки пером. Начало — середина корешка на столешнице, низ строк к +Y."""
    rng = random.Random(19)
    board(oak, (-0.20, 0, 0.007), (0.20, 0, 0.007), 0.27, 0.014)
    for s in (-1, 1):
        rise = lambda x: 0.017 + 0.020 * math.sin(math.pi * min(1.0, abs(x) / 0.185) ** 0.6)
        at = lambda x, y, d=0.0: Vector((x, y, rise(x) + d))
        xs = [s * 0.185 * k / 6 for k in range(7)]
        grid(cloth, [[at(x, y) for x in xs] for y in (-0.122, 0.0, 0.122)], 0, lambda c: UP)
        for y in (-0.122, 0.122):
            grid(cloth, [[at(x, y) for x in xs], [Vector((x, y, 0.013)) for x in xs]], 0, lambda c, y=y: Vector((0, y, 0)), smooth=False)
        add_face(cloth, [at(s * 0.185, -0.122), at(s * 0.185, 0.122), Vector((s * 0.185, 0.122, 0.013)), Vector((s * 0.185, -0.122, 0.013))], Vector((s, 0, 0)), 0)
        for k in range(5 if s > 0 else 8):
            y, x = -0.090 + 0.024 * k, 0.024
            while x < 0.155 - (0.05 if k == 4 else 0.0):
                w = rng.uniform(0.010, 0.026)
                add_face(ink, [at(s * q, z, 0.0025) for q, z in ((x, y - 0.005), (x + w, y - 0.005), (x + w, y + 0.005), (x, y + 0.005))], UP, 0)
                x += w + 0.007


def crypt_gate(iron, place, arch):
    """Кованая калитка склепа: закрыта, за ней темно."""
    top = arch.half_curve()
    for k in range(-3, 4):
        u = 0.14 * k
        height = next((w0 + (w1 - w0) * (-abs(u) - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(top, top[1:]) if u0 <= -abs(u) <= u1), arch.spring)
        a, b = place(u, 0.04, -0.18), place(u, height - 0.02, -0.18)
        sweep(iron, [a, b], circle(0.014, 8), Vector((0, 1, 0)), smooth=True)
    for w in (0.30, 1.05, 1.36):
        bar(iron, [(-0.48, w), (0.48, w)], 0.05, -0.17, -0.145, place, 0)
    bar(iron, circle_path((0.0, 1.21), 0.11, 12), 0.025, -0.17, -0.150, place, 0, closed=True)


def shuttered(trim, oak, iron, dark, place, center, half, sill, spring):
    """Стрельчатое окошко, заколоченное досками."""
    arch = Arch(half, half * 1.2, spring, 5, base=sill)
    add_face(dark, [place(center + u, w, 0.012) for u, w in arch.curve()], place(0, 0, 1) - place(0, 0, 0), 0)
    bar(trim, [(center + u, w) for u, w in arch.curve(0.07)], 0.16, -0.01, 0.10, place, 0)
    beam(trim, center - half - 0.18, center + half + 0.18, [(0.0, sill - 0.16), (0.14, sill - 0.12), (0.14, sill - 0.03), (0.0, sill + 0.03)], place, 0)
    for k, (w, tilt) in enumerate(((sill + 0.18, 0.05), (sill + 0.46, -0.07), (sill + 0.78, 0.04))):
        a, b = place(center - half - 0.10, w - tilt, 0.13), place(center + half + 0.10, w + tilt, 0.13)
        board(oak, a, b, 0.17, 0.035, up=place(0, 0, 1) - place(0, 0, 0))
        for p in (a.lerp(b, 0.07), a.lerp(b, 0.93)):
            box_at(iron, lambda u, w0, t, q=p: q + (place(u, w0, t) - place(0, 0, 0)), 0, 0, 0.022, (0.03, 0.03, 0.02))


# ---------------------------------------------------------------- надгробия: для MultiMesh, начало на земле, лицо в -X
def stone_cross(bm, matrix, height, half=0.075):
    """Латинский крест с расширенными концами: замкнутое тело."""
    arm, mid = height * 0.33, height * 0.66
    w, flare = half, half * 1.55
    outline = [(w * 1.15, 0.0), (w, mid - w), (arm - 0.07, mid - w), (arm, mid - flare), (arm, mid + flare), (arm - 0.07, mid + w), (w, mid + w), (w, height - 0.07), (flare, height)]
    outline = outline + [(-y, z) for y, z in outline[::-1]]
    rows = [[matrix @ Vector((x, y * k, mid + (z - mid) * k)) for y, z in outline] for x, k in ((-half * 0.85, 0.96), (-half * 0.55, 1.0), (half * 0.55, 1.0), (half * 0.85, 0.96))]
    # Контур невыпуклый: бока строятся по обходу, лица закрывает triangle_fill
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    n = len(outline)
    for a, b in zip(verts, verts[1:]):
        for k in range(n):
            j = (k + 1) % n
            faces.append(bm.faces.new((a[k], b[k], b[j], a[j])))
    faces += [bm.faces.new(verts[0]), bm.faces.new(verts[-1][::-1])]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def lump(bm, width, depth, height, seed):
    """Холмик земли у надгробия."""
    rng = random.Random(seed)
    rings = [[Vector((r * depth * math.cos(a) * rng.uniform(0.9, 1.1), r * width * math.sin(a) * rng.uniform(0.9, 1.1), z)) for a in (math.tau * k / 9 for k in range(9))] for r, z in ((1.0, -0.06), (0.72, height * 0.7), (0.3, height))]
    grid(bm, rings, 0, lambda c: Vector((c.x, c.y, 0.8)), closed=True)
    add_face(bm, rings[-1], UP, 0, smooth=True)


def grave_iron(stone, iron, earth):
    """Кованый крест с трилистниками на концах и кольцом, в каменном башмаке. Высота 1.6 м."""
    slab(stone, [(-0.17, -0.24), (0.17, -0.24), (0.17, 0.24), (-0.17, 0.24)], [(0.05, -0.15), (0.05, 0.14), (0.0, 0.20), (0.0, 0.36), (-0.07, 0.44)], 0, bottom=False)
    mid = 1.14
    flat = rect(0.045, 0.026)
    side = Vector((1, 0, 0))
    sweep(iron, [Vector((0, 0, 0.40)), Vector((0, 0, 1.50))], flat, side)
    sweep(iron, [Vector((0, -0.38, mid)), Vector((0, 0.38, mid))], flat, side)
    sweep(iron, [Vector((0, 0.20 * math.cos(a), mid + 0.20 * math.sin(a))) for a in (math.tau * k / 16 for k in range(16))], rect(0.026, 0.020), side, closed=True)
    for y, z, turn in ((0, 1.50, 90), (0.38, mid, 0), (-0.38, mid, 180)):
        a = math.radians(turn)
        for lobe in (-80, 0, 80):
            b = a + math.radians(lobe)
            c = Vector((0, y + 0.062 * math.cos(b), z + 0.062 * math.sin(b)))
            lathe(iron, Matrix.Translation(c) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.020, -0.020), (0.044, -0.010), (0.044, 0.010), (0.020, 0.020)], 8)
    for s in (-1, 1):
        for t in (-1, 1):
            curl = [Vector((0, s * (0.03 + 0.10 * f), mid + t * (0.03 + 0.10 * f + 0.05 * math.sin(f * 3.1)))) for f in (0.0, 0.35, 0.7, 1.0)]
            sweep(iron, curl, rect(0.020, 0.016), side, taper=0.6)
    lump(earth, 0.55, 0.42, 0.10, 3)


def grave_cross(stone, trim, earth):
    """Каменный крест на двух ступенях, высота 1.6 м."""
    slab(stone, [(-0.26, -0.34), (0.26, -0.34), (0.26, 0.34), (-0.26, 0.34)], [(0.0, -0.15), (0.0, 0.14), (-0.10, 0.17), (-0.10, 0.32), (-0.15, 0.36)], 0, bottom=False)
    stone_cross(trim, Matrix.Translation((0, 0, 0.30)), 1.30, 0.085)
    lump(earth, 0.62, 0.5, 0.09, 4)


def headstone_body(stone, trim, outline, thick):
    """Плита по контуру (y, z) с выбранным полем, рамкой и строчками стёртой надписи."""
    rows = [[Vector((x, y * k, z * (0.985 + 0.015 * k))) for y, z in outline] for x, k in ((-thick, 0.95), (-thick * 0.7, 1.0), (thick * 0.7, 1.0), (thick, 0.95))]
    middle = Vector((0, 0, 0.5))
    grid(stone, rows, 0, lambda c: c - middle, closed=True, smooth=False)
    for row, s in zip((rows[0], rows[-1]), (-1, 1)):
        add_face(stone, row, Vector((s, 0, 0)), 0)
    face = turned_wall(-thick, 0.0, 180.0)
    inner = [(-y * 0.80, 0.16 + (z - 0.16) * 0.88) for y, z in outline if z > 0.05]
    bar(trim, [(inner[0][0], 0.20)] + inner + [(inner[-1][0], 0.20)], 0.035, -0.01, 0.022, face, 0)
    bar(trim, [(0, 0.60), (0, 0.80)], 0.035, -0.005, 0.02, face, 0)
    bar(trim, [(-0.07, 0.73), (0.07, 0.73)], 0.035, -0.005, 0.021, face, 0)
    for w, half in ((0.50, 0.17), (0.43, 0.20), (0.36, 0.14)):
        bar(trim, [(-half, w), (half, w)], 0.016, -0.005, 0.008, face, 0)


def grave_lancet(stone, trim, earth):
    """Плита со стрельчатым верхом, высота 1 м: та же, что act4_yard.headstone."""
    arch = Arch(0.34, 0.36, 0.64, 5, base=-0.15)
    headstone_body(stone, trim, arch.curve(), 0.08)
    lump(earth, 0.55, 0.34, 0.08, 5)


def grave_round(stone, trim, earth):
    """Плита с плечиками и полукруглым верхом, высота 1 м."""
    top = [(0.24 * math.cos(a), 0.76 + 0.24 * math.sin(a)) for a in (math.pi * k / 8 for k in range(9))]
    outline = [(0.34, -0.15), (0.34, 0.70), (0.30, 0.76)] + top + [(-0.30, 0.76), (-0.34, 0.70), (-0.34, -0.15)]
    headstone_body(stone, trim, outline, 0.09)
    lump(earth, 0.55, 0.36, 0.08, 6)


def grave_tomb(stone, trim, earth):
    """Лежачая плита на низком цоколе, длина 1.9 м вдоль X."""
    slab(stone, [(-0.92, -0.42), (0.92, -0.42), (0.92, 0.42), (-0.92, 0.42)], [(0.06, -0.15), (0.06, 0.10), (0.0, 0.15), (0.0, 0.28)], 0, top=False, bottom=False)
    slab(stone, [(-0.92, -0.42), (0.92, -0.42), (0.92, 0.42), (-0.92, 0.42)], [(0.04, 0.28), (0.07, 0.32), (0.07, 0.40), (0.0, 0.45)], 0)
    flat = lambda u, w, t: Vector((-w, u, 0.45 + t))
    bar(trim, [(0, -0.70), (0, 0.66)], 0.10, -0.01, 0.03, flat, 0)
    bar(trim, [(-0.24, 0.30), (0.24, 0.30)], 0.10, -0.01, 0.031, flat, 0)
    lump(earth, 0.75, 1.15, 0.06, 7)


OAK_DARK = forge.material("OakDark", 0.3)
BLOOD = forge.material("Blood", 0.1)
S, T, F, I = [M["STONE"]], [M["TRIM"], M["SHADE"]], [M["TRACERY"], M["SHADE"]], [M["IRON"]]
HOUSE = {"Stone": S, "Trim": T, "Tracery": F, "Lead": [ROOF_LEAD], "Dark": [M["GLASS"]], "Oak": [M["OAK"]], "Iron": I}
MODULES = {
    "act5_fence_wall": (fence_wall, {"Stone": S, "Trim": T, "Dark": [M["GLASS"]]}),
    "act5_arch_grille": (arch_grille, {"Grille": I, "LockPlate": [M["STEEL"]]}),
    "act5_arch_grille_pried": (arch_grille_pried, {"Stone": S, "Grille": I, "LockPlate": [M["STEEL"]]}),
    "act5_fence_breach": (fence_breach, {"Stone": S, "Trim": T, "Iron": I}),
    "act5_breach_blood": (breach_blood, {"Plinth": [BLOOD], "Pikes": [BLOOD]}),
    "act5_breach_debris": (breach_debris, {"Stone": S, "Trim": T, "Iron": I}),
    "act5_gravestone_slab": (gravestone_slab, {"Stone": [M["TRIM"]], "Trim": [M["SHADE"]]}),
    "act5_gravestone_stump": (gravestone_stump, {"Stone": [M["TRIM"]], "Trim": [M["TRIM"]], "Earth": [OAK_DARK]}),
    "act5_novice_note": (novice_note, {"Cloth": [M["TRIM"]], "Ink": [M["GLASS"]]}),
    "act5_well": (well, {"Stone": S, "Trim": [M["TRIM"]], "Oak": [M["OAK"]], "Iron": I, "Dark": [M["GLASS"]]}),
    "act5_gate": (gate, {"Stone": S, "Trim": T, "Tracery": F}),
    "act5_gate_leaves": (gate_leaves, {"Iron": I}),
    "act5_gate_rubble": (gate_rubble, {"Stone": S, "Trim": T, "Tracery": F, "RubbleCol-colonly": S}),
    "act5_crypt": (house(1.5, 2.1, 2.3, 1.5, True), HOUSE),
    "act5_lodge": (house(2.3, 3.0, 2.6, 2.3, False), {**HOUSE, "Room": S, "Ceiling": [M["OAK"]]}),
    "act5_lodge_door": (lodge_door, {"Oak": [M["OAK"]], "Iron": I}),
    "act5_lodge_furniture": (lodge_furniture, {"Oak": [M["OAK"]], "Iron": I, "Clay": [M["TRIM"]], "Sack": [M["TRACERY"]]}),
    "act5_lodge_crowbar": (lodge_crowbar, {"Iron": I}),
    "act5_lodge_blindfold": (lodge_blindfold, {"Cloth": [M["TRIM"]], "Dirt": [M["SHADE"]]}),
    "act5_lodge_record": (lodge_record, {"Cloth": [M["TRIM"]], "Ink": [M["GLASS"]], "Oak": [M["OAK"]]}),
}


def merged(build, count):
    """Для MultiMesh нужен один меш: части становятся его слотами."""
    def run(bm):
        parts = [bmesh.new() for _ in range(count)]
        build(*parts)
        for slot, part in enumerate(parts):
            verts = {v: bm.verts.new(v.co) for v in part.verts}
            for face in part.faces:
                copy = bm.faces.new([verts[v] for v in face.verts])
                # Второй слот камня в частях — тёмное поле ниш
                copy.smooth, copy.material_index = face.smooth, slot
            part.free()
    return run


REPEATED = {
    "act5_fence_pillar": (merged(fence_pillar, 2), {"Mesh": [M["STONE"], M["TRIM"]]}),
    "act5_fence_span": (merged(fence_span, 3), {"Mesh": [M["STONE"], M["TRIM"], M["IRON"]]}),
    "act5_grave_iron": (merged(grave_iron, 3), {"Mesh": [M["STONE"], M["IRON"], OAK_DARK]}),
    "act5_grave_cross": (merged(grave_cross, 3), {"Mesh": [M["STONE"], M["TRIM"], OAK_DARK]}),
    "act5_grave_lancet": (merged(grave_lancet, 3), {"Mesh": [M["STONE"], M["TRIM"], OAK_DARK]}),
    "act5_grave_round": (merged(grave_round, 3), {"Mesh": [M["STONE"], M["TRIM"], OAK_DARK]}),
    "act5_grave_tomb": (merged(grave_tomb, 3), {"Mesh": [M["STONE"], M["TRIM"], OAK_DARK]}),
}

if __name__ == "__main__":
    everything = {**MODULES, **REPEATED}
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    # Выборочная сборка не затирает общий .blend
    plan.spaced({name: everything[name] for name in names or everything}, ROOT, "act5_yard_part" if names else "act5_yard", 40.0)
