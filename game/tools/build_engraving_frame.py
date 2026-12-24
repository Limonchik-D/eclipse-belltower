"""Резная готическая рама гравюры в Крипте: профилированный багет, стрельчатое навершие с трилистником и угловые трилистники.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/crypt_engraving_frame.blend и game/assets/models/crypt_engraving_frame.glb. Бюджет — 1 500 треугольников.
Начало координат — середина гравюры на плоскости стены, лицо в -Y. Саму гравюру кладёт QuadMesh в scenes/CryptEngraving.tscn.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import clear, lathe, material, prism
from gothic import Arch, add_face, bar, beam, build_module, circle_path, foil_path, moulding

# Полуширина и полувысота листа, 3:4
HALF_W, HALF_H = 0.45, 0.60
BAGUETTE = [(-0.012, 0.018), (0.012, 0.050), (0.032, 0.055), (0.050, 0.030), (0.078, 0.072), (0.108, 0.080), (0.130, 0.055), (0.140, 0.0)]
OUTER = BAGUETTE[-1][0]
# Подъём навершия: почти равносторонняя стрельчатая арка
RISE = 0.86
FACING = Vector((0, -1, 0))


def place(u, w, t):
    return Vector((u, -t, w))


def build(body, detail):
    # ---- багет: один профиль по четырём сторонам, углы на ус
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    rings = [[place(sx * (HALF_W + o), sz * (HALF_H + o), t) for sx, sz in corners] for o, t in BAGUETTE]
    sides = [Vector((0, 0, -1)), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((-1, 0, 0))]
    for (a, b), (p, q) in zip(zip(rings, rings[1:]), zip(BAGUETTE, BAGUETTE[1:])):
        for k in range(4):
            # Лицо грани — по нормали профиля: внутренний скат багета смотрит на лист
            facing = sides[k] * (p[1] - q[1]) + FACING * (q[0] - p[0])
            quad = [a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]]
            add_face(body, quad, facing, 0)
    # ---- навершие: доска, стрельчатый багет и трилистник в круге
    top = HALF_H + OUTER
    arch = Arch(HALF_W + OUTER - 0.05, RISE, top, 7, base=top)
    add_face(body, [place(u, w, 0.022) for u, w in arch.curve()], FACING, 0)
    moulding(body, arch, [(0.05, 0.0), (0.045, 0.060), (0.0, 0.072), (-0.030, 0.045), (-0.045, 0.020)], place, 0, (0, -1, 1))
    eye = (0.0, top + 0.30)
    add_face(detail, [place(u, w, 0.026) for u, w in circle_path(eye, 0.165, 14)], FACING, 1)
    bar(detail, circle_path(eye, 0.170, 14), 0.036, 0.02, 0.062, place, 0, closed=True)
    bar(detail, foil_path(eye, 0.066, 0.070, [90, 210, 330], 4), 0.024, 0.02, 0.052, place, 0, closed=True)
    # ---- крабы по скату и крестоцвет
    curve = arch.curve(0.05)
    for index in (3, 5):
        for u, w in (curve[index], curve[-1 - index]):
            out = math.degrees(math.atan2(u, 0.5))
            lathe(detail, Matrix.Translation(place(u, w, 0.034)) @ Matrix.Rotation(math.radians(out), 4, "Y"), [(0.016, -0.01), (0.036, 0.022), (0.012, 0.046), (0.026, 0.064), (0.0, 0.088)], 6)
    lathe(detail, Matrix.Translation(place(0, top + RISE + 0.03, 0.036)), [(0.030, 0.0), (0.020, 0.05), (0.055, 0.085), (0.020, 0.115), (0.040, 0.145), (0.0, 0.215)], 8)
    # ---- угловые трилистники на квадратных накладках
    for sx, sz in corners:
        cu, cw = sx * (HALF_W + 0.066), sz * (HALF_H + 0.066)
        half = 0.082
        prism(body, [(cu - half, cw - half), (cu + half, cw - half), (cu + half, cw + half), (cu - half, cw + half)], -0.094, 0.0, 0.010)
        bar(detail, foil_path((cu, cw - 0.006), 0.026, 0.029, [90, 210, 330], 4), 0.014, 0.088, 0.110, place, 0, closed=True)
    # ---- полка с консолью
    low = -HALF_H - OUTER
    beam(body, -HALF_W - OUTER - 0.05, HALF_W + OUTER + 0.05, [(0.0, low), (0.105, low), (0.120, low - 0.03), (0.060, low - 0.075), (0.045, low - 0.10), (0.0, low - 0.12)], place, 0)
    for u in (-0.36, 0.36):
        lathe(detail, Matrix.Translation(place(u, low - 0.29, 0.020)), [(0.0, 0.0), (0.028, 0.035), (0.016, 0.065), (0.050, 0.125), (0.058, 0.18)], 8)


clear()
OAK, TRIM, SHADE = material("Oak", 0.4), material("Moulding", 0.9), material("StoneShade", 0.3)
result = build_module(ROOT, "crypt_engraving_frame", build, {"FrameBody": [OAK], "FrameDetail": [TRIM, SHADE]})
print("FRAME", sum(result.values()), result)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/crypt_engraving_frame.blend"))
