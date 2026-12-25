"""«Яма Сомневающихся» в полу Крипты: колодец грубой кладки, кованая напольная решётка, разбитый фонарь и останки.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_crypt_pit.py
Сохраняет assets_raw/models/crypt_pit.blend и game/assets/models/: crypt_pit.glb, crypt_pit_grate.glb, crypt_pit_lantern.glb, crypt_pit_relics.glb.
Ноль — середина проёма на уровне пола. В Godot Z = -Y: север ямы (к лебёдке) — это +Y здесь.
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
from forge import circle, hoop, lathe, rect, sweep
from gothic import Arch, add_face, bar, finish, grid, stone_block
from skull import skull

ROOT = TOOLS.parents[1]
UP = Vector((0, 0, 1))

HALF, DEPTH = 1.0, 2.2      # проём 2 × 2 м, дно на 2.2 м ниже пола
RIM = 1.25                  # обвязка из тёсаного камня: целиком под плитами пола, их кромка 10 см и есть край проёма
SLAB = 0.10                 # толщина плит пола у проёма. Рисунок швов у пола общий, привязан к миру и доходит до самой решётки
RIM_DEPTH = 0.30
BAR_STEP = 0.25             # между прутьями видно дно

# Стороны колодца: точка стены по (u вдоль, w вверх, t внутрь ямы)
SIDES = {
    "north": lambda u, w, t: Vector((u, HALF - t, w)),
    "south": lambda u, w, t: Vector((-u, -HALF + t, w)),
    "east": lambda u, w, t: Vector((HALF - t, -u, w)),
    "west": lambda u, w, t: Vector((-HALF + t, u, w)),
}


# ---------------------------------------------------------------- колодец
def hewn(bm, place, u0, u1, w0, w1, face, rng, mat=0):
    """Грубо отёсанный камень стены: выпуклое лицо со сбитыми углами, бока уходят в шов."""
    joint, chip = 0.010, 0.028
    outer = [(u0 + joint, w0 + joint), (u1 - joint, w0 + joint), (u1 - joint, w1 - joint), (u0 + joint, w1 - joint)]
    middle = ((u0 + u1) / 2, (w0 + w1) / 2)
    front = place(0, 0, 1) - place(0, 0, 0)
    inner = []
    for u, w in outer:
        inner.append((u + math.copysign(chip * rng.uniform(0.5, 1.5), middle[0] - u), w + math.copysign(chip * rng.uniform(0.5, 1.5), middle[1] - w), face + rng.uniform(-0.012, 0.012)))
    grid(bm, [[place(u, w, -0.06) for u, w in outer], [place(u, w, face - 0.022) for u, w in outer], [place(*p) for p in inner]], mat,
         lambda c: front + (c - place(*middle, -0.05)), closed=True, smooth=False)
    add_face(bm, [place(*p) for p in inner], front, mat)


def build_pit(collection):
    rng = random.Random(17)
    walls, rim, floor = bmesh.new(), bmesh.new(), bmesh.new()
    for place in SIDES.values():
        front = place(0, 0, 1) - place(0, 0, 0)
        # Раствор за камнями: щелей в пустоту нет
        add_face(walls, [place(u, w, -0.05) for u, w in ((-HALF - 0.06, -DEPTH - 0.05), (HALF + 0.06, -DEPTH - 0.05), (HALF + 0.06, -RIM_DEPTH + 0.02), (-HALF - 0.06, -RIM_DEPTH + 0.02))], front, 1)
        w = -DEPTH
        for course in range(6):
            top = -RIM_DEPTH if course == 5 else w + (-RIM_DEPTH - w) / (6 - course) * rng.uniform(0.86, 1.14)
            edges, u = [-HALF], -HALF
            while HALF - u > 0.62:
                u += rng.uniform(0.34, 0.60)
                edges.append(u)
            edges.append(HALF)
            for a, b in zip(edges, edges[1:]):
                hewn(walls, place, a, b, w, top, rng.uniform(-0.018, 0.022), rng)
            w = top
        # Обвязка под плитами пола: выкружка к стенке. Своих плит сверху у неё нет, иначе её стыки спорят со швами пола
        cuts = [-RIM, -0.48 + rng.uniform(-0.1, 0.1), 0.30 + rng.uniform(-0.1, 0.1), RIM]
        for number, (a, b) in enumerate(zip(cuts, cuts[1:])):
            joint_a, joint_b = (0.0 if number == 0 else 0.007), (0.0 if number == 2 else 0.007)  # на углах плиты сходятся в ус
            profile = [(-0.25, -SLAB), (0.0, -SLAB), (-0.035, -0.14), (-0.035, -0.20), (0.03, -0.26), (0.03, -RIM_DEPTH)]
            ends = []
            for u, joint in ((a, joint_a), (b, -joint_b)):
                ends.append([place((math.copysign(HALF - t, u) if abs(u) == RIM else u + joint), w, t) for t, w in profile])
            grid(rim, ends, 0, lambda c, f=front: f + UP, smooth=False)
    # Дно: битые плиты на разной высоте, между ними земля
    add_face(floor, [Vector((x, y, -DEPTH - 0.03)) for x, y in ((-1.06, -1.06), (1.06, -1.06), (1.06, 1.06), (-1.06, 1.06))], UP, 1)
    xs = [-1.02, -0.36, 0.38, 1.02]
    ys = [-1.02, -0.52, 0.10, 1.02]
    for x0, x1 in zip(xs, xs[1:]):
        for y0, y1 in zip(ys, ys[1:]):
            slope = Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))
            lift = -DEPTH + rng.uniform(-0.012, 0.012)
            corners = [(x0 + 0.014, y0 + 0.014), (x1 - 0.014, y0 + 0.014), (x1 - 0.014, y1 - 0.014), (x0 + 0.014, y1 - 0.014)]
            top = [Vector((x + rng.uniform(-0.012, 0.012), y + rng.uniform(-0.012, 0.012), lift + slope.x * (x - (x0 + x1) / 2) + slope.y * (y - (y0 + y1) / 2))) for x, y in corners]
            add_face(floor, top, UP, 0)
            for k in range(4):
                p, q = top[k], top[(k + 1) % 4]
                out = (p + q) / 2 - sum(top, Vector()) / 4
                add_face(floor, [p, q, q - UP * 0.05, p - UP * 0.05], Vector((out.x, out.y, 0)), 0)
    # Выпавшие из кладки камни в юго-западном углу
    for spot, size in (((-0.72, -0.70, 0.07), (0.30, 0.22, 0.17)), ((-0.48, -0.84, 0.05), (0.17, 0.14, 0.11))):
        stone_block(floor, Matrix.Translation(Vector(spot) - UP * DEPTH) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(0.12, 4, "X"), size, rng)
    finish(collection, "PitWalls", walls, [PIT, VOID])
    finish(collection, "PitRim", rim, [MOULD])
    finish(collection, "PitFloor", floor, [PIT, VOID])


# ---------------------------------------------------------------- решётка
def build_grate(collection):
    """Напольная решётка вровень с полом: семь прутьев вдоль Y, две поперечины, у рамы стрельчатые арочки между прутьями."""
    rng = random.Random(5)
    bars, knots = bmesh.new(), bmesh.new()
    edge = HALF - 0.032
    frame = [Vector((x, y, -0.030)) for x, y in ((-edge, -edge), (edge, -edge), (edge, edge), (-edge, edge))]
    sweep(bars, frame, rect(0.062, 0.056), UP, closed=True)
    lines = [BAR_STEP * k for k in range(-3, 4)]
    for number, x in enumerate(lines):
        # Прутья чуть гуляют: ковали вручную. Вверх ни один не выступает, об него спотыкались бы
        rod = [Vector((x + 0.005 * math.sin(k * 1.9 + number * 2.3), -edge + 2 * edge * k / 8, -0.024 - rng.uniform(0.0, 0.004))) for k in range(9)]
        if number == 4:
            # Снизу его тянули на себя
            rod = [p + Vector((0.030, 0, -0.045)) * math.sin(math.pi * min(k / 6, 1.0)) ** 2 for k, p in enumerate(rod)]
        sweep(bars, rod, circle(0.021, 10), Vector((1, 0, 0)), smooth=True)
    for y in (-0.5, 0.5):
        sweep(bars, [Vector((-edge + 2 * edge * k / 6, y, -0.058)) for k in range(7)], circle(0.018, 10), Vector((0, 1, 0)), smooth=True)
        for number, x in enumerate(lines):
            if number == 4:
                continue
            lathe(knots, Matrix.Translation((x, y, -0.040)) @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "Z"), [(0.026, -0.044), (0.040, -0.030), (0.040, 0.020), (0.028, 0.032)], 8, False)
    # Стрельчатые арочки у северного и южного краёв
    arch = Arch(BAR_STEP / 2 - 0.012, 0.17, 0.0, 4)
    for sy in (-1, 1):
        for k in range(-4, 4):
            if k == -4 or k == 3:
                continue
            middle = (k + 0.5) * BAR_STEP
            sweep(bars, [Vector((middle + u, sy * (edge - 0.02 - w), -0.026)) for u, w in arch.curve()], rect(0.016, 0.026), UP)
    # Лапы, которыми рама держится в камне
    for angle in range(4):
        turn = Matrix.Rotation(math.pi / 2 * angle, 4, "Z")
        for u in (-0.62, 0.62):
            lathe(knots, turn @ Matrix.Translation((u, edge, -0.004)), [(0.030, -0.03), (0.030, -0.002), (0.016, 0.004)], 8, False)
    for name, bm in (("GrateBars", bars), ("GrateKnots", knots)):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        finish(collection, name, bm, [GRATE])
    build_fetters(collection)


def plate(bm, outline, z0, z1, chamfer=0.0):
    """Кованая пластина по выпуклому контуру (x, y): дна нет, оно лежит на камне. chamfer — сбитая кромка сверху."""
    center = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    rings = []
    for z, inset in ((z0, 0.0), (z1, chamfer)):
        rings.append([bm.verts.new((*(Vector(p) - (Vector(p) - center).normalized() * inset), z)) for p in outline])
    for p, q in zip(rings, rings[1:]):
        for k in range(len(outline)):
            j = (k + 1) % len(outline)
            bm.faces.new((p[k], p[j], q[j], q[k]))
    bm.faces.new(rings[-1])


def rivet(bm, x, y, z, radius=0.013):
    plate(bm, [(x + px, y + py) for px, py in circle(radius, 5)], z - 0.002, z + 0.009, radius * 0.45)


def build_fetters(collection):
    """Чем решётка заперта снаружи: на севере две петли, вбитые в камень, на юге задвижка с заклёпанным замком и штырём.
    Только вид: взаимодействия и коллайдера нет, над полом железо выступает не выше 5 см."""
    bm = bmesh.new()
    edge = HALF - 0.032
    for x in (-0.56, 0.56):
        # Полоса петли сужается к острию, под её шарниром рама решётки
        plate(bm, [(x - 0.040, 1.012), (x + 0.040, 1.012), (x + 0.034, 1.20), (x + 0.050, 1.25), (x, 1.36), (x - 0.050, 1.25), (x - 0.034, 1.20)], -0.004, 0.014, 0.006)
        plate(bm, [(x - 0.036, edge - 0.15), (x + 0.036, edge - 0.15), (x + 0.036, edge + 0.02), (x - 0.036, edge + 0.02)], -0.010, 0.008)
        lathe(bm, Matrix.Translation((x - 0.062, 1.000, 0.010)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), [(0.024, 0.0), (0.024, 0.124)], 10)
        for y in (1.075, 1.225):
            rivet(bm, x, y, 0.014)
    # Плита замка на камне, задвижка сквозь две проушины: одна на раме, вторая на плите
    plate(bm, [(-0.115, -1.30), (0.115, -1.30), (0.115, -1.05), (-0.115, -1.05)], -0.004, 0.010, 0.006)
    for x in (-0.095, 0.095):
        for y in (-1.28, -1.07):
            rivet(bm, x, y, 0.010, 0.011)
    lathe(bm, Matrix.Translation((-0.045, -1.16, 0.026)) @ Matrix.Rotation(-math.pi / 2, 4, "X"), [(0.017, 0.0), (0.017, 0.37)], 10)
    for y in (-0.968, -1.085):
        loop = [Vector((-0.045 + dx, y, z)) for dx, z in ((-0.030, -0.006), (-0.026, 0.034), (0.0, 0.050), (0.026, 0.034), (0.030, -0.006))]
        sweep(bm, loop, rect(0.010, 0.034), Vector((0, 1, 0)))
    # Замок-короб поперёк конца задвижки, проржавел насквозь; штырь вбит сверху, шляпка расплющена
    plate(bm, [(-0.090, -1.27), (0.070, -1.27), (0.085, -1.21), (0.070, -1.15), (-0.090, -1.15)], 0.006, 0.050, 0.012)
    lathe(bm, Matrix.Translation((0.028, -1.21, 0.046)) @ Matrix.Rotation(0.12, 4, "X"), [(0.012, -0.004), (0.021, 0.008), (0.017, 0.016)], 8, False)
    for x, y in ((-0.070, -1.25), (-0.070, -1.17)):
        rivet(bm, x, y, 0.049, 0.010)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, "GrateFetters", bm, [GRATE])


# ---------------------------------------------------------------- разбитый фонарь
def build_lantern(collection):
    """Готический фонарь без огня: шатёр сбит набок, двух стоек нет, одна выгнута. Ноль — середина клетки, верх по Z."""
    bm = bmesh.new()
    lathe(bm, Matrix.Translation((0, 0, -0.15)), [(0.012, -0.075), (0.050, -0.045), (0.098, -0.015), (0.102, 0.006), (0.084, 0.012)], 6, False)
    lathe(bm, Matrix.Translation((0, 0, -0.14)), [(0.034, 0.0), (0.030, 0.022), (0.013, 0.024), (0.011, 0.045)], 8, False)
    roof = Matrix.Translation((0.020, -0.012, 0.055)) @ Matrix.Rotation(0.30, 4, "Y") @ Matrix.Rotation(0.14, 4, "X")
    lathe(bm, roof, [(0.096, -0.006), (0.104, 0.004), (0.100, 0.016), (0.062, 0.050), (0.026, 0.100), (0.012, 0.135), (0.020, 0.142), (0.006, 0.165)], 6, False)
    for k in range(6):
        a = math.tau * k / 6
        foot = Vector((0.084 * math.cos(a), 0.084 * math.sin(a), -0.146))
        head = roof @ Vector((0.088 * math.cos(a), 0.088 * math.sin(a), 0.0))
        lathe(bm, roof @ Matrix.Translation((0.098 * math.cos(a), 0.098 * math.sin(a), 0.006)), [(0.010, 0.0), (0.012, 0.014), (0.002, 0.042)], 4, False)
        if k == 1:
            continue
        points = [foot.lerp(head, t / 4) for t in range(5)]
        if k == 2:
            points = [foot, foot + Vector((-0.02, 0.05, 0.05)), foot + Vector((-0.05, 0.085, 0.075))]
        elif k == 4:
            points = [p + Vector((0.0, -0.045, 0.0)) * math.sin(math.pi * t / 4) for t, p in enumerate(points)]
        side = Vector((math.cos(a), math.sin(a), 0.0))
        sweep(bm, points, circle(0.0085, 8), side, smooth=True)
    ring = [Vector((0.030 * math.cos(b), 0.0, 0.190 + 0.030 * math.sin(b))) for b in (math.tau * k / 10 for k in range(10))]
    sweep(bm, [roof @ p for p in ring], circle(0.006, 8), (roof.to_3x3() @ Vector((0, 1, 0))).normalized(), closed=True, smooth=True)
    # Сорванная створка висит на одной петле
    leaf = Matrix.Translation((0.090, 0.030, -0.075)) @ Matrix.Rotation(0.55, 4, "X") @ Matrix.Rotation(0.4, 4, "Z")
    outline = [(-0.040, -0.065), (0.040, -0.065), (0.040, 0.030), (0.0, 0.080), (-0.040, 0.030)]
    front, back = ([bm.verts.new(leaf @ Vector((t, u, w))) for u, w in outline] for t in (0.004, -0.004))
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for k in range(5):
        j = (k + 1) % 5
        bm.faces.new((front[j], front[k], back[k], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, "BrokenLantern", bm, [IRON])


# ---------------------------------------------------------------- останки
def ribbon(bm, points, widths, thick, side):
    """Полоса ткани с толщиной. side — направление ширины, общее для всей полосы или своё у каждой точки."""
    rings = []
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        across = side[i] if isinstance(side, list) else side
        across = (across - tangent * across.dot(tangent)).normalized()
        normal = tangent.cross(across)
        w = widths[i] if isinstance(widths, list) else widths
        rings.append([bm.verts.new(point + across * (w * a) + normal * (thick * b)) for a, b in ((-1, 0), (-0.35, 0.9), (0.35, 0.7), (1, 0), (0.35, -0.9), (-0.35, -0.7))])
    for p, q in zip(rings, rings[1:]):
        for k in range(6):
            bm.faces.new((p[k], p[(k + 1) % 6], q[(k + 1) % 6], q[k])).smooth = True
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])


def knot(bm, spot, axis, rng, size=0.040):
    """Узел: сплющенный ком и два рваных хвоста."""
    turn = Matrix.Translation(spot) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
    lathe(bm, turn, [(0.45 * size, -1.0 * size), (0.95 * size, -0.45 * size), (size, 0.25 * size), (0.5 * size, size)], 7)
    for sign in (-1, 1):
        out = (turn.to_3x3() @ Vector((sign, rng.uniform(-0.5, 0.5), 0))).normalized()
        tail = [spot + out * (0.02 + 0.042 * k) - UP * (0.022 * k * k) for k in range(4)]
        ribbon(bm, tail, [0.014, 0.026, 0.030, 0.012], 0.005, turn.to_3x3() @ Vector((0, 0, 1)))


def wall_ring(bm, place, u, w):
    """Скоба в кладке и кольцо под ней. Возвращает нижнюю точку кольца."""
    out = place(0, 0, 1) - place(0, 0, 0)
    along = place(1, 0, 0) - place(0, 0, 0)
    lathe(bm, Matrix.Translation(place(u, w, 0.0)) @ out.to_track_quat("Z", "Y").to_matrix().to_4x4(), [(0.052, -0.04), (0.052, 0.026), (0.030, 0.036), (0.018, 0.060)], 8, False)
    center = place(u, w - 0.055, 0.052)
    sweep(bm, [center + along * (0.062 * math.cos(a)) + UP * (0.062 * math.sin(a)) for a in (math.tau * k / 14 for k in range(14))], circle(0.0105, 8), out, closed=True, smooth=True)
    return center - UP * 0.062


def chain(bm, start, along, out, count):
    """Свисающие звенья через одно развёрнуты. Последнее разогнуто: цепь порвали."""
    for k in range(count):
        center = start - UP * (0.024 + 0.066 * k)
        side, normal = (out, along) if k % 2 == 0 else (along, out)
        steps = 8
        points = [center + side * (0.024 * math.cos(a)) + UP * (0.044 * math.sin(a)) for a in (math.tau * i / steps + math.pi / 2 for i in range(steps))]
        if k == count - 1:
            points = points[:6]
            points[-1] += side * 0.045 - UP * 0.02
            sweep(bm, points, circle(0.0080, 8), normal, smooth=True)
        else:
            sweep(bm, points, circle(0.0080, 8), normal, closed=True, smooth=True)


def gaping_skull(bm, matrix, triangles=320):
    """Череп с залитыми тушью глазницами и носом: с двух метров сквозь решётку одного рельефа не видно."""
    skull(bm, matrix, triangles)
    for x, z, width, height in ((0.030, 0.092, 0.021, 0.020), (-0.030, 0.092, 0.021, 0.020), (0.0, 0.060, 0.010, 0.016)):
        first = len(bm.faces)
        lathe(bm, matrix @ Matrix.Translation((x, -0.082, z)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Diagonal((width, height, 1.0, 1.0)), [(0.4, -0.012), (1.0, -0.004), (1.0, 0.0), (0.5, 0.003)], 8)
        bm.faces.ensure_lookup_table()
        for face in bm.faces[first:]:
            face.material_index = 1


def long_bone(bm, start, direction, length, radius):
    axis = direction.normalized()
    profile = [(0.6, 0.0), (1.9, 0.03), (1.7, 0.09), (1.0, 0.17), (0.9, 0.5), (1.0, 0.83), (1.8, 0.91), (1.9, 0.97), (0.6, 1.0)]
    lathe(bm, Matrix.Translation(start) @ axis.to_track_quat("Z", "Y").to_matrix().to_4x4(), [(radius * r, length * z) for r, z in profile], 7)


def build_relics(collection):
    rng = random.Random(29)
    irons, rope, rags, bone = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    bottom = -DEPTH

    # Верёвка из сорванных повязок: от дна до кольца на северной стене. До решётки ей не хватило 0.9 м
    north = SIDES["north"]
    hook = wall_ring(irons, north, -0.40, -0.90)
    path = [hook + Vector((0.012 * math.sin(k * 1.3), -0.012 - 0.010 * k, -0.118 * k)) for k in range(11)]
    path[-1].z = bottom + 0.055
    path += [Vector((-0.33, 0.72, bottom + 0.030)), Vector((-0.20, 0.64, bottom + 0.026)), Vector((-0.06, 0.66, bottom + 0.026)), Vector((0.05, 0.75, bottom + 0.026)), Vector((0.02, 0.86, bottom + 0.028))]
    twist = [Vector((math.cos(k * 0.75), math.sin(k * 0.75) * 0.6, 0.0)) if k < 11 else Vector((0.3, 0.2, 1.0)) for k in range(len(path))]
    ribbon(rope, path, [0.044 + 0.012 * math.sin(k * 2.1) for k in range(len(path))], 0.018, twist)
    for k in (0, 2, 4, 7, 9, 12, 14):
        axis = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
        knot(rope, path[k] + (UP * 0.012 if k > 10 else Vector()), axis, rng, 0.058 if k else 0.064)

    # Кольца с обрывками цепей: восточная и западная стены
    for name, u, w, count in (("east", 0.30, -1.02, 7), ("west", -0.18, -0.78, 5)):
        place = SIDES[name]
        chain(irons, wall_ring(irons, place, u, w), place(1, 0, 0) - place(0, 0, 0), place(0, 0, 1) - place(0, 0, 0), count)

    # Тот, кто вязал: череп, рёбра и кости руки под верёвкой
    # Черепа запрокинуты к решётке: сверху видны глазницы, а не гладкое темя
    gaping_skull(bone, Matrix.Translation((-0.56, 0.40, bottom + 0.085)) @ Matrix.Rotation(0.35, 4, "Z") @ Matrix.Rotation(-1.05, 4, "X") @ Matrix.Scale(1.25, 4))
    spine = Vector((-0.70, 0.10, bottom + 0.035))
    for k in range(5):
        root = spine + Vector((0.050 * k, -0.082 * k, 0.0))
        reach = 0.20 - 0.014 * abs(k - 2)
        outward = Vector((0.80, 0.60, 0.0))
        points = [root + outward * (reach * (1 - math.cos(a))) + UP * (0.135 * math.sin(a)) for a in (math.pi * 0.86 * i / 6 for i in range(7))]
        sweep(bone, points, rect(0.016, 0.030), Vector((-0.60, 0.80, 0.0)), taper=0.55, smooth=True)
    for k in range(6):
        lathe(bone, Matrix.Translation(spine + Vector((0.050 * k - 0.018, -0.082 * k + 0.03, -0.010))) @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X"), [(0.022, -0.024), (0.036, -0.010), (0.036, 0.012), (0.022, 0.026)], 6)
    long_bone(bone, Vector((-0.30, 0.34, bottom + 0.022)), Vector((0.30, 0.16, 0.0)), 0.36, 0.017)
    # Второй — у южной стены
    gaping_skull(bone, Matrix.Translation((0.30, -0.62, bottom + 0.085)) @ Matrix.Rotation(-0.75, 4, "Z") @ Matrix.Rotation(-0.95, 4, "X") @ Matrix.Scale(1.2, 4))
    long_bone(bone, Vector((0.02, -0.62, bottom + 0.024)), Vector((-0.28, 0.10, 0.0)), 0.38, 0.017)

    # Повязки, которые не успели связать
    for start, heading, length in ((Vector((0.16, 0.20, bottom + 0.016)), 0.5, 0.46), (Vector((0.52, -0.42, bottom + 0.016)), 2.4, 0.34)):
        points = [start]
        for k in range(6):
            angle = heading + 0.55 * math.sin(k * 1.4)
            points.append(points[-1] + Vector((math.cos(angle), math.sin(angle), 0.0)) * length / 6 + UP * (0.012 * math.sin(k * 2.2)))
        ribbon(rags, points, [0.020, 0.036, 0.040, 0.034, 0.040, 0.032, 0.012], 0.006, Vector((-math.sin(heading), math.cos(heading), 0.15)))
    for name, bm, materials in (("PitIrons", irons, [IRON]), ("BlindfoldRope", rope, [LINEN]), ("Blindfolds", rags, [LINEN]), ("Bones", bone, [BONE, VOID])):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        finish(collection, name, bm, materials, 60.0)


forge.clear()
PIT, VOID, MOULD, SHADE, IRON, GRATE, LINEN, BONE = (forge.material(n, t) for n, t in (
    ("PitStone", 0.35), ("Void", 0.0), ("Moulding", 0.9), ("StoneShade", 0.15), ("PitIron", 0.4), ("GrateIron", 0.6), ("Linen", 0.85), ("Bone", 0.6)))
report = {}
for name, build in (("crypt_pit", build_pit), ("crypt_pit_grate", build_grate), ("crypt_pit_lantern", build_lantern), ("crypt_pit_relics", build_relics)):
    group = forge.new_collection(name)
    build(group)
    report[name] = forge.export(group, ROOT / f"game/assets/models/{name}.glb")
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/crypt_pit.blend"))
for name, counts in report.items():
    print("BUILT", name, sum(counts.values()), counts)
