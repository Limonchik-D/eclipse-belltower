"""Обстановка нефа: саркофаг, скамьи, престол, обломки сводов, железная печать, створка Врат и балка колокола.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_props.blend и game/assets/models/: nave_tomb, nave_bench, nave_bench_broken, nave_altar, nave_rubble,
seal_pedestal, seal_chains, seal_rune, gate_leaf, gate_lock, bell_beam, chain_ends (.glb).
Верх +Z, лицо предмета смотрит в -Y (в Godot это +Z). Размеры подогнаны под коллайдеры в сценах.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import block, circle, clear, export, hoop, lathe, material, new_collection, prism, rect, spiral, sweep
from gothic import Arch, add_face, bar, blind_lancet, chamfered, finish, foil_path, shaft, slab


def face_place(center, normal):
    """Место точки (u, w, t) на вертикальной грани: center — середина её низа, normal — куда она смотрит."""
    center, normal = Vector(center), Vector((*normal, 0))
    along = Vector((-normal.y, normal.x, 0))
    return lambda u, w, t: center + along * u + normal * t + Vector((0, 0, w))


def solid(collection, name, bm, materials, sharp_angle=38.0):
    """Меш из замкнутых тел: нормали наружу, гладкие дуги, острые рёбра."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True
    finish(collection, name, bm, materials, sharp_angle)


def box_sides(half_x, half_y):
    """Четыре боковые грани коробки: центр низа, нормаль, половина ширины."""
    return [((0, -half_y, 0), (0, -1), half_x), ((0, half_y, 0), (0, 1), half_x), ((-half_x, 0, 0), (-1, 0), half_y), ((half_x, 0, 0), (1, 0), half_y)]


def corners(half_x, half_y):
    return [(sx * half_x, sy * half_y, math.degrees(math.atan2(sy, sx))) for sx in (-1, 1) for sy in (-1, 1)]


# ---------------------------------------------------------------- саркофаг 2.3 × 1.2 × 1.15
def build_tomb(collection):
    chest, detail, lid = bmesh.new(), bmesh.new(), bmesh.new()
    slab(chest, chamfered(-1.15, 1.15, 0.60, 0.07), [(0.0, 0.0), (0.0, 0.12), (-0.09, 0.26)], 0)
    slab(chest, chamfered(-1.02, 1.02, 0.47, 0.05), [(0.0, 0.24), (0.0, 0.76), (0.12, 0.82), (0.12, 0.865), (0.07, 0.90)], 0, top=False)
    # Борт и тёмное нутро: крышку можно сдвинуть
    rim, hollow = chamfered(-1.09, 1.09, 0.54, 0.05), chamfered(-0.90, 0.90, 0.36, 0.05)
    for k in range(8):
        j = (k + 1) % 8
        add_face(chest, [Vector((*rim[k], 0.90)), Vector((*rim[j], 0.90)), Vector((*hollow[j], 0.90)), Vector((*hollow[k], 0.90))], Vector((0, 0, 1)), 0)
        middle = Vector((-(hollow[k][0] + hollow[j][0]), -(hollow[k][1] + hollow[j][1]), 0))
        add_face(chest, [Vector((*hollow[k], 0.90)), Vector((*hollow[j], 0.90)), Vector((*hollow[j], 0.55)), Vector((*hollow[k], 0.55))], middle, 1)
    add_face(chest, [Vector((*p, 0.55)) for p in hollow], Vector((0, 0, 1)), 1)
    for center, normal, half in box_sides(1.02, 0.47):
        place = face_place(center, normal)
        count = 5 if half > 0.6 else 2
        step = (half * 2 - 0.16) / count
        for i in range(count):
            blind_lancet(detail, (i - (count - 1) / 2) * step, step / 2 - 0.05, 0.32, 0.52, 0.17, place, 0.055, 0.045, steps=4)
    for x, y, angle in corners(1.0, 0.45):
        shaft(detail, x, y, angle, [(0.075, 0.26), (0.075, 0.32), (0.045, 0.37), (0.045, 0.68), (0.08, 0.76), (0.08, 0.80)], 0, 6, 280.0)
    # Крышка двускатная, с выпуклым крестом. Низ врезан в скат борта: в одной плоскости с ним край рябил бы
    outline = chamfered(-1.10, 1.10, 0.55, 0.06)
    slab(lid, outline, [(0.0, 0.885), (0.0, 1.00), (-0.06, 1.03)], 0, top=False)
    top, ridge = [Vector((p[0] - math.copysign(0.06, p[0]), p[1] - math.copysign(0.06, p[1]), 1.03)) for p in outline], 1.13
    a, b = Vector((-0.86, 0, ridge)), Vector((0.86, 0, ridge))
    add_face(lid, [top[0], top[1], b, a], Vector((0, -1, 1)), 0)
    add_face(lid, [top[4], top[5], a, b], Vector((0, 1, 1)), 0)
    add_face(lid, [top[1], top[2], top[3], top[4], b], Vector((1, 0, 1)), 0)
    add_face(lid, [top[5], top[6], top[7], top[0], a], Vector((-1, 0, 1)), 0)
    block(lid, (0.0, 0, 1.125), (1.70, 0.11, 0.07), 0.02)
    block(lid, (0.40, 0, 1.095), (0.11, 0.74, 0.07), 0.02)
    finish(collection, "TombChest", chest, [STONE, SHADE], 15.0)
    finish(collection, "TombDetail", detail, [TRIM, SHADE])
    # Грани плоские: на сглаженных скатах белая кромка рвётся в ползущие крапины
    finish(collection, "TombLid", lid, [TRIM], 8.0)


