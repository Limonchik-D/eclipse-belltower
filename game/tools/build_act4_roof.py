"""Акт IV: свинцовая крыша нефа, аркбутаны, шпиль над Средокрестием и двор внизу.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_roof.py
Сохраняет assets_raw/models/act4_roof.blend и game/assets/models/act4_roof_*.glb, act4_spire.glb, act4_courtyard.glb и другие.
Начало координат модулей крыши — ось конька на уровне желоба (21 м от земли). Восток — +Y, юг — +X, как в act4_plan.py.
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
import act3_plan as plan
import forge
from act3_plan import lancet_window
from act4_plan import *
from build_act4_tower import pinnacle
from forge import circle, hoop, lathe, rect, sweep
from gothic import (Arch, add_face, along_wall, balustrade, bar, beam, blind_lancet, circle_path, foil_path, grid, moulding, panel, pierced_panel,
                    slab, string_course, turned_wall)

ROOT = TOOLS.parents[1]
UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))
BAY = 6.0
EAVES, RISE = 5.2, 2.85        # скат: полуширина и подъём конька
WALK = 7.1                     # внешний край желоба, дальше парапет
FACE = 7.4                     # наружная плоскость стены нефа
DROP = 12.0                    # сколько стены видно ниже желоба
PIER = 13.4                    # ось внешнего устоя аркбутана


def slope_sheet(lead, x0, z0, x1, z1, y0, y1, seams, lift=0.0):
    """Скат из свинцовых листов: плоскость и валики фальцев вдоль ската, на стыках листов — поперечные нахлёсты."""
    a, b = Vector((x0, 0, z0)), Vector((x1, 0, z1))
    along = (b - a).normalized()
    normal = Vector((-along.z, 0, along.x))
    if normal.z < 0.0:
        normal = -normal
    ends = [[p + Vector((0, y, 0)) for y in (y0, y1)] for p in (a, b)]
    grid(lead, ends, 0, lambda c: normal, smooth=False)
    step = (y1 - y0) / seams
    for k in range(seams):
        y = y0 + step * (k + 0.5)
        rows = [[p + Vector((0, y + dy, 0)) + normal * h for dy, h in ((-0.055, 0.0), (-0.038, 0.055), (0.038, 0.055), (0.055, 0.0))] for p in (a, b)]
        grid(lead, rows, 0, lambda c: normal, smooth=False)
        add_face(lead, rows[0], -along, 0)
        # Нахлёст листов в шахматном порядке
        for f in ((0.30, 0.66) if k % 2 else (0.15, 0.48, 0.83)):
            p = a.lerp(b, f)
            left, right = y + 0.05, y + step - 0.05
            rows = [[p + along * d + Vector((0, yy, 0)) + normal * h for d, h in ((-0.09, 0.004), (0.0, 0.028), (0.02, 0.004))] for yy in (left, right)]
            grid(lead, rows, 0, lambda c: normal, smooth=False)


def ridge(lead, y0, y1):
    """Свинцовый валик конька."""
    profile = [(-0.20, RISE - 0.10), (-0.11, RISE + 0.05), (0.0, RISE + 0.10), (0.11, RISE + 0.05), (0.20, RISE - 0.10)]
    grid(lead, [[Vector((x, y, z)) for x, z in profile] for y in (y0, y1)], 0, lambda c: UP)


def cresting(iron, y0, y1, step=0.5):
    """Низкий кованый гребень из трилистников вдоль конька. Отдельный модуль: у горгульи он выломан, там переходят через конёк."""
    count = round((y1 - y0) / step)
    step = (y1 - y0) / count
    timber(iron, (0, y0, RISE + 0.14), (0, y1, RISE + 0.14), 0.035, 0.05)
    for k in range(count):
        y = y0 + step * (k + 0.5)
        for s in (-1, 1):
            path = [Vector((0, y + s * d, RISE + h)) for d, h in ((step * 0.48, 0.15), (step * 0.40, 0.27), (step * 0.18, 0.31), (0.0, 0.44))]
            sweep(iron, path, rect(0.026, 0.022), Vector((1, 0, 0)))
        lathe(iron, Matrix.Translation((0, y, RISE + 0.42)), [(0.012, 0.0), (0.036, 0.03), (0.012, 0.06), (0.028, 0.085), (0.004, 0.14)], 5)


def roof_bay(lead, stone, trim, tracery, glass, leading, breach=None):
    """Травея крыши нефа: два ската, два желоба с парапетами и верх стены с окнами. Y от 0 до BAY.
    breach — от и до какого Y южный парапет выломан."""
    place = along_wall()
    for s in (-1, 1):
        slope_sheet(lead, s * EAVES, 0.10, 0.0, RISE, 0.0, BAY, 8)
        # Карниз ската, желоб и его свинцовое дно
        grid(lead, [[Vector((s * x, y, z)) for x, z in ((EAVES + 0.02, 0.12), (EAVES + 0.10, 0.06), (EAVES + 0.06, 0.0), (WALK, 0.0))] for y in (0.0, BAY)], 0, lambda c: UP + Vector((s * 0.2, 0, 0)), smooth=False)
        for y in (1.0, 3.0, 5.0):
            box(lead, (min(s * (EAVES + 0.08), s * WALK), y - 0.045, 0.0), (max(s * (EAVES + 0.08), s * WALK), y + 0.045, 0.035), 0, skip=((0, 0, -1),))
        side = lambda u, w, t, k=s: Vector((k * (WALK + 0.15 + t), u if k > 0 else BAY - u, w))
        for u0, u1 in ((0.42, breach[0]), (breach[1], BAY - 0.42)) if breach and s > 0 else ((0.42, BAY - 0.42),):
            balustrade(tracery, u0, u1, side, 0, step=0.74)
        pinnacle(trim, tracery, s * (WALK + 0.15), 0.0, -0.05, 0.74, 3.9)
        # Наружная стена под парапетом
        wall = turned_wall(s * FACE, BAY / 2, 0.0 if s > 0 else 180.0)
        window = lancet_window(trim, tracery, glass, leading, wall, 0.0, 1.35, -8.6, -4.2, 2.4, 6)
        pierced_panel(stone, -BAY / 2, BAY / 2, -DROP, -0.02, [window], wall)
        beam(trim, -BAY / 2, BAY / 2, [(0.0, -1.10), (0.10, -0.95), (0.10, -0.80), (0.30, -0.42), (0.34, -0.26), (0.34, -0.10), (0.05, 0.02), (0.0, 0.02)], wall, 0)
    ridge(lead, 0.0, BAY)


def flyer(stone, trim, tracery):
    """Аркбутан: устой с уступами и пинаклем, две дуги к стене. Ось — в начале координат, нефная стена в -X, устой в +X."""
    for depth, z0, z1 in ((1.55, -21.0, -11.0), (1.25, -11.0, -5.5), (0.95, -5.5, -1.2)):
        slab(stone, [(PIER - depth, -0.55), (PIER + depth, -0.55), (PIER + depth, 0.55), (PIER - depth, 0.55)], [(0.0, z0), (0.0, z1)], 0, bottom=False, top=False)
        slab(trim, [(PIER - depth, -0.55), (PIER + depth, -0.55), (PIER + depth, 0.55), (PIER - depth, 0.55)], [(0.0, z1 - 0.12), (0.08, z1 - 0.04), (0.08, z1 + 0.05), (-0.22, z1 + 0.42)], 0, bottom=False)
    for angle in (0.0, 90.0, 180.0, 270.0):
        a = math.radians(angle)
        reach = 0.95 if angle in (0.0, 180.0) else 0.55
        face = turned_wall(PIER + reach * math.cos(a), reach * math.sin(a), angle)
        half = 0.34 if angle in (0.0, 180.0) else 0.60
        blind_lancet(trim, 0.0, half, -4.9, -2.6, 0.7, face, 0.13, 0.09, trefoil=True)
    pinnacle(trim, tracery, PIER, 0.0, -1.0, 1.25, 6.6)
    # Две дуги: нижняя держит свод, верхняя — кровлю. Верх каждой — прямой скат с водостоком
    span = PIER - 0.7 - FACE
    for top_out, top_in, belly in ((-2.6, -0.9, 2.3), (-6.6, -4.9, 2.3)):
        steps = 10
        outer = [(FACE + span * k / steps, top_in + (top_out - top_in) * k / steps) for k in range(steps + 1)]
        inner = []
        for k in range(steps + 1):
            f = k / steps
            inner.append((FACE + span * f, top_in - 0.55 - (belly + 0.6) * (1 - math.sqrt(max(0.0, 1 - f ** 2.0))) + (top_out - top_in) * 0.35 * f))
        half = 0.26
        for y, out in ((-half, -1), (half, 1)):
            grid(stone, [[Vector((x, y, z)) for x, z in line] for line in (outer, inner)], 0, lambda c: Vector((0, out, 0)), smooth=False)
        grid(stone, [[Vector((x, y, z)) for x, z in inner] for y in (-half, half)], 0, lambda c: DOWN, smooth=False)
        cap = [(-half - 0.08, -0.06), (-half - 0.08, 0.06), (-0.10, 0.20), (0.10, 0.20), (half + 0.08, 0.06), (half + 0.08, -0.06)]
        grid(trim, [[Vector((x, y, z + h)) for y, h in cap] for x, z in (outer[0], outer[-1])], 0, lambda c: UP, smooth=False)
    # Ажур между дугами
    for k in range(4):
        x = FACE + 0.8 + span * 0.8 * k / 4
        f = (x - FACE) / span
        for y in (-0.10, 0.10):
            side = (lambda u, w, t: Vector((u, -0.02 - t, w))) if y < 0 else (lambda u, w, t: Vector((u, 0.02 + t, w)))
            bar(tracery, [(x, -5.1 - 1.7 * f), (x, -2.0 - 1.5 * f)], 0.13, 0.0, 0.10, side, 0)


def aisle_roof(lead, stone, trim):
    """Односкатная кровля бокового нефа под аркбутанами и его наружная стена. Y от 0 до BAY, +X наружу."""
    slope_sheet(lead, PIER - 1.0, -13.2, FACE, -10.6, 0.0, BAY, 7)
    wall = turned_wall(PIER - 0.9, BAY / 2, 0.0)
    panel(stone, -BAY / 2, BAY / 2, -21.0, -13.2, wall)
    beam(trim, -BAY / 2, BAY / 2, [(0.0, -13.7), (0.16, -13.4), (0.20, -13.2), (0.20, -13.0), (-0.1, -12.95)], wall, 0)
    for u in (-0.95, 0.95):
        blind_lancet(trim, u, 0.72, -19.0, -15.6, 1.1, wall, 0.18, 0.12, trefoil=True)


HALF_TRANSEPT, TRANSEPT_REACH = 6.0, 14.0
TRANSEPT_WALL, TRANSEPT_RISE = 2.1, 3.6


def transept_roof(lead, stone, trim, tracery):
    """Рукава трансепта над крышей нефа: стены с глухой аркатурой, крутая кровля поперёк и щипцы с пинаклями. Начало — ось Средокрестия."""
    for s in (-1, 1):
        wall = turned_wall(0.0, s * HALF_TRANSEPT, 90.0 * s)
        panel(stone, -TRANSEPT_REACH, TRANSEPT_REACH, -DROP, TRANSEPT_WALL, wall)
        beam(trim, -TRANSEPT_REACH, TRANSEPT_REACH, [(0.0, TRANSEPT_WALL - 0.45), (0.10, TRANSEPT_WALL - 0.32), (0.24, TRANSEPT_WALL - 0.10), (0.24, TRANSEPT_WALL + 0.06), (0.0, TRANSEPT_WALL + 0.12)], wall, 0)
        for k in range(20):
            blind_lancet(trim, -TRANSEPT_REACH + 0.7 + 1.4 * k, 0.52, 0.25, 1.05, 0.42, wall, 0.13, 0.09, steps=4)
        # Кровля поперёк: тот же приём, повёрнутый на 90°
        sheet = bmesh.new()
        slope_sheet(sheet, HALF_TRANSEPT + 0.12, TRANSEPT_WALL + 0.05, 0.0, TRANSEPT_WALL + TRANSEPT_RISE, -TRANSEPT_REACH, TRANSEPT_REACH, 34)
        turn = Matrix.Rotation(math.radians(90 * s), 4, "Z")
        for face in sheet.faces:
            points = [turn @ v.co for v in face.verts]
            add_face(lead, points, turn @ face.normal, 0)
        sheet.free()
        # Щипец рукава с розой
        end = turned_wall(s * TRANSEPT_REACH, 0.0, 0.0 if s > 0 else 180.0)
        for t, out in ((0.0, 1), (-0.7, -1)):
            normal = (end(0, 0, 1) - end(0, 0, 0)) * out
            add_face(stone, [end(-HALF_TRANSEPT, -DROP, t), end(HALF_TRANSEPT, -DROP, t), end(HALF_TRANSEPT, TRANSEPT_WALL, t), end(0, TRANSEPT_WALL + TRANSEPT_RISE + 0.9, t), end(-HALF_TRANSEPT, TRANSEPT_WALL, t)], normal, 0)
        for k in (-1, 1):
            a, b = end(k * (HALF_TRANSEPT + 0.1), TRANSEPT_WALL + 0.02, -0.35), end(0, TRANSEPT_WALL + TRANSEPT_RISE + 0.95, -0.35)
            timber(trim, a, b, 0.95, 0.22)
        bar(tracery, circle_path((0, -4.2), 2.9, 24), 0.35, -0.05, 0.22, end, 0, closed=True)
        bar(tracery, foil_path((0, -4.2), 1.7, 1.0, [k * 60 for k in range(6)], 5), 0.18, -0.05, 0.15, end, 0, closed=True)
        for k in (-1, 1):
            pinnacle(trim, tracery, s * (TRANSEPT_REACH - 0.35), k * (HALF_TRANSEPT + 0.1), TRANSEPT_WALL - 0.9, 1.15, 6.4)
        lathe(trim, Matrix.Translation((s * (TRANSEPT_REACH - 0.35), 0, TRANSEPT_WALL + TRANSEPT_RISE + 0.9)), [(0.16, 0.0), (0.30, 0.25), (0.10, 0.45), (0.34, 0.75), (0.10, 1.0), (0.02, 1.5)], 6, smooth=False)


def spire(stone, trim, tracery):
    """Ажурный шпиль над Средокрестием: световой ярус, венец пинаклей и сквозной восьмигранный шатёр. Начало — ось Средокрестия, 0 — желоб."""
    base, drum_top = TRANSEPT_WALL + 1.2, 13.5
    half = 3.3
    # Четверик со сквозными стрельчатыми проёмами
    for angle in (0.0, 90.0, 180.0, 270.0):
        a = math.radians(angle)
        for depth, out in ((0.0, 1), (-0.7, -1)):
            face = turned_wall((half + depth) * math.cos(a), (half + depth) * math.sin(a), angle)
            openings = [(u, Arch(0.95, 1.9, 9.0, 6, base=5.2), 0.0) for u in (-1.35, 1.35)]
            pierced_panel(stone, -half, half, base - 3.0, drum_top, openings, face, back=out < 0)
        face = turned_wall(half * math.cos(a), half * math.sin(a), angle)
        for u in (-1.35, 1.35):
            arch = Arch(0.95, 1.9, 9.0, 6, base=5.2)
            view = lambda p, w, t, c=u: face(c + p, w, t)
            middle = view(0, 8.0, -0.35)
            grid(stone, [[view(p, w, t) for p, w in arch.curve()] for t in (-0.7, 0.0)], 0, lambda c, m=middle: m - c, smooth=False)
            bar(trim, [(u + p, w) for p, w in arch.curve(0.10)], 0.22, -0.02, 0.16, face, 0)
            for back in (False, True):
                deep = (lambda p, w, t: face(p, w, -0.35 + t)) if not back else (lambda p, w, t: face(p, w, -0.35 - t))
                bar(tracery, [(u, 5.2), (u, 10.6)], 0.16, 0.0, 0.10, deep, 0)
                bar(tracery, circle_path((u, 9.6), 0.46, 10), 0.13, 0.0, 0.10, deep, 0, closed=True)
            gable = [(u - 1.3, 10.2), (u, 13.0), (u + 1.3, 10.2)]
            bar(trim, gable, 0.26, -0.02, 0.24, face, 0)
        for z in (4.6, drum_top - 0.55):
            beam(trim, -half - 0.1, half + 0.1, [(0.0, z), (0.14, z + 0.12), (0.22, z + 0.30), (0.22, z + 0.42), (0.0, z + 0.55)], face, 0)
        balustrade(tracery, -half + 0.5, half - 0.5, lambda u, w, t: face(u, drum_top + w * 1.2, t - 0.12), 0, step=0.95)
    for x in (-1, 1):
        for y in (-1, 1):
            pinnacle(trim, tracery, x * (half + 0.05), y * (half + 0.05), base - 2.6, 1.35, 17.5)
            pinnacle(trim, tracery, x * 2.35, y * 2.35, drum_top - 0.2, 0.75, 7.6)
    # Шатёр: восемь рёбер с краббами, пояса и сквозные розетки
    z0, z1, r0 = drum_top - 0.1, 43.0, 2.75
    at = lambda k, z: Vector((math.cos(math.tau * (k + 0.5) / 8), math.sin(math.tau * (k + 0.5) / 8), 0)) * (r0 * (z1 - z) / (z1 - z0) + 0.06) + Vector((0, 0, z))
    levels = [z0 + (z1 - z0) * f for f in (0.0, 0.17, 0.33, 0.48, 0.62, 0.75, 0.87)]
    for k in range(8):
        a, b = at(k, z0), at(k, z1)
        out = Vector((a.x, a.y, 0)).normalized()
        sweep(trim, [a, a.lerp(b, 0.5), b], rect(0.34, 0.34), Vector((-out.y, out.x, 0)), taper=0.32)
        for j in range(1, 26):
            f = j / 26.5
            p = a.lerp(b, f) + out * 0.12 * (1 - f * 0.5)
            s = 0.30 * (1 - f * 0.6)
            n = Vector((-out.y, out.x, 0))
            quad = [p - UP * s * 0.7, p + out * s * 1.2 + UP * s * 0.2, p + out * s * 0.7 + UP * s * 1.3, p + UP * s * 0.8]
            for side in (-1, 1):
                add_face(tracery, [q + n * side * s * 0.28 for q in quad], n * side, 0)
        for low, high in zip(levels, levels[1:]):
            p, q, r, s = at(k, low), at(k + 1, low), at(k + 1, high), at(k, high)
            timber(tracery, s, r, 0.12, 0.20)
            middle, wide = (p + q + r + s) / 4, (p - q).length
            normal = Vector((middle.x, middle.y, 0)).normalized()
            across = (q - p).normalized()
            rise = ((r + s) / 2 - (p + q) / 2).normalized()
            size = min(wide * 0.30, (high - low) * 0.22)
            plane = lambda u, w, t, m=middle, c=across, h=rise, d=normal: m + c * u + h * w + d * t
            for back in (1, -1):
                bar(tracery, circle_path((0, size * 0.9), size, 10), size * 0.30, 0.0, 0.10, lambda u, w, t, pl=plane, sg=back: pl(u, w, t * sg), 0, closed=True)
                reach = (high - low) * 0.46
                bar(tracery, [(-wide * 0.42, -reach), (0.0, -size * 0.2), (wide * 0.42, -reach)], size * 0.26, 0.0, 0.10, lambda u, w, t, pl=plane, sg=back: pl(u, w, t * sg), 0)
    lathe(trim, Matrix.Translation((0, 0, z1 - 0.9)), [(0.10, 0.0), (0.42, 0.35), (0.16, 0.7), (0.34, 1.1), (0.10, 1.5), (0.05, 2.6)], 8, smooth=False)
    timber(trim, (-0.55, 0, z1 + 1.1), (0.55, 0, z1 + 1.1), 0.09, 0.09)


def west_gable(stone, trim, tracery, lead):
    """Западный щипец нефа между башнями, вид со звонницы сбоку и сзади. Начало — ось конька."""
    for y, out in ((0.0, -1), (0.8, 1)):
        add_face(stone, [Vector((x, y, z)) for x, z in ((-WALK - 0.3, -DROP), (WALK + 0.3, -DROP), (WALK + 0.3, 0.9), (0, RISE + 2.6), (-WALK - 0.3, 0.9))], Vector((0, out, 0)), 0)
    for s in (-1, 1):
        timber(trim, (s * (WALK + 0.35), 0.4, 0.95), (0, 0.4, RISE + 2.65), 1.05, 0.24)
        for k in range(1, 9):
            f = k / 9
            x, z = s * (WALK + 0.35) * (1 - f), 0.95 + (RISE + 1.70) * f
            lathe(tracery, Matrix.Translation((x, 0.4, z + 0.08)), [(0.05, 0.0), (0.17, 0.16), (0.05, 0.26), (0.11, 0.36), (0.01, 0.48)], 5, smooth=False)
    pinnacle(trim, tracery, 0.0, 0.4, RISE + 2.3, 0.7, 3.2)


def stair_turret(stone, trim, tracery, iron, dark):
    """Лестничная башенка у контрфорса: спуск с крыши к Акту V. Начало — порог на уровне желоба, дверь смотрит в -Y."""
    r, cy, top = 1.42, 1.42, 3.6
    ring = lambda k, rr: Vector((rr * math.cos(math.tau * (k + 0.5) / 8), cy + rr * math.sin(math.tau * (k + 0.5) / 8), 0))
    apothem = r * math.cos(math.pi / 8)
    for k in range(8):
        angle = 45.0 * k
        a = math.radians(angle)
        face = turned_wall(apothem * math.cos(a), cy + apothem * math.sin(a), angle)
        half = r * math.sin(math.pi / 8)
        if angle == 270.0:
            arch = Arch(half - 0.10, 0.72, 1.62, 6, base=0.0)
            pierced_panel(stone, -half, half, 0.0, top, [(0.0, arch, 0.0)], face)
            bar(trim, [(u, w) for u, w in arch.curve(0.04)], 0.11, -0.02, 0.10, face, 0)
            panel(stone, -half, half, -9.0, 0.0, face)
        else:
            panel(stone, -half, half, -9.0, top, face)
            blind_lancet(trim, 0.0, half * 0.55, 1.1, 2.3, 0.45, face, 0.09, 0.08, trefoil=True)
        beam(trim, -half - 0.03, half + 0.03, [(0.0, top - 0.35), (0.09, top - 0.22), (0.16, top - 0.05), (0.16, top + 0.06), (0.0, top + 0.12)], face, 0)
        gable = [(-half, top + 0.1), (0.0, top + 0.95), (half, top + 0.1)]
        add_face(trim, [face(u, w, 0.04) for u, w in gable], face(0, 0, 1) - face(0, 0, 0), 0)
        bar(tracery, gable, 0.09, 0.02, 0.13, face, 0)
        tip = Vector((0, cy, top + 5.2))
        p, q = ring(k, r * 0.98) + UP * top, ring(k + 1, r * 0.98) + UP * top
        add_face(trim, [p, q, tip], (p + q) / 2 - Vector((0, cy, top)), 0)
    lathe(tracery, Matrix.Translation((0, cy, top + 5.0)), [(0.05, 0.0), (0.20, 0.18), (0.07, 0.34), (0.16, 0.52), (0.02, 0.9)], 6, smooth=False)
    # Тёмное нутро и перекладины лестницы вниз
    grid(dark, [[ring(k, r * 0.86) + UP * z for k in range(8)] for z in (-3.0, top - 0.3)], 0, lambda c: Vector((-c.x, cy - c.y, 0)), closed=True, smooth=False)
    add_face(dark, [ring(k, r * 0.86) - UP * 3.0 for k in range(8)], UP, 0)
    add_face(dark, [ring(k, r * 0.86) + UP * (top - 0.3) for k in range(8)], DOWN, 0)
    for s in (-1, 1):
        lathe(iron, Matrix.Translation((s * 0.26, cy + 0.78, -2.8)), [(0.026, 0.0), (0.026, 4.0)], 8)
    for k in range(12):
        timber(iron, (-0.26, cy + 0.78, -2.6 + 0.32 * k), (0.26, cy + 0.78, -2.6 + 0.32 * k), 0.032, 0.032)


def roof_grille(half):
    """Кованая решётка с пиками поперёк ската нефа: здесь крыша для игрока кончается. half — полуширина. Начало — ось конька на уровне желоба."""
    def build(iron):
        slope = lambda x: 0.10 + (RISE - 0.10) * (1.0 - abs(x) / EAVES)
        at = lambda x, h: Vector((x, 0.0, slope(x) + h))
        for s in (-1, 1):
            count = round(half / 0.24)
            step = half / count
            for h, size in ((0.22, 0.05), (1.34, 0.05), (1.58, 0.035)):
                timber(iron, at(0.0, h), at(s * half, h), size, size * 0.8)
            for k in range(0 if s > 0 else 1, count + 1):
                x = s * step * k
                if k % 6 == 0:
                    # Опорная стойка с шатровым навершием, вбита в свинец
                    timber(iron, at(x, -0.15), at(x, 1.95), 0.085, 0.085, up=(1, 0, 0))
                    lathe(iron, Matrix.Translation(at(x, 1.93)), [(0.05, 0.0), (0.085, 0.04), (0.03, 0.09), (0.06, 0.16), (0.004, 0.40)], 6, smooth=False)
                    timber(iron, at(x, 1.2), Vector((x, -0.75 if half < EAVES - 1.0 else 0.75, slope(x) + 0.02)), 0.045, 0.045)
                    continue
                tall = 1.78 if k % 2 else 1.70
                timber(iron, at(x, 0.02), at(x, tall), 0.030, 0.030, up=(1, 0, 0), caps=False)
                lathe(iron, Matrix.Translation(at(x, tall - 0.02)), [(0.014, 0.0), (0.042, 0.06), (0.003, 0.24)], 4, smooth=False)
            # Кольца между верхними тягами
            for k in range(count):
                x = s * step * (k + 0.5)
                ring = [at(x, 1.46) + Vector((0.075 * math.cos(b), 0, 0.075 * math.sin(b))) for b in (math.tau * i / 8 for i in range(8))]
                sweep(iron, ring, rect(0.018, 0.018), Vector((0, 1, 0)), closed=True)
    return build


def courtyard(stone, trim, lead, dark):
    """Клуатр внизу: двор с колодцем, четыре крыла с аркадами, сторожевая башня и ограда. Нужен только силуэт сверху. Начало — центр двора на земле."""
    rng = random.Random(9)
    add_face(stone, [Vector((x, y, 0.0)) for x, y in ((-34, -40), (22, -40), (22, 40), (-34, 40))], UP, 0)
    inner, depth, wall, crest = 9.5, 4.6, 4.2, 7.4
    for angle in (0.0, 90.0, 180.0, 270.0):
        a = math.radians(angle)
        out = Vector((math.cos(a), math.sin(a), 0))
        along = Vector((-out.y, out.x, 0))
        at = lambda d, u, z: out * d + along * u + UP * z
        face = lambda u, w, t: at(inner - t, u, w)
        arches = [(-7.6 + 1.9 * k, Arch(0.72, 1.0, 1.9, 5, base=0.35), 0.0) for k in range(9)]
        pierced_panel(stone, -inner, inner, 0.0, wall, arches, face)
        add_face(dark, [at(inner + 0.9, u, z) for u, z in ((-inner, 0), (inner, 0), (inner, wall), (-inner, wall))], -out, 0)
        for d, back in ((inner - 0.35, -1), (inner + depth + 0.35, 1)):
            reach = inner + (depth if back > 0 else 0)
            quad = [at(d, -reach, wall), at(d, reach, wall), at(inner + depth / 2, inner + depth / 2, crest), at(inner + depth / 2, -inner - depth / 2, crest)]
            add_face(lead, quad, out * back + UP, 0)
        add_face(stone, [at(inner + depth, u, z) for u, z in ((-inner - depth, 0), (inner + depth, 0), (inner + depth, wall), (-inner - depth, wall))], out, 0)
        for k in range(5):
            timber(trim, at(inner + depth + 0.3, -12 + 6 * k, 0), at(inner + depth + 0.3, -12 + 6 * k, wall - 0.3), 0.8, 0.8, up=out)
    # Колодец с кованой дугой, дорожки крестом, сухие деревья
    slab(trim, [(1.2 * math.cos(math.tau * k / 8), 1.2 * math.sin(math.tau * k / 8)) for k in range(8)], [(0.25, 0.0), (0.25, 0.2), (0.0, 0.3), (0.0, 1.0), (0.12, 1.05), (0.12, 1.2)], 0, bottom=False)
    sweep(trim, [Vector((1.15 * math.cos(a), 0, 1.2 + 1.7 * math.sin(a))) for a in (math.pi * k / 8 for k in range(9))], rect(0.10, 0.10), Vector((0, 1, 0)))
    for x0, y0, x1, y1 in ((-0.9, -9.4, 0.9, -1.6), (-0.9, 1.6, 0.9, 9.4), (-9.4, -0.9, -1.6, 0.9), (1.6, -0.9, 9.4, 0.9)):
        box(trim, (x0, y0, 0.0), (x1, y1, 0.06), 0, skip=((0, 0, -1),))
    for x, y in ((-5.2, -5.0), (5.4, 4.8), (-5.0, 5.6)):
        tree(dark, Vector((x, y, 0)), rng)
    # Воротная башня и ограда на севере
    slab(stone, [(-26, -3.2), (-19.6, -3.2), (-19.6, 3.2), (-26, 3.2)], [(0.0, 0.0), (0.0, 10.5)], 0, bottom=False)
    tip = Vector((-22.8, 0, 17.5))
    ring = [Vector((x, y, 10.5)) for x, y in ((-26.4, -3.6), (-19.2, -3.6), (-19.2, 3.6), (-26.4, 3.6))]
    for i in range(4):
        add_face(lead, [ring[i], ring[(i + 1) % 4], tip], (ring[i] + ring[(i + 1) % 4]) / 2 - Vector((-22.8, 0, 10.5)) + UP, 0)
    for y0, y1 in ((-40, -3.2), (3.2, 40)):
        box(stone, (-23.4, y0, 0.0), (-22.2, y1, 4.6), 0, skip=((0, 0, -1),))
        for k in range(int((y1 - y0) / 2.4)):
            box(trim, (-23.5, y0 + 2.4 * k + 0.3, 4.6), (-22.1, y0 + 2.4 * k + 1.5, 5.5), 0, skip=((0, 0, -1),))


def tree(bm, root, rng):
    def grow(start, direction, length, thick, level):
        middle = start + direction * length * 0.5 + Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0)) * length
        end = start + direction * length
        normal = direction.cross(Vector((0.3, 1, 0.2))).normalized()
        sweep(bm, [start, middle, end], circle(thick, 4), normal, taper=0.55)
        if level:
            for _ in range(3):
                bend = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.0, 0.8)))
                grow(end, (direction + bend * 0.85).normalized(), length * rng.uniform(0.55, 0.75), thick * 0.52, level - 1)
    grow(root, Vector((0.05, 0.02, 1)).normalized(), 2.3, 0.22, 3)


def tower_flank(stone, trim):
    """Восточный бок колокольни ниже звонницы: виден с парапета. Лицо на x = 0 в сторону +X, 0 — земля."""
    place = along_wall()
    half = INNER + BELFRY_WALL
    panel(stone, -half, half, 0.0, 21.0, place)
    for z in (6.6, 13.6, 19.9):
        string_course(trim, -half, half, z, place)
    for u in (-half + 0.5, half - 0.5):
        for depth, z0, z1 in ((1.7, 0.0, 9.0), (1.3, 9.0, 16.0), (0.95, 16.0, 19.1)):
            box(stone, (0.0, u - 0.58, z0), (depth, u + 0.58, z1), 0, skip=((-1, 0, 0), (0, 0, -1)))
            rows = [[Vector((x, u + s * 0.66, z)) for x, z in ((depth + 0.08, z1 - 0.05), (depth + 0.08, z1 + 0.05), (depth - 0.45, z1 + 0.55), (0.0, z1 + 0.60))] for s in (-1, 1)]
            grid(trim, rows, 0, lambda c: Vector((1, 0, 1)), smooth=False)
    for u in (-2.6, 0.0, 2.6):
        blind_lancet(trim, u, 0.85, 14.8, 17.6, 1.3, place, 0.22, 0.14, trefoil=True)
        blind_lancet(trim, u, 0.85, 7.8, 11.4, 1.3, place, 0.22, 0.14, trefoil=True)


M = plan.materials()
SHELL = {"Stone": [M["STONE"], M["SHADE"]], "Trim": [M["TRIM"], M["SHADE"]], "Tracery": [M["TRACERY"], M["SHADE"]]}
ROOF_LEAD = forge.material("RoofLead", 0.35)
MODULES = {
    "act4_roof_bay": (roof_bay, {"Lead": [ROOF_LEAD], **SHELL, "Glass": [M["GLASS"]], "Leading": [M["TRIM"], M["SHADE"], M["LEAD"]]}),
    "act4_cresting": (lambda iron: cresting(iron, 0.0, BAY), {"Iron": [M["IRON"]]}),
    "act4_roof_grille": (roof_grille(5.1), {"Iron": [M["IRON"]]}),
    "act4_roof_grille_gable": (roof_grille(3.68), {"Iron": [M["IRON"]]}),
    "act4_flyer": (flyer, SHELL),
    "act4_aisle_roof": (aisle_roof, {"Lead": [ROOF_LEAD], "Stone": [M["STONE"]], "Trim": [M["TRIM"], M["SHADE"]]}),
    "act4_transept_roof": (transept_roof, {"Lead": [ROOF_LEAD], **SHELL}),
    "act4_spire": (spire, SHELL),
    "act4_west_gable": (west_gable, {**SHELL, "Lead": [ROOF_LEAD]}),
    "act4_stair_turret": (stair_turret, {**SHELL, "Iron": [M["IRON"]], "Dark": [M["GLASS"]]}),
    "act4_courtyard": (courtyard, {"Stone": [M["STONE"]], "Trim": [M["TRIM"]], "Lead": [ROOF_LEAD], "Dark": [M["GLASS"]]}),
    "act4_tower_flank": (tower_flank, {"Stone": [M["STONE"]], "Trim": [M["TRIM"], M["SHADE"]]}),
}

if __name__ == "__main__":
    plan.spaced(MODULES, ROOT, "act4_roof", 60.0)
