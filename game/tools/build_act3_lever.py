"""Акт III, «Венец Капелл»: рычаг-противовес капеллы и каменная табличка у портала «В БАШНЮ».

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_lever.py
Сохраняет assets_raw/models/act3_lever.blend и game/assets/models/act3_chapel_lever.glb, act3_tower_plaque.glb.
Лицо предмета смотрит в +X, ширина идёт по Y. Начало координат рычага — ось рукояти на стене, таблички — середина плиты.

Механизм рычага: груз висит на коротком плече и держит рукоять поднятой. Рукоять вниз — плечо поднимает груз,
цепь над ним уходит в каменный зев. Lever крутится вокруг своего начала, Weight ездит вверх вместе с цепью.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from forge import block, circle, lathe, new_collection, prism, rect, sweep
from gothic import Arch, add_face, along_wall, bar, beam, blind_lancet, finish, grid

ROOT = TOOLS.parents[1]
FRONT = Vector((1, 0, 0))
ALONG = Vector((0, 1, 0))
TO_FRONT = Matrix.Rotation(math.radians(90), 4, "Y")      # ось точёного тела → +X
TO_HAND = Matrix.Rotation(math.radians(90), 4, "X")       # ось точёного тела → -Y, к рукояти

# Рычаг. SWING — на сколько рукоять отклоняется от горизонтали вверх и вниз, её же ставит ChapelLever.tscn
PIVOT_X, SWING = 0.155, 32.0
ARM, HANDLE = 0.17, 0.50
CHAIN_Y = ARM * (1 + math.cos(math.radians(SWING))) / 2
HOOD = (0.70, 1.02)


def solid(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True


def plate(bm, outline, x0, x1):
    """Плоская кованая деталь: контур (y, z), толщина по X."""
    front = [bm.verts.new((x1, y, z)) for y, z in outline]
    back = [bm.verts.new((x0, y, z)) for y, z in outline]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((front[i], back[i], back[j], front[j]))


def stone_board(stone, arch, depth):
    """Стрельчатая плита на стене со снятой фаской."""
    place = along_wall()
    axis = place(0.0, arch.spring, 0.0)
    rows = [[place(u, w, t) for u, w in arch.curve(offset)] for offset, t in ((0.0, 0.0), (0.0, depth - 0.02), (-0.02, depth))]
    grid(stone, rows, 0, lambda c: c - axis, smooth=False)
    add_face(stone, rows[-1], FRONT, 0)


def chain(bm, x, y, low, count, pitch):
    """Звенья стоят вдоль Z, соседние повёрнуты на 90°."""
    for i in range(count):
        flat, normal = (ALONG, FRONT) if i % 2 else (FRONT, ALONG)
        center = Vector((x, y, low + pitch * (i + 0.5)))
        path = [center + flat * (0.034 * math.cos(a)) + Vector((0, 0, pitch * 0.68 * math.sin(a))) for a in (math.tau * k / 6 for k in range(6))]
        sweep(bm, path, circle(0.012, 4), normal, closed=True, smooth=True)


def build_lever(collection, m):
    stone, trim, frame, lever, weight, links = (bmesh.new() for _ in range(6))
    place = along_wall()
    board = Arch(0.33, 0.44, 0.88, 5, base=-0.50)
    stone_board(stone, board, 0.07)
    bar(trim, [(u, w) for u, w in board.curve(-0.045)], 0.05, 0.06, 0.105, place, 0)
    # Консоль, на которой стоит груз, и зев над ним, куда уходит цепь
    beam(trim, -0.37, 0.37, [(-0.01, -0.80), (0.05, -0.77), (0.07, -0.68), (0.17, -0.60), (0.21, -0.57), (0.21, -0.50), (-0.01, -0.48)], place, 0)
    low, high = HOOD
    prism(trim, [(0.05, low), (0.26, low), (0.26, high - 0.16), (0.05, high + 0.06)], CHAIN_Y - 0.11, CHAIN_Y + 0.11)
    bmesh.ops.recalc_face_normals(trim, faces=trim.faces)
    mouth = [(PIVOT_X + dx, CHAIN_Y + dy, low - 0.002) for dx, dy in ((-0.075, -0.075), (0.075, -0.075), (0.075, 0.075), (-0.075, 0.075))]
    add_face(trim, [Vector(p) for p in mouth], Vector((0, 0, -1)), 1)

    # Храповой сектор со стороны рукояти: зубья смотрят наружу, собачка сидит на рычаге
    teeth, span = 9, 104.0
    outer = []
    for k in range(teeth):
        a = math.radians(180 + span / 2 - span * k / teeth)
        b = math.radians(180 + span / 2 - span * (k + 0.8) / teeth)
        outer += [(0.255 * math.cos(a), 0.255 * math.sin(a)), (0.222 * math.cos(b), 0.222 * math.sin(b))]
    inner = [(0.165 * math.cos(a), 0.165 * math.sin(a)) for a in (math.radians(180 - span / 2 + span * k / 6) for k in range(7))]
    plate(frame, outer + inner, 0.068, 0.094)
    for turn in (-40, 40):
        a = math.radians(180 + turn)
        sweep(frame, [Vector((0.080, r * math.cos(a), r * math.sin(a))) for r in (0.03, 0.18)], rect(0.035, 0.02), FRONT)
    lathe(frame, TO_FRONT, [(0.085, 0.065), (0.085, 0.090), (0.040, 0.100), (0.040, 0.200), (0.056, 0.205), (0.050, 0.228), (0.022, 0.240)], 10)

    # Рычаг в горизонтали, начало — на оси
    lathe(lever, Matrix.Translation((-0.030, 0, 0)) @ TO_FRONT, [(0.070, 0.0), (0.078, 0.012), (0.078, 0.048), (0.070, 0.060)], 10)
    arm = [Vector((0, ARM, 0)), Vector((0, 0.06, 0)), Vector((0, -0.07, 0)), Vector((0, -0.20, 0.014)), Vector((0, -0.31, 0.0))]
    sweep(lever, arm, rect(0.052, 0.038), FRONT, taper=0.72)
    lathe(lever, Matrix.Translation((0, -0.27, 0)) @ TO_HAND, [(0.024, 0.0), (0.041, 0.014), (0.041, 0.030), (0.027, 0.046), (0.034, 0.110), (0.028, 0.170), (0.045, 0.190), (0.050, 0.212), (0.030, HANDLE - 0.265)], 8)
    lathe(lever, Matrix.Translation((-0.028, ARM, 0)) @ TO_FRONT, [(0.036, 0.0), (0.036, 0.056)], 8)
    plate(lever, [(-0.215, 0.030), (-0.262, 0.036), (-0.272, 0.0), (-0.240, -0.022)], -0.085, -0.018)

    # Груз с проушиной, начало — на высоте короткого плеча
    sweep(weight, [Vector((0, 0.046 * math.cos(a), 0.046 * math.sin(a))) for a in (math.tau * k / 8 for k in range(8))], circle(0.013, 4), FRONT, closed=True, smooth=True)
    lathe(weight, Matrix.Identity(4), [(0.060, -0.395), (0.084, -0.372), (0.084, -0.318), (0.070, -0.300), (0.070, -0.170), (0.084, -0.152), (0.084, -0.118), (0.020, -0.075), (0.016, -0.045)], 8, smooth=False)
    chain(links, 0.0, 0.0, 0.035, 7, 0.118)

    for bm in (frame, lever, weight, links):
        solid(bm)
    finish(collection, "Base", stone, [m["STONE"]])
    finish(collection, "Trim", trim, [m["TRIM"], m["SHADE"]])
    finish(collection, "Ratchet", frame, [m["IRON"]])
    for name, bm, spot in (("Lever", lever, (PIVOT_X, 0, 0)), ("Weight", weight, (PIVOT_X, CHAIN_Y, 0)), ("Chain", links, (PIVOT_X, CHAIN_Y, 0))):
        finish(collection, name, bm, [m["IRON"]])
        collection.objects[name].location = spot
    # Покой: рукоять поднята, груз опущен. Эти же положения ставит scripts/chapel_lever.gd
    collection.objects["Lever"].rotation_euler.x = math.radians(-SWING)
    for name in ("Weight", "Chain"):
        collection.objects[name].location.z = -ARM * math.sin(math.radians(SWING))


def build_plaque(collection, m):
    """Плита в глухом ланцете у портала: резной засов на трёх цепях под затмением, ниже поле для надписи."""
    stone, trim, relief, field = (bmesh.new() for _ in range(4))
    place = along_wall()
    board = Arch(0.37, 0.42, 0.34, 6, base=-0.50)
    stone_board(stone, board, 0.09)
    bar(trim, board.curve(-0.035), 0.07, 0.07, 0.125, place, 0)
    beam(trim, -0.42, 0.42, [(-0.01, -0.70), (0.05, -0.66), (0.09, -0.58), (0.15, -0.55), (0.15, -0.49), (-0.01, -0.46)], place, 0)
    beam(trim, -0.31, 0.31, [(0.08, 0.075), (0.115, 0.060), (0.115, 0.035), (0.08, 0.020)], place, 0)
    # Поле рельефа под тёмным трилистником
    blind_lancet(field, 0.0, 0.27, 0.10, 0.34, 0.32, along_wall(0.088), 0.035, 0.03, shade=1, steps=6)
    lathe(relief, Matrix.Translation((0.092, 0, 0.50)) @ TO_FRONT, [(0.088, 0.0), (0.088, 0.024), (0.062, 0.034), (0.062, 0.016), (0.01, 0.016)], 14)
    for y in (-0.15, 0.0, 0.15):
        top = 0.40 if y == 0.0 else 0.43
        for k in range(4):
            block(relief, (0.104, y, 0.235 + (top - 0.235) * (k + 0.5) / 4), (0.024, 0.030 if k % 2 else 0.016, (top - 0.235) / 4.6), 0.0)
    block(relief, (0.108, 0, 0.200), (0.036, 0.46, 0.056), 0.008)
    lathe(relief, Matrix.Translation((0.120, 0, 0.200)) @ TO_FRONT, [(0.046, 0.0), (0.046, 0.014), (0.026, 0.020)], 10)
    finish(collection, "Plate", stone, [m["TRIM"]])
    finish(collection, "Frame", trim, [m["TRIM"]])
    solid(relief)
    finish(collection, "Field", field, [m["TRIM"], m["SHADE"]])
    finish(collection, "Relief", relief, [m["TRIM"]])


forge.clear()
M = plan.materials()
for step, (name, build) in enumerate({"act3_chapel_lever": build_lever, "act3_tower_plaque": build_plaque}.items()):
    collection = new_collection(name)
    build(collection, M)
    counts = forge.export(collection, ROOT / f"game/assets/models/{name}.glb")
    print("BUILT", name, sum(counts.values()), counts)
    for obj in collection.objects:
        obj.name = f"{name}.{obj.name}"
        obj.location.y += step * 2.0
print("CHAIN_Y", round(CHAIN_Y, 4), "TRAVEL", round(ARM * math.sin(math.radians(SWING)), 4))
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/act3_lever.blend"))
