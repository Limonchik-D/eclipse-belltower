"""Кованый напольный канделябр: витая стойка, три ножки с завитками, ажурное кольцо-корона и семь потухших свечей.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender. Образец: docs/refs/candelabra_ref.jpg.
Сохраняет assets_raw/models/candelabra.blend и экспортирует game/assets/models/candelabra.glb.
Frame отбрасывает тень, у Detail и Candles она выключена в candelabra.glb.import.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import (add_mesh, bezier, clear, export, hoop, in_plane, lathe, material, new_collection, rect, spiral, sweep)

LEGS = 3
KNOT_Z = 0.47
STEM_TOP = 1.36
STEM_RADIUS = 0.030
STEM_TURNS = 5.0
STEM_STEPS = 44
# Корона: два обруча и стрельчатая аркада между ними
RING_RADIUS = 0.27
RING_LOW, RING_HIGH = 1.50, 1.585
RING_SIDES = 24
ARCADE = 12
CANDLES = 6
CUP_Z = 1.66
CENTER_CUP_Z = 1.80
CANDLE_RADIUS = 0.030
# Свечи оплыли по-разному
CANDLE_HEIGHTS = [0.15, 0.10, 0.17, 0.08, 0.13, 0.11, 0.14]


def at(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def build_frame(bm):
    # Гранёный прут, скрученный вокруг своей оси
    lathe(bm, at(), [(STEM_RADIUS, KNOT_Z + (STEM_TOP - KNOT_Z) * i / STEM_STEPS) for i in range(STEM_STEPS + 1)], 4, False, math.tau * STEM_TURNS)
    for z in (KNOT_Z, STEM_TOP):
        lathe(bm, at(z=z), [(0.030, -0.045), (0.046, -0.030), (0.036, -0.012), (0.050, 0.0), (0.036, 0.012), (0.046, 0.030), (0.030, 0.045)], 10)
    lathe(bm, at(), [(0.018, STEM_TOP), (0.018, CENTER_CUP_Z - 0.04)], 8)
    bar = rect(0.026, 0.020)
    for i in range(LEGS):
        angle = math.tau * i / LEGS + math.pi / 2
        # Ножка: дуга от узла к острому колену, от него — дуга внутрь и завиток на полу
        knee = bezier((0.025, KNOT_Z - 0.02), (0.045, 0.36), (0.12, 0.345), (0.215, 0.375), 7)
        shin = bezier((0.215, 0.375), (0.135, 0.30), (0.125, 0.13), (0.215, 0.040), 8)
        foot = spiral((0.215, 0.040), -38.0, 400.0, 0.36, 15, 1.25)
        for path, taper in ((knee, 1.0), (shin + foot[1:], 0.75)):
            points, normal = in_plane(path, angle)
            sweep(bm, points, bar, normal, taper)
    for z in (RING_LOW, RING_HIGH):
        hoop(bm, at(z=z), [(RING_RADIUS - 0.012, -0.010), (RING_RADIUS + 0.012, -0.010), (RING_RADIUS + 0.012, 0.010), (RING_RADIUS - 0.012, 0.010)], RING_SIDES)
    for i in range(CANDLES):
        # Подкос от узла к обручу с изломом, как на образце
        points, normal = in_plane(bezier((0.035, STEM_TOP + 0.015), (0.11, STEM_TOP + 0.01), (0.12, 1.42), (0.150, 1.445), 5)
                                  + bezier((0.150, 1.445), (0.185, 1.43), (0.25, 1.44), (RING_RADIUS, RING_LOW), 5)[1:], math.tau * i / CANDLES)
        sweep(bm, points, rect(0.018, 0.016), normal)


def build_cup(bm, x, y, z):
    """Чашка и четыре лепестка, которые держат свечу."""
    lathe(bm, at(x, y, z), [(0.016, -0.040), (0.020, -0.012), (0.044, -0.004), (0.050, 0.012), (0.040, 0.018)], 8)
    for k in range(4):
        petal = [(0.042, 0.010), (0.043, 0.050), (0.045, 0.085), (0.062, 0.115)]
        points, normal = in_plane(petal, math.tau * (k + 0.5) / 4)
        sweep(bm, [p + Vector((x, y, z)) for p in points], rect(0.006, 0.020), normal, 0.45)


def build_detail(bm):
    # Рожки над узлом ножек и крючки под короной
    for i in range(LEGS):
        points, normal = in_plane(spiral((0.028, KNOT_Z + 0.02), 85.0, -190.0, 0.21, 9, 1.2), math.tau * i / LEGS + math.pi / 2)
        sweep(bm, points, rect(0.018, 0.018), normal, 0.35)
    for i in range(CANDLES):
        points, normal = in_plane(spiral((0.030, STEM_TOP - 0.02), -30.0, 200.0, 0.13, 7, 1.2), math.tau * (i + 0.5) / CANDLES)
        sweep(bm, points, rect(0.013, 0.013), normal, 0.4)
    # Аркада: стрельчатые арки между обручами
    for i in range(ARCADE):
        a0, a1 = (math.tau * (i + k) / ARCADE for k in (0.0, 1.0))
        middle = (a0 + a1) / 2
        top = Vector((RING_RADIUS * math.cos(middle), RING_RADIUS * math.sin(middle), RING_HIGH))
        normal = Vector((math.cos(middle), math.sin(middle), 0.0))
        for angle in (a0, a1):
            foot = Vector((RING_RADIUS * math.cos(angle), RING_RADIUS * math.sin(angle), RING_LOW))
            shoulder = foot.lerp(top, 0.38) + Vector((0, 0, 0.022))
            sweep(bm, [foot, shoulder, top], rect(0.010, 0.010), normal)
    # Зубцы короны между свечами
    for i in range(CANDLES):
        angle = math.tau * (i + 0.5) / CANDLES
        lathe(bm, at(RING_RADIUS * math.cos(angle), RING_RADIUS * math.sin(angle), RING_HIGH),
              [(0.010, 0.0), (0.008, 0.028), (0.020, 0.045), (0.002, 0.085)], 4, False)
        angle = math.tau * i / CANDLES
        x, y = (RING_RADIUS + 0.018) * math.cos(angle), (RING_RADIUS + 0.018) * math.sin(angle)
        # Стержень чашки проходит сквозь обручи и кончается каплей
        lathe(bm, at(x, y), [(0.002, 1.395), (0.015, 1.430), (0.009, 1.465), (0.013, 1.490), (0.013, CUP_Z - 0.03)], 6)
        build_cup(bm, x, y, CUP_Z)
    build_cup(bm, 0.0, 0.0, CENTER_CUP_Z)


def build_candles(bm):
    spots = [((RING_RADIUS + 0.018) * math.cos(math.tau * i / CANDLES), (RING_RADIUS + 0.018) * math.sin(math.tau * i / CANDLES), CUP_Z) for i in range(CANDLES)]
    for (x, y, z), height in zip(spots + [(0.0, 0.0, CENTER_CUP_Z)], CANDLE_HEIGHTS):
        r = CANDLE_RADIUS
        lathe(bm, at(x, y, z), [(r, 0.012), (r, height * 0.7), (r * 1.08, height * 0.86), (r * 0.86, height), (r * 0.45, height - 0.010)], 10)
        lathe(bm, at(x, y, z), [(0.004, height - 0.010), (0.003, height + 0.022)], 4, False)


clear()
collection = new_collection("Candelabra")
iron, wax = material("Iron", 0.05), material("Wax", 0.85)
for name, build, mat in (("Frame", build_frame, iron), ("Detail", build_detail, iron), ("Candles", build_candles, wax)):
    bm = bmesh.new()
    build(bm)
    add_mesh(collection, name, bm, mat)
root = Path(ROOT)  # корень репозитория передаёт вызывающий код
result = {"triangles": export(collection, root / "game/assets/models/candelabra.glb"),
          "height": max(max(v.co.z for v in o.data.vertices) for o in collection.objects)}
bpy.ops.wm.save_as_mainfile(filepath=str(root / "assets_raw/models/candelabra.blend"))