# ---------------------------------------------------------------- скамья 2.4 × 0.65
BENCH_END = [(-0.30, 0.0), (0.30, 0.0), (0.30, 0.07), (0.25, 0.10), (0.25, 0.62), (0.20, 0.70), (0.13, 0.86), (0.17, 0.93), (0.15, 1.00), (0.08, 1.03), (0.05, 1.12),
             (0.0, 1.05), (-0.02, 0.98), (0.03, 0.92), (0.04, 0.84), (-0.02, 0.70), (-0.14, 0.62), (-0.25, 0.56), (-0.27, 0.48), (-0.25, 0.42), (-0.25, 0.10), (-0.30, 0.07)]


def bench_end(bm, matrix):
    """Боковина с маковкой. Контур в плоскости YZ, толщина вдоль X."""
    front = [bm.verts.new(matrix @ Vector((-0.045, y, z))) for y, z in BENCH_END]
    back = [bm.verts.new(matrix @ Vector((0.045, y, z))) for y, z in BENCH_END]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(front)):
        j = (i + 1) % len(front)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    # Резьба на внешних сторонах: стрельчатая рамка
    arch = Arch(0.15, 0.17, 0.32, 4, base=0.15).curve()
    for side in (-1, 1):
        sweep(bm, [matrix @ Vector((side * 0.05, y - 0.02, z)) for y, z in arch], rect(0.03, 0.03), matrix.to_3x3() @ Vector((1, 0, 0)), closed=True)


def bench_planks(bm, matrix, x0, x1, has_stretcher):
    middle, length = (x0 + x1) / 2, x1 - x0
    parts = [((middle, -0.03, 0.475), (length, 0.44, 0.05)), ((middle, -0.235, 0.42), (length, 0.04, 0.10)), ((middle, 0.17, 0.80), (length, 0.05, 0.10)),
             ((middle, 0.19, 0.58), (length, 0.035, 0.09))]
    if has_stretcher:
        parts.append(((middle, 0.05, 0.12), (length, 0.05, 0.09)))
    for center, size in parts:
        start = len(bm.verts)
        block(bm, center, size, 0.012)
        bm.verts.ensure_lookup_table()
        for vert in bm.verts[start:]:
            vert.co = matrix @ vert.co
    count = max(2, round(length / 0.32))
    for i in range(count):
        x = x0 + length * (i + 0.5) / count
        sweep(bm, [matrix @ Vector((x, 0.18, 0.60)), matrix @ Vector((x, 0.18, 0.77))], rect(0.035, 0.025), matrix.to_3x3() @ Vector((0, 1, 0)))


