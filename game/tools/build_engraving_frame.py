"""Монументальное готическое ретабло гравюры в Крипте: стрельчатый багет с масверком, вимперг с крабами, пинакли, полка на кронштейнах.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/crypt_engraving_frame.blend и game/assets/models/crypt_engraving_frame.glb. Бюджет — 3 000 треугольников.
Образец: docs/refs/crypt_engraving_frame_ref.jpeg. Начало координат — середина листа на плоскости стены, лицо в -Y.
Лист гравюры — меш Sheet: вырезан по арке, картинка 3:4 лежит на нём без искажений. Материал назначен в scenes/CryptEngraving.tscn.
"""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

from forge import circle, clear, lathe, material, prism, sweep
from gothic import Arch, add_face, bar, beam, build_module, circle_path, foil_path, moulding

# Высоты ниже — от пола Крипты, MIDDLE — середина листа: на эту высоту ставится CryptEngraving в Act1_Crypt.tscn
SILL, MIDDLE = 0.84, 1.97
HALF, SPRING, RISE = 0.80, 2.02, 1.10
OPENING = Arch(HALF, RISE, SPRING, 9, base=SILL)
# Лист чуть шире проёма: край уходит под багет
SHEET_W = 1.70
SHEET_H = SHEET_W * 4 / 3
# Багет: сдвиг наружу от проёма, вынос от стены
BAGUETTE = [(0.0, 0.020), (0.0, 0.075), (0.028, 0.085), (0.045, 0.060), (0.075, 0.115), (0.115, 0.125), (0.145, 0.095), (0.165, 0.030)]
# Вимперг: пята, вершина и ось пинаклей
GABLE_FOOT, GABLE_TOP = (1.00, 2.42), 3.86
PINNACLE, PINNACLE_HALF = 1.075, 0.085
FACING = Vector((0, -1, 0))
UP = Vector((0, 0, 1))


def place(u, w, t):
    return Vector((u, -t, w - MIDDLE))


