"""Механизм Окна-Розы на западной трибуне: стойка со штурвалом, кольца кованой заслонки с приводом и каменная табличка.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/rose_mechanism.blend и game/assets/models/: rose_wheel_stand.glb, rose_shutters.glb, rose_tablet.glb.
Лицо моделей в -Y (в Godot +Z), к игроку. У стойки и таблички ноль на полу, у заслонки — в середине Розы.
Привод виден целиком: ось штурвала → короб у стены → граненый вал → шестерня у своего кольца заслонки.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

import sigils
from forge import circle, clear, export, hoop, lathe, material, new_collection, prism, rect, sweep
from gothic import Arch, add_face, bar, chamfered, circle_path, finish, foil_path, grid, slab

# Середина циферблата над полом, вынос оси до стены за стойкой
AXIS_W, WALL_T = 1.42, -1.58
DIAL_R, SIGN_R, ROUNDEL_R = 0.68, 0.475, 0.135
# Кольца заслонки: внутренний и внешний радиус. Порядок — внешнее, среднее, внутреннее
RINGS = [(1.99, 2.83), (1.09, 1.90), (0.20, 1.00)]
UP = Vector((0, 0, 1))


def place(u, w, t):
    return Vector((u, -t, w))


def facing(u, w, t):
    """Матрица точёной детали: ось смотрит на зрителя."""
    return Matrix.Translation(place(u, w, t)) @ Matrix.Rotation(math.radians(90), 4, "X")


def solid(collection, name, bm, materials, location=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, name, bm, materials)
    collection.objects[name].location = location


def shell(collection, name, bm, materials, location=(0, 0, 0)):
    """Резьба: грани уже повёрнуты вручную."""
    finish(collection, name, bm, materials)
    collection.objects[name].location = location


def pierced(bm, outer, inner, t0, t1, mat=0):
    """Пластина со сквозным отверстием: в контурах поровну точек."""
    rows = []
    for a, b in zip(outer, inner):
        rows.append([place(*a, t0), place(*a, t1), place(*b, t1), place(*b, t0)])
    n = len(rows)
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    for i in range(n):
        p, q = verts[i], verts[(i + 1) % n]
        for k in range(4):
            bm.faces.new((p[k], q[k], q[(k + 1) % 4], p[(k + 1) % 4])).material_index = mat


def teeth(bm, radius, count, height, width, t0, t1):
    for k in range(count):
        a = math.tau * k / count
        out, side = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a)))
        root, tip = out * (radius - 0.008), out * (radius + height)
        prism(bm, [tuple(root - side * width / 2), tuple(tip - side * width * 0.3), tuple(tip + side * width * 0.3), tuple(root + side * width / 2)], -t1, -t0)


# ---------------------------------------------------------------- стойка и штурвал
def build_stand(stone, dark, iron, rng):
    """Каменный устой: гранёный цоколь, пучок колонок с глухими нишами, циферблат и щипец с фиалом за ним."""
    slab(stone, chamfered(-0.46, 0.46, 0.36, 0.13), [(0.0, 0.0), (0.0, 0.11), (-0.035, 0.15), (-0.035, 0.20), (-0.09, 0.25), (-0.11, 0.30)], 0, bottom=False)
    slab(stone, chamfered(-0.25, 0.25, 0.20, 0.07), [(0.02, 0.28), (0.0, 0.33), (0.0, 0.56), (0.05, 0.61), (0.05, 0.65), (0.11, 0.70), (0.11, 0.76)], 0, bottom=False)
    for x in (-0.25, 0.25):
        for y in (-0.19, 0.19):
            lathe(stone, Matrix.Translation((x, y, 0.27)), [(0.070, 0.0), (0.070, 0.03), (0.042, 0.06), (0.042, 0.26), (0.052, 0.28), (0.046, 0.30), (0.075, 0.36)], 8)
    front = lambda u, w, t: place(u, w, 0.20 + t)
    # Тёмная ниша, в ней стоят засечки номера: Mark1–Mark3
    niche = Arch(0.135, 0.13, 0.46, 5, base=0.345)
    add_face(dark, [front(u, w, 0.004) for u, w in niche.curve()], Vector((0, -1, 0)), 0)
    bar(stone, niche.curve(0.012), 0.032, 0.0, 0.035, front, 0)
    # Циферблат
    lathe(stone, facing(0, AXIS_W, 0), [(DIAL_R - 0.10, -0.10), (DIAL_R - 0.02, -0.08), (DIAL_R, -0.04), (DIAL_R, 0.05), (DIAL_R - 0.025, 0.085), (DIAL_R - 0.05, 0.075), (DIAL_R - 0.065, 0.055)], 40)
    dial = lambda u, w, t: place(u, AXIS_W + w, 0.055 + t)
    # Между медальонами — резные клинья, внутри круга — двойная тяга
    for k in range(6):
        a = math.radians(60 * k + 30)
        spot = (0.50 * math.sin(a), 0.50 * math.cos(a))
        bar(stone, foil_path(spot, 0.040, 0.042, [90 - 60 * k - 30 + d for d in (-120, 0, 120)], 3), 0.018, 0.0, 0.026, dial, 0, closed=True)
        out = Vector((math.sin(a), math.cos(a)))
        side = Vector((out.y, -out.x))
        sigils.boss(stone, [tuple(out * 0.595), tuple(out * 0.625 + side * 0.10), tuple(out * 0.628 - side * 0.10)], 0.0, 0.022, dial, 0)
    for k, sign in enumerate(sigils.ROSE_SIGNS):
        a = math.radians(60 * k)
        sigils.roundel_parts(stone, dark, sign, (SIGN_R * math.sin(a), SIGN_R * math.cos(a)), ROUNDEL_R, dial, 0.0, 16)
    sigils.disc(dark, (0, 0), 0.315, dial, 0.003, 0, 28)
    sigils.ring(stone, (0, 0), [(0.335, 0.0), (0.330, 0.022), (0.312, 0.022), (0.305, 0.003)], dial, 0, 32)
    # Трещины и сколы
    for start, heading, length in (((-0.20, 0.60), 250, 0.34), ((0.56, -0.28), 170, 0.26), ((0.30, 0.55), 330, 0.16)):
        sigils.crack(dark, start, heading, length, 0.014, dial, 0.0035, rng, 0)
    sigils.crack(dark, (-0.10, 0.60), 260, 0.26, 0.012, lambda u, w, t: place(u, w, 0.20 + t), 0.004, rng, 0)
    # Спинка за шестернёй и щипец над циферблатом
    prism(stone, [(-0.17, 0.70), (0.17, 0.70), (0.17, 2.12), (0.21, 2.19), (-0.21, 2.19), (-0.17, 2.12)], 0.20, 0.30, 0.012)
    prism(stone, [(-0.25, 2.18), (0.25, 2.18), (0.0, 2.56)], 0.17, 0.32, 0.012)
    bar(dark, foil_path((0, 2.29), 0.036, 0.040, [90, 210, 330], 4), 0.022, -0.17, -0.155, place, 0, closed=True)
    for side in (-1, 1):
        for part in (0.25, 0.6):
            lathe(stone, Matrix.Translation(place(side * 0.25 * (1 - part), 2.18 + 0.38 * part, -0.245)) @ Matrix.Rotation(math.radians(side * 57), 4, "Y"), [(0.026, -0.02), (0.040, 0.03), (0.014, 0.055), (0.034, 0.08), (0.0, 0.115)], 6)
    lathe(stone, Matrix.Translation(place(0, 2.52, -0.245)), [(0.034, 0.0), (0.024, 0.06), (0.050, 0.085), (0.022, 0.11), (0.030, 0.16), (0.0, 0.26)], 8)
    # Кованые скобы на цоколе и защёлка над шестернёй
    for z in (0.355, 0.535):
        sweep(iron, [Vector((x, y, z)) for x, y in chamfered(-0.262, 0.262, 0.212, 0.075)], rect(0.012, 0.030), UP, closed=True)
    for x in (-0.18, 0.18):
        for z in (0.355, 0.535):
            lathe(iron, facing(x, z, 0.218), [(0.017, 0.0), (0.017, 0.006), (0.006, 0.016)], 8)
    sweep(iron, [place(u, w, -0.14) for u, w in ((0.20, 2.14), (0.30, 2.10), (0.315, 2.11), (0.235, 2.19))], rect(0.035, 0.030), Vector((0, 1, 0)), closed=True)


def build_marks(collection):
    """Номер кольца заслонки: одна, две или три засечки в нише цоколя."""
    for number in (1, 2, 3):
        bm = bmesh.new()
        for k in range(number):
            u = (k - (number - 1) / 2) * 0.062
            sigils.boss(bm, [(u - 0.017, 0.52), (u + 0.017, 0.52), (u + 0.008, 0.365), (u - 0.008, 0.365)], 0.0, 0.02, lambda a, w, t: place(a, w, 0.204 + t), 0)
        shell(collection, f"Mark{number}", bm, [TRIM])


def build_wheel(bm, steel):
    """Кованое колесо вокруг своей оси: шестерня за камнем, витые спицы, рукояти и хомут-указатель, который охватывает выбранный знак.
    steel — светлые спицы и обод: на чёрном поле в середине диска чёрных не видно."""
    # Шестерня торчит из-за циферблата
    pierced(bm, circle_path((0, 0), 0.735, 40), circle_path((0, 0), 0.60, 40), -0.165, -0.115)
    teeth(bm, 0.735, 30, 0.045, 0.075, -0.165, -0.115)
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        sweep(bm, [Vector((0.05 * math.cos(a), 0.14, 0.05 * math.sin(a))), Vector((0.62 * math.cos(a), 0.14, 0.62 * math.sin(a)))], rect(0.06, 0.03), Vector((0, 1, 0)))
    # Ось до стены: гранёная, чтобы было видно вращение
    lathe(bm, facing(0, 0, 0), [(0.036, WALL_T), (0.036, 0.20)], 6, smooth=False)
    for t in (-0.42, -1.30):
        lathe(bm, facing(0, 0, 0), [(0.036, t), (0.062, t + 0.02), (0.062, t + 0.07), (0.036, t + 0.09)], 6, smooth=False)
    # Ступица, обод и спицы
    lathe(steel, facing(0, 0, 0), [(0.075, 0.075), (0.090, 0.10), (0.090, 0.15), (0.062, 0.175), (0.066, 0.20), (0.030, 0.235), (0.0, 0.245)], 12)
    hoop(steel, facing(0, 0, 0), [(0.285 + 0.020 * math.cos(math.tau * k / 8), 0.150 + 0.020 * math.sin(math.tau * k / 8)) for k in range(8)], 28)
    for k in range(6):
        a = math.radians(90 - 60 * k)
        out, side = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        spot = lambda r, s=0.0, t=0.150: out * r + side * s + Vector((0, -t, 0))
        turn = Matrix.Translation(spot(0.0)) @ Matrix(((out.x, side.x, 0, 0), (0, 0, -1, 0), (out.z, side.z, 0, 0), (0, 0, 0, 1))) @ Matrix.Rotation(math.radians(90), 4, "Y")
        lathe(steel, turn, [(0.017, 0.07)] + [(0.016, 0.09 + 0.028 * j) for j in range(7)] + [(0.017, 0.28)], 4, smooth=False, twist=math.radians(260))
        # Завитки у обода
        for s in (-1, 1):
            curl = [spot(0.275, s * 0.012), spot(0.235, s * 0.045), spot(0.195, s * 0.058), spot(0.180, s * 0.036), spot(0.198, s * 0.028)]
            sweep(steel, curl, circle(0.0075, 6), Vector((0, 1, 0)), taper=0.6, smooth=True)
        if k:
            lathe(steel, turn, [(0.015, 0.30), (0.024, 0.318), (0.013, 0.330)], 8)
    # Рукояти на ободе смотрят на игрока
    for k in range(3):
        a = math.radians(30 + 120 * k)
        lathe(steel, facing(0.285 * math.cos(a), 0.285 * math.sin(a), 0), [(0.016, 0.16), (0.013, 0.185), (0.024, 0.215), (0.026, 0.255), (0.012, 0.285), (0.0, 0.292)], 8)
    # Указатель: остриё и хомут вокруг медальона
    hoop(bm, facing(0, SIGN_R, 0), [(ROUNDEL_R + 0.030, 0.105), (ROUNDEL_R + 0.030, 0.140), (ROUNDEL_R + 0.004, 0.140), (ROUNDEL_R + 0.004, 0.105)], 24, smooth=False)
    prism(bm, [(-0.030, 0.300), (0.030, 0.300), (0.020, 0.345), (-0.020, 0.345)], -0.150, -0.110)
    prism(bm, [(-0.042, 0.632), (0.042, 0.632), (0.0, 0.715)], -0.140, -0.105)
    for side in (-1, 1):
        curl = [Vector((side * x, -0.125, z)) for x, z in ((0.150, 0.535), (0.185, 0.560), (0.200, 0.595), (0.182, 0.612), (0.170, 0.596))]
        sweep(bm, curl, circle(0.010, 6), Vector((0, 1, 0)), taper=0.6, smooth=True)


# ---------------------------------------------------------------- заслонка Розы
def blade(middle, half, r0, r1, steps=5):
    """Лист заслонки: стрельчатый к ободу, контур в координатах кольца."""
    spot = lambda a, r: (r * math.sin(math.radians(middle + a)), r * math.cos(math.radians(middle + a)))
    left = [(-half * f, r0 + (r1 - r0) * g) for f, g in ((0.55, 0.0), (0.86, 0.16), (1.0, 0.36), (0.94, 0.58), (0.62, 0.82), (0.0, 1.0))]
    points = left + [(-a, r) for a, r in reversed(left[:-1])]
    return [spot(a, r) for a, r in points] + [spot(0.0, r0 - (r1 - r0) * 0.04)]


def build_ring(bm, r0, r1):
    """Кольцо диафрагмы: два обода, пять глухих листов с просветом и одно открытое окно на 12 часах, отмеченное коронкой."""
    steps = 48 if r1 > 1.5 else 32
    for a, b in ((r1, r1 - 0.075), (r0 + 0.075, r0)):
        pierced(bm, circle_path((0, 0), a, steps), circle_path((0, 0), b, steps), 0.0, 0.045)
    teeth(bm, r1, steps, 0.035, 0.09, 0.005, 0.040)
    for k in range(6):
        edge = math.radians(60 * k + 30)
        out = Vector((math.sin(edge), 0, math.cos(edge)))
        sweep(bm, [out * (r0 + 0.04) + Vector((0, -0.022, 0)), out * (r1 - 0.04) + Vector((0, -0.022, 0))], rect(0.045, 0.040), Vector((0, 1, 0)))
        if k == 0:
            continue
        half = math.degrees(min(0.40 * (r0 + r1) / 2, (r1 - r0) * 0.72) / ((r0 + r1) / 2))
        outer = blade(60 * k, half, r0 + 0.10, r1 - 0.09)
        # Просвет повторяет лист: втрое меньше, вокруг его середины
        middle = Vector((math.sin(math.radians(60 * k)), math.cos(math.radians(60 * k)))) * (r0 + (r1 - r0) * 0.47)
        inner = [tuple(middle + (Vector(p) - middle) * 0.30) for p in outer]
        pierced(bm, outer, inner, 0.008, 0.032)
    # Коронка над открытым окном
    for a in (-9, 0, 9):
        a = a * 1.6 / r1
        spot = lambda da, r: (r * math.sin(math.radians(a + da)), r * math.cos(math.radians(a + da)))
        w = 5.0 / r1
        prism(bm, [spot(-w, r1 - 0.07), spot(w, r1 - 0.07), spot(0, r1 - (0.24 if a == 0 else 0.17))], -0.045, 0.0)


def rod(collection, name, a, b):
    """Гранёный вал с муфтой и коническими шестернями на концах, крутится вокруг своей оси Z."""
    length = (b - a).length
    bm = bmesh.new()
    flat = Matrix.Identity(4)
    lathe(bm, flat, [(0.028, 0.02 + (length - 0.04) * k / 24) for k in range(25)], 4, smooth=False, twist=math.radians(900))
    for z in (0.10, length * 0.5, length - 0.14):
        lathe(bm, flat, [(0.034, z - 0.03), (0.052, z - 0.015), (0.052, z + 0.015), (0.034, z + 0.03)], 8, smooth=False)
    for z, sign in ((0.0, 1), (length, -1)):
        cone = [(0.105, z), (0.105, z + sign * 0.025), (0.060, z + sign * 0.075)]
        lathe(bm, flat, cone if sign > 0 else cone[::-1], 10, smooth=False)
        for k in range(10):
            t = math.tau * k / 10
            out = Vector((math.cos(t), math.sin(t), 0))
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(out * 0.112 + UP * (z + sign * 0.012)) @ Matrix.Rotation(t, 4, "Z") @ Matrix.Diagonal((0.030, 0.030, 0.026, 1.0)))
    solid(collection, name, bm, [STEEL])
    obj = collection.objects[name]
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    obj.location = a


def build_shutters(collection):
    # Плоскость колец: перед масверком, внутри откоса. t отсчитан от плоскости стены
    for number, (r0, r1) in enumerate(RINGS, 1):
        bm = bmesh.new()
        build_ring(bm, r0, r1)
        solid(collection, f"Ring{number}", bm, [IRON], (0, 0.135, 0))
    # Приводы: от короба у стены на высоте оси штурвала до зубцов своего кольца
    floor = AXIS_W - 4.95
    frame = bmesh.new()
    ends = [((-2.7, floor), -72.0, 0), ((0.0, floor), 180.0, 1), ((2.7, floor), 143.0, 2)]
    for number, (start, angle, ring) in enumerate(ends, 1):
        reach = RINGS[ring][1] + 0.03
        a = place(start[0], start[1] + 0.13, 0.15)
        if number == 1:
            # Вал стоит отвесно: точка обода прямо над штурвалом
            angle = -math.degrees(math.asin(2.7 / reach))
            tip = place(-2.7, -math.sqrt(reach ** 2 - 2.7 ** 2), 0.15)
        else:
            tip = place(reach * math.sin(math.radians(angle)), reach * math.cos(math.radians(angle)), 0.15)
        rod(collection, f"Rod{number}", a, tip)
        # Короб у стены
        u, w = start
        prism(frame, [(u - 0.17, w - 0.17), (u + 0.17, w - 0.17), (u + 0.17, w + 0.10), (u + 0.09, w + 0.19), (u - 0.09, w + 0.19), (u - 0.17, w + 0.10)], -0.06, 0.0, 0.012)
        for side in (-1, 1):
            prism(frame, [(u + side * 0.13, w - 0.15), (u + side * 0.17, w - 0.15), (u + side * 0.17, w + 0.08), (u + side * 0.13, w + 0.08)][::side], -0.21, -0.05, 0.006)
            for z in (-0.13, 0.05):
                lathe(frame, facing(u + side * 0.105, w + z, 0.055), [(0.020, 0.0), (0.020, 0.008), (0.007, 0.022)], 8)
        # Скобы, которые держат вал на стене
        for part in (0.32, 0.80):
            spot = a.lerp(tip, part)
            sweep(frame, [Vector((spot.x + x, y, spot.z)) for x, y in ((-0.075, 0.03), (-0.075, -0.15), (-0.045, -0.20), (0.045, -0.20), (0.075, -0.15), (0.075, 0.03))], rect(0.014, 0.05), UP)
    solid(collection, "DriveFrame", frame, [IRON])


# ---------------------------------------------------------------- табличка
def build_tablet(stone, dark, light, iron, rng):
    """Каменная стела с наклонной плитой: круг из шести знаков, оси между противоположными и три круга Розы в середине."""
    slab(stone, chamfered(-0.40, 0.40, 0.30, 0.10), [(0.0, 0.0), (0.0, 0.09), (-0.04, 0.13), (-0.04, 0.17), (-0.09, 0.22)], 0, bottom=False)
    slab(stone, chamfered(-0.25, 0.25, 0.16, 0.06), [(0.0, 0.20), (0.0, 0.62), (0.05, 0.68), (0.05, 0.72), (0.12, 0.80)], 0, bottom=False)
    front = lambda u, w, t: place(u, w, 0.16 + t)
    for side in (-1, 1):
        lancet = Arch(0.085, 0.11, 0.48, 4, base=0.27)
        add_face(dark, [front(side * 0.115 + u, w, 0.004) for u, w in lancet.curve()], Vector((0, -1, 0)), 0)
        bar(stone, [(side * 0.115 + u, w) for u, w in lancet.curve(0.008)], 0.026, 0.0, 0.028, front, 0)
    # Плита отклонена назад: на неё смотрят сверху
    lean = Matrix.Translation(place(0, 1.18, -0.02)) @ Matrix.Rotation(math.radians(-32), 4, "X")
    plate = lambda u, w, t: lean @ place(u, w, t)
    outline = sigils.chipped([(-0.47, -0.52), (0.47, -0.52), (0.47, 0.34), (0.30, 0.47), (0.0, 0.62), (-0.30, 0.47), (-0.47, 0.34)], rng, 0.10, 0.030, 0.30)
    rows = [[plate(u * k, w * k, t) for u, w in outline] for k, t in ((0.96, -0.09), (1.0, -0.07), (1.0, -0.012), (0.975, 0.008))]
    grid(stone, rows, 0, lambda c: (c - lean.translation), closed=True, smooth=False)
    add_face(stone, rows[-1], plate(0, 0, 1) - plate(0, 0, 0), 0)
    add_face(stone, rows[0], plate(0, 0, -1) - plate(0, 0, 0), 0)
    face = lambda u, w, t: plate(u, w, 0.008 + t)
    center = (0.0, -0.01)
    sigils.disc(dark, center, 0.435, face, 0.002, 0, 36)
    sigils.ring(light, center, [(0.450, 0.0), (0.445, 0.026), (0.425, 0.026), (0.415, 0.002)], face, 0, 40)
    around = lambda r, k: (center[0] + r * math.sin(math.radians(60 * k)), center[1] + r * math.cos(math.radians(60 * k)))
    # Три круга Розы: тонкие, чтобы не спорить с осями
    for r in (0.150, 0.100, 0.050):
        bar(light, circle_path(center, r, 24), 0.007, 0.002, 0.005, face, 0, closed=True)
    # Оси противоположных знаков: штрихпунктир через центр, шире и выше кругов. Доли — от середины к знаку
    for k in range(6):
        for start, end in ((0.0, 0.052), (0.070, 0.084), (0.102, 0.152), (0.170, 0.208)):
            bar(light, [around(start, k), around(end, k)], 0.026, 0.003, 0.010, face, 0)
    for k, sign in enumerate(sigils.ROSE_SIGNS):
        sigils.roundel_parts(light, dark, sign, around(0.310, k), 0.098, face, 0.003, 14)
    # Углы: трилистники, понизу — строка, стёртая до засечек
    for u, w in ((-0.38, -0.44), (0.38, -0.44), (0.0, 0.525)):
        bar(light, foil_path((u, w), 0.026, 0.028, [90, 210, 330], 3), 0.014, 0.0, 0.018, face, 0, closed=True)
    for start, heading, length in (((0.44, 0.22), 205, 0.20), ((-0.20, -0.51), 100, 0.13), ((-0.45, 0.05), 330, 0.10)):
        sigils.crack(dark, start, heading, length, 0.012, face, 0.004, rng, 0)
    # Кованые скобы держат расколотую плиту
    for u, w, turn in ((0.425, 0.325, 62), (-0.445, -0.33, -80)):
        spot = lean @ Matrix.Translation(place(u, w, 0.012)) @ Matrix.Rotation(math.radians(turn), 4, "Y")
        sweep(iron, [spot @ Vector((x, y, 0)) for x, y in ((-0.062, 0.02), (-0.057, -0.020), (0.057, -0.020), (0.062, 0.02))], rect(0.012, 0.024), (spot.to_3x3() @ UP).normalized())


clear()
TRIM, SHADE, IRON, STEEL = material("Moulding", 0.9), material("StoneShade", 0.2), material("Iron", 0.1), material("Steel", 0.5)
result = {}

models = new_collection("rose_wheel_stand")
parts = [bmesh.new() for _ in range(3)]
build_stand(*parts, random.Random(41))
for name, bm, mat, make in zip(("Stand", "StandShade", "StandIron"), parts, (TRIM, SHADE, IRON), (shell, shell, solid)):
    make(models, name, bm, [mat])
build_marks(models)
wheel, spokes = bmesh.new(), bmesh.new()
build_wheel(wheel, spokes)
solid(models, "Wheel", wheel, [IRON], (0, 0, AXIS_W))
solid(models, "WheelSpokes", spokes, [STEEL])
models.objects["WheelSpokes"].parent = models.objects["Wheel"]
result["rose_wheel_stand"] = export(models, Path(ROOT) / "game/assets/models/rose_wheel_stand.glb")

models = new_collection("rose_shutters")
build_shutters(models)
result["rose_shutters"] = export(models, Path(ROOT) / "game/assets/models/rose_shutters.glb")
for obj in models.objects:
    obj.location.x += 6.0

models = new_collection("rose_tablet")
parts = [bmesh.new() for _ in range(4)]
build_tablet(*parts, random.Random(12))
for name, bm, mat, make in zip(("Tablet", "TabletShade", "TabletRelief", "TabletIron"), parts, (TRIM, SHADE, TRIM, IRON), (shell, shell, shell, solid)):
    make(models, name, bm, [mat])
result["rose_tablet"] = export(models, Path(ROOT) / "game/assets/models/rose_tablet.glb")
for obj in models.objects:
    obj.location.x -= 2.0
print("ROSE", {k: (sum(v.values()), v) for k, v in result.items()})
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/rose_mechanism.blend"))