def build_bench(collection, broken):
    wood = bmesh.new()
    bench_end(wood, Matrix.Translation((-1.14, 0, 0)))
    if not broken:
        bench_end(wood, Matrix.Translation((1.14, 0, 0)))
        bench_planks(wood, Matrix.Identity(4), -1.10, 1.10, True)
        block(wood, (0, 0.0, 0.225), (0.07, 0.36, 0.45), 0.012)
    else:
        # Правая боковина выломана: доски легли концом на пол, она сама упала рядом
        tilt = Matrix.Translation((-1.10, 0, 0.40)) @ Matrix.Rotation(math.radians(11.0), 4, "Y") @ Matrix.Translation((1.10, 0, -0.40))
        bench_planks(wood, tilt, -1.10, 0.78, False)
        bench_end(wood, Matrix.Translation((0.62, 0.02, 0.05)) @ Matrix.Rotation(math.radians(24.0), 4, "Z") @ Matrix.Rotation(math.radians(90.0), 4, "Y"))
    solid(collection, "BrokenBenchWood" if broken else "BenchWood", wood, [OAK])


# ---------------------------------------------------------------- престол 3.2 × 1.35 на подиуме 4.2 × 2.0
def build_altar(collection):
    body, detail, mensa = bmesh.new(), bmesh.new(), bmesh.new()
    slab(body, chamfered(-2.10, 2.10, 1.0, 0.10), [(0.0, 0.0), (0.0, 0.08), (-0.03, 0.11)], 0, bottom=False)
    slab(body, chamfered(-1.86, 1.86, 0.80, 0.08), [(0.0, 0.10), (0.0, 0.19), (-0.03, 0.22)], 0, bottom=False)
    slab(body, chamfered(-1.50, 1.50, 0.58, 0.06), [(0.06, 0.21), (0.06, 0.30), (0.0, 0.36), (0.0, 0.98), (0.05, 1.04), (0.05, 1.08)], 0, bottom=False)
    for center, normal, half in box_sides(1.50, 0.58):
        place = face_place(center, normal)
        count = 5 if half > 1.0 else 2
        step = (half * 2 - 0.20) / count
        for i in range(count):
            blind_lancet(detail, (i - (count - 1) / 2) * step, step / 2 - 0.055, 0.42, 0.68, 0.24, place, 0.075, 0.06, trefoil=True, steps=5)
    for x, y, angle in corners(1.48, 0.56):
        shaft(detail, x, y, angle, [(0.10, 0.36), (0.10, 0.42), (0.06, 0.48), (0.06, 0.88), (0.10, 0.98), (0.10, 1.02)], 0, 6, 280.0)
    # Плита расколота, правая часть осела
    crack = [(0.42, -0.70), (0.30, -0.38), (0.46, -0.12), (0.34, 0.20), (0.50, 0.44), (0.40, 0.70)]
    left = [(-1.62, -0.70), *crack, (-1.62, 0.70)]
    right = [(x + 0.035, y) for x, y in crack[::-1]] + [(1.62, -0.70), (1.62, 0.70)]
    settle = Matrix.Translation((0.4, 0, 1.08)) @ Matrix.Rotation(math.radians(1.6), 4, "Y") @ Matrix.Rotation(math.radians(-2.2), 4, "Z") @ Matrix.Translation((-0.4, 0, -1.08))
    for outline, matrix in ((left, Matrix.Identity(4)), (right, settle)):
        rows = [[mensa.verts.new(matrix @ Vector((x, y, z))) for x, y in outline] for z in (1.08, 1.24)]
        mensa.faces.new(rows[0])
        mensa.faces.new(rows[1])
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            mensa.faces.new((rows[0][i], rows[0][j], rows[1][j], rows[1][i]))
    finish(collection, "AltarBody", body, [STONE])
    finish(collection, "AltarDetail", detail, [TRIM, SHADE])
    solid(collection, "AltarMensa", mensa, [TRIM], 20.0)


