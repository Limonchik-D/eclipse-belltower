"""Акт IV, ярус 2: часовой привод откидного трапа, сам трап и блоки под потолком.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_mechanism.py
Сохраняет assets_raw/models/act4_mechanism.blend и game/assets/models/act4_clockwork.glb, act4_trap.glb, act4_sheave.glb.

Одна цепочка: груз — цепь — барабан — вал — цепь — трап. На том же валу храповик со стопором и цевочная шестерня,
она крутит большое часовое колесо, от него вторая и третья шестерни и ветряк. Клин заколочен в цевки, стопор держит храповик.
Каждая подвижная деталь — отдельный меш с началом координат на своей оси, их вращает scripts/tower_clockwork.gd.
Вал идёт вдоль стены D (Y в Blender), колёса смотрят лицом на выход с лестницы (ось X).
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
from act4_plan import *
from forge import circle, hoop, lathe, rect, sweep
from gothic import finish

ROOT = TOOLS.parents[1]
UP = Vector((0, 0, 1))
TO_X = Matrix.Rotation(math.radians(90), 4, "Y")
TO_Y = Matrix.Rotation(math.radians(-90), 4, "X")

SHAFT_AT = Vector((4.95, 0.0, 2.10))          # ось вала
WHEEL_AT = Vector((4.60, 3.05, 2.10))         # большое колесо
MODULE = 0.05                                  # радиус = модуль × зубья / 2
TEETH = (44, 20, 14)
PEGS, STAVES, PINION = 40, 8, 0.20             # цевочная пара 5 : 1
DRUM = 0.30
TRAP_DRUM, WEIGHT_DRUM, RATCHET_AT = -3.05, -1.62, -2.30
PAWL_AT = Vector((4.40, RATCHET_AT, 2.66))
TRAP_LENGTH = math.hypot(2 * CORNER - 0.5, FLIGHT)   # низ не доходит до угла: между ним и козлами вала остаётся проход


def close(bm):
    """Сначала сшить торцы с боками, потом искать, где у тела наружу: иначе торец — отдельная грань, и повернуть её не с чем сверить."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def radius(teeth):
    return MODULE * teeth / 2


def gear_ring(bm, teeth, inner, x0, x1, phase):
    """Кольцо с трапециевидными зубьями. phase — угол середины зуба от +Y к +Z."""
    r, pitch = radius(teeth), math.tau / teeth
    outer = []
    for k in range(teeth):
        a = phase + k * pitch
        for turn, rr in ((-0.27, r - 0.060), (-0.13, r + 0.048), (0.13, r + 0.048), (0.27, r - 0.060)):
            outer.append((a + turn * pitch, rr))
    rows = {}
    for key, x, points in (("fo", x1, outer), ("bo", x0, outer)):
        rows[key] = [bm.verts.new((x, rr * math.cos(a), rr * math.sin(a))) for a, rr in points]
    # Внутренний край вдвое реже: по две точки на зуб
    for key, x in (("fi", x1), ("bi", x0)):
        rows[key] = [bm.verts.new((x, inner * math.cos(phase + (k * 0.5 - 0.25) * pitch), inner * math.sin(phase + (k * 0.5 - 0.25) * pitch))) for k in range(teeth * 2)]
    n, m = len(outer), teeth * 2
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rows["fo"][i], rows["bo"][i], rows["bo"][j], rows["fo"][j]))
    for k in range(m):
        a, b = k * 2, (k * 2 + 1) % n
        c = (k * 2 + 2) % n
        q = (k + 1) % m
        for o, i, flip in (("fo", "fi", False), ("bo", "bi", True)):
            for loop in ((rows[o][a], rows[o][b], rows[i][k]), (rows[o][b], rows[o][c], rows[i][q], rows[i][k])):
                bm.faces.new(loop[::-1] if flip else loop)
        bm.faces.new((rows["fi"][k], rows["bi"][k], rows["bi"][q], rows["fi"][q]))