def crocket(bm, u, w, t, lean, size):
    """Краб: гранёный лист на ножке, наклонён наружу от ската."""
    turn = Matrix.Translation(place(u, w, t)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
    lathe(bm, turn, [(0.022 * size, -0.03), (0.034 * size, 0.028 * size), (0.012 * size, 0.052 * size), (0.028 * size, 0.074 * size), (0.0, 0.104 * size)], 6)


def fleuron(bm, w, size):
    """Крестоцвет: стебель, четыре листа накрест и бутон."""
    foot = place(0, w, 0.055)
    lathe(bm, Matrix.Translation(foot), [(0.036 * size, -0.05), (0.026 * size, 0.05 * size), (0.044 * size, 0.07 * size), (0.022 * size, 0.09 * size),
                                         (0.026 * size, 0.17 * size), (0.040 * size, 0.215 * size), (0.0, 0.30 * size)], 8)
    for side in (-1, 1):
        curl = [Vector((side * x * size, 0, z * size)) + foot for x, z in ((0.015, 0.105), (0.065, 0.125), (0.098, 0.165), (0.088, 0.205))]
        sweep(bm, curl, circle(0.021 * size, 6), Vector((0, 1, 0)), taper=0.55, smooth=True)


def build_pinnacle(body, detail, side):
    """Стройный столбик с фиалом: цоколь у полки, медальон у пяты арки, щипец и гранёный шпиль с крабами."""
    u, half = side * PINNACLE, PINNACLE_HALF
    prism(body, [(u - half, SILL - MIDDLE), (u + half, SILL - MIDDLE), (u + half, 2.72 - MIDDLE), (u - half, 2.72 - MIDDLE)], -0.105, 0.0)
    # Желобок по лицу столбика
    bar(body, [(u, 1.12), (u, 1.78)], 0.062, 0.10, 0.128, place, 0)
    bar(body, [(u, 2.20), (u, 2.62)], 0.062, 0.10, 0.128, place, 0)
    for w, size in ((SILL + 0.115, 0.115), (SPRING - 0.02, 0.108)):
        prism(body, [(u - size, w - size - MIDDLE), (u + size, w - size - MIDDLE), (u + size, w + size - MIDDLE), (u - size, w + size - MIDDLE)], -0.150, 0.0, 0.012)
        bar(detail, foil_path((u, w - 0.008), 0.034, 0.037, [90, 210, 330], 4), 0.018, 0.143, 0.168, place, 0, closed=True)
    # Щипец фиала и шпиль
    prism(body, [(u - half - 0.022, 2.70 - MIDDLE), (u + half + 0.022, 2.70 - MIDDLE), (u, 2.94 - MIDDLE)], -0.125, 0.0)
    spire = [(0.092, 2.76), (0.080, 2.84), (0.016, 3.36), (0.034, 3.385), (0.016, 3.41), (0.030, 3.445), (0.0, 3.50)]
    lathe(detail, Matrix.Translation(place(u, 0, 0.060)), [(r, w) for r, w in spire], 8, smooth=False)
    for w, r in ((2.98, 0.064), (3.14, 0.044)):
        for lean in (-1, 1):
            crocket(detail, u + lean * r, w, 0.060, lean * 62, 0.62)


def build_tracery(detail):
    """Масверк под вершиной арки: круг с трилистником и две малые арки, сходящиеся к висячей консоли."""
    eye, radius = (0.0, 2.705), 0.215
    bar(detail, circle_path(eye, radius, 16), 0.050, 0.022, 0.078, place, 0, closed=True)
    bar(detail, foil_path(eye, 0.088, 0.088, [90, 210, 330], 5), 0.030, 0.022, 0.062, place, 0, closed=True)
    for side in (-1, 1):
        small = Arch(HALF / 2 - 0.01, 0.46, SPRING, 6)
        middle = side * HALF / 2
        bar(detail, [(middle + u, w) for u, w in small.curve()], 0.046, 0.022, 0.078, place, 0)
        # Лопасти внутри малой арки
        bar(detail, foil_path((middle, SPRING + 0.055), 0.195, 0.180, [-8, 90, 188], 5, (0, 180)), 0.028, 0.022, 0.058, place, 0)
    lathe(detail, Matrix.Translation(place(0, SPRING - 0.17, 0.045)), [(0.0, 0.0), (0.022, 0.035), (0.014, 0.060), (0.044, 0.115), (0.050, 0.180), (0.036, 0.200)], 8)


def build(body, detail, board, sheet):
    # ---- лист: точка арки (u, w) → место на картинке
    outline = OPENING.curve(0.012)
    face = add_face(sheet, [place(u, w, 0.018) for u, w in outline], FACING, 0)
    uv = sheet.loops.layers.uv.new("UVMap")
    for loop in face.loops:
        loop[uv].uv = (loop.vert.co.x / SHEET_W + 0.5, loop.vert.co.z / SHEET_H + 0.5)
    # ---- багет: стойки и арка одним профилем
    moulding(body, OPENING, BAGUETTE, place, 0, (0, -1, 1))
    beam(body, -HALF - 0.17, HALF + 0.17, [(0.020, SILL + 0.045), (0.080, SILL + 0.035), (0.090, SILL), (0.0, SILL)], place, 0)
    build_tracery(detail)
    # ---- вимперг: доска между аркой и скатами, профиль ската, глухой трилистник над аркой
    edge = OPENING.curve(0.12)[1:-1]
    middle = len(edge) // 2
    slope = lambda u: GABLE_TOP - (GABLE_TOP - GABLE_FOOT[1]) * abs(u) / GABLE_FOOT[0]
    for a, b in zip(edge, edge[1:]):
        add_face(board, [place(*a, 0.040), place(*b, 0.040), place(b[0], slope(b[0]), 0.040), place(a[0], slope(a[0]), 0.040)], FACING, 0)
    assert abs(edge[middle][0]) < 1e-6 and all(slope(u) > w + 0.02 for u, w in edge), "арка выходит за скат вимперга"
    foot = (GABLE_FOOT[0], GABLE_FOOT[1])
    bar(body, [(-foot[0], foot[1]), (0.0, GABLE_TOP), foot], 0.105, 0.0, 0.110, place, 0)
    bar(body, [(-foot[0] + 0.03, foot[1] - 0.02), (0.0, GABLE_TOP - 0.10), (foot[0] - 0.03, foot[1] - 0.02)], 0.030, 0.035, 0.066, place, 0)
    bar(detail, foil_path((0.0, 3.42), 0.052, 0.055, [90, 210, 330], 5), 0.026, 0.038, 0.066, place, 0, closed=True)
    lean = math.degrees(math.atan2(GABLE_TOP - foot[1], foot[0]))
    for part in (0.24, 0.42, 0.60, 0.78):
        for side in (-1, 1):
            u = side * foot[0] * (1 - part)
            crocket(detail, u + side * 0.030, slope(u) + 0.020, 0.055, side * lean, 1.15)
    fleuron(detail, GABLE_TOP, 1.0)
    for side in (-1, 1):
        build_pinnacle(body, detail, side)
    # ---- полка-карниз и два резных кронштейна
    beam(body, -1.27, 1.27, [(0.0, SILL), (0.205, SILL), (0.235, SILL - 0.025), (0.235, SILL - 0.070), (0.175, SILL - 0.105), (0.150, SILL - 0.150), (0.0, SILL - 0.165)], place, 0)
    for u in (-0.78, 0.78):
        beam(body, u - 0.075, u + 0.075, [(0.0, SILL - 0.16), (0.185, SILL - 0.16), (0.180, SILL - 0.215), (0.110, SILL - 0.275), (0.095, SILL - 0.36), (0.045, SILL - 0.44), (0.0, SILL - 0.47)], place, 0)
        lathe(detail, Matrix.Translation(place(u, SILL - 0.56, 0.040)), [(0.0, 0.0), (0.030, 0.030), (0.018, 0.055), (0.040, 0.105), (0.030, 0.135)], 8)


clear()
OAK, TRIM, PRINT = material("Oak", 0.4), material("Moulding", 0.9), material("Print", 0.7)
result = build_module(ROOT, "crypt_engraving_frame", build, {"FrameBody": [OAK], "FrameDetail": [OAK], "FrameBoard": [OAK], "Sheet": [PRINT]})
print("FRAME", sum(result.values()), result)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/crypt_engraving_frame.blend"))