# ---------------------------------------------------------------- обломки свода
def build_rubble(collection):
    """Куски нервюр, клинчатые камни и щебень. Расстановка случайная, но одна и та же при каждом запуске."""
    stone, trim = bmesh.new(), bmesh.new()
    dice = random.Random(7)
    turn = lambda: Matrix.Rotation(dice.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(dice.uniform(-0.35, 0.35), 4, "X") @ Matrix.Rotation(dice.uniform(-0.35, 0.35), 4, "Y")
    for x, y, size in ((-0.30, 0.10, 0.44), (0.28, 0.24, 0.36), (0.05, -0.30, 0.30), (-0.55, -0.28, 0.22), (0.60, -0.10, 0.24), (0.34, -0.48, 0.16), (-0.12, 0.52, 0.18), (-0.70, 0.22, 0.14)):
        matrix = Matrix.Translation((x, y, size * 0.30)) @ turn()
        created = bmesh.ops.create_cube(stone, size=1.0, matrix=Matrix.Diagonal((size * dice.uniform(1.0, 1.5), size, size * dice.uniform(0.6, 0.85), 1.0)))
        for vert in created["verts"]:
            vert.co = matrix @ (vert.co * dice.uniform(0.78, 1.12))
        stone.normal_update()
        bmesh.ops.bevel(stone, geom=list({e for v in created["verts"] for e in v.link_edges}), offset=size * 0.07, segments=1, affect="EDGES")
    # Обломки нервюр: профиль ребра свода, сколотый по торцам
    profile = [(-0.20, 0.10), (-0.20, -0.02), (-0.10, -0.17), (0.10, -0.17), (0.20, -0.02), (0.20, 0.10)]
    for x, y, z, length, yaw, roll in ((-0.05, 0.02, 0.36, 0.78, 0.5, 2.5), (0.48, 0.42, 0.17, 0.52, -0.7, 0.3), (-0.52, 0.48, 0.17, 0.42, 2.0, 3.0)):
        matrix = Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(dice.uniform(-0.2, 0.2), 4, "Y") @ Matrix.Rotation(roll, 4, "X")
        rings = [[trim.verts.new(matrix @ Vector((end * length / 2 + dice.uniform(-0.06, 0.06), py, pz))) for py, pz in profile] for end in (-1, 1)]
        trim.faces.new(rings[0])
        trim.faces.new(rings[1])
        for k in range(6):
            trim.faces.new((rings[0][k], rings[0][(k + 1) % 6], rings[1][(k + 1) % 6], rings[1][k]))
    solid(collection, "RubbleStone", stone, [STONE], 25.0)
    solid(collection, "RubbleRibs", trim, [TRIM], 25.0)


# ---------------------------------------------------------------- железная печать
SEAL_FRONT = 0.42      # узел RuneVisuals стоит на этом выносе, высота 1.32
SEAL_HEIGHT = 1.32


def chain(bm, points, size, wire):
    """Цепь из овальных звеньев вдоль ломаной: соседние звенья повёрнуты на 90°."""
    lengths = [(b - a).length for a, b in zip(points, points[1:])]
    count = max(2, round(sum(lengths) / (size * 1.45)))
    for i in range(count):
        s = sum(lengths) * (i + 0.5) / count
        k = 0
        while k < len(lengths) - 1 and s > lengths[k]:
            s -= lengths[k]
            k += 1
        along = (points[k + 1] - points[k]).normalized()
        middle = points[k] + along * s
        outward = Vector((middle.x, middle.y, 0)).normalized() if Vector((middle.x, middle.y)).length > 0.05 else Vector((0, -1, 0))
        outward = (outward - along * outward.dot(along)).normalized()
        side = along.cross(outward)
        across, normal = (side, outward) if i % 2 == 0 else (outward, side)
        ring = [middle + along * size * math.cos(a) + across * size * 0.58 * math.sin(a) for a in (math.tau * j / 8 for j in range(8))]
        sweep(bm, ring, circle(wire, 4), normal, closed=True, smooth=True)


def build_seal_pedestal(collection):
    body, detail = bmesh.new(), bmesh.new()
    square = lambda half, cut: chamfered(-half, half, half, cut)
    slab(body, square(0.62, 0.16), [(0.0, 0.0), (0.0, 0.18), (-0.05, 0.24), (-0.08, 0.24), (-0.10, 0.38), (-0.17, 0.46)], 0, bottom=False)
    slab(body, square(0.36, 0.10), [(0.0, 0.44), (0.0, 1.92)], 0, top=False, bottom=False)
    slab(detail, square(0.36, 0.10), [(0.02, 0.46), (0.05, 0.50), (0.02, 0.56)], 0, top=False, bottom=False)
    slab(detail, square(0.36, 0.10), [(0.0, 1.90), (0.04, 1.94), (0.02, 1.98), (0.09, 2.08), (0.12, 2.10), (0.12, 2.20), (0.06, 2.24)], 0, bottom=False)
    # Навершие: четыре щипца и гранёный шатёр
    apex = Vector((0, 0, 2.62))
    ring = [Vector((x * 0.80, y * 0.80, 2.24)) for x, y in square(0.36, 0.10)]
    for k in range(8):
        middle = (ring[k] + ring[(k + 1) % 8]) / 2
        add_face(detail, [ring[k], ring[(k + 1) % 8], apex], Vector((middle.x, middle.y, 0.3)), 0)
    for center, normal, half in box_sides(0.36, 0.36):
        place = face_place(center, normal)
        bar(detail, [(-0.27, 2.22), (0.0, 2.50), (0.27, 2.22)], 0.07, -0.12, 0.06, place, 0)
        if normal != (0, -1):
            blind_lancet(detail, 0.0, 0.17, 0.72, 1.40, 0.34, place, 0.06, 0.05, trefoil=True, steps=5)
    for x, y, angle in corners(0.33, 0.33):
        shaft(detail, x, y, angle, [(0.075, 0.52), (0.075, 0.58), (0.05, 0.64), (0.05, 1.76), (0.085, 1.88), (0.085, 1.92)], 0, 6, 250.0)
    finish(collection, "SealPedestal", body, [BASALT])
    finish(collection, "SealPedestalDetail", detail, [BASALT, SHADE])


def build_seal_chains(collection):
    iron = bmesh.new()
    # Кованые хомуты вокруг столпа и диск печати на них
    for z in (0.86, 1.78):
        outline = chamfered(-0.425, 0.425, 0.425, 0.13)
        path = [Vector((x, y, z)) for x, y in outline]
        sweep(iron, path, rect(0.035, 0.09), Vector((0, 0, 1)), closed=True)
        for x, y in outline:
            lathe(iron, Matrix.Translation((x * 1.04, y * 1.04, z - 0.03)), [(0.028, 0.0), (0.028, 0.06)], 6)
    facing = Matrix.Translation((0, -SEAL_FRONT + 0.03, SEAL_HEIGHT)) @ Matrix.Rotation(math.radians(90), 4, "X")
    lathe(iron, facing, [(0.32, -0.05), (0.33, -0.02), (0.33, 0.0), (0.29, 0.02), (0.27, 0.005)], 20)
    for k in range(12):
        a = math.tau * k / 12
        lathe(iron, facing @ Matrix.Translation((0.305 * math.cos(a), 0.305 * math.sin(a), 0.0)), [(0.020, 0.0), (0.016, 0.028)], 5)
    # Цепи крест-накрест от хомута к хомуту, поверх диска не идут
    y = -0.475
    for sx in (-1, 1):
        for sz in (-1, 1):
            start = Vector((sx * 0.225, y, SEAL_HEIGHT + sz * 0.225))
            chain(iron, [start, Vector((sx * 0.40, -0.45, SEAL_HEIGHT + sz * 0.44)), Vector((sx * 0.47, 0.0, SEAL_HEIGHT + sz * 0.40)), Vector((sx * 0.40, 0.42, SEAL_HEIGHT + sz * 0.28))], 0.062, 0.014)
    solid(collection, "SealIron", iron, [STEEL])


def build_seal_rune(collection):
    """Руна на диске. Начало координат — центр диска, узел RuneVisuals."""
    rune = bmesh.new()
    ridge = [(-0.030, 0.0), (0.030, 0.0), (0.0, 0.030)]
    normal = Vector((0, -1, 0))
    front = lambda x, z: Vector((x, -0.022, z))
    strokes = [[(0.0, -0.225), (0.0, 0.225)], [(-0.15, 0.11), (0.0, 0.21)], [(0.0, 0.21), (0.15, 0.11)], [(-0.13, -0.15), (0.13, -0.15)], [(-0.10, 0.0), (0.0, 0.10)], [(0.0, 0.10), (0.10, 0.0)],
               [(0.10, 0.0), (0.0, -0.10)], [(0.0, -0.10), (-0.10, 0.0)]]
    for stroke in strokes:
        sweep(rune, [front(x, z) for x, z in stroke], ridge, normal)
    solid(collection, "Rune", rune, [RUNE], 20.0)


# ---------------------------------------------------------------- створка Врат Средокрестия 2.46 × 6.2 × 0.44 вместе с кольцами и накладками
def build_gate_leaf(collection):
    """Начало координат — середина створки, петли у x = -1.23. Правая створка — та же, повёрнутая на 180° вокруг вертикали."""
    plate, frame, detail = bmesh.new(), bmesh.new(), bmesh.new()
    block(plate, (0, 0, 0), (2.42, 0.12, 6.16), 0.0)
    for x, z, w, h in ((-1.15, 0, 0.16, 6.2), (1.15, 0, 0.16, 6.2), (0, 3.02, 2.14, 0.16), (0, -2.98, 2.14, 0.24), (0, 0.98, 2.14, 0.13), (0, -1.06, 2.14, 0.13)):
        block(frame, (x, 0, z), (w, 0.24, h), 0.02)
    for normal in ((0, -1), (0, 1)):
        place = face_place((0, normal[1] * 0.06, 0), normal)
        # Три яруса стрельчатых филёнок с трилистниками, на каждом ярусе по четыре
        for sill, spring, rise in ((-2.80, -1.75, 0.50), (-0.94, 0.28, 0.50), (1.10, 2.30, 0.50)):
            for i in range(4):
                center = (i - 1.5) * 0.535
                arch = Arch(0.225, rise * 0.8, spring, 5, base=sill)
                bar(detail, [(center + u, w) for u, w in arch.curve()], 0.075, -0.01, 0.06, place, 0)
                bar(detail, [(center + u, w) for u, w in foil_path((0.0, spring + 0.03), 0.085, 0.085, [-15, 90, 195], 4, (-90, 270))], 0.045, -0.01, 0.045, place, 0)
        for z in (-1.40, 0.62, 2.62):
            hinge(detail, place, 1.20 * normal[1], z)
        # Заклёпки по раме
        for k in range(15):
            for u in (-1.15, 1.15):
                rivet(detail, place, u, -2.85 + k * 0.41, 0.06)
        # Кольцо на гранёном щитке у притвора
        u = -0.92 * normal[1]
        ring_center = place(u, -1.42, 0.10)
        turn = Matrix.Translation(ring_center) @ Matrix.Rotation(math.radians(90 if normal[1] < 0 else -90), 4, "X")
        lathe(detail, turn, [(0.13, -0.10), (0.13, 0.0), (0.07, 0.035), (0.05, 0.05)], 8)
        sweep(detail, [ring_center + Vector((0.12 * math.sin(a), normal[1] * 0.045, -0.12 + 0.12 * math.cos(a))) for a in (math.tau * k / 12 for k in range(12))],
              circle(0.018, 6), Vector((0, 1, 0)), closed=True, smooth=True)
    solid(collection, "GatePlate", plate, [IRON])
    solid(collection, "GateFrame", frame, [STEEL])
    finish(collection, "GateDetail", detail, [STEEL])


def rivet(bm, place, u, w, t):
    ring = [place(u + 0.032 * x, w + 0.032 * y, t) for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1))]
    front = place(0, 0, 1) - place(0, 0, 0)
    for k in range(4):
        add_face(bm, [ring[k], ring[(k + 1) % 4], place(u, w, t + 0.035)], front, 0)