def spokes(bm, count, r0, r1, x0, x1, turn=0.0):
    """Готические спицы: пучок из прута и двух дуг, которые сходятся стрельчатой аркой у обода."""
    middle, depth = (x0 + x1) / 2, (x1 - x0) * 0.62
    for k in range(count):
        a = turn + math.tau * k / count
        polar = lambda r, b: Vector((middle, r * math.cos(b), r * math.sin(b)))
        sweep(bm, [polar(r0, a), polar(r1, a)], rect(0.062, depth), Vector((1, 0, 0)))
        half = math.pi / count
        for s in (-1, 1):
            arc = [polar(r0 + (r1 - r0) * f, a + s * half * g) for f, g in ((0.34, 0.10), (0.62, 0.36), (0.84, 0.72), (0.99, 1.0))]
            sweep(bm, arc, rect(0.034, depth * 0.7), Vector((1, 0, 0)))


def hub(bm, r, x0, x1):
    lathe(bm, Matrix.Translation((x0, 0, 0)) @ TO_X, [(r * 0.7, 0.0), (r, 0.02), (r, (x1 - x0) - 0.02), (r * 0.7, x1 - x0)], 10)


def mesh_phases():
    """Углы осей и фазы зубьев: зуб одного колеса стоит во впадине другого."""
    r1, r2, r3 = (radius(t) for t in TEETH)
    first = math.radians(128)
    second = math.radians(28)
    two = WHEEL_AT + Vector((0, math.cos(first), math.sin(first))) * (r1 + r2)
    three = two + Vector((0, math.cos(second), math.sin(second))) * (r2 + r3)
    p1 = first
    pitch2, pitch3 = math.tau / TEETH[1], math.tau / TEETH[2]
    p2 = first + math.pi + pitch2 / 2
    offset = (p2 - second + pitch2 / 2) % pitch2 - pitch2 / 2
    p3 = second + math.pi - offset * r2 / r3 + pitch3 / 2
    return two, three, (p1, p2, p3)


