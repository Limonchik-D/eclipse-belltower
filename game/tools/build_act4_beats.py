"""Акт IV, крыша и рана: такелажный крюк на ферме колокола, обрывок стяга у горгульи, пролом в южном парапете, двор за ним и решётка его дренажной арки.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_beats.py
Сохраняет assets_raw/models/act4_beats.blend и game/assets/models/act4_{frame_hook,gargoyle_banner,roof_bay_breach,yard,yard_grille}.glb. Оси — как в act4_plan.py.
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
from build_act4_roof import ROOF_LEAD, SHELL, WALK, roof_bay, tree
from forge import bezier, block, circle, lathe, rect, sweep
from gothic import Arch, add_face, bar, grid, panel, pierced_panel, reveal, slab, turned_wall

ROOT = TOOLS.parents[1]
UP, OUT = Vector((0, 0, 1)), Vector((1, 0, 0))


def frame_hook(iron, oak):
    """Ржавый такелажный крюк на обрывке цепи и расщеплённый скол бруса. Начало — на наружной грани ригеля, посередине его высоты, +X — к проходу."""
    # Кованая накладка с проушиной
    box(iron, (0.0, -0.075, -0.11), (0.022, 0.075, 0.11), 0, skip=((-1, 0, 0),))
    sweep(iron, [Vector((0.02, 0, 0.035)), Vector((0.085, 0, 0.02)), Vector((0.085, 0, -0.045)), Vector((0.02, 0, -0.06))], rect(0.026, 0.026), Vector((0, 1, 0)))
    # Два звена: каждое следующее повёрнуто поперёк
    for z, across in ((-0.095, Vector((0, 1, 0))), (-0.195, Vector((1, 0, 0)))):
        side = Vector((1, 0, 0)) if across.y else Vector((0, 1, 0))
        ring = [Vector((0.07, 0, z)) + side * (0.034 * math.cos(a)) + UP * (0.066 * math.sin(a)) for a in (math.tau * k / 6 for k in range(6))]
        sweep(iron, ring, rect(0.020, 0.020), across, closed=True)
    # Крюк: шейка, глубокий изгиб и вытянутое острие, глядящее в проход
    spine = [Vector((0.07, 0, -0.245)), Vector((0.065, 0, -0.33))] + bezier((0.065, 0, -0.33), (0.02, 0, -0.52), (0.21, 0, -0.56), (0.235, 0, -0.36), 5)[1:]
    sweep(iron, spine, circle(0.021, 5), Vector((0, 1, 0)), taper=0.22, smooth=True)
    # Скол бруса: рваные щепки торчат наружу
    for y, z, length, lean, size in ((0.30, 0.03, 0.27, 0.14, 0.055), (0.375, -0.04, 0.17, -0.05, 0.045), (0.24, -0.08, 0.13, 0.03, 0.040)):
        base = [Vector((-0.02, y + a * size, z + b * size)) for a, b in ((-1, -0.5), (0.8, -0.8), (0.4, 0.9))]
        tip = Vector((length, y + lean, z + length * 0.30))
        middle = sum(base, Vector()) / 3
        for i in range(3):
            p, q = base[i], base[(i + 1) % 3]
            add_face(oak, [p, q, tip], (p + q) / 2 - middle, 0)


def gargoyle_banner(staff, cloth):
    """Обрывок стяга на кованом древке за спинкой пьедестала. Полотнище продолжает плечо там, где у горгульи обломано крыло: издали это вторая рука.
    Древко отнесено от камня на кронштейнах, полотнище уходит назад: в самый сильный порыв оно не достаёт до крыла (check_act4, часть banner).
    Начало — на коньке под горгульей, +X — на юг, по ветру. UV.x полотнища: 0 — у древка, 1 — у рваного края."""
    foot, top = Vector((0.24, 0.84, -0.05)), Vector((0.42, 0.90, 3.30))
    sweep(staff, [foot, top], circle(0.026, 6), Vector((0, 1, 0)), taper=0.8, smooth=True)
    axis = (top - foot).normalized()
    lathe(staff, Matrix.Translation(top), [(0.020, -0.02), (0.045, 0.02), (0.018, 0.06), (0.030, 0.10), (0.003, 0.24)], 6, smooth=False)
    for h in (0.42, 0.62):
        p = foot + axis * h
        box(staff, (p.x - 0.03, 0.50, p.z - 0.022), (p.x + 0.03, p.y + 0.04, p.z + 0.022))
    # Полотнище: рваный край длинными языками, снизу короче
    rng = random.Random(5)
    columns, rows = 9, 7
    reach = [1.62, 1.90, 1.40, 1.72, 1.12, 1.34, 0.74]
    points = []
    for j in range(rows):
        v = j / (rows - 1)
        anchor = top - axis * (0.10 + 1.15 * v)
        line = []
        for i in range(columns):
            u = i / (columns - 1)
            sag = -0.10 * u * u - 0.10 * u * v
            line.append(anchor + Vector((reach[j] * u, 0.09 * math.sin(u * 7.5 + v * 1.7) * u + 0.14 * u, sag + rng.uniform(-0.02, 0.02) * u)))
        points.append(line)
    uv = cloth.loops.layers.uv.new("UVMap")
    for j in range(rows - 1):
        for i in range(columns - 1):
            # Прорехи: у края между языками и одна посередине
            if (i >= columns - 3 and j in (1, 4)) or (i, j) == (4, 3):
                continue
            corners = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
            face = add_face(cloth, [points[a][b] for a, b in corners], Vector((0, -1, 0)), 0, smooth=True)
            for loop in face.loops:
                a, b = min(corners, key=lambda c: (points[c[0]][c[1]] - loop.vert.co).length)
                loop[uv].uv = (b / (columns - 1), 1.0 - a / (rows - 1))


BREACH = (0.98, 3.10)


def roof_bay_breach(lead, stone, trim, tracery, glass, leading, iron):
    """Травея, где упавший камень выломал звено южного парапета: через пролом виден двор."""
    roof_bay(lead, stone, trim, tracery, glass, leading, BREACH)
    rng = random.Random(4)
    x = WALK + 0.15
    # Обломанный цоколь: рваный край не выше колена
    blocks = [(0.0, 0.66), (0.10, 0.58), (0.16, 0.34), (0.36, 0.30), (0.42, 0.15), (0.78, 0.17), (0.84, 0.08), (1.22, 0.05), (1.30, 0.14), (1.58, 0.16), (1.66, 0.36), (1.92, 0.42), (1.98, 0.70), (BREACH[1] - BREACH[0], 0.74)]
    line = [(BREACH[0] + y, h) for y, h in blocks]
    for t, out in ((-0.15, -1), (0.15, 1)):
        for (y0, h0), (y1, h1) in zip(line, line[1:]):
            add_face(trim, [Vector((x + t, y0, 0)), Vector((x + t, y1, 0)), Vector((x + t, y1, h1)), Vector((x + t, y0, h0))], Vector((out, 0, 0)), 0)
    grid(trim, [[Vector((x + t, y, h)) for y, h in line] for t in (-0.15, 0.15)], 0, lambda c: UP, smooth=False)
    for (y, h), out in ((line[0], -1), (line[-1], 1)):
        add_face(trim, [Vector((x + t, y, z)) for t, z in ((-0.15, 0), (0.15, 0), (0.15, h), (-0.15, h))], Vector((0, out, 0)), 0)
    # Погнутая железная тяга, что шла внутри поручня: дальше не пройти
    y0, y1 = BREACH
    bent = bezier((x, y0 - 0.1, 0.95), (x + 0.10, y0 + 0.5, 0.55), (x + 0.45, y1 - 0.8, 0.34), (x, y1 + 0.1, 0.95), 9)
    sweep(iron, bent, circle(0.022, 6), Vector((0, 0, 1)), smooth=True)
    # Железные штыри, на которых стояли балясины
    for y, height, lean in ((0.56, 0.62, -0.05), (1.10, 0.56, 0.06), (1.62, 0.72, 0.03)):
        sweep(iron, [Vector((x, y0 + y, 0.05)), Vector((x + 0.02, y0 + y + lean * 0.3, height * 0.6)), Vector((x + 0.07, y0 + y + lean, height))], circle(0.026, 6), Vector((0, 1, 0)), taper=0.8, smooth=True)
    # Обломки поручня в желобе, у самого края
    for y, back, size in ((1.25, 0.34, 0.20), (1.62, 0.42, 0.12), (2.72, 0.36, 0.17), (2.35, 0.30, 0.09)):
        turn = Matrix.Translation((x - back, y, size * 0.45)) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X")
        ring = [[turn @ Vector((a * size * 0.8, b * size * k, c * size * 0.5)) for a, c in ((-1, -1), (1, -1), (0.8, 1), (-0.9, 0.7))] for b, k in ((-1, 1.0), (1, 0.8))]
        grid(trim, ring, 0, lambda c, m=turn.translation.copy(): c - m, closed=True, smooth=False)
        for row, s in zip(ring, (-1, 1)):
            add_face(trim, row, turn.to_3x3() @ Vector((0, s, 0)), 0)


WALL, THICK, FENCE = 3.6, 1.1, 46.0
# Арка низкая: человек проходит в неё согнувшись
ARCH_HALF, ARCH_SPRING = 0.85, 0.85


def yard(earth, stone, trim, lead, dark):
    """Церковный двор за южным парапетом: внешняя ограда с дренажной аркой, сторожка, склеп и покосившиеся кресты. Нужен только сверху.
    Начало — порог дренажной арки на внутренней грани ограды, +X — наружу, на юг, +Y — на восток."""
    rng = random.Random(23)
    add_face(earth, [Vector((x, y, 0.0)) for x, y in ((-34, -FENCE), (26, -FENCE), (26, 34), (-34, 34))], UP, 0)
    # Тропа к арке: протоптанная полоса чуть светлее земли
    track = [(-13.5, -22.0), (-8.0, -17.5), (-5.2, -12.0), (-4.2, -6.5), (-2.6, -2.0), (0.0, 0.0), (6.0, 1.2)]
    rows = []
    for k, (x, y) in enumerate(track):
        a, b = Vector((*track[max(k - 1, 0)], 0)), Vector((*track[min(k + 1, len(track) - 1)], 0))
        side = (b - a).normalized().cross(UP) * rng.uniform(0.55, 0.85)
        rows.append([Vector((x, y, 0.03)) - side, Vector((x, y, 0.03)) + side])
    grid(stone, rows, 0, lambda c: UP, smooth=False)
    # Ограда: арка с тёмным ходом насквозь, по сторонам глухая стена с контрфорсами и скатным верхом
    arch = Arch(ARCH_HALF, 0.86, ARCH_SPRING, 5, base=0.0)
    for x, angle in ((0.0, 180.0), (THICK, 0.0)):
        face = turned_wall(x, 0.0, angle)
        pierced_panel(stone, -3.0, 3.0, 0.0, WALL, [(0.0, arch, 0.0)], face)
        bar(trim, arch.curve(0.10), 0.26, -0.02, 0.14, face, 0)
    reveal(dark, arch, turned_wall(0.0, 0.0, 180.0), -THICK, 0.0)
    for y0, y1 in ((-FENCE, -3.0), (3.0, 34.0)):
        box(stone, (0.0, y0, 0.0), (THICK, y1, WALL), 0, skip=((0, 0, -1), (0, 0, 1)))
    grid(trim, [[Vector((x, y, z)) for x, z in ((-0.14, WALL - 0.10), (-0.14, WALL + 0.04), (THICK / 2, WALL + 0.55), (THICK + 0.14, WALL + 0.04), (THICK + 0.14, WALL - 0.10))] for y in (-FENCE, 34.0)], 0, lambda c: Vector((c.x - THICK / 2, 0, 0.6)), smooth=False)
    for k in range(-7, 6):
        y = 6.0 * k + (2.6 if k >= 0 else 2.2)
        if abs(y) > 2.0:
            box(trim, (-0.55, y - 0.42, 0.0), (0.0, y + 0.42, WALL - 0.75), 0, skip=((1, 0, 0), (0, 0, -1)))
    # Сторожка у арки: каменный сруб под крутой кровлей
    house(stone, lead, dark, trim, Vector((-3.6, 8.6, 0)), 0.0, 2.3, 3.0, 2.6, 2.3)
    # Склеп у тропы: огонёк на миг уходит за него
    house(stone, lead, dark, trim, Vector((-8.4, -9.4, 0)), 14.0, 1.5, 2.1, 2.3, 1.5)
    # Кресты и плиты, все покосились
    spots = [(-6.9, -14.6), (-9.8, -13.4), (-11.8, -15.2), (-2.2, -13.2), (-1.9, -9.0), (-2.4, -17.0), (-6.4, -4.6), (-9.3, -3.4), (-12.4, -5.2), (-7.4, 0.6), (-10.8, 2.2), (-14.6, -9.6), (-15.2, -1.4), (-6.2, -20.4), (-12.6, -20.6), (-14.2, 5.4)]
    for i, (x, y) in enumerate(spots):
        lean = Matrix.Translation((x, y, -0.05)) @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.22, 0.22), 4, "X") @ Matrix.Rotation(rng.uniform(-0.12, 0.12), 4, "Y")
        if i % 3 == 0:
            grave_cross(trim, lean, rng.uniform(1.35, 1.8))
        else:
            headstone(trim, lean, rng.uniform(0.8, 1.15))
    for x, y in ((-13.0, -12.4), (-4.6, 3.6), (-17.0, 1.0)):
        tree(dark, Vector((x, y, 0)), rng)


def house(stone, lead, dark, trim, center, angle, half_x, half_y, wall, rise):
    """Постройка под двускатной кровлей, конёк вдоль Y. Дверь — тёмный проём со стороны собора."""
    turn = Matrix.Translation(center) @ Matrix.Rotation(math.radians(angle), 4, "Z")
    at = lambda x, y, z: turn @ Vector((x, y, z))
    flat = turn.to_3x3()
    for s in (-1, 1):
        add_face(stone, [at(s * half_x, -half_y, 0), at(s * half_x, half_y, 0), at(s * half_x, half_y, wall), at(s * half_x, -half_y, wall)], flat @ Vector((s, 0, 0)), 0)
        add_face(stone, [at(-half_x, s * half_y, 0), at(half_x, s * half_y, 0), at(half_x, s * half_y, wall), at(0, s * half_y, wall + rise), at(-half_x, s * half_y, wall)], flat @ Vector((0, s, 0)), 0)
        eave = 0.28
        drop = rise * eave / half_x
        # Скат — плита толщиной 5 см: её край видно и снизу
        low, high = Vector((s * (half_x + eave), 0, wall - drop)), Vector((0, 0, wall + rise + 0.04))
        sheet = [[at(p.x, y, p.z) for p in (low, high, high - UP * 0.05, low - UP * 0.05)] for y in (-half_y - 0.2, half_y + 0.2)]
        middle = sum(sheet[0] + sheet[1], Vector()) / 8
        grid(lead, sheet, 0, lambda c, m=middle: (c - m).dot(flat @ Vector((s * rise, 0, half_x))) * (flat @ Vector((s * rise, 0, half_x))), closed=True, smooth=False)
        for row, out in zip(sheet, (-1, 1)):
            add_face(lead, row, flat @ Vector((0, out, 0)), 0)
    add_face(dark, [at(-half_x - 0.02, y, z) for y, z in ((-0.5, 0), (0.5, 0), (0.5, 1.6), (0, 2.1), (-0.5, 1.6))], flat @ Vector((-1, 0, 0)), 0)
    timber(trim, at(0, -half_y - 0.25, wall + rise + 0.05), at(0, half_y + 0.25, wall + rise + 0.05), 0.16, 0.14, up=(0, 0, 1))


def grave_cross(bm, place, height):
    arm, beam_z = height * 0.30, height * 0.70
    turn = lambda x, y, z: place @ Vector((x, y, z))
    side = place.to_3x3() @ Vector((1, 0, 0))
    board(bm, turn(0, 0, 0), turn(0, 0, height), 0.16, 0.13, up=side)
    board(bm, turn(0, -arm, beam_z), turn(0, arm, beam_z), 0.13, 0.16, up=side)


def headstone(bm, place, height):
    """Надгробная плита со стрельчатым верхом."""
    outline = [(-0.34, 0.0), (0.34, 0.0), (0.34, height * 0.68), (0.18, height * 0.90), (0.0, height), (-0.18, height * 0.90), (-0.34, height * 0.68)]
    rows = [[place @ Vector((x, y, z)) for y, z in outline] for x in (-0.08, 0.08)]
    middle = place @ Vector((0, 0, height / 2))
    grid(bm, rows, 0, lambda c: c - middle, closed=True, smooth=False)
    for row, s in zip(rows, (-1, 1)):
        add_face(bm, row, place.to_3x3() @ Vector((s, 0, 0)), 0)


def yard_grille(iron):
    """Кованая решётка дренажной арки под навесным замком. Стоит, если Послушника не спасли. Прутья толстые: на неё смотрят с крыши, с 36 м."""
    arch = Arch(ARCH_HALF, 0.86, ARCH_SPRING, 5, base=0.0)
    face = turned_wall(0.0, 0.0, 180.0)
    curve = arch.curve()

    def top(u):
        for (u0, w0), (u1, w1) in zip(curve, curve[1:]):
            if u0 != u1 and min(u0, u1) <= u <= max(u0, u1):
                return w0 + (w1 - w0) * (u - u0) / (u1 - u0)
        return ARCH_SPRING

    for k in range(-3, 4):
        u = 0.24 * k
        block(iron, tuple(face(u, top(u) / 2, -0.16)), (0.08, 0.08, top(u)), 0.012)
    for w in (0.30, 0.86, 1.30):
        half = max(u for u in (i * 0.01 for i in range(86)) if top(u) >= w)
        block(iron, tuple(face(0.0, w, -0.10)), (0.06, half * 2, 0.10), 0.012)
    # Навесной замок с дужкой на средней перекладине
    block(iron, tuple(face(0.12, 0.62, -0.03)), (0.10, 0.26, 0.26), 0.03)
    sweep(iron, [Vector(face(0.12 + 0.08 * math.cos(a), 0.74 + 0.16 * math.sin(a), -0.03)) for a in [math.pi * i / 8 for i in range(9)]], circle(0.024, 8), Vector((1, 0, 0)))


def main():
    m = plan.materials()
    modules = {
        "act4_frame_hook": (frame_hook, {"HookIron": [m["IRON"]], "HookSplinters": [m["OAK"]]}),
        "act4_gargoyle_banner": (gargoyle_banner, {"Staff": [m["IRON"]], "Cloth": [forge.material("BannerCloth", 0.05)]}),
        "act4_roof_bay_breach": (roof_bay_breach, {"Lead": [ROOF_LEAD], **SHELL, "Glass": [m["GLASS"]], "Leading": [m["TRIM"], m["SHADE"], m["LEAD"]], "Iron": [m["IRON"]]}),
        "act4_yard_grille": (yard_grille, {"Grille": [m["TRIM"]]}),
        "act4_yard": (yard, {"Earth": [forge.material("OakDark", 0.3)], "Stone": [m["STONE"]], "Trim": [m["TRIM"]], "Lead": [ROOF_LEAD], "Dark": [m["GLASS"]]}),
    }
    plan.spaced(modules, ROOT, "act4_beats", 60.0)


if __name__ == "__main__":
    main()
