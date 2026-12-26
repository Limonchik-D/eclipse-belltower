"""Акт IV, схватка на звоннице: клиновой топор, клин с тягой, настил звонаря, засов двери и обломок рамы.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_duel.py
Сохраняет assets_raw/models/act4_duel.blend и game/assets/models/{wedge_axe,act4_*}.glb. Оси и размеры — как в act4_plan.py.
"""
import math
import random
import sys
from pathlib import Path

from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act4_plan import *
from build_act4_tower import AXIS_Z, DARK, POST, POST_NORTH
from forge import hoop, lathe, rect, sweep
from gothic import add_face, grid

ROOT = TOOLS.parents[1]
UP = Vector((0, 0, 1))


def wedge_axe(haft, head, steel):
    """Короткий тяжёлый клиновой топор плотника. Начало — середина рукояти, рукоять вдоль Z, лезвие в -Y."""
    rows = []
    for z, w, d, y in ((-0.34, 0.034, 0.050, 0.010), (-0.31, 0.030, 0.046, 0.012), (-0.24, 0.025, 0.036, 0.004), (-0.08, 0.026, 0.040, -0.006), (0.10, 0.025, 0.038, 0.0), (0.24, 0.024, 0.040, 0.0), (0.325, 0.023, 0.038, 0.0)):
        rows.append([Vector((w / 2 * math.cos(a), y + d / 2 * math.sin(a), z)) for a in (math.tau * k / 8 for k in range(8))])
    grid(haft, rows, 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=True)
    add_face(haft, rows[0], -UP, 0)
    add_face(haft, rows[-1], UP, 0)
    # Обмотка кожей у хвата и клинышек в проухе
    for z in (-0.225, -0.195, -0.165):
        lathe(head, Matrix.Translation((0, 0.001, z)), [(0.022, -0.011), (0.0255, -0.006), (0.0255, 0.006), (0.022, 0.011)], 8)
    # Голова: обух, щёки, клин к лезвию. Сечения (y, полутолщина, низ, верх)
    sections = [(0.088, 0.036, 0.205, 0.292), (0.080, 0.041, 0.198, 0.299), (0.045, 0.041, 0.200, 0.297), (0.030, 0.037, 0.206, 0.291), (-0.030, 0.034, 0.206, 0.291), (-0.090, 0.021, 0.192, 0.300), (-0.142, 0.009, 0.170, 0.316)]
    ring = lambda y, t, low, high: [Vector((-t, y, low + 0.010)), Vector((-t * 0.6, y, low)), Vector((t * 0.6, y, low)), Vector((t, y, low + 0.010)), Vector((t, y, high - 0.010)), Vector((t * 0.6, y, high)), Vector((-t * 0.6, y, high)), Vector((-t, y, high - 0.010))]
    rows = [ring(*part) for part in sections]
    grid(head, rows, 0, lambda c: Vector((c.x, 0, c.z - 0.248)), closed=True, smooth=False)
    add_face(head, rows[0], Vector((0, 1, 0)), 0)
    # Стальная наварка лезвия дугой
    count = 6
    edge = []
    for k in range(count + 1):
        f = k / count
        z = 0.160 + 0.166 * f
        edge.append((z, -0.176 - 0.016 * math.sin(math.pi * f)))
    for side in (-1, 1):
        for (z0, y0), (z1, y1) in zip(edge, edge[1:]):
            inner = lambda z: Vector((side * 0.009, -0.142, 0.170 + (z - 0.160) * 0.146 / 0.166))
            add_face(steel, [inner(z0), inner(z1), Vector((0, y1, z1)), Vector((0, y0, z0))], Vector((side, -0.1, 0)), 0)
    for z, normal in ((0, -UP), (count, UP)):
        zz, yy = edge[z]
        base = 0.170 if z == 0 else 0.316
        add_face(steel, [Vector((-0.009, -0.142, base)), Vector((0.009, -0.142, base)), Vector((0, yy, zz))], normal, 0)