def build_clockwork(collection, m):
    iron, steel, oak = m["IRON"], m["STEEL"], m["OAK"]
    two, three, phases = mesh_phases()
    parts = {}

    # Большое колесо: зубья по ободу, цевки на тыльной стороне сцеплены с шестернёй вала
    wheel = bmesh.new()
    gear_ring(wheel, TEETH[0], 0.88, -0.05, 0.05, phases[0])
    spokes(wheel, 6, 0.12, 0.90, -0.05, 0.05)
    hub(wheel, 0.16, -0.12, 0.14)
    for k in range(PEGS):
        a = math.pi + math.tau * k / PEGS
        spot = Vector((0.05, 0.965 * math.cos(a), 0.965 * math.sin(a)))
        lathe(wheel, Matrix.Translation(spot) @ TO_X, [(0.030, 0.0), (0.030, 0.13), (0.018, 0.155)], 6)
    parts["GreatWheel"] = (wheel, WHEEL_AT, iron)
    for name, at, teeth, phase, count in (("SecondWheel", two, TEETH[1], phases[1], 5), ("ThirdWheel", three, TEETH[2], phases[2], 4)):
        bm = bmesh.new()
        r = radius(teeth)
        gear_ring(bm, teeth, r - 0.14, -0.045, 0.045, phase)
        spokes(bm, count, 0.07, r - 0.12, -0.045, 0.045)
        hub(bm, 0.085, -0.10, 0.12)
        parts[name] = (bm, at, iron)
    # Ветряк: тормозит ход, сидит на оси третьей шестерни у стены
    fly = bmesh.new()
    for s in (-1, 1):
        timber(fly, (0, 0, s * 0.04), (0, 0, s * 0.52), 0.05, 0.03, up=(1, 0, 0))
        board(fly, (0.0, 0, s * 0.26), (0.0, 0, s * 0.56), 0.20, 0.018, up=(1, 0.5, 0))
    parts["Fly"] = (fly, three + Vector((0.42, 0, 0)), iron)

    # Вал с барабанами, храповиком и цевочной шестернёй
    drum = bmesh.new()
    lathe(drum, Matrix.Translation((0, -3.52, 0)) @ TO_Y, [(0.055, 0.0), (0.055, 5.95)], 10)
    for at, half in ((TRAP_DRUM, 0.22), (WEIGHT_DRUM, 0.22)):
        lathe(drum, Matrix.Translation((0, at - half, 0)) @ TO_Y, [(0.10, 0.0), (0.40, 0.005), (0.40, 0.045), (DRUM - 0.03, 0.055), (DRUM - 0.03, 2 * half - 0.055), (0.40, 2 * half - 0.045), (0.40, 2 * half - 0.005), (0.10, 2 * half)], 16)
        # Намотка: витки цепи на барабане
        for k in range(5):
            y = at - half + 0.09 + (2 * half - 0.18) * k / 4
            hoop(drum, Matrix.Translation((0, y, 0)) @ TO_Y, [(DRUM - 0.03, -0.028), (DRUM + 0.022, -0.016), (DRUM + 0.022, 0.016), (DRUM - 0.03, 0.028)], 14)
    teeth = 16
    outline = []
    for k in range(teeth):
        a, b = math.tau * k / teeth, math.tau * (k + 0.88) / teeth
        outline += [(0.35, a + 0.0), (0.455, b)]
    lathe(drum, Matrix.Translation((0, RATCHET_AT - 0.09, 0)) @ TO_Y, [(0.13, 0.0), (0.13, 0.18)], 10)
    ratchet(drum, outline, RATCHET_AT - 0.05, RATCHET_AT + 0.05)
    for y in (1.72, 2.20):
        lathe(drum, Matrix.Translation((0, y - 0.02, 0)) @ TO_Y, [(0.10, 0.0), (0.255, 0.004), (0.255, 0.036), (0.10, 0.04)], 14)
    for k in range(STAVES):
        a = math.tau * (k + 0.5) / STAVES
        lathe(drum, Matrix.Translation((PINION * math.cos(a), 1.72, PINION * math.sin(a))) @ TO_Y, [(0.030, 0.0), (0.030, 0.48)], 6)
    parts["DrumShaft"] = (drum, SHAFT_AT, iron)

    # Стопор: собачка сверху упирается в зуб, длинная рукоять висит к проходу
    pawl = bmesh.new()
    sweep(pawl, [Vector((0, 0, 0)), Vector((0.055, 0, -0.17)), Vector((0.135, 0, -0.40))], rect(0.075, 0.06), Vector((0, 1, 0)), taper=0.62)
    sweep(pawl, [Vector((0.0, 0, 0.0)), Vector((-0.16, 0, -0.16)), Vector((-0.34, 0, -0.62)), Vector((-0.46, 0, -1.16))], rect(0.062, 0.05), Vector((0, 1, 0)), taper=0.8)
    lathe(pawl, Matrix.Translation((0, -0.085, 0)) @ TO_Y, [(0.03, 0.0), (0.075, 0.01), (0.075, 0.16), (0.03, 0.17)], 10)
    grip = Matrix.Translation((-0.455, 0, -1.13)) @ Matrix.Rotation(math.radians(192), 4, "Y")
    lathe(pawl, grip, [(0.026, 0.0), (0.043, 0.02), (0.030, 0.06), (0.038, 0.16), (0.030, 0.26), (0.050, 0.29), (0.036, 0.34)], 8)
    parts["Pawl"] = (pawl, PAWL_AT, steel)

    # Клин: дубовый с кованой шапкой, торчит из цевок в проход
    wedge = bmesh.new()
    section = lambda x, h, w: [Vector((x, -w, -h)), Vector((x, w, -h)), Vector((x, w, h)), Vector((x, -w, h))]
    from gothic import add_face, grid
    grid(wedge, [section(-0.44, 0.105, 0.075), section(-0.10, 0.085, 0.070), section(0.24, 0.018, 0.060)], 0, lambda c: Vector((0, c.y, c.z)), closed=True, smooth=False)
    add_face(wedge, section(0.24, 0.018, 0.060), Vector((1, 0, 0)), 0)
    add_face(wedge, section(-0.44, 0.105, 0.075), Vector((-1, 0, 0)), 0)
    parts["Wedge"] = (wedge, SHAFT_AT + Vector((-0.20, 1.86, 0.0)), oak)
    cap = bmesh.new()
    for x in (-0.43, -0.30):
        sweep(cap, [Vector((x + 0.03, a * 0.082, b * 0.112)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], rect(0.018, 0.055), Vector((1, 0, 0)), closed=True)
    parts["WedgeIron"] = (cap, SHAFT_AT + Vector((-0.20, 1.86, 0.0)), iron)

    frame(parts, three, iron, oak)
    for name, (bm, at, mat) in parts.items():
        close(bm)
        finish(collection, name, bm, [mat], 34.0)
        collection.objects[name].location = at


def ratchet(bm, outline, y0, y1):
    """Храповик: пологая спинка зуба и отвесный упор. outline — (радиус, угол от +X к +Z)."""
    front = [bm.verts.new((r * math.cos(a), y0, r * math.sin(a))) for r, a in outline]
    back = [bm.verts.new((r * math.cos(a), y1, r * math.sin(a))) for r, a in outline]
    hubs = [bm.verts.new((0, y, 0)) for y in (y0, y1)]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
        bm.faces.new((hubs[0], front[j], front[i]))
        bm.faces.new((hubs[1], back[i], back[j]))


def frame(parts, three, iron, oak):
    """Кованая клеть часов с пинаклями и дубовые козлы под валом."""
    cage = bmesh.new()
    x0, x1, y0, y1, top = 4.42, 5.38, 1.22, 4.28, 4.35
    for x in (x0, x1):
        for y in (y0, y1):
            post = Vector((x, y, 0))
            for w, z0, z1 in ((0.15, 0.0, 0.34), (0.085, 0.34, 3.95), (0.13, 3.95, 4.12)):
                timber(cage, post + UP * z0, post + UP * z1, w, w, up=(1, 0, 0), chamfer=0.25)
            lathe(cage, Matrix.Translation(post + UP * 4.12), [(0.085, 0.0), (0.105, 0.03), (0.065, 0.10), (0.012, 0.62)], 4, smooth=False)
            lathe(cage, Matrix.Translation(post + UP * 4.70), [(0.012, 0.0), (0.05, 0.03), (0.015, 0.07), (0.034, 0.10), (0.004, 0.16)], 6)
        for z in (0.36, 3.98):
            timber(cage, (x, y0, z), (x, y1, z), 0.05, 0.10)
        # Стрельчатая арка между стойками держит верх клети и не заслоняет колесо
        from gothic import Arch
        arch = Arch((y1 - y0) / 2 - 0.05, 1.05, 2.92, 7)
        sweep(cage, [Vector((x, (y0 + y1) / 2 + u, w)) for u, w in arch.curve()], rect(0.055, 0.045), Vector((1, 0, 0)))
    for y in (y0, y1):
        for z in (0.36, 3.98):
            timber(cage, (x0, y, z), (x1, y, z), 0.05, 0.10)
        for s in (-1, 1):
            timber(cage, ((x0 + x1) / 2 - s * 0.44, y, 0.42), ((x0 + x1) / 2 + s * 0.44, y, 3.90), 0.022, 0.06, up=(0, 1, 0))
    # Оси колёс лежат на вертикальных полосах клети, полосы за колёсами
    second, third, _ = mesh_phases()
    for axis, x_front, x_back in ((WHEEL_AT, 4.44, 5.36), (second, 4.44, 5.36), (third, 4.44, 5.36)):
        lathe(cage, Matrix.Translation((x_front, axis.y, axis.z)) @ TO_X, [(0.042, 0.0), (0.042, x_back - x_front)], 8)
        for x in (x_front, x_back):
            timber(cage, (x, axis.y, 0.36), (x, axis.y, 3.98), 0.030, 0.075, up=(0, 1, 0))
            lathe(cage, Matrix.Translation((x - 0.035, axis.y, axis.z)) @ TO_X, [(0.06, 0.0), (0.085, 0.01), (0.085, 0.06), (0.06, 0.07)], 8)
    parts["Cage"] = (cage, Vector(), iron)

    trestles, bearings = bmesh.new(), bmesh.new()
    x, z = SHAFT_AT.x, SHAFT_AT.z
    for y in (-3.42, -1.95, -1.24, 1.42, 2.36):
        if y < 0:
            for s in (-1, 1):
                timber(trestles, (x + s * 0.46, y, 0.0), (x + s * 0.12, y, z - 0.10), 0.17, 0.17, up=(0, 1, 0))
            timber(trestles, (x - 0.40, y, 0.62), (x + 0.40, y, 0.62), 0.12, 0.17)
            timber(trestles, (x - 0.30, y, z - 0.17), (x + 0.30, y, z - 0.17), 0.22, 0.20)
        else:
            timber(bearings, (x0, y, z - 0.13), (x1, y, z - 0.13), 0.06, 0.09)
        for s in (-1, 1):
            box(bearings, (x + s * 0.13 - 0.045, y - 0.07, z - 0.08), (x + s * 0.13 + 0.045, y + 0.07, z + 0.09))
        sweep(bearings, [Vector((x + 0.17 * math.cos(a), y, z + 0.06 + 0.10 * math.sin(a))) for a in (math.pi * k / 6 for k in range(7))], rect(0.035, 0.10), Vector((0, 1, 0)))
    for s in (-1, 1):
        timber(trestles, (x + s * 0.44, -3.56, 0.10), (x + s * 0.44, -1.10, 0.10), 0.20, 0.20)
    # Стойка стопора: ось собачки над храповиком
    for y in (RATCHET_AT - 0.17, RATCHET_AT + 0.17):
        timber(trestles, (PAWL_AT.x + 0.02, y, 0.12), (PAWL_AT.x + 0.02, y, PAWL_AT.z + 0.22), 0.12, 0.12, up=(0, 1, 0))
    timber(trestles, (PAWL_AT.x + 0.02, RATCHET_AT - 0.30, PAWL_AT.z + 0.26), (PAWL_AT.x + 0.02, RATCHET_AT + 0.30, PAWL_AT.z + 0.26), 0.16, 0.13)
    for z1 in (0.98, PAWL_AT.z + 0.10):
        timber(trestles, (PAWL_AT.x + 0.02, RATCHET_AT + 0.17, z1), (5.46, RATCHET_AT + 0.17, z1), 0.09, 0.12)
        timber(trestles, (PAWL_AT.x + 0.02, RATCHET_AT - 0.17, z1), (5.46, RATCHET_AT - 0.17, z1), 0.09, 0.12)
    # Брусья под потолком: на них висят блоки обеих цепей
    timber(trestles, (1.25, WEIGHT_DRUM, 6.54), (5.5, WEIGHT_DRUM, 6.54), 0.20, 0.18)
    timber(trestles, (3.7, -3.60, 6.54), (5.5, -3.60, 6.54), 0.20, 0.18)
    lathe(bearings, Matrix.Translation((PAWL_AT.x, RATCHET_AT - 0.27, PAWL_AT.z)) @ TO_Y, [(0.032, 0.0), (0.032, 0.54)], 8)
    parts["Trestles"] = (trestles, Vector(), oak)
    parts["Bearings"] = (bearings, Vector(), iron)


def build_trap(collection, m):
    """Откидной трап. Петля — в начале координат, поднятый лежит горизонтально вдоль +X. Перила со стороны зала (+Y)."""
    oak, iron = bmesh.new(), bmesh.new()
    rng = random.Random(17)
    half, length = (INNER - STAIR) / 2, TRAP_LENGTH
    count = 25
    for i in range(count):
        x = length * (i + 0.5) / count
        board(oak, (x, -half + rng.uniform(0, 0.02), -0.035), (x, half - rng.uniform(0, 0.02), -0.035), length / count - 0.014, 0.07)
    for i in range(20):
        x = 0.30 + (length - 0.6) * i / 19
        timber(oak, (x, -half + 0.12, 0.018), (x, half - 0.20, 0.018), 0.055, 0.045)
    for y in (-half + 0.16, half - 0.16):
        timber(oak, (0.02, y, -0.19), (length - 0.04, y, -0.19), 0.17, 0.24)
    rail = lambda u, w, t: Vector((u, half - 0.09 + t, w))
    oak_rail(oak, iron, 0.25, length - 0.75, rail, 0.92, 31)
    for y in (-half + 0.16, half - 0.16):
        sweep(iron, [Vector((-0.02, y, -0.02)), Vector((0.55, y, 0.006)), Vector((1.25, y, 0.006))], rect(0.10, 0.016), Vector((0, 0, 1)), taper=0.5)
        lathe(iron, Matrix.Translation((0, y - 0.09, -0.02)) @ TO_Y, [(0.045, 0.0), (0.045, 0.18)], 8)
    timber(iron, (length - 0.02, -half, -0.05), (length - 0.02, half, -0.05), 0.03, 0.17)
    # Проушина, за которую держит цепь: у внутреннего края, под перилами
    at = Vector((length - 0.17, half - 0.05, 0.03))
    box(iron, at + Vector((-0.10, -0.05, -0.24)), at + Vector((0.10, 0.02, 0.02)))
    hoop(iron, Matrix.Translation(at + UP * 0.07) @ TO_Y, [(0.066 + 0.018 * math.cos(b), 0.018 * math.sin(b)) for b in (math.tau * k / 6 for k in range(6))], 12)
    finish(collection, "Oak", oak, [m["OAK"]])
    close(iron)
    finish(collection, "Iron", iron, [m["IRON"]])


def build_sheave(collection, m):
    """Блок под балкой: ось колеса — в начале координат, колесо в плоскости XZ. Серьга поднимается к балке на 0.32 м."""
    cheeks, wheel = bmesh.new(), bmesh.new()
    lathe(wheel, Matrix.Translation((0, -0.045, 0)) @ TO_Y, [(0.05, 0.0), (0.19, 0.0), (0.155, 0.030), (0.155, 0.060), (0.19, 0.090), (0.05, 0.090)], 16)
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        lathe(wheel, Matrix.Translation((0.10 * math.cos(a), -0.055, 0.10 * math.sin(a))) @ TO_Y, [(0.022, 0.0), (0.022, 0.11)], 6)
    for s in (-1, 1):
        sweep(cheeks, [Vector((0, s * 0.075, -0.09)), Vector((0, s * 0.075, 0.24)), Vector((0, s * 0.02, 0.31))], rect(0.022, 0.09), Vector((1, 0, 0)))
    lathe(cheeks, Matrix.Translation((0, -0.12, 0)) @ TO_Y, [(0.026, 0.0), (0.026, 0.24)], 8)
    box(cheeks, (-0.16, -0.10, 0.29), (0.16, 0.10, 0.33))
    for bm in (cheeks, wheel):
        close(bm)
    finish(collection, "Cheeks", cheeks, [m["IRON"]])
    finish(collection, "Wheel", wheel, [m["IRON"]])


if __name__ == "__main__":
    forge.clear()
    M = plan.materials()
    for step, (name, build) in enumerate({"act4_clockwork": build_clockwork, "act4_trap": build_trap, "act4_sheave": build_sheave}.items()):
        collection = forge.new_collection(name)
        build(collection, M)
        counts = forge.export(collection, ROOT / f"game/assets/models/{name}.glb")
        print("BUILT", name, sum(counts.values()), counts)
        for obj in collection.objects:
            obj.name = f"{name}.{obj.name}"
            obj.location.y += step * 12.0
    two, three, _ = mesh_phases()
    print("AXES", [round(v, 3) for v in (*two, *three)], "TRAP", round(TRAP_LENGTH, 3), "LOWERED", round(math.degrees(math.asin(FLIGHT / TRAP_LENGTH)), 3), "PITCH", round(radius(TEETH[0]) + radius(TEETH[1]), 3))
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/act4_mechanism.blend"))
