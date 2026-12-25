"""Улики и плиты головоломки «Свет Окна-Розы»: медальоны «Покорного» и «Боровшегося», пюпитр с хроникой, барельеф Свидетеля, шесть плит пола нефа.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/rose_clues.blend и game/assets/models/: clue_eclipse_shrine.glb, clue_step_medallion.glb, gothic_lectern.glb,
gothic_relief_tablet.glb, nave_sigil_1.glb … nave_sigil_6.glb.
Настенные предметы: ноль на полу у стены, лицо в -Y (в Godot +Z). Напольные: ноль в середине, верх знака — к +Y (в Godot -Z).
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

import sigils
from forge import circle, clear, export, hoop, lathe, material, new_collection, prism, rect, sweep
from gothic import Arch, add_face, bar, beam, chamfered, finish, foil_path, grid, moulding, rubble, slab

UP = Vector((0, 0, 1))
# Радиус плиты нефа: с парапета трибуны до неё 25–30 м
SLAB_R = 1.0


def wall(u, w, t):
    return Vector((u, -t, w))


def ground(u, w, t):
    return Vector((u, w, t))


def save(name, parts, materials, shift):
    """parts: имя меша → (bmesh, имя материала, замкнутое ли тело)."""
    models = new_collection(name)
    for part, (bm, mat, is_solid) in parts.items():
        if is_solid:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        finish(models, part, bm, [materials[mat]])
    result[name] = export(models, Path(ROOT) / f"game/assets/models/{name}.glb")
    for obj in models.objects:
        obj.location.x += shift
        obj.name = f"{name}.{obj.name}"


def wax_stub(bm, x, y, z, height, rng):
    """Оплывший огарок."""
    lathe(bm, Matrix.Translation((x, y, z)), [(0.040, 0.0), (0.030, 0.008), (0.021, height * 0.4), (0.024, height * 0.55), (0.019, height * 0.9), (0.013, height), (0.004, height - 0.004), (0.003, height + 0.016)], 8,
          twist=rng.uniform(0, 1))


def crocket(bm, u, w, t, lean, size):
    turn = Matrix.Translation(wall(u, w, t)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
    lathe(bm, turn, [(0.022 * size, -0.03), (0.034 * size, 0.028 * size), (0.012 * size, 0.052 * size), (0.028 * size, 0.074 * size), (0.0, 0.104 * size)], 6)


# ---------------------------------------------------------------- «Затмение» перед Покорным
def build_shrine():
    """Настенная ниша-киот: стрельчатая арка, щипец с крабами и медальон «Затмение» в глубине. Полка в огарках: ему долго молились."""
    rng = random.Random(3)
    stone, dark, wax = bmesh.new(), bmesh.new(), bmesh.new()
    arch = Arch(0.62, 0.78, 1.42, 9, base=0.34)
    # Тело ниши выступает из стены, поле — тёмное
    add_face(dark, [wall(u, w, 0.012) for u, w in arch.curve(0.01)], Vector((0, -1, 0)), 0)
    moulding(stone, arch, [(0.0, 0.0), (0.0, 0.13), (0.03, 0.15), (0.05, 0.12), (0.08, 0.20), (0.12, 0.21), (0.15, 0.17), (0.17, 0.0)], wall, 0, (0, -1, 1))
    # Лопасти под аркой
    for side in (-1, 1):
        small = Arch(0.27, 0.34, 1.50, 5)
        bar(stone, [(side * 0.305 + u, w) for u, w in small.curve()], 0.045, 0.0, 0.07, wall, 0)
    bar(stone, foil_path((0, 1.985), 0.052, 0.056, [90, 210, 330], 4), 0.030, 0.0, 0.06, wall, 0, closed=True)
    # Щипец
    foot, top = (0.82, 1.66), 2.68
    bar(stone, [(-foot[0], foot[1]), (0.0, top), foot], 0.10, 0.0, 0.17, wall, 0)
    slope = lambda u: top - (top - foot[1]) * abs(u) / foot[0]
    for part in (0.22, 0.42, 0.62, 0.82):
        for side in (-1, 1):
            u = side * foot[0] * (1 - part)
            crocket(stone, u + side * 0.03, slope(u) + 0.02, 0.085, side * 51, 1.1)
    lathe(stone, Matrix.Translation(wall(0, top - 0.02, 0.085)), [(0.034, 0.0), (0.024, 0.06), (0.052, 0.085), (0.022, 0.11), (0.030, 0.17), (0.0, 0.27)], 8)
    # Полка на трёх консолях
    beam(stone, -0.88, 0.88, [(0.0, 0.36), (0.30, 0.36), (0.33, 0.335), (0.33, 0.29), (0.27, 0.255), (0.23, 0.20), (0.0, 0.18)], wall, 0)
    for u in (-0.62, 0.0, 0.62):
        beam(stone, u - 0.07, u + 0.07, [(0.0, 0.19), (0.23, 0.19), (0.20, 0.13), (0.10, 0.07), (0.05, 0.0), (0.0, 0.0)], wall, 0)
    # Медальон: лучистый обод, поле и знак
    middle = (0.0, 1.06)
    sigils.ring(stone, middle, [(0.545, 0.012), (0.535, 0.075), (0.495, 0.080), (0.475, 0.045), (0.445, 0.045), (0.430, 0.085), (0.400, 0.085), (0.385, 0.020)], wall, 0, 36)
    for k in range(24):
        a = math.tau * k / 24
        spot = lambda da, r: (middle[0] + r * math.cos(a + da), middle[1] + r * math.sin(a + da))
        sigils.boss(dark, [spot(-0.05, 0.470), spot(0.05, 0.470), spot(0.0, 0.448)], 0.040, 0.047, wall, 0)
    sigils.carve(stone, sigils.eclipse, middle, 0.335, wall, 0.012, 0.065, 0)
    for start, heading, length in (((0.30, 1.42), 235, 0.36), ((-0.52, 0.90), 15, 0.22)):
        sigils.crack(dark, start, heading, length, 0.016, wall, 0.088, rng, 0)
    for u, w, r in ((-0.70, 0.30, 0.0), (0.55, 0.30, 0.0)):
        sigils.crack(dark, (u, 0.345), 280, 0.14, 0.012, wall, 0.3315, rng, 0, 0)
    for u, t, h in ((-0.74, 0.17, 0.11), (-0.66, 0.24, 0.07), (-0.57, 0.16, 0.15), (0.60, 0.20, 0.09), (0.70, 0.15, 0.13), (0.76, 0.24, 0.05)):
        wax_stub(wax, u, -t, 0.36, h, rng)
    save("clue_eclipse_shrine", {"Shrine": (stone, "Moulding", False), "ShrineShade": (dark, "StoneShade", False), "Wax": (wax, "Steel", True)}, MATERIALS, 0.0)


# ---------------------------------------------------------------- плиты в полу
def floor_plate(sign, radius, rng, field, relief, carved, seams, bevel=0.022, share=0.70):
    """Круглая плита вровень с полом: зазор, каменный обод с зубчатой резьбой, тёмное поле и светлый знак. Выступает на 2 см."""
    k = radius
    sigils.disc(seams, (0, 0), 1.035 * k, ground, 0.003, 0, 44)
    edge = sigils.chipped(circle(k, 44), rng, 9.0, 0.045 * k, 0.22)
    inner = circle(0.765 * k, 44)
    rows = [[ground(*p, 0.003) for p in edge], [ground(p[0] * 0.985, p[1] * 0.985, bevel) for p in edge], [ground(*p, bevel) for p in inner], [ground(p[0] * 0.975, p[1] * 0.975, 0.005) for p in inner]]
    grid(relief, rows, 0, lambda c: UP, closed=True, smooth=False)
    sigils.disc(field, (0, 0), 0.75 * k, ground, 0.005, 0, 44)
    # Обод: тёмный жёлоб и клинья «собачий зуб»
    sigils.ring(field, (0, 0), [(0.945 * k, bevel + 0.0015), (0.825 * k, bevel + 0.0015)], ground, 0, 44, smooth=False)
    for j in range(24):
        a = math.tau * (j + 0.5) / 24
        spot = lambda da, r: (r * k * math.cos(a + da), r * k * math.sin(a + da))
        if j % 6 == 0 or rng.random() > 0.10:
            sigils.boss(relief, [spot(-0.085, 0.838), spot(0.085, 0.838), spot(0.0, 0.932)], bevel, bevel + 0.006, ground, 0)
    sigils.carve(carved, sign, (0, 0), share * k, ground, 0.005, bevel, 0)
    for _ in range(3):
        a = rng.uniform(0, math.tau)
        sigils.crack(seams, (0.97 * k * math.cos(a), 0.97 * k * math.sin(a)), math.degrees(a) + 180 + rng.uniform(-25, 25), rng.uniform(0.25, 0.55) * k, 0.022 * k, ground, bevel + 0.008, rng, 0)


def build_floor_sigils():
    for number, sign in enumerate(sigils.SLAB_SIGNS, 1):
        field, relief, carved, seams = (bmesh.new() for _ in range(4))
        floor_plate(sign, SLAB_R, random.Random(100 + number), field, relief, carved, seams, share=0.735)
        save(f"nave_sigil_{number}", {"Field": (field, "SigilField", False), "Relief": (relief, "SigilRim", False), "Sign": (carved, "SigilSign", False), "Seams": (seams, "StoneShade", False)}, MATERIALS, 3.0 * number)


def build_step_medallion():
    """Медальон «Шаг» в полу у стены, под костяной рукой."""
    field, relief, seams = (bmesh.new() for _ in range(3))
    floor_plate(sigils.step, 0.52, random.Random(8), field, relief, relief, seams, 0.026, 0.66)
    save("clue_step_medallion", {"Relief": (relief, "Moulding", False), "Field": (field, "StoneShade", False), "Seams": (seams, "StoneShade", False)}, MATERIALS, -2.0)


# ---------------------------------------------------------------- пюпитр
def chain(bm, points, link=0.052, wire=0.0065):
    """Кованая цепь вдоль ломаной: звенья через одно повёрнуты накрест."""
    path = [Vector(p) for p in points]
    lengths = [(b - a).length for a, b in zip(path, path[1:])]
    count = round(sum(lengths) / (link * 0.72))
    for k in range(count):
        s = sum(lengths) * (k + 0.5) / count
        for a, b, size in zip(path, path[1:], lengths):
            if s <= size:
                break
            s -= size
        turn = Matrix.Translation(a.lerp(b, min(s / size, 1.0))) @ (b - a).to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(90 * (k % 2) + 20), 4, "X")
        half, r = link * 0.27, link * 0.23
        oval = [Vector((half + r * math.cos(t), r * math.sin(t), 0)) for t in (math.radians(-90 + 60 * j) for j in range(4))] + [Vector((-half + r * math.cos(t), r * math.sin(t), 0)) for t in (math.radians(90 + 60 * j) for j in range(4))]
        sweep(bm, [turn @ p for p in oval], circle(wire, 6), (turn.to_3x3() @ UP).normalized(), closed=True, smooth=True)


def build_lectern():
    """Каменный пюпитр с раскрытой хроникой на цепи. Читатель стоит со стороны лица, доска наклонена к нему."""
    rng = random.Random(21)
    stone, dark, iron, leather, pages, ink = (bmesh.new() for _ in range(6))
    slab(stone, chamfered(-0.40, 0.40, 0.36, 0.14), [(0.0, 0.0), (0.0, 0.09), (-0.035, 0.12), (-0.035, 0.17), (-0.10, 0.23)], 0, bottom=False)
    slab(stone, chamfered(-0.16, 0.16, 0.16, 0.06), [(0.03, 0.20), (0.0, 0.26), (0.0, 0.74), (0.05, 0.80), (0.05, 0.84), (0.14, 0.93), (0.14, 0.97)], 0, bottom=False)
    for x in (-0.17, 0.17):
        for y in (-0.17, 0.17):
            lathe(stone, Matrix.Translation((x, y, 0.20)), [(0.075, 0.0), (0.075, 0.03), (0.046, 0.07), (0.055, 0.10), (0.040, 0.13), (0.040, 0.50), (0.052, 0.52), (0.042, 0.55), (0.078, 0.63)], 8)
    front = lambda u, w, t: Vector((u, -0.16 - t, w))
    lancet = Arch(0.082, 0.12, 0.56, 4, base=0.30)
    add_face(dark, [front(u, w, 0.004) for u, w in lancet.curve()], Vector((0, -1, 0)), 0)
    bar(stone, lancet.curve(0.006), 0.022, 0.0, 0.022, front, 0)
    # Доска: сколотая плита с бортиком. Локально u — вправо, w — вверх по скату, t — от камня к читателю
    lean = Matrix.Translation((0, -0.02, 1.13)) @ Matrix.Rotation(math.radians(-52), 4, "X")
    desk = lambda u, w, t: lean @ wall(u, w, t)
    outline = sigils.chipped([(-0.46, -0.36), (0.46, -0.36), (0.46, 0.36), (-0.46, 0.36)], rng, 0.11, 0.028, 0.30)
    rows = [[desk(u * k, w * k, t) for u, w in outline] for k, t in ((0.60, -0.16), (0.96, -0.075), (1.0, -0.06), (1.0, -0.010), (0.975, 0.004))]
    grid(stone, rows, 0, lambda c: c - lean.translation, closed=True, smooth=False)
    add_face(stone, rows[-1], desk(0, 0, 1) - desk(0, 0, 0), 0)
    beam(stone, -0.43, 0.43, [(0.004, -0.265), (0.060, -0.272), (0.070, -0.300), (0.050, -0.335), (0.004, -0.340)], desk, 0)
    for side in (-1, 1):
        bar(stone, foil_path((side * 0.405, 0.30), 0.020, 0.022, [0, 90, 180, 270], 3), 0.012, 0.0, 0.020, desk, 0, closed=True)
    sigils.crack(dark, (0.45, 0.10), 200, 0.12, 0.012, desk, 0.0055, rng, 0)
    sigils.crack(dark, (-0.45, -0.18), 20, 0.10, 0.012, desk, 0.0055, rng, 0)
    # Хроника: доски переплёта, два блока страниц с прогибом, окованные углы
    book = lambda u, w, t: desk(u, w - 0.005, t + 0.004)
    for side in (-1, 1):
        prism_points = [(side * 0.012, -0.235), (side * 0.362, -0.240), (side * 0.366, 0.236), (side * 0.012, 0.235)]
        sigils.boss(leather, prism_points, 0.0, 0.020, book, 0)
        # Обрез и верхняя страница: у корешка толще, к краю сходит
        curve = [(0.004, 0.030), (0.020, 0.062), (0.060, 0.074), (0.130, 0.070), (0.220, 0.058), (0.300, 0.046), (0.338, 0.040)]
        rows = [[book(side * u, w, t) for u, t in curve] for w in (-0.215, 0.0, 0.215)]
        grid(pages, rows, 0, lambda c: desk(0, 0, 1) - desk(0, 0, 0))
        for w, out in ((-0.215, -1), (0.215, 1)):
            row = [book(side * u, w, t) for u, t in curve] + [book(side * 0.338, w, 0.018), book(side * 0.004, w, 0.018)]
            add_face(pages, row, desk(0, out, 0) - desk(0, 0, 0), 0)
        add_face(pages, [book(side * 0.338, w, t) for w, t in ((-0.215, 0.018), (0.215, 0.018), (0.215, 0.040), (-0.215, 0.040))], desk(side, 0, 0) - desk(0, 0, 0), 0)
        height = lambda u: next(t0 + (t1 - t0) * (u - u0) / (u1 - u0) for (u0, t0), (u1, t1) in zip(curve, curve[1:]) if u0 <= u <= u1) + 0.0018
        line = lambda u0, u1, w, h: [add_face(ink, [book(side * u, z, height(u)) for u, z in ((a, w), (b, w), (b, w + h), (a, w + h))], desk(0, 0, 1) - desk(0, 0, 0), 0)
                                     for a, b in ((u0, min(u1, 0.13)), (max(u0, 0.13), min(u1, 0.22)), (max(u0, 0.22), u1)) if b - a > 0.003]
        for j in range(11):
            w = 0.165 - 0.033 * j
            if side < 0 and j < 5:
                continue
            u = 0.052
            while u < 0.285:
                word = rng.uniform(0.022, 0.060)
                line(u, min(u + word, 0.305), w, 0.011)
                u += word + 0.012
            if side > 0 and j == 10:
                break
    # Буквица и гравюра на левой странице: колокол над склонёнными
    left = lambda u, w, t: book(-0.185 + u, 0.105 + w, 0.0655 + t + 0.075 * (u + 0.03))
    bar(ink, [(-0.105, -0.075), (0.105, -0.075), (0.105, 0.085), (-0.105, 0.085)], 0.008, 0.0, 0.002, left, 0, closed=True)
    sigils.carve(ink, sigils.bell, (0.0, 0.012), 0.062, left, 0.0, 0.0025, 0)
    # Корешок, углы и застёжки
    sigils.boss(leather, [(-0.02, -0.238), (0.02, -0.238), (0.02, 0.238), (-0.02, 0.238)], 0.0, 0.026, book, 0)
    for su in (-1, 1):
        for sw in (-1, 1):
            corner = [(su * 0.374, sw * 0.246), (su * 0.300, sw * 0.246), (su * 0.318, sw * 0.228), (su * 0.345, sw * 0.205), (su * 0.356, sw * 0.176), (su * 0.374, sw * 0.176)]
            sigils.boss(iron, corner, -0.002, 0.027, book, 0)
        sigils.boss(iron, [(su * 0.355, -0.035), (su * 0.440, -0.018), (su * 0.452, 0.0), (su * 0.440, 0.018), (su * 0.355, 0.035)], 0.006, 0.018, book, 0)
    # Цепь от корешка к кольцу на устое
    anchor = Vector((0.30, -0.27, 0.80))
    start = book(0.372, -0.20, 0.018)
    hoop(iron, Matrix.Translation(anchor) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.036 + 0.007 * math.cos(math.tau * k / 6), 0.007 * math.sin(math.tau * k / 6)) for k in range(6)], 12)
    lathe(iron, Matrix.Translation((0.215, -0.235, 0.835)) @ Matrix.Rotation(math.radians(110), 4, "Y"), [(0.034, 0.0), (0.034, 0.012), (0.013, 0.022), (0.011, 0.095)], 8)
    chain(iron, [start, start + Vector((0.055, -0.05, -0.08)), start + Vector((0.075, -0.045, -0.22)), Vector((0.40, -0.40, 0.66)), Vector((0.345, -0.325, 0.665)), anchor + Vector((0, -0.01, -0.034))])
    # Огарок и осколки у подножия
    rubble(stone, [(Vector((0.50, -0.26, 0)), 0.10), (Vector((-0.47, -0.30, 0)), 0.07), (Vector((0.44, 0.10, 0)), 0.06)], 6)
    save("gothic_lectern", {"Lectern": (stone, "Moulding", False), "LecternShade": (dark, "StoneShade", False), "LecternIron": (iron, "Iron", True), "BookCover": (leather, "Oak", False),
                            "BookPages": (pages, "Moulding", False), "BookInk": (ink, "StoneShade", False)}, MATERIALS, -4.0)


# ---------------------------------------------------------------- барельеф Свидетеля
def build_relief():
    """Настенная плита: колокол и оковы сбиты зубилом, между ними перерубленная ось, а верхний медальон Свидетеля пуст."""
    rng = random.Random(33)
    stone, dark, iron = (bmesh.new() for _ in range(3))
    arch = Arch(0.66, 0.70, 1.62, 9, base=0.62)
    outline = sigils.chipped([(-0.80, 0.52), (0.80, 0.52), (0.80, 1.62)] + [(u, w) for u, w in reversed(arch.curve(0.14)[2:-2])] + [(-0.80, 1.62)], rng, 0.12, 0.035, 0.28)
    middle = (0.0, 1.42)
    rows = [[wall(middle[0] + (u - middle[0]) * k, middle[1] + (w - middle[1]) * k, t) for u, w in outline] for k, t in ((1.0, 0.0), (1.0, 0.075), (0.985, 0.095))]
    grid(stone, rows, 0, lambda c: c - wall(*middle, -0.2), closed=True, smooth=False)
    add_face(stone, rows[-1], Vector((0, -1, 0)), 0)
    face = lambda u, w, t: wall(u, w, 0.095 + t)
    add_face(dark, [face(u, w, 0.003) for u, w in arch.curve(-0.03)], Vector((0, -1, 0)), 0)
    moulding(stone, Arch(0.63, 0.67, 1.62, 9, base=0.65), [(0.0, 0.0), (0.0, 0.045), (0.022, 0.055), (0.035, 0.035), (0.060, 0.070), (0.085, 0.060), (0.095, 0.0)], face, 0, (0, -1, 1))
    beam(stone, -0.86, 0.86, [(0.0, 0.62), (0.20, 0.62), (0.22, 0.60), (0.22, 0.555), (0.16, 0.52), (0.12, 0.45), (0.0, 0.43)], wall, 0)
    for u in (-0.55, 0.55):
        lathe(stone, Matrix.Translation(wall(u, 0.24, 0.05)), [(0.0, 0.0), (0.035, 0.04), (0.018, 0.07), (0.050, 0.13), (0.062, 0.21)], 8)
    # Два сбитых знака
    for side, sign in ((-1, sigils.bell), (1, sigils.shackles)):
        spot = (side * 0.315, 1.06)
        sigils.roundel_parts(stone, dark, sign, spot, 0.270, face, 0.0, 24, 0.72)
        gash = lambda a, b, h: [(spot[0] + x, spot[1] + z) for x, z in ((a[0] - h, a[1] + h), (a[0] + h, a[1] + h * 1.4), (b[0] + h, b[1] - h), (b[0] - h, b[1] - h * 1.3))]
        for a, b in (((-side * 0.21, 0.20), (side * 0.20, -0.21)), ((side * 0.19, 0.21), (-side * 0.20, -0.19))):
            sigils.boss(dark, sigils.chipped(gash(a, b, 0.020), rng, 0.05, 0.012, 0.6), 0.030, 0.0365, face, 0)
    # Пустой медальон Свидетеля в четырёхлистнике. Без лучей: они сделали бы его «Затмением»
    top = (0.0, 1.68)
    sigils.ring(stone, top, [(0.175, 0.003), (0.170, 0.040), (0.145, 0.040), (0.130, 0.005)], face, 0, 24)
    bar(stone, foil_path(top, 0.180, 0.150, [0, 90, 180, 270], 6), 0.034, 0.003, 0.036, face, 0, closed=True)
    # Ось: одна тяга, перерубленная посередине
    for side in (-1, 1):
        bar(stone, [(side * 0.50, 0.735), (side * 0.070, 0.735)], 0.030, 0.003, 0.030, face, 0)
        sigils.ring(stone, (side * 0.53, 0.735), [(0.045, 0.003), (0.043, 0.032), (0.022, 0.032), (0.018, 0.004)], face, 0, 12)
    for start, heading, length in (((0.72, 1.55), 215, 0.24), ((-0.74, 0.70), 60, 0.30), ((0.30, 2.06), 300, 0.18), ((-0.76, 1.50), 340, 0.14)):
        sigils.crack(dark, start, heading, length, 0.016, face, 0.0035, rng, 0)
    for u, w in ((-0.725, 0.92), (0.725, 0.92), (-0.725, 1.42), (0.725, 1.42)):
        lathe(iron, Matrix.Translation(face(u, w, 0)) @ Matrix.Rotation(math.radians(90), 4, "X"), [(0.034, 0.0), (0.034, 0.008), (0.020, 0.014), (0.024, 0.030), (0.0, 0.046)], 8)
    save("gothic_relief_tablet", {"ReliefTablet": (stone, "Moulding", False), "ReliefShade": (dark, "StoneShade", False), "ReliefIron": (iron, "Iron", True)}, MATERIALS, -7.0)


clear()
MATERIALS = {"Moulding": material("Moulding", 0.9), "StoneShade": material("StoneShade", 0.15), "Iron": material("Iron", 0.1), "Steel": material("Steel", 0.5), "Oak": material("Oak", 0.25),
             "SigilField": material("SigilField", 0.12), "SigilRim": material("SigilRim", 0.85), "SigilSign": material("SigilSign", 0.85)}
result = {}
build_shrine()
build_step_medallion()
build_lectern()
build_relief()
build_floor_sigils()
print("CLUES", {k: sum(v.values()) for k, v in result.items()})
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/rose_clues.blend"))