def bell_wedge(oak, iron):
    """Клин-стопор: дубовый клин с кованой шляпкой, забит вдоль X. Начало — у проушины, шляпка в +X."""
    rows = [[Vector((x, y * w, z * h)) for y, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for x, w, h in ((-0.24, 0.030, 0.012), (0.16, 0.034, 0.052))]
    grid(oak, rows, 0, lambda c: Vector((0, c.y, c.z)), closed=True, smooth=False)
    add_face(oak, rows[0], Vector((-1, 0, 0)), 0)
    slope = Matrix.Translation((0.15, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    lathe(iron, slope, [(0.0, 0.0), (0.060, 0.0), (0.070, 0.012), (0.070, 0.045), (0.050, 0.062), (0.0, 0.064)], 8, smooth=False)


def bell_tie(rod, iron):
    """Тяга стопора на северо-западном столбе: от клина вверх, по балке фермы к скобе на шейке оси. Клин держит её натянутой.
    Rod поднимается, когда клин выбит, Iron — неподвижные скобы. Начало — ось башни на полу звонницы."""
    x, face, low = -POST_NORTH, -(POST + 0.18), 1.30
    out = face - 0.045
    top = AXIS_Z - 0.10
    path = [Vector((x, out, low - 0.12)), Vector((x, out, top - 0.10)), Vector((x, out + 0.10, top)), Vector((x, -0.42, top)), Vector((x, -0.30, top + 0.16)), Vector((x, -0.20, top + 0.32)), Vector((x, 0.0, top + 0.37)), Vector((x, 0.20, top + 0.32)), Vector((x, 0.27, top + 0.12))]
    sweep(rod, path, rect(0.028, 0.075), Vector((1, 0, 0)))
    # Проушина клина на конце тяги и упор под ней на столбе
    for s in (-1, 1):
        box(rod, (x + s * 0.055 - 0.018, out - 0.075, low - 0.16), (x + s * 0.055 + 0.018, out + 0.02, low + 0.12))
    box(iron, (x - 0.15, face - 0.115, low - 0.20), (x + 0.15, face, low - 0.055))
    for h in (2.15, 3.35):
        box(iron, (x - 0.10, out - 0.03, h), (x + 0.10, face, h + 0.07))
    for y in (-1.55, -0.75):
        box(iron, (x - 0.09, y - 0.035, top - 0.22), (x + 0.09, y + 0.035, top + 0.035))


def ringer_deck(plank1, plank2, plank3, plank4, joists, iron):
    """Настил звонаря у восточного края колодца, под самой губой колокола: четыре старые доски на двух консолях. Начало — ось башни на полу."""
    rng = random.Random(12)
    for i, (bm, y, x0, x1) in enumerate(((plank1, 1.92, 0.10, 1.90), (plank2, 1.71, 0.16, 1.94), (plank3, 1.50, 0.08, 1.52), (plank4, 1.30, 0.20, 1.48))):
        lift = 0.035 + rng.uniform(-0.004, 0.006)
        board(bm, (x0, y + rng.uniform(-0.012, 0.012), lift), (x1, y + rng.uniform(-0.012, 0.012), lift + rng.uniform(-0.008, 0.008)), 0.195, 0.055)
    for x in (0.36, 1.32):
        timber(joists, (x, 2.32, -0.075), (x, 1.20, -0.075), 0.13, 0.15)
        timber(joists, (x, 2.0, -0.95), (x, 1.36, -0.13), 0.10, 0.11, up=(1, 0, 0))
        box(iron, (x - 0.09, 1.86, -0.17), (x + 0.09, 1.96, 0.002))


def door_bar(left, right, iron):
    """Засов двери на крышу: дубовый брус поперёк полотна в кованых крюках, концы заведены в косяки. Он уже треснул посередине: две половины. Начало — середина бруса, брус вдоль X."""
    jag = [(-0.07, 0.035), (-0.03, -0.045), (0.02, 0.05), (0.07, -0.02)]
    for bm, s in ((left, -1), (right, 1)):
        rows = []
        for y in (-0.05, 0.05):
            rows.append([Vector((s * 0.86, y, -0.075)), Vector((s * 0.86, y, 0.075))] + [Vector((x, y, z)) for z, x in reversed(jag)])
        grid(bm, rows, 0, lambda c, k=s: Vector((0.0 if abs(c.x) < 0.8 and abs(c.z) > 0.06 else (k if abs(c.x) > 0.8 else -k), 0, c.z if abs(c.z) > 0.06 else 0)), closed=True, smooth=False)
        add_face(bm, rows[0], Vector((0, -1, 0)), 0)
        add_face(bm, rows[1], Vector((0, 1, 0)), 0)
    for x in (-0.44, 0.44):
        path = [Vector((x, 0.10, 0.02)), Vector((x, 0.09, -0.095)), Vector((x, -0.072, -0.095)), Vector((x, -0.080, 0.10))]
        sweep(iron, path, rect(0.018, 0.075), Vector((1, 0, 0)))
        box(iron, (x - 0.05, 0.085, -0.17), (x + 0.05, 0.10, 0.10))


def frame_chunk(oak, iron):
    """Обломок рамы, который срывает засов: расщеплённый брус с рваной кованой полосой. Начало — в середине."""
    rng = random.Random(4)
    timber(oak, (-0.36, 0, 0), (0.30, 0, 0), 0.24, 0.26, caps=True)
    for s in (-1, 1):
        for k in range(5):
            y, z = rng.uniform(-0.08, 0.08), rng.uniform(-0.09, 0.09)
            base = -0.35 if s < 0 else 0.29
            timber(oak, (base, y, z), (base + s * rng.uniform(0.10, 0.26), y * 1.3, z * 1.3), 0.05, 0.05)
    sweep(iron, [Vector((-0.02, 0.135, -0.16)), Vector((-0.02, 0.135, 0.14)), Vector((0.0, -0.05, 0.15)), Vector((0.06, -0.20, 0.24)), Vector((0.14, -0.26, 0.40))], rect(0.02, 0.09), Vector((1, 0, 0)))


def main():
    forge.clear()
    m = plan.materials()
    dark = forge.material("OakDark", 0.3)
    oak, iron, steel = [m["OAK"]], [m["IRON"]], [m["STEEL"]]
    modules = {
        "wedge_axe": (wedge_axe, {"Haft": oak, "Head": iron, "Edge": steel}),
        "act4_bell_wedge": (bell_wedge, {"Oak": oak, "Iron": iron}),
        "act4_bell_tie": (bell_tie, {"Rod": iron, "Iron": iron}),
        "act4_ringer_deck": (ringer_deck, {"Plank1": oak, "Plank2": [dark], "Plank3": oak, "Plank4": oak, "Joists": [dark], "Iron": iron}),
        "act4_door_bar": (door_bar, {"BarLeft": oak, "BarRight": oak, "Iron": iron}),
        "act4_frame_chunk": (frame_chunk, {"Oak": oak, "Iron": iron}),
    }
    plan.spaced(modules, ROOT, "act4_duel", 6.0)


if __name__ == "__main__":
    main()
