"""Акт III: преграда и скамьи Хоров, алтарь, постамент статуи, портал «В БАШНЮ» и глухой портал напротив.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_props.py
Сохраняет assets_raw/models/act3_props.blend и game/assets/models/act3_*.glb.
Лицо предмета смотрит в +X, ширина идёт по Y, пол на нуле. Размеры подогнаны под коллайдеры в scenes/architecture/act3/.
"""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import blind_roundel
from forge import block, circle, lathe, rect, spiral, sweep
from gothic import Arch, add_face, along_wall, bar, beam, blind_lancet, chamfered, circle_path, foil_path, grid, panel, shaft, slab, turned_wall

ROOT = TOOLS.parents[1]
UP = Vector((0, 0, 1))
FRONT = Vector((1, 0, 0))


def solid(bm):
    """Замкнутые тела: нормали наружу, грани гладкие, острые рёбра расставит finish."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True


def ring8(radius, z):
    return [Vector((radius * math.cos(math.radians(22.5 + 45 * k)), radius * math.sin(math.radians(22.5 + 45 * k)), z)) for k in range(8)]


# ---------------------------------------------------------------- преграда Хоров, 2.7 м
SCREEN_HALF, SCREEN_TOP = 0.16, 2.36


def screen_post(stone, trim, y):
    """Столбик у прохода: гранёный ствол и пинакль."""
    square = lambda r: [(-r, y - r), (r, y - r), (r, y + r), (-r, y + r)]
    slab(stone, square(0.19), [(0.05, 0.0), (0.05, 0.22), (0.0, 0.30), (0.0, 2.34)], 0, top=False, bottom=False)
    slab(trim, square(0.19), [(0.0, 2.30), (0.06, 2.37), (0.06, 2.45), (-0.04, 2.52)], 0)
    spire = [(0.21, 2.50), (0.21, 2.60), (0.25, 2.64), (0.18, 2.69), (0.05, 3.06), (0.09, 3.10), (0.09, 3.14), (0.02, 3.24)]
    grid(trim, [[Vector((r * math.cos(math.radians(45 + 90 * k)), y + r * math.sin(math.radians(45 + 90 * k)), z)) for k in range(4)] for r, z in spire], 0,
         lambda c: Vector((c.x, c.y - y, 0.05)), closed=True, smooth=False)


def screen(spans, posts, step=0.62):
    """Резная каменная преграда: глухая аркатура с двух сторон, карниз и гребень. spans — отрезки по Y."""
    def build(stone, trim, detail):
        for y0, y1 in spans:
            count = max(1, round((y1 - y0) / step))
            pitch = (y1 - y0) / count
            for sign in (1, -1):
                place = (lambda u, w, t: Vector((t, u, w))) if sign > 0 else (lambda u, w, t: Vector((-t, u, w)))
                front = lambda u, w, t: place(u, w, SCREEN_HALF + t)
                panel(stone, y0, y1, 0, SCREEN_TOP, front)
                beam(trim, y0, y1, [(-0.01, 0.40), (0.05, 0.35), (0.08, 0.28), (0.08, 0.0)], front, 0)
                for i in range(count):
                    at = y0 + pitch * (i + 0.5)
                    blind_lancet(detail, at, pitch / 2 - 0.05, 0.52, 1.50, pitch * 0.62, front, 0.09, 0.07, trefoil=True, steps=5)
            beam(trim, y0, y1, [(SCREEN_HALF, SCREEN_TOP - 0.10), (SCREEN_HALF + 0.09, SCREEN_TOP), (SCREEN_HALF + 0.09, SCREEN_TOP + 0.08), (0.08, SCREEN_TOP + 0.15),
                                (-0.08, SCREEN_TOP + 0.15), (-SCREEN_HALF - 0.09, SCREEN_TOP + 0.08), (-SCREEN_HALF - 0.09, SCREEN_TOP), (-SCREEN_HALF, SCREEN_TOP - 0.10)], along_wall(), 0)
            # Гребень: трёхгранные зубцы с двух сторон
            for i in range(count * 2):
                at, w = y0 + pitch / 2 * (i + 0.5), SCREEN_TOP + 0.13
                tip = Vector((0, at, w + 0.24))
                base = [Vector((x, at + y, w)) for x, y in ((0.06, -0.10), (0.06, 0.10), (-0.06, 0.10), (-0.06, -0.10))]
                for k in range(4):
                    a, b = base[k], base[(k + 1) % 4]
                    add_face(detail, [a, b, tip], (a + b) / 2 - Vector((0, at, w)), 0)
        for y in posts:
            screen_post(stone, trim, y)
    return build


# ---------------------------------------------------------------- скамьи певчих
STALL_PITCH, STALL_COUNT = 0.64, 6
STALL_HALF = STALL_PITCH * STALL_COUNT / 2
ARM = [(-0.30, 0.0), (0.26, 0.0), (0.26, 0.10), (0.20, 0.16), (0.18, 0.60), (0.24, 0.74), (0.28, 0.86), (0.22, 0.98), (0.10, 1.02), (-0.02, 0.98), (-0.12, 1.06), (-0.30, 1.10)]


def stall_end(bm, y, outline, thickness):
    """Щека между местами: контур в плоскости XZ."""
    left = [bm.verts.new((x, y - thickness / 2, z)) for x, z in outline]
    right = [bm.verts.new((x, y + thickness / 2, z)) for x, z in outline]
    bm.faces.new(left)
    bm.faces.new(right[::-1])
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((left[j], left[i], right[i], right[j]))


def build_high_stall(wood, carving):
    """Задний ряд: шесть мест с высокими спинками и сплошным резным навесом. Спинка — на x = -0.34."""
    block(wood, (-0.36, 0, 1.25), (0.08, STALL_HALF * 2, 2.50), 0.0)
    block(wood, (0.0, 0, 0.06), (0.74, STALL_HALF * 2 + 0.10, 0.12), 0.0)
    for i in range(STALL_COUNT + 1):
        y = (i - STALL_COUNT / 2) * STALL_PITCH
        stall_end(wood, y, [(x, z + 0.10) for x, z in ARM], 0.07)
        sweep(wood, [Vector((-0.28, y, 1.18)), Vector((-0.28, y, 2.34))], rect(0.07, 0.09), Vector((0, 1, 0)))
        # Шишка подлокотника
        lathe(wood, Matrix.Translation((0.16, y, 1.08)), [(0.03, 0.0), (0.06, 0.05), (0.05, 0.10), (0.015, 0.15)], 8)
    back = lambda u, w, t: Vector((-0.32 + t, u, w))
    for i in range(STALL_COUNT):
        y = (i - (STALL_COUNT - 1) / 2) * STALL_PITCH
        # Сиденье поднято или опущено: хор ушёл не разом
        if i in (1, 4):
            block(wood, (-0.22, y, 0.80), (0.05, 0.54, 0.46), 0.0)
            lathe(wood, Matrix.Translation((-0.18, y, 0.72)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.10, 0.0), (0.13, 0.03), (0.04, 0.09)], 8)
        else:
            block(wood, (-0.06, y, 0.56), (0.44, 0.54, 0.05), 0.0)
            block(wood, (0.12, y, 0.49), (0.05, 0.50, 0.10), 0.0)
        blind_lancet(carving, y, 0.23, 1.28, 1.86, 0.30, back, 0.05, 0.05, trefoil=True, steps=5)
        gable = along_wall(0.16)
        bar(carving, [(y - 0.30, 2.40), (y, 2.76), (y + 0.30, 2.40)], 0.06, -0.03, 0.05, gable, 0)
        bar(carving, foil_path((y, 2.50), 0.045, 0.045, [90, 210, 330], 3), 0.03, -0.02, 0.03, gable, 0, closed=True)
    # Навес на консолях
    canopy = [(-0.40, 2.34), (0.16, 2.34), (0.16, 2.50), (0.10, 2.56), (-0.40, 2.62)]
    stall_end(wood, 0.0, canopy, STALL_HALF * 2 + 0.08)
    for i in range(STALL_COUNT + 1):
        y = (i - STALL_COUNT / 2) * STALL_PITCH
        bar_path = [Vector((-0.26 + 0.40 * k / 4, y, 2.02 + 0.32 * math.sin(math.pi / 2 * k / 4))) for k in range(5)]
        sweep(wood, bar_path, rect(0.05, 0.05), Vector((0, 1, 0)))
        lathe(carving, Matrix.Translation((0.12, y, 2.52)), [(0.05, 0.0), (0.05, 0.10), (0.07, 0.13), (0.015, 0.34)], 6)
    solid(wood)


def build_low_stall(wood, carving):
    """Передний ряд: места мальчиков-певчих и пюпитр-стенка перед ними."""
    block(wood, (0.0, 0, 0.05), (0.72, STALL_HALF * 2 + 0.06, 0.10), 0.0)
    block(wood, (-0.33, 0, 0.52), (0.06, STALL_HALF * 2, 0.90), 0.0)
    block(wood, (-0.18, 0, 0.44), (0.30, STALL_HALF * 2, 0.05), 0.0)
    block(wood, (0.29, 0, 0.50), (0.06, STALL_HALF * 2, 0.84), 0.0)
    # Наклонная доска пюпитра с бортиком
    stall_end(wood, 0.0, [(0.12, 0.90), (0.38, 0.99), (0.38, 1.03), (0.10, 0.94)], STALL_HALF * 2 + 0.04)
    outline = [(-0.36, 0.0), (0.36, 0.0), (0.36, 0.92), (0.30, 1.04), (0.22, 1.10), (0.10, 1.00), (-0.06, 0.74), (-0.20, 0.80), (-0.28, 1.00), (-0.36, 1.06)]
    for y in (-STALL_HALF - 0.02, 0.0, STALL_HALF + 0.02):
        stall_end(wood, y, outline, 0.08)
        lathe(wood, Matrix.Translation((0.24, y, 1.06)), [(0.035, 0.0), (0.07, 0.06), (0.055, 0.12), (0.015, 0.20)], 8)
    face = along_wall(0.32)
    for i in range(STALL_COUNT):
        y = (i - (STALL_COUNT - 1) / 2) * STALL_PITCH
        blind_lancet(carving, y, 0.25, 0.20, 0.54, 0.26, face, 0.05, 0.045, trefoil=True, steps=5)
    solid(wood)


# ---------------------------------------------------------------- главный алтарь-престол
def build_altar(stone, detail, mensa):
    """Лицом к Хорам. Две низкие ступени: выше 0.2 м шаг Звонаря не берёт. Без ретабло: над плитой должна быть видна статуя."""
    side = lambda half_x, half_y, cut: [(-half_x + cut, -half_y), (half_x - cut, -half_y), (half_x, -half_y + cut), (half_x, half_y - cut),
                                        (half_x - cut, half_y), (-half_x + cut, half_y), (-half_x, half_y - cut), (-half_x, -half_y + cut)]
    slab(stone, side(1.05, 1.80, 0.10), [(0.0, 0.0), (0.0, 0.08), (-0.03, 0.11)], 0, bottom=False)
    slab(stone, side(0.85, 1.60, 0.08), [(0.0, 0.10), (0.0, 0.19), (-0.03, 0.22)], 0, bottom=False)
    slab(stone, side(0.56, 1.36, 0.06), [(0.07, 0.21), (0.07, 0.32), (0.0, 0.39), (0.0, 1.02), (0.06, 1.09), (0.06, 1.13)], 0, bottom=False)
    slab(mensa, side(0.68, 1.50, 0.05), [(-0.05, 1.12), (0.0, 1.17), (0.0, 1.27), (-0.02, 1.30)], 0)
    slab(mensa, [(-0.52, -1.05), (-0.28, -1.05), (-0.28, 1.05), (-0.52, 1.05)], [(0.0, 1.29), (0.0, 1.44), (0.03, 1.47), (0.03, 1.50)], 0, bottom=False)
    for angle, reach, half in ((0, 0.56, 1.36), (180, 0.56, 1.36), (90, 1.36, 0.56), (-90, 1.36, 0.56)):
        a = math.radians(angle)
        place = turned_wall(reach * math.cos(a), reach * math.sin(a), angle)
        count = 5 if half > 1.0 else 2
        step = (half * 2 - 0.18) / count
        for i in range(count):
            blind_lancet(detail, (i - (count - 1) / 2) * step, step / 2 - 0.05, 0.45, 0.70, 0.25, place, 0.075, 0.06, trefoil=True, steps=5)
        for i in range(count + 1):
            spot = place((i - count / 2) * step, 0, 0.03)
            shaft(detail, spot.x, spot.y, angle, [(0.065, 0.39), (0.065, 0.46), (0.035, 0.51), (0.035, 0.86), (0.07, 0.96), (0.07, 1.02)], 0, 5, 200.0)
    # Пять крестов освящения на плите
    for x, y in ((0.18, 0.0), (0.50, -1.25), (0.50, 1.25), (-0.12, -1.25), (-0.12, 1.25)):
        for size in ((0.16, 0.035, 0.014), (0.035, 0.16, 0.014)):
            block(mensa, (x, y, 1.302), size, 0.0)


# ---------------------------------------------------------------- восьмигранный постамент статуи
def build_plinth(stone, detail):
    levels = [(1.40, 0.0), (1.40, 0.13), (1.36, 0.16), (1.18, 0.16), (1.18, 0.30), (1.14, 0.33), (1.02, 0.33), (1.02, 0.42), (0.94, 0.50), (0.94, 1.22), (1.02, 1.30), (1.08, 1.34), (1.08, 1.44), (1.02, 1.48)]
    grid(stone, [ring8(r, z) for r, z in levels], 0, lambda c: Vector((c.x, c.y, 0.2)), closed=True, smooth=False)
    add_face(stone, ring8(1.02, 1.48), UP, 0)
    reach = 0.94 * math.cos(math.radians(22.5))
    for k in range(8):
        angle = 45.0 * k
        a = math.radians(angle)
        place = turned_wall(reach * math.cos(a), reach * math.sin(a), angle)
        blind_lancet(detail, 0.0, 0.24, 0.58, 0.90, 0.26, place, 0.07, 0.055, trefoil=True, steps=5)
        b = math.radians(angle + 22.5)
        shaft(detail, 0.93 * math.cos(b), 0.93 * math.sin(b), angle + 22.5, [(0.08, 0.50), (0.08, 0.56), (0.045, 0.62), (0.045, 1.04), (0.085, 1.15), (0.085, 1.22)], 0, 5, 250.0)


# ---------------------------------------------------------------- портал «В БАШНЮ»
DOOR = Arch(1.7, 2.8, 3.4, 9, base=0.0)
BOLT_Z, ROLLER_Z, ROLLER_X = 1.62, 4.95, 0.92
CHAIN_Y, WEIGHT_Y = 1.22, 2.62


def nail(bm, place, u, w, t, size=0.036):
    ring = [place(u + size * x, w + size * y, t) for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1))]
    front = place(0, 0, 1) - place(0, 0, 0)
    for k in range(4):
        add_face(bm, [ring[k], ring[(k + 1) % 4], place(u, w, t + size)], front, 0)


def build_leaf(sign):
    """Створка: дубовые доски, кованые жиковины и рама. Петли у края проёма, начало координат — ось портала."""
    def build(wood, iron):
        place = along_wall()
        edge = [(u, w) for u, w in DOOR.curve(-0.01) if u * sign >= -1e-6]
        head = lambda u: DOOR.spring + math.sqrt(max(DOOR.radius ** 2 - (abs(u) + DOOR.shift) ** 2, 0.0))
        # Доски с фаской: шов читается тушью
        count = 5
        for k in range(count):
            u0, u1 = 0.015 + 1.665 * k / count, 0.015 + 1.665 * (k + 1) / count
            outline = [(u0, 0.03), (u1, 0.03), (u1, head(u1) - 0.02), ((u0 + u1) / 2, head((u0 + u1) / 2) - 0.02), (u0, head(u0) - 0.02)]
            chip = 0.014
            middle = ((u0 + u1) / 2, 2.0)
            inner = [(u + math.copysign(chip, middle[0] - u) * (abs(u - middle[0]) > 1e-6), w) for u, w in outline]
            grid(wood, [[place(sign * u, w, 0.03) for u, w in outline], [place(sign * u, w, 0.05) for u, w in inner]], 0, lambda c: FRONT, closed=True, smooth=False)
            add_face(wood, [place(sign * u, w, 0.05) for u, w in inner], FRONT, 0)
        # Рама по краю створки
        rim = [(sign * abs(u), w) for u, w in edge]
        bar(iron, rim, 0.17, 0.04, 0.10, place, 0)
        bar(iron, [(sign * 0.055, 0.03), (sign * 0.055, head(0.055) - 0.05)], 0.10, 0.04, 0.10, place, 0)
        for w in (0.62, 2.62, 3.72):
            reach = 1.62 if w < 3.5 else 1.50
            bar(iron, [(sign * reach, w), (sign * 0.42, w)], 0.12, 0.045, 0.085, place, 0)
            for up in (1, -1):
                for start, heading, turn, length in ((0.62, 160, -300, 0.62), (1.18, 130, -260, 0.42)):
                    curl = spiral((start, 0.0), heading * 1.0, turn, length, 9)
                    bar(iron, [(sign * p.x, w + up * abs(p.y) if p.y < 0 else w + up * p.y) for p in curl], 0.045, 0.045, 0.08, place, 0)
            for k in range(4):
                nail(iron, place, sign * (reach - 0.12 - 0.30 * k), w, 0.085)
        for k in range(9):
            nail(iron, place, sign * 1.63, 0.25 + 0.36 * k, 0.10, 0.03)
        # Кольцо
        center = place(sign * 0.30, 1.12, 0.10)
        lathe(iron, Matrix.Translation(center) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.10, -0.05), (0.10, 0.0), (0.05, 0.03), (0.03, 0.05)], 8)
        sweep(iron, [center + Vector((0.04, 0.10 * math.sin(a), -0.10 + 0.10 * math.cos(a))) for a in (math.tau * k / 12 for k in range(12))], circle(0.016, 6), FRONT, closed=True, smooth=True)
    return build


def build_tower_door(left, right, left_iron, right_iron, bolt, keepers, weight, chain):
    """Створки, ритуальный засов поперёк них и противовес. Груз на цепи через вал тянет засов вверх, когда его отпустят капеллы.
    Меши разделены: в фазе 4В засов, груз и створки двигаются порознь."""
    build_leaf(-1)(left, left_iron)
    build_leaf(1)(right, right_iron)
    # Засов: окованный брус со щитом-затмением посередине
    block(bolt, (0.30, 0, BOLT_Z), (0.20, 4.30, 0.30), 0.03)
    for y in (-2.02, -1.22, -0.62, 0.62, 1.22, 2.02):
        block(bolt, (0.30, y, BOLT_Z), (0.25, 0.12, 0.35), 0.015)
    disc = Matrix.Translation((0.40, 0, BOLT_Z)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    lathe(bolt, disc, [(0.36, -0.10), (0.36, 0.03), (0.32, 0.07), (0.27, 0.05), (0.27, 0.03), (0.17, 0.03), (0.13, 0.07), (0.05, 0.09)], 16)
    for k in range(12):
        a = math.tau * k / 12
        block(bolt, (0.455, 0.22 * math.cos(a), BOLT_Z + 0.22 * math.sin(a)), (0.03, 0.035, 0.035), 0.0)
    for side in (-1, 1):
        # Проушина под цепь
        sweep(bolt, [Vector((0.30, side * CHAIN_Y + 0.07 * math.cos(a), BOLT_Z + 0.20 + 0.07 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))], circle(0.022, 6), FRONT, closed=True, smooth=True)
        # Направляющие: паз, в котором ходит конец засова
        for x in (0.13, 0.47):
            block(keepers, (x, side * 2.04, 2.55), (0.07, 0.16, 2.70), 0.012)
        for z in (1.28, 3.86):
            block(keepers, (0.28, side * 2.04, z), (0.48, 0.24, 0.12), 0.02)
        # Кронштейн вала
        y = side * 2.15
        sweep(keepers, [Vector((-0.02, y, ROLLER_Z - 0.62)), Vector((0.35, y, ROLLER_Z - 0.52)), Vector((ROLLER_X - 0.12, y, ROLLER_Z - 0.20)), Vector((ROLLER_X, y, ROLLER_Z))], rect(0.09, 0.08), Vector((0, 1, 0)))
        block(keepers, (ROLLER_X / 2 - 0.02, y, ROLLER_Z), (ROLLER_X + 0.10, 0.09, 0.10), 0.012)
    along = Matrix.Rotation(math.radians(-90), 4, "X")
    lathe(keepers, Matrix.Translation((ROLLER_X, -2.30, ROLLER_Z)) @ along, [(0.07, 0.0), (0.07, 5.20)], 10)
    for y in (-CHAIN_Y, CHAIN_Y, WEIGHT_Y):
        lathe(keepers, Matrix.Translation((ROLLER_X, y - 0.11, ROLLER_Z)) @ along, [(0.17, 0.0), (0.17, 0.03), (0.11, 0.05), (0.11, 0.17), (0.17, 0.19), (0.17, 0.22)], 12)
    # Груз: кованый гранёный колокол с кольцом
    top = 3.30
    lathe(weight, Matrix.Translation((ROLLER_X + 0.12, WEIGHT_Y, 0)), [(0.20, top - 1.10), (0.26, top - 1.04), (0.26, top - 0.86), (0.22, top - 0.80), (0.22, top - 0.34), (0.26, top - 0.28), (0.26, top - 0.18), (0.10, top - 0.06), (0.05, top)], 8, smooth=False)
    sweep(weight, [Vector((ROLLER_X + 0.12 + 0.07 * math.cos(a), WEIGHT_Y, top + 0.06 + 0.07 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))], circle(0.02, 6), Vector((0, 1, 0)), closed=True, smooth=True)
    for y, x, low in ((-CHAIN_Y, ROLLER_X - 0.12, None), (CHAIN_Y, ROLLER_X - 0.12, None), (WEIGHT_Y, ROLLER_X + 0.12, top + 0.13)):
        start = Vector((x, y, ROLLER_Z - 0.02))
        end = Vector((0.30, y, BOLT_Z + 0.27)) if low is None else Vector((x, y, low))
        links(chain, start, end)
    for bm in (bolt, keepers, weight, chain):
        solid(bm)


def links(bm, start, end, pitch=0.115):
    """Цепь из овальных звеньев, соседние повёрнуты на 90°."""
    count = max(2, round((end - start).length / pitch))
    axis = (end - start).normalized()
    side = Vector((0, 1, 0))
    for i in range(count):
        center = start.lerp(end, (i + 0.5) / count)
        flat = side if i % 2 else axis.cross(side).normalized()
        normal = axis.cross(flat)
        path = [center + flat * (0.040 * math.cos(a)) + axis * (0.078 * math.sin(a)) for a in (math.tau * k / 8 for k in range(8))]
        sweep(bm, path, circle(0.013, 4), normal, closed=True, smooth=True)


# ---------------------------------------------------------------- глухой портал южного рукава
def build_blind_portal(stone, detail):
    """Портал напротив башенного: заложен камнем, в кладке — большой рельефный масверк."""
    place = along_wall()
    add_face(stone, [place(u, w, 0) for u, w in DOOR.curve(0.02)], FRONT, 0)
    for side in (-1, 1):
        blind_lancet(detail, side * 0.82, 0.62, 0.55, 3.0, 1.05, place, 0.15, 0.12, trefoil=True, steps=7)
    blind_roundel(detail, (0.0, 4.75), 0.62, place, 6)
    beam(detail, -1.68, 1.68, [(-0.01, 0.42), (0.10, 0.36), (0.10, 0.0)], place, 0)
    bar(detail, DOOR.curve(-0.06), 0.14, -0.01, 0.13, place, 0)


forge.clear()
M = plan.materials()
S, T, D, OAK, IRON, STEEL = (M[k] for k in ("STONE", "TRIM", "SHADE", "OAK", "IRON", "STEEL"))
SCREEN = {"Wall": [S], "Trim": [T], "Detail": [T, D]}
plan.spaced({
    "act3_choir_screen": (screen([(-1.62, 1.62)], []), SCREEN),
    "act3_choir_screen_gap": (screen([(-1.62, -1.16), (1.16, 1.62)], [-1.12, 1.12], 0.46), SCREEN),
    "act3_choir_screen_west": (screen([(-1.26, 1.02)], [1.10]), SCREEN),
    "act3_choir_stall": (build_high_stall, {"Wood": [OAK], "Carving": [OAK, D]}),
    "act3_choir_bench": (build_low_stall, {"Wood": [OAK], "Carving": [OAK, D]}),
    "act3_high_altar": (build_altar, {"Body": [S], "Detail": [T, D], "Mensa": [T]}),
    "act3_statue_plinth": (build_plinth, {"Body": [S], "Detail": [T, D]}),
    "act3_tower_door": (build_tower_door, {"LeafLeft": [OAK], "LeafRight": [OAK], "IronLeft": [IRON], "IronRight": [IRON], "Bolt": [STEEL], "Keepers": [IRON],
                                           "Counterweight": [STEEL], "Chain": [STEEL]}),
    "act3_blind_portal": (build_blind_portal, {"Wall": [S], "Detail": [T, D]}),
}, ROOT, "act3_props", 7.0)
