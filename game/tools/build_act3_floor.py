"""Акт III: пол. Три меша встык на одной высоте — по зонам молнии: зал, Хоры, проходы с Деамбулаторием и капеллами.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_floor.py
Сохраняет assets_raw/models/act3_floor.blend и game/assets/models/act3_floor.glb. Начало координат — центр Средокрестия, восток — +Y.
Рисунок плит привязан к миру, поэтому стыков мешей не видно.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import BAY, RING_INNER, SECTOR
from gothic import add_face

ROOT = TOOLS.parents[1]
CENTER = 5.4 + BAY * 4       # центр полукружия
EDGE = 5.0                   # граница зала и Хоров — под западной преградой
OUTER = 16.0


def build(hall, choir, ring):
    face = lambda bm, points: add_face(bm, [Vector((*p, 0)) for p in points], Vector((0, 0, 1)), 0)
    face(hall, [(-OUTER, -14.6), (OUTER, -14.6), (OUTER, EDGE), (-OUTER, EDGE)])
    face(choir, [(-RING_INNER, EDGE), (RING_INNER, EDGE), (RING_INNER, CENTER), (-RING_INNER, CENTER)])
    for side in (-1, 1):
        face(ring, [(side * RING_INNER, EDGE), (side * OUTER, EDGE), (side * OUTER, CENTER), (side * RING_INNER, CENTER)])
    spot = lambda r, a: (r * math.sin(math.radians(a)), CENTER + r * math.cos(math.radians(a)))
    for k in range(5):
        a, b = -90 + SECTOR * k, -90 + SECTOR * (k + 1)
        face(choir, [(0, CENTER), spot(RING_INNER, a), spot(RING_INNER, b)])
        face(ring, [spot(RING_INNER, a), spot(OUTER, a), spot(OUTER, b), spot(RING_INNER, b)])


forge.clear()
S = plan.materials()["STONE"]
plan.spaced({"act3_floor": (build, {"FloorHall": [S], "FloorChoir": [S], "FloorRing": [S]})}, ROOT, "act3_floor")
