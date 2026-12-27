"""Акт IV, лестничная башенка на южном желобе: гранёная шахта со шпилем, винтовая лестница внутри и кованая дверь во двор.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_turret.py
Сохраняет assets_raw/models/act4_turret.blend и game/assets/models/act4_{stair_turret,turret_stair,yard_door,roof_bay_turret}.glb.
Начало координат — порог верхнего входа на уровне желоба, вход смотрит в -Y. Меш TurretCol-colonly при импорте в Godot становится коллайдером.
Угол витка считается от входа в сторону +X: спуск уходит направо и вниз. Высоту до земли (21 м) прячет темнота: витков хватает на DEPTH метров.
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
from build_act4_roof import DROP, M, ROOF_LEAD, SHELL, roof_bay
from build_act4_tower import door_leaf
from forge import lathe
from gothic import Arch, add_face, bar, beam, blind_lancet, grid, moulding, pierced_panel, panel, turned_wall

ROOT = TOOLS.parents[1]
UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))
OUTER, RADIUS, NEWEL = 2.15, 1.86, 0.28
APOTHEM = OUTER * math.cos(math.pi / 8)
TOP = 3.6                       # карниз башенки
SPRING = 3.0                    # пята свода внутри
DOOR = Arch(0.70, 0.95, 1.70, 6, base=0.0)
STEPS, RISE, SWEEP = 22, 0.19, 19.5
START = 34.0
END = START + STEPS * SWEEP
DEPTH = STEPS * RISE
SOFFIT = 0.24
EDGE = -62.0                    # свободный край верхней площадки
LAST = END + 72.0               # торцевая стена с дверью во двор
YARD = Arch(0.60, 0.75, 1.40 - DEPTH, 6, base=-DEPTH)
SLITS = (128.0, 246.0, 420.0)


def spot(angle, r, z):
    a = math.radians(angle)
    return Vector((math.sin(a) * r, APOTHEM - math.cos(a) * r, z))


def away(c):
    return Vector((c.x, c.y - APOTHEM, 0))


def ramp(angle):
    return -DEPTH * (angle - START) / (END - START)


def spread(a, b, step):
    count = max(1, math.ceil(abs(b - a) / step))
    return [a + (b - a) * k / count for k in range(count + 1)]


def shell(stone, trim, tracery):
    """Снаружи: восьмигранник со шпилем, вход в южный желоб."""
    ring = lambda k, rr: Vector((rr * math.cos(math.tau * (k + 0.5) / 8), APOTHEM + rr * math.sin(math.tau * (k + 0.5) / 8), 0))
    half = OUTER * math.sin(math.pi / 8)
    for k in range(8):
        face = side(k)
        if k == 6:
            pierced_panel(stone, -half, half, -DROP, TOP, [(0.0, DOOR, 0.0)], face)
            bar(trim, DOOR.curve(0.06), 0.12, -0.02, 0.10, face, 0)
        else:
            panel(stone, -half, half, -DROP, TOP, face)
            blind_lancet(trim, 0.0, half * 0.55, 1.1, 2.3, 0.55, face, 0.09, 0.08, trefoil=True)
        beam(trim, -half - 0.03, half + 0.03, [(0.0, TOP - 0.35), (0.09, TOP - 0.22), (0.16, TOP - 0.05), (0.16, TOP + 0.06), (0.0, TOP + 0.12)], face, 0)
        gable = [(-half, TOP + 0.1), (0.0, TOP + 1.25), (half, TOP + 0.1)]
        for t, out in ((0.04, 1), (0.02, -1)):
            add_face(trim, [face(u, w, t) for u, w in gable], (face(0, 0, 1) - face(0, 0, 0)) * out, 0)
        bar(tracery, gable, 0.09, 0.02, 0.13, face, 0, back=True)
        tip = Vector((0, APOTHEM, TOP + 6.6))
        p, q = ring(k, OUTER * 0.98) + UP * TOP, ring(k + 1, OUTER * 0.98) + UP * TOP
        add_face(trim, [p, q, tip], (p + q) / 2 - Vector((0, APOTHEM, TOP)), 0)
    lathe(tracery, Matrix.Translation((0, APOTHEM, TOP + 6.4)), [(0.05, 0.0), (0.20, 0.18), (0.07, 0.34), (0.16, 0.52), (0.02, 0.9)], 6, smooth=False)


def side(k):
    """Грань восьмигранника: k = 6 смотрит на вход."""
    a = math.tau * k / 8
    return turned_wall(APOTHEM * math.cos(a), APOTHEM + APOTHEM * math.sin(a), 45.0 * k)


def reach(u):
    """Угол, под которым точка входа с отступом u от оси лежит на стене шахты."""
    return math.degrees(math.asin(u / RADIUS))


def shaft_wall(bm, step):
    """Стена шахты изнутри: цилиндр с одним проёмом наверху."""
    half = reach(DOOR.curve()[-1][0])
    grid(bm, [[spot(x, RADIUS, z) for x in spread(half, 360.0 - half, step)] for z in (-DEPTH, SPRING)], 0, lambda c: -away(c))
    curve = DOOR.curve()[1:-1]
    for (u0, w0), (u1, w1) in zip(curve, curve[1:]):
        a, b = reach(u0), reach(u1)
        add_face(bm, [spot(a, RADIUS, w0), spot(b, RADIUS, w1), spot(b, RADIUS, SPRING), spot(a, RADIUS, SPRING)], -away(spot(0, RADIUS, 0)), 0)
        add_face(bm, [spot(a, RADIUS, -DEPTH), spot(b, RADIUS, -DEPTH), spot(b, RADIUS, 0.0), spot(a, RADIUS, 0.0)], -away(spot(0, RADIUS, 0)), 0)


def entrance(bm):
    """Толща стены у входа: откосы, свод и порог."""
    curve = DOOR.curve()
    middle = Vector((0, 0.1, DOOR.spring))
    grid(bm, [[spot(reach(u), RADIUS, w) for u, w in curve], [Vector((u, 0, w)) for u, w in curve]], 0, lambda c: middle - c, smooth=False)
    sill = [u for u, _ in curve[1:-1]]
    grid(bm, [[spot(reach(u), RADIUS, 0.0) for u in sill], [Vector((u, -0.02, 0.0)) for u in sill]], 0, lambda c: UP, smooth=False)


def sector(bm, a, b, z, facing):
    for p, q in zip(spread(a, b, 9.0), spread(a, b, 9.0)[1:]):
        add_face(bm, [spot(p, NEWEL - 0.02, z), spot(p, RADIUS + 0.02, z), spot(q, RADIUS + 0.02, z), spot(q, NEWEL - 0.02, z)], facing, 0)


def end_place(u, w, t):
    """Место на торцевой стене: u — от столба к наружной стене, t — навстречу идущему вниз."""
    facing = (spot(LAST - 1.0, 1.0, 0) - spot(LAST, 1.0, 0)).normalized()
    return spot(LAST, (NEWEL + RADIUS) / 2 + u, w) + facing * t


def parapet(bm, width, height, coping=None):
    """Каменная преграда на свободном крае верхней площадки."""
    out, along = spot(EDGE, 1.0, 0) - spot(EDGE, 0.0, 0), spot(EDGE + 90.0, 1.0, 0) - spot(EDGE + 90.0, 0.0, 0)
    at = lambda r, t, z: spot(EDGE, r, z) + along * t
    # Камень прямой, столб круглый: торец уходит в столб целиком, вместе с дальним углом
    inner = 0.10
    for t, s in ((0.0, -1), (width, 1)):
        add_face(bm, [at(inner, t, -SOFFIT), at(RADIUS + 0.02, t, -SOFFIT), at(RADIUS + 0.02, t, height), at(inner, t, height)], along * s, 0)
    add_face(bm, [at(inner, 0.0, height), at(RADIUS + 0.02, 0.0, height), at(RADIUS + 0.02, width, height), at(inner, width, height)], UP, 0)
    if coping:
        profile = [(-0.05, height - 0.03), (-0.07, height + 0.03), (width / 2, height + 0.10), (width + 0.07, height + 0.03), (width + 0.05, height - 0.03)]
        rows = [[at(r, t, z) for t, z in profile] for r in (inner, RADIUS + 0.02)]
        grid(coping, rows, 0, lambda c: UP, smooth=False)
        add_face(coping, [rows[0][0], rows[0][-1], rows[1][-1], rows[1][0]], DOWN, 0)


def threshold(bm):
    """Порог двери во двор: плита во всю глубину проёма, впритык под створкой, и притвор перед ней со скошенными рёбрами.
    Оба камня уходят под косяки: сверху, снизу и сбоку под створкой виден только камень."""
    add_face(bm, [end_place(u, 0.012 - DEPTH, t) for u, t in ((-0.80, -0.75), (0.80, -0.75), (0.80, 0.02), (-0.80, 0.02))], UP, 0)
    # Створка стоит на t = -0.14 и открывается от игрока: притвор ей не мешает и на 3 см перекрывает её низ
    profile = [(0.14, -0.01), (0.12, 0.030), (0.09, 0.050), (-0.080, 0.050), (-0.096, 0.036), (-0.096, -0.01)]
    grid(bm, [[end_place(u, w - DEPTH, t) for t, w in profile] for u in (-0.80, 0.80)], 0, lambda c: UP, smooth=False)


def body(bm):
    """Общее для камня и коллизии: площадки, порог, торцевая стена выше двери."""
    sector(bm, EDGE, START, 0.0, UP)
    sector(bm, END, LAST, -DEPTH, UP)
    entrance(bm)


def stair(steps, core, wall, trim, tracery, glass, detail, col):
    """Внутри: площадка, 22 ступени за виток с четвертью, столб, свод и дверная стена внизу."""
    for i in range(STEPS):
        a, b = START + i * SWEEP, START + (i + 1) * SWEEP
        top = -(i + 0.5) * RISE
        nose = b + 2.0
        ahead = spot(b + 1.0, 1.0, 0) - spot(b, 1.0, 0)
        r0, r1 = NEWEL - 0.02, RADIUS + 0.02
        low = max(top - RISE, -DEPTH)
        add_face(steps, [spot(b, r0, low), spot(b, r1, low), spot(b, r1, top - 0.05), spot(b, r0, top - 0.05)], ahead, 0)
        add_face(steps, [spot(b, r0, top - 0.05), spot(b, r1, top - 0.05), spot(nose, r1, top - 0.05), spot(nose, r0, top - 0.05)], DOWN, 1)
        add_face(steps, [spot(nose, r0, top - 0.05), spot(nose, r1, top - 0.05), spot(nose, r1, top), spot(nose, r0, top)], ahead, 1)
        middle = (a + b) / 2
        for p, q in ((a, middle), (middle, nose)):
            add_face(steps, [spot(p, r0, top), spot(p, r1, top), spot(q, r1, top), spot(q, r0, top)], UP, 0)
    # Кромка верхней площадки над первой ступенью
    ahead = spot(START + 1.0, 1.0, 0) - spot(START, 1.0, 0)
    add_face(steps, [spot(START, NEWEL, -RISE / 2), spot(START, RADIUS, -RISE / 2), spot(START, RADIUS, 0.0), spot(START, NEWEL, 0.0)], ahead, 0)
    # ---- камень: низ марша, площадка, столб, стена с дверью
    body(core)
    sector(core, EDGE, START, -SOFFIT, DOWN)
    grid(core, [[spot(x, NEWEL - 0.02, ramp(x) - SOFFIT), spot(x, RADIUS + 0.02, ramp(x) - SOFFIT)] for x in spread(START, END, 7.0)], 0, lambda c: DOWN)
    ceiling = ramp(LAST - 360.0) - SOFFIT
    pierced_panel(core, -(RADIUS - NEWEL) / 2 - 0.02, (RADIUS - NEWEL) / 2 + 0.02, -DEPTH, ceiling, [(0.0, YARD, 0.0)], end_place)
    curve = YARD.curve()
    middle = end_place(0.0, YARD.spring, -0.15)
    grid(core, [[end_place(u, w, t) for u, w in curve] for t in (0.0, -0.75)], 0, lambda c: middle - c, smooth=False)
    threshold(core)
    parapet(core, 0.16, 0.95, trim)
    around = spread(0.0, 360.0, 36.0)[:-1]
    grid(core, [[spot(x, NEWEL, z) for x in around] for z in (-DEPTH, SPRING + 0.35)], 0, away, closed=True)
    # ---- стена шахты и свод: от стены к столбу
    shaft_wall(wall, 10.0)
    vault = [(RADIUS + 0.02, SPRING), (RADIUS * 0.86, SPRING + 0.32), (RADIUS * 0.55, SPRING + 0.52), (NEWEL, SPRING + 0.35)]
    grid(wall, [[spot(x, r, z) for x in spread(0.0, 360.0, 18.0)] for r, z in vault], 0, lambda c: DOWN)
    # ---- профили: нервюры, поручень на стене, капитель и база столба, архивольт двери
    for k in range(8):
        rows = [[spot(22.5 + 45.0 * k + math.degrees(d / max(r, 0.3)), r - 0.01, z - h) for d, h in ((-0.05, 0.0), (-0.03, 0.08), (0.03, 0.08), (0.05, 0.0))] for r, z in vault]
        grid(trim, rows, 0, lambda c: DOWN, smooth=False)
    for z, sign in ((SPRING + 0.05, 1), (-DEPTH + 0.02, -1)):
        grid(trim, [[spot(x, NEWEL + r, z + h * sign) for x in around] for r, h in ((0.02, -0.30), (0.07, -0.24), (0.04, -0.16), (0.16, 0.0), (0.16, 0.08))], 0, away, closed=True)
    profile = [(0.0, -0.09), (0.06, -0.05), (0.09, 0.0), (0.06, 0.05), (0.0, 0.07)]
    grid(trim, [[spot(x, RADIUS - t, ramp(x) + 0.96 + w) for t, w in profile] for x in spread(START + 6.0, END - 4.0, 7.0)], 0, lambda c: -away(c))
    moulding(trim, YARD, [(0.20, 0.0), (0.17, 0.06), (0.08, 0.06), (0.04, 0.0), (0.0, -0.05)], end_place, 0, (0, -1, 0.5))
    # ---- окна-щели
    for angle in SLITS:
        place = lambda u, w, t, x=angle: spot(x + math.degrees(u / RADIUS), RADIUS - t, w)
        sill = ramp(angle) + 1.35
        light = Arch(0.17, 0.32, sill + 0.80, 5, base=sill)
        add_face(glass, [place(u, w, 0.015) for u, w in light.curve()], -away(spot(angle, 1.0, 0)), 0)
        bar(tracery, light.curve(0.05), 0.13, -0.02, 0.10, place, 0)
        for w in (sill + 0.28, sill + 0.56, sill + 0.84):
            bar(detail, [(-0.17, w), (0.17, w)], 0.03, 0.0, 0.05, place, 0)
    add_face(glass, [end_place(u * 1.02, w, -0.74) for u, w in curve], end_place(0, 0, 1) - end_place(0, 0, 0), 0)
    # ---- коллизия: гладкий пандус вместо ступеней
    body(col)
    rings = [NEWEL - 0.05, 0.6, 1.0, 1.4, RADIUS + 0.02]
    for r0, r1 in zip(rings, rings[1:]):
        grid(col, [[spot(x, r0, ramp(x)), spot(x, r1, ramp(x))] for x in spread(START, END, 4.0)], 0, lambda c: UP)
    shaft_wall(col, 5.0)
    grid(col, [[spot(x, NEWEL, z) for x in spread(0.0, 360.0, 15.0)[:-1]] for z in (-DEPTH, SPRING)], 0, away, closed=True)
    parapet(col, 0.16, 1.6)
    panel(col, -(RADIUS - NEWEL) / 2 - 0.02, (RADIUS - NEWEL) / 2 + 0.02, -DEPTH, ceiling, end_place)
    half = OUTER * math.sin(math.pi / 8)
    for k in range(8):
        pierced_panel(col, -half, half, -0.4, TOP, [(0.0, DOOR, 0.0)] if k == 6 else [], side(k))


def yard_door(oak, iron):
    """Створка двери во двор. Петля — в начале координат."""
    door_leaf(oak, iron, YARD.curve()[-1][0], YARD.spring + DEPTH, 0.75, 0.38, 1.30)


def report():
    """Места узлов сцены в осях Godot, от порога башенки."""
    godot = lambda v: tuple(round(x, 4) for x in (v.x, v.z, -v.y))
    zero = end_place(0, 0, 0)
    face = end_place(0, 0, 1) - zero
    along = UP.cross(face)
    side_u = (end_place(1, 0, 0) - zero).dot(along)
    half = YARD.curve()[-1][0]
    print("YARD hinge", godot(end_place(-half * (1 if side_u > 0 else -1), -DEPTH, -0.14)), "X", godot(face), "Z", godot(-along))
    print("YARD middle", godot(end_place(0, -DEPTH, 0)), "axis", godot(Vector((0, APOTHEM, 0))), "depth", DEPTH)


if __name__ == "__main__":
    leading = [M["TRIM"], M["SHADE"], M["LEAD"]]
    plan.spaced({
        "act4_stair_turret": (shell, SHELL),
        "act4_turret_stair": (stair, {"Steps": [M["STONE"], M["TRIM"]], "Core": [M["STONE"]], "ShaftWall": [M["STONE"]], "StairTrim": [M["TRIM"]], "Tracery": [M["TRACERY"]],
                                      "Glass": [M["GLASS"]], "Bars": [M["IRON"]], "TurretCol-colonly": [M["STONE"]]}),
        "act4_yard_door": (yard_door, {"Oak": [M["OAK"]], "Iron": [M["IRON"]]}),
        "act4_roof_bay_turret": (lambda *parts: roof_bay(*parts, stair=2.25), {"Lead": [ROOF_LEAD], **SHELL, "Glass": [M["GLASS"]], "Leading": leading}),
    }, ROOT, "act4_turret", 60.0)
    report()
