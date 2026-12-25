"""Обломок кованого прута решётки: один конец расплющен и отогнут в рычаг, другой сломан. Второй меш — он же, погнутый о замок.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_iron_prybar.py
Прут лежит вдоль X, рычаг на +X отогнут вверх, ноль — в середине. Оба меша на одном месте: сцена показывает один из них.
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

OUT = TOOLS.parents[0] / "assets/models/iron_prybar.glb"
HALF, THICK = 0.21, 0.021
STEPS = 19


def axis(bend):
    """Ось прута: точки и касательные в плоскости XZ. bend — излом у рычага, градусы: гнётся там, где упирался в дужку."""
    points, headings = [Vector((-HALF, 0, 0))], []
    for k in range(STEPS):
        t = (k + 0.5) / STEPS
        lever = max(0.0, (t - 0.80) / 0.20)
        heading = math.radians(52 * lever + bend * min(1.0, max(0.0, (t - 0.42) / 0.20)))
        headings.append(heading)
        points.append(points[-1] + Vector((math.cos(heading), 0, math.sin(heading))) * 2 * HALF / STEPS)
    headings.append(headings[-1])
    return points, headings


def build(bend):
    rng = random.Random(7)
    bm = bmesh.new()
    points, headings = axis(bend)
    middle = sum(points, Vector()) / len(points) if bend else Vector()
    rings = []
    for k, (point, heading) in enumerate(zip(points, headings)):
        t = k / STEPS
        flat = max(0.0, (t - 0.72) / 0.28)
        width = THICK * (1.0 + 0.95 * flat) * rng.uniform(0.93, 1.07)
        height = THICK * (1.0 - 0.80 * flat) * rng.uniform(0.93, 1.07)
        # Витая середина, как у прутьев решётки
        twist = math.tau * 0.75 * min(1.0, max(0.0, (t - 0.14) / 0.46))
        turn = Matrix.Rotation(-heading, 3, "Y") @ Matrix.Rotation(twist, 3, "X")
        ring = []
        for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            # Сломанный конец: рваный скол, рычаг: выщербленная кромка
            jag = rng.uniform(-0.022, 0.012) if k == 0 else rng.uniform(-0.007, 0.004) if k == STEPS else 0.0
            ring.append(bm.verts.new(point - middle + turn @ Vector((jag, u * width / 2, w * height / 2))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    for end in (rings[0], rings[-1]):
        centre = bm.verts.new(sum((v.co for v in end), Vector()) / 4 + Vector((0.006 if end is rings[0] else 0.0, 0, 0)))
        for i in range(4):
            bm.faces.new((end[i], end[(i + 1) % 4], centre))
    # Обойма, которой прут держался в решётке: перекошена, с заклёпкой
    for place, half, size in ((3, 0.012, 0.0185), (15, 0.008, 0.0165)):
        turn = Matrix.Translation(points[place] - middle) @ Matrix.Rotation(-headings[place], 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(0.22, 4, "X")
        forge.lathe(bm, turn @ Matrix.Rotation(math.pi / 4, 4, "Z"), [(size * 0.86, -half), (size * 1.08, -half * 0.4), (size * 1.08, half * 0.4), (size * 0.86, half)], 6, smooth=False)
    return bm


forge.clear()
models = forge.new_collection("iron_prybar")
iron = forge.material("Iron", 0.1)
forge.add_mesh(models, "Prybar", build(0.0), iron)
forge.add_mesh(models, "PrybarBent", build(-58.0), iron)
counts = forge.export(models, OUT)
print("PRYBAR", sum(counts.values()), counts)