def hinge(bm, place, u0, z):
    """Жиковина: полоса от петли с завитками. u0 — место петли вдоль грани."""
    direction = 1 if u0 < 0 else -1
    bar(bm, [(u0, z), (u0 + direction * 1.75, z)], 0.13, 0.05, 0.105, place, 0)
    for up in (1, -1):
        curl = spiral((0.0, 0.0), 12 * up, 300 * up, 0.78, 10)
        bar(bm, [(u0 + direction * (1.45 + p.x), z + p.y) for p in curl], 0.055, 0.05, 0.10, place, 0)
        curl = spiral((0.0, 0.0), 50 * up, 260 * up, 0.55, 8)
        bar(bm, [(u0 + direction * (0.55 + p.x), z + p.y) for p in curl], 0.05, 0.05, 0.10, place, 0)


def build_gate_lock(collection):
    lock = bmesh.new()
    shield = [(-0.25, 0.20), (0.0, 0.26), (0.25, 0.20), (0.25, -0.06), (0.15, -0.26), (0.0, -0.37), (-0.15, -0.26), (-0.25, -0.06)]
    prism(lock, shield, -0.09, 0.09, 0.02)
    prism(lock, [(x * 0.72, z * 0.72) for x, z in shield], -0.115, -0.08)
    sweep(lock, [Vector((-0.15, 0, 0.18))] + [Vector((0.15 * -math.cos(math.pi * k / 8), 0, 0.30 + 0.15 * math.sin(math.pi * k / 8))) for k in range(9)] + [Vector((0.15, 0, 0.18))],
          circle(0.036, 8), Vector((0, 1, 0)), smooth=True)
    hole = bmesh.new()
    keyhole = [Vector((0.045 * math.sin(a), -0.118, -0.01 + 0.045 * math.cos(a))) for a in (math.radians(-150 + 300 * k / 8) for k in range(9))] + [Vector((0.045, -0.118, -0.17)), Vector((-0.045, -0.118, -0.17))]
    add_face(hole, keyhole, Vector((0, -1, 0)), 0)
    solid(collection, "Lock", lock, [STEEL])
    finish(collection, "LockKeyhole", hole, [IRON])


