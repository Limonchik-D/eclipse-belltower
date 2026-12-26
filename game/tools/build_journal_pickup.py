"""Записи паломника: раскрытая сшитая книжка из пустых пергаментных листов в потёртой коже, развязанные ремешки и обломок угля.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_journal_pickup.py
Книжка лежит на плоскости Z = 0, корешок вдоль Y, читатель со стороны -Y (в Godot это +Z). Уголь лежит на правой странице.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge

OUT = TOOLS.parents[0] / "assets/models/journal_pickup.glb"
PAGE_W, PAGE_H = 0.165, 0.235
COVER_W, COVER_H, COVER_T = 0.178, 0.256, 0.007
ROWS = 4
# Верх раскрытого блока: выгнут у сгиба и сходит к обрезу (x в долях ширины, z в метрах)
CURVE = [(0.02, 0.012), (0.10, 0.026), (0.30, 0.031), (0.60, 0.026), (0.86, 0.018), (1.00, 0.013)]


def cover():
    bm = bmesh.new()
    rng = random.Random(5)
    for side in (-1, 1):
        # Потёртая кожа: углы сбиты, край чуть гуляет
        outline = [(0.0, -COVER_H / 2), (COVER_W - 0.016, -COVER_H / 2), (COVER_W, -COVER_H / 2 + 0.014), (COVER_W + 0.002, 0.0),
                   (COVER_W, COVER_H / 2 - 0.02), (COVER_W - 0.022, COVER_H / 2), (0.0, COVER_H / 2)]
        points = [Vector((side * x, y + (rng.uniform(-0.003, 0.003) if x else 0.0), 0.0)) for x, y in outline]
        low = [bm.verts.new(p) for p in points]
        top = [bm.verts.new(p + Vector((0, 0, COVER_T))) for p in points]
        bm.faces.new(low)
        bm.faces.new(top[::-1])
        for i in range(len(low)):
            j = (i + 1) % len(low)
            bm.faces.new((low[i], low[j], top[j], top[i]))
    # Ремешки-завязки распущены по сторонам
    for start, end, bend in (((COVER_W - 0.004, 0.012), (0.275, -0.055), 0.03), ((-COVER_W + 0.004, 0.012), (-0.262, 0.066), -0.024)):
        a, b = Vector((*start, 0.0055)), Vector((*end, 0.0025))
        middle = (a + b) / 2 + Vector((0, bend, 0.002))
        forge.sweep(bm, forge.bezier(a, a.lerp(middle, 0.7), b.lerp(middle, 0.7), b, 6), forge.rect(0.009, 0.0035), Vector((0, 0, 1)), taper=0.7)
    return bm


def pages():
    bm = bmesh.new()
    rng = random.Random(11)
    for side in (-1, 1):
        rows = []
        for r in range(ROWS + 1):
            y = PAGE_H * (r / ROWS - 0.5)
            row = []
            for x, z in CURVE:
                # Пергамент ведёт: обрез неровный, угол листа приподнят
                lift = 0.012 if side > 0 and r == ROWS and x == 1.0 else rng.uniform(0.0, 0.0022)
                shift = rng.uniform(-0.004, 0.001) if x == 1.0 else 0.0
                row.append(bm.verts.new((side * (PAGE_W * x + shift), y, COVER_T + z + lift)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(len(CURVE) - 1):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i])).smooth = True
        # Обрез блока до крышки
        edge = [row[-1] for row in rows]
        for line in (edge, rows[0], rows[-1]):
            low = [bm.verts.new((v.co.x, v.co.y, COVER_T)) for v in line]
            for i in range(len(line) - 1):
                bm.faces.new((line[i], line[i + 1], low[i + 1], low[i]))
    return bm


def ink():
    """Нитки сшива в сгибе и щели между тетрадями на обрезе."""
    bm = bmesh.new()
    forge.block(bm, (0.0, 0.0, COVER_T + 0.007), (0.007, PAGE_H, 0.012), 0.0)
    for y in (-0.085, -0.045, 0.045, 0.085):
        forge.block(bm, (0.0, y, COVER_T + 0.018), (0.028, 0.0035, 0.013), 0.0)
    for side in (-1, 1):
        for z in (0.0045, 0.0090):
            forge.block(bm, (side * PAGE_W * 0.55, -PAGE_H / 2 - 0.0006, COVER_T + z), (PAGE_W * 0.82, 0.0012, 0.0012), 0.0)
    return bm


def charcoal():
    bm = bmesh.new()
    rng = random.Random(3)
    rings = []
    for k, (t, radius) in enumerate(((-0.040, 0.0075), (-0.026, 0.0118), (0.000, 0.0125), (0.024, 0.0105), (0.043, 0.0045))):
        rings.append([bm.verts.new((t + rng.uniform(-0.004, 0.004), radius * math.cos(math.tau * i / 8) * rng.uniform(0.82, 1.15), radius * math.sin(math.tau * i / 8) * rng.uniform(0.82, 1.15)))
                      for i in range(8)])
    for a, b in zip(rings, rings[1:]):
        for i in range(8):
            bm.faces.new((a[i], a[(i + 1) % 8], b[(i + 1) % 8], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    # Крошка рядом
    for x, y, size in ((0.052, -0.020, 0.0065), (0.034, -0.030, 0.0045)):
        created = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size)
        for vert in created["verts"]:
            vert.co = Vector((vert.co.x * 1.3, vert.co.y, vert.co.z * 0.7)) + Vector((x, y, -0.008))
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.088, -0.030, COVER_T + 0.040)) @ Matrix.Rotation(math.radians(38), 4, "Z") @ Matrix.Rotation(math.radians(4), 4, "Y"), verts=bm.verts)
    return bm


forge.clear()
models = forge.new_collection("journal_pickup")
forge.add_mesh(models, "JournalCover", cover(), forge.material("Oak", 0.3))
forge.add_mesh(models, "JournalPages", pages(), forge.material("Moulding", 0.94))
forge.add_mesh(models, "JournalInk", ink(), forge.material("StoneShade", 0.18))
forge.add_mesh(models, "Charcoal", charcoal(), forge.material("Iron", 0.1))
counts = forge.export(models, OUT)
print("JOURNAL", sum(counts.values()), counts)
