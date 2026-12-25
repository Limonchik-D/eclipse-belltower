"""Угловая паутина: ступица, радиальные нити к двум стенам и рваная ловчая спираль с провисом.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_cobweb.py
Угол стен в нуле. Крепления лежат только на осях +X и -Z (в Godot +X и -Y): сцена кладёт обе оси на камень.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge

OUT = TOOLS.parents[0] / "assets/models/cobweb_corner.glb"
HUB = Vector((0.41, 0.05, -0.39))
# Крепления: доли по верхней и по боковой стене
TOP = (0.16, 0.42, 0.66, 0.93, 1.20, 1.47)
SIDE = (0.14, 0.37, 0.63, 0.88, 1.13, 1.40)
TURNS = 10
THREAD, SPIRAL = 0.0042, 0.0029


def thread(bm, points, radius):
    """Нить: трёхгранная трубка без торцов."""
    rings = []
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        across = tangent.cross(Vector((0, 1, 0))).normalized()
        up = tangent.cross(across)
        rings.append([bm.verts.new(point + (across * u + up * v)) for u, v in forge.circle(radius, 3)])
    for a, b in zip(rings, rings[1:]):
        for k in range(3):
            bm.faces.new((a[k], a[(k + 1) % 3], b[(k + 1) % 3], b[k])).smooth = True


def sagged(a, b, sag, steps, pull=Vector((0, 0, -1))):
    return [a.lerp(b, t) + pull * sag * 4 * t * (1 - t) for t in (i / steps for i in range(steps + 1))]


def along(path, share):
    """Точка на ломаной по доле её длины."""
    lengths = [(b - a).length for a, b in zip(path, path[1:])]
    left = share * sum(lengths)
    for (a, b), length in zip(zip(path, path[1:]), lengths):
        if left <= length:
            return a.lerp(b, left / length)
        left -= length
    return path[-1].copy()


def build():
    rng = random.Random(19)
    bm = bmesh.new()
    top = [Vector((x, 0, 0)) for x in TOP]
    side = [Vector((0, 0, -z)) for z in SIDE]
    # Свободный край: провисшая рама между дальними креплениями, тянется к ступице
    frame = sagged(top[-1], side[-1], 0.07, 8, (HUB - (top[-1] + side[-1]) / 2).normalized())
    thread(bm, frame, THREAD)
    free = [along(frame, share) for share in (0.24, 0.42, 0.60, 0.79)]
    ends = side[:-1] + [side[-1]] + free[::-1] + [top[-1]] + top[:-1][::-1]
    radials = []
    for end in ends:
        radials.append(sagged(HUB, end, rng.uniform(0.004, 0.016) + 0.012 * (end - HUB).length, 4))
    torn = {8}
    for k, path in enumerate(radials):
        if k in torn:
            # Лопнувшая нить: обрывок висит от рамы
            hang = path[-1]
            thread(bm, [hang, hang + Vector((0.010, 0.012, -0.09)), hang + Vector((-0.006, 0.02, -0.19)), hang + Vector((0.012, 0.015, -0.27))], SPIRAL)
        else:
            thread(bm, path, THREAD if k % 3 else THREAD * 1.15)
    # Ловчая спираль: чем дальше от ступицы, тем больше прорех
    count = len(radials)
    for turn in range(TURNS):
        for k in range(count):
            nxt = (k + 1) % count
            if k in torn or nxt in torn or rng.random() < 0.09 + 0.026 * turn:
                continue
            share = lambda index: min(0.95, 0.10 + 0.085 * (turn + index / count) + 0.012 * math.sin(index * 2.3 + turn))
            a, b = along(radials[k], share(k)), along(radials[nxt], share(k + 1))
            if (b - a).length > 0.40:
                continue
            inward = (HUB - (a + b) / 2).normalized()
            pull = (inward * 0.75 + Vector((0, 0, -0.45))).normalized()
            thread(bm, sagged(a, b, 0.10 * (a - b).length, 2, pull), SPIRAL)
    # Обрывки спирали свисают с рамы
    for share, length in ((0.12, 0.16), (0.35, 0.10), (0.70, 0.21), (0.90, 0.12)):
        start = along(frame, share)
        thread(bm, [start, start + Vector((0.008, 0.006, -length * 0.5)), start + Vector((-0.010, 0.004, -length))], SPIRAL)
    return bm


forge.clear()
models = forge.new_collection("cobweb_corner")
bm = build()
obj = forge.add_mesh(models, "CobwebMesh", bm, forge.material("CobwebSilk", 0.8))
counts = forge.export(models, OUT)
print("COBWEB", sum(counts.values()), counts)