# ---------------------------------------------------------------- балка Погребального колокола
def build_bell_beam(collection):
    """Дубовая балка от стены до стены под щекой свода. На ней висят две железные скобы, в их ушках лежат цапфы колокола.
    Начало координат — на оси качания колокола: в сцене у балки и у колокола одно место."""
    wood, iron = bmesh.new(), bmesh.new()
    block(wood, (0, 0, 0.90), (8.90, 0.46, 0.36), 0.04)
    for side in (-1, 1):
        x = side * 3.34
        for y in (-0.255, 0.255):
            block(iron, (x, y, 0.72), (0.18, 0.05, 0.80), 0.01)
            sweep(iron, [Vector((x, y, 0.36)), Vector((x, y * 0.42, 0.12))], rect(0.05, 0.18), Vector((1, 0, 0)))
            lathe(iron, Matrix.Translation((x, y * 1.08, 0.90)) @ Matrix.Rotation(math.radians(90 if y < 0 else -90), 4, "X"), [(0.05, 0.0), (0.035, 0.05)], 6)
        block(iron, (x, 0, 1.105), (0.18, 0.56, 0.05), 0.01)
        axle = Matrix.Rotation(math.radians(90 * side), 4, "Y")
        hoop(iron, Matrix.Translation((x - side * 0.08, 0, 0)) @ axle, [(0.09, 0.0), (0.17, 0.0), (0.17, 0.16), (0.09, 0.16)], 12)
        lathe(iron, Matrix.Translation((side * 3.08, 0, 0)) @ axle, [(0.085, 0.0), (0.085, 0.40), (0.05, 0.44)], 10)
        # Обвязка у стены
        block(iron, (side * 4.18, 0, 0.90), (0.12, 0.52, 0.42), 0.01)
    solid(collection, "BeamOak", wood, [OAK])
    solid(collection, "BeamIron", iron, [IRON])


