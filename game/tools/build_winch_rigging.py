"""Подъёмный механизм решётки: лебёдка с рычагом и барабаном, шкив на каменном кронштейне, горловина в кладке и звено цепи.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender.
Сохраняет assets_raw/models/winch_rigging.blend и экспортирует в game/assets/models/: winch_lever.glb, pulley_bracket.glb,
chain_port.glb, chain_link.glb. Вращающиеся детали — отдельные узлы с началом координат на своей оси.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import (add_empty, add_mesh, block, circle, clear, export, hoop, lathe, material, new_collection, prism, rect, sweep)

# Шаг цепи PITCH повторён в ChainRun.pitch, радиусы хода цепи — в WinchRigging
WIRE = 0.014
LINK_LENGTH, LINK_WIDTH = 0.19, 0.105
PITCH = LINK_LENGTH - 4 * WIRE
AXLE_Z = 1.18
DRUM_CHAIN_RADIUS = 0.13
WHEEL_CHAIN_RADIUS = 0.16
WALL_Y = 0.28

ALONG_X = Matrix.Rotation(math.pi / 2, 4, "Y")
ALONG_Y = Matrix.Rotation(-math.pi / 2, 4, "X")
SIDE_VIEW = Matrix.Rotation(math.pi / 2, 4, "Z")


def link(bm, matrix):
    """Кованое звено: длинная ось Z, плоскость XZ."""
    radius = LINK_WIDTH / 2 - WIRE
    straight = LINK_LENGTH / 2 - WIRE - radius
    path = [Vector((radius * math.cos(a), 0, math.copysign(straight, s) + radius * math.sin(a)))
            for s, start in ((1, 0.0), (-1, math.pi)) for a in (start + math.pi * k / 4 for k in range(5))]
    first = len(bm.verts)
    sweep(bm, path, circle(WIRE, 6), Vector((0, 1, 0)), closed=True, smooth=True)
    bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts[first:])


def side_prism(bm, outline, x0, x1, bevel=0.0):
    """Призма вдоль X по контуру (y, z)."""
    part = bmesh.new()
    prism(part, [(y, z) for y, z in outline], -x1, -x0, bevel)
    bmesh.ops.transform(part, matrix=SIDE_VIEW, verts=part.verts)
    mesh = bpy.data.meshes.new("part")
    part.to_mesh(mesh)
    part.free()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


def lancet(half, base, spring, steps=5):
    """Стрельчатый контур (x, z) снизу справа против часовой стрелки."""
    right = [(2 * half * math.cos(a) - half, spring + 2 * half * math.sin(a)) for a in (math.pi / 3 * k / steps for k in range(steps + 1))]
    return [(half, base)] + right + [(-x, z) for x, z in reversed(right[:-1])] + [(-half, base)]


def build_winch(collection):
    root = add_empty(collection, "WinchRoot")
    bm = bmesh.new()
    block(bm, (0, 0, 0.07), (0.86, 0.72, 0.14), 0.025)
    block(bm, (0, 0, 0.17), (0.76, 0.62, 0.08), 0.030)
    block(bm, (0, 0, 0.50), (0.66, 0.52, 0.62), 0.030)
    block(bm, (0, 0, 0.82), (0.74, 0.60, 0.06), 0.022)
    block(bm, (0, 0, 0.88), (0.84, 0.70, 0.09), 0.018)
    # Глухая аркада на лице и на тыльной стороне
    for side in (-1, 1):
        for x in (-0.15, 0.15):
            path = [Vector((x + u, side * 0.265, z)) for u, z in lancet(0.105, 0.27, 0.56)]
            sweep(bm, path, rect(0.026, 0.030), Vector((0, 1, 0)))
    add_mesh(collection, "WinchPedestal", bm, stone, parent=root)

    bm = bmesh.new()
    cheek = [(y, z) for y, z in lancet(0.17, 0.92, 1.16)]
    for x in (-0.175, 0.175):
        side_prism(bm, cheek, x - 0.018, x + 0.018, 0.006)
        block(bm, (x, 0, 0.94), (0.09, 0.42, 0.035), 0.006)
        for y in (-0.17, 0.17):
            lathe(bm, Matrix.Translation((x, y, 0.955)), [(0.020, 0.0), (0.016, 0.014), (0.004, 0.020)], 6, False)
    # Собачка храповика
    side_prism(bm, [(0.115, 1.455), (0.150, 1.480), (0.205, 1.400), (0.190, 1.300), (0.150, 1.330), (0.160, 1.390)], 0.205, 0.235, 0.004)
    lathe(bm, Matrix.Translation((0.19, 0.145, 1.44)) @ ALONG_X, [(0.016, -0.01), (0.016, 0.06)], 8)
    add_mesh(collection, "WinchMechanism", bm, iron, parent=root)

    bm = bmesh.new()
    lathe(bm, ALONG_X, [(0.034, -0.25), (0.034, -0.15), (0.150, -0.145), (0.150, -0.120), (0.105, -0.115), (0.105, 0.115), (0.150, 0.120),
                        (0.150, 0.145), (0.034, 0.150), (0.034, 0.270)], 12)
    teeth = 12
    gear = []
    for k in range(teeth):
        a = math.tau * k / teeth
        gear += [(0.200 * math.cos(a), 0.200 * math.sin(a)), (0.162 * math.cos(a + 0.10), 0.162 * math.sin(a + 0.10))]
    side_prism(bm, gear, 0.205, 0.235)
    # Витки намотанной цепи
    for row, x in enumerate((-0.075, 0.0, 0.075)):
        for k in range(6):
            a = math.tau * (k + row / 3) / 6
            turn = Matrix.Rotation(-a, 4, "X") @ Matrix.Translation((x, 0, DRUM_CHAIN_RADIUS)) @ Matrix.Rotation(math.pi / 2, 4, "X")
            link(bm, turn @ Matrix.Rotation(math.pi / 2 * (k % 2) + 0.35, 4, "Z"))
    add_mesh(collection, "Drum", bm, iron, (0, 0, AXLE_Z), root)

    pivot = add_empty(collection, "LeverPivot", (-0.245, 0, AXLE_Z), root)
    bm = bmesh.new()
    lathe(bm, ALONG_X, [(0.030, -0.045), (0.062, -0.036), (0.070, 0.0), (0.062, 0.036), (0.030, 0.045)], 10)
    lathe(bm, Matrix.Identity(4), [(0.030, 0.04)] + [(0.026 - 0.008 * k / 14, 0.12 + 0.60 * k / 14) for k in range(15)] + [(0.022, 0.76)], 4, False, 5.0)
    lathe(bm, Matrix.Translation((0, 0, 0.84)), [(0.018, -0.10), (0.040, -0.075), (0.026, -0.050), (0.032, 0.0), (0.040, 0.05), (0.030, 0.085), (0.044, 0.105), (0.006, 0.150)], 10)
    add_mesh(collection, "LeverArm", bm, iron, parent=pivot)


def build_pulley(collection):
    bm = bmesh.new()
    # Плита у стены и профилированный выступ, на котором висит вилка шкива
    block(bm, (0, WALL_Y - 0.035, 0.0), (0.38, 0.13, 0.62), 0.022)
    block(bm, (0, WALL_Y - 0.030, -0.34), (0.28, 0.11, 0.10), 0.022)
    side_prism(bm, [(0.33, 0.26), (0.19, 0.26), (0.12, 0.28), (0.06, 0.33), (-0.06, 0.34), (-0.11, 0.37), (-0.14, 0.40), (-0.14, 0.47), (0.33, 0.58)],
               -0.15, 0.15, 0.012)
    add_mesh(collection, "BracketStone", bm, stone)

    bm = bmesh.new()
    for y in (-0.082, 0.082):
        block(bm, (0, y, 0.165), (0.060, 0.016, 0.42), 0.004)
        lathe(bm, Matrix.Translation((0, y, 0)) @ ALONG_Y, [(0.045, -0.012), (0.045, 0.012)], 10)
    lathe(bm, ALONG_Y, [(0.004, -0.125), (0.026, -0.112), (0.026, 0.110)], 8)
    add_mesh(collection, "BracketFork", bm, iron)

    bm = bmesh.new()
    hoop(bm, ALONG_Y, [(0.185, -0.055), (0.143, -0.022), (0.143, 0.022), (0.185, 0.055), (0.120, 0.050), (0.120, -0.050)], 18, False)
    lathe(bm, ALONG_Y, [(0.044, -0.052), (0.044, 0.052)], 10)
    for k in range(5):
        a = math.tau * k / 5
        out = Vector((math.cos(a), 0, math.sin(a)))
        sweep(bm, [out * 0.035, out * 0.125], rect(0.030, 0.034), Vector((0, 1, 0)), 0.8)
    add_mesh(collection, "Wheel", bm, iron)


def build_port(collection):
    """Горловина: цепь уходит в кладку над решёткой. Начало координат — центр кольца."""
    bm = bmesh.new()
    side_prism(bm, [(0.33, -0.02), (-0.13, -0.02), (-0.13, -0.09), (-0.09, -0.12), (0.02, -0.15), (0.12, -0.21), (0.19, -0.30), (0.33, -0.30)], -0.15, 0.15, 0.012)
    add_mesh(collection, "PortStone", bm, stone)
    bm = bmesh.new()
    hoop(bm, Matrix.Identity(4), [(0.068, -0.03), (0.110, -0.03), (0.102, 0.015), (0.082, 0.035), (0.068, 0.030)], 12)
    add_mesh(collection, "PortCollar", bm, iron)


clear()
stone, iron = material("Stone", 0.7), material("Iron", 0.35)
root_path = Path(ROOT)  # корень репозитория передаёт вызывающий код
triangles = {}
for offset, (name, build) in enumerate((("winch_lever", build_winch), ("pulley_bracket", build_pulley), ("chain_port", build_port), ("chain_link", None))):
    group = new_collection(name)
    if build is not None:
        build(group)
    else:
        bm = bmesh.new()
        link(bm, Matrix.Identity(4))
        add_mesh(group, "ChainLink", bm, iron)
    triangles[name] = export(group, root_path / f"game/assets/models/{name}.glb")
    # В файле Blender детали стоят рядом, а экспортированы каждая из начала координат
    for obj in group.objects:
        if obj.parent is None:
            obj.location.x += offset * 1.2
bpy.ops.wm.save_as_mainfile(filepath=str(root_path / "assets_raw/models/winch_rigging.blend"))
result = {"triangles": triangles, "pitch": PITCH}