# ---------------------------------------------------------------- концы висячей цепи
HANGING_CHAIN = 8.6


def build_chain_ends(collection):
    """Розетка с кольцом, на которой цепь висит под сводом, и крюк на нижнем конце. Сами звенья — MultiMesh в HangingChain.tscn."""
    iron = bmesh.new()
    lathe(iron, Matrix.Translation((0, 0, -0.10)), [(0.05, 0.0), (0.12, 0.03), (0.24, 0.09), (0.24, 0.60)], 8)
    for matrix in (Matrix.Translation((0, 0, -0.17)), Matrix.Translation((0, 0, -HANGING_CHAIN))):
        sweep(iron, [matrix @ Vector((0.085 * math.cos(a), 0, 0.085 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))], circle(0.022, 6), Vector((0, 1, 0)), closed=True)
    bend = [Vector((0, 0, -HANGING_CHAIN - 0.07)), Vector((0, 0, -HANGING_CHAIN - 0.26))]
    bend += [Vector((0.14 - 0.14 * math.cos(a), 0, -HANGING_CHAIN - 0.26 - 0.14 * math.sin(a))) for a in (math.radians(25 * k) for k in range(1, 9))]
    sweep(iron, bend, circle(0.030, 8), Vector((0, 1, 0)), taper=0.35, smooth=True)
    solid(collection, "ChainEnds", iron, [IRON])


clear()
STONE, TRIM, SHADE, OAK = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3), material("Oak", 0.4)
IRON, STEEL, BASALT, RUNE = material("Iron", 0.1), material("Steel", 0.5), material("Basalt", 0.15), material("Rune", 1.0)
MODELS = {
    "nave_tomb": build_tomb,
    "nave_bench": lambda c: build_bench(c, False),
    "nave_bench_broken": lambda c: build_bench(c, True),
    "nave_altar": build_altar,
    "nave_rubble": build_rubble,
    "seal_pedestal": build_seal_pedestal,
    "seal_chains": build_seal_chains,
    "seal_rune": build_seal_rune,
    "gate_leaf": build_gate_leaf,
    "gate_lock": build_gate_lock,
    "bell_beam": build_bell_beam,
    "chain_ends": build_chain_ends,
}
result = {}
for index, (name, build) in enumerate(MODELS.items()):
    models = new_collection(name)
    build(models)
    result[name] = export(models, Path(ROOT) / f"game/assets/models/{name}.glb")
    # В .blend предметы стоят в ряд
    for obj in models.objects:
        obj.location.y += index * 4.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_props.blend"))
