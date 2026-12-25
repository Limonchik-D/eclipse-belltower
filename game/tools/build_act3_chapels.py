"""Акт III, убранство капелл: гробницы настоятелей, алтарь-складень, кованый шатёр, лампада, полотнище, декор ниш Трансепта, доска эпитафии.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_chapels.py
Сохраняет assets_raw/models/act3_chapels.blend и game/assets/models/act3_*.glb.
Лицо предмета смотрит в +X, ширина идёт по Y, пол на нуле. У настенного декора стена — на x = 0.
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
import sigils
from act3_plan import blind_roundel
from forge import block, circle, lathe, rect, spiral, sweep
from gothic import Arch, add_face, bar, beam, blind_lancet, chamfered, foil_path, grid, panel, pierced_panel, reveal, rubble, shaft, slab, turned_wall

ROOT = TOOLS.parents[1]
UP, FRONT, ALONG = Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))


def sides(half_x, half_y):
    """Четыре стены короба: (место, полуширина)."""
    return [(turned_wall(half_x, 0, 0), half_y), (turned_wall(-half_x, 0, 180), half_y), (turned_wall(0, half_y, 90), half_x), (turned_wall(0, -half_y, -90), half_x)]


def solid(bm, faces_before=0):
    """Точёные и кованые детали: нормали наружу, грани гладкие."""
    import bmesh
    faces = list(bm.faces)[faces_before:]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for face in faces:
        face.smooth = True


def slope_place(half_x, base, rise):
    """Скат двускатной крышки со стороны лица: u вдоль гробницы, w от края к коньку, t наружу."""
    along = Vector((-half_x, 0, rise)).normalized()
    out = Vector((rise, 0, half_x)).normalized()
    return lambda u, w, t: Vector((half_x, u, base)) + along * w + out * t


# ---------------------------------------------------------------- ящик гробницы
DADO_X, DADO_TOP = 0.52, 0.50


def chest(stone, detail, half_y, top, carve, seed):
    """Цоколь с гладким поясом (сюда крепят цепи «Покорных», здесь же место под знаки фазы 4В), выше — резной ящик и карниз."""
    rng = random.Random(seed)
    slab(stone, sigils.chipped(chamfered(-0.60, 0.60, half_y + 0.08, 0.06), rng, 0.30, 0.03, 0.3), [(0.0, 0.0), (0.0, 0.10), (-0.03, 0.13)], 0, bottom=False)
    slab(stone, chamfered(-DADO_X, DADO_X, half_y, 0.05), [(0.0, 0.12), (0.0, 0.42), (-0.03, 0.46), (-0.03, DADO_TOP)], 0, bottom=False)
    slab(stone, chamfered(-0.45, 0.45, half_y - 0.07, 0.04), [(0.0, DADO_TOP - 0.02), (0.0, top - 0.14), (0.05, top - 0.09), (0.08, top - 0.05), (0.08, top)], 0, bottom=False)
    for place, half in sides(0.45, half_y - 0.07):
        carve(detail, place, half, DADO_TOP, top - 0.14)
    for x in (-1, 1):
        for y in (-1, 1):
            angle = math.degrees(math.atan2(y, x))
            shaft(detail, x * 0.435, y * (half_y - 0.085), angle, [(0.085, 0.48), (0.085, 0.54), (0.045, 0.59), (0.045, top - 0.26), (0.085, top - 0.16), (0.085, top - 0.12)], 0, 5, 270.0)


def arcade(count_long, count_short):
    def carve(detail, place, half, low, high):
        count = count_long if half > 0.6 else count_short
        step = (half * 2 - 0.14) / count
        rise = min(0.24, step * 0.55)
        for i in range(count):
            at = (i - (count - 1) / 2) * step
            blind_lancet(detail, at, step / 2 - 0.045, low + 0.04, high - rise - 0.05, rise, place, 0.055, 0.055, trefoil=True, steps=4)
        for i in range(1, count):
            spot = place((i - count / 2) * step, 0, 0.012)
            normal = place(0, 0, 1) - place(0, 0, 0)
            shaft(detail, spot.x, spot.y, math.degrees(math.atan2(normal.y, normal.x)), [(0.042, low), (0.042, low + 0.04), (0.022, low + 0.07), (0.022, high - 0.12), (0.045, high - 0.04), (0.045, high)], 0, 4, 200.0)
    return carve


def roundels(detail, place, half, low, high):
    count = 4 if half > 0.6 else 1
    step = (half * 2 - 0.14) / count
    radius = min(step / 2 - 0.05, (high - low) / 2 - 0.02)
    for i in range(count):
        blind_roundel(detail, ((i - (count - 1) / 2) * step, (low + high) / 2), radius, lambda u, w, t, p=place: p(u, w, t * 0.5), 4)
    for i in range(1, count):
        bar(detail, [((i - count / 2) * step, low), ((i - count / 2) * step, high)], 0.05, -0.01, 0.05, place, 0)


def coped_lid(lid, half_x, half_y, base, rise, seed, hip=0.30):
    """Двускатная крышка со сбитыми кромками."""
    rng = random.Random(seed)
    outline = sigils.chipped(chamfered(-half_x, half_x, half_y, 0.06), rng, 0.20, 0.045, 0.32)
    slab(lid, outline, [(-0.05, base), (0.0, base + 0.04), (0.0, base + 0.10), (-0.04, base + 0.13)], 0, top=False)
    rim = [Vector((p[0] - math.copysign(0.04, p[0]), p[1] - math.copysign(0.04, p[1]), base + 0.13)) for p in outline]
    ridge = lambda p: Vector((0, max(-half_y + hip, min(half_y - hip, p.y)), base + 0.13 + rise))
    grid(lid, [rim, [ridge(p) for p in rim]], 0, lambda c: Vector((c.x, c.y * 0.2, 0.6)), closed=True, smooth=False)


def ridge_cross(bm, half_x, half_y, base, rise, arm_at, wide=0.10):
    """Крест по коньку: древко вдоль гробницы, перекладина ложится на оба ската, концы расходятся лилией."""
    top = base + rise
    length = half_y - 0.26
    sweep(bm, [Vector((0, -length, top + 0.01)), Vector((0, length, top + 0.01))], rect(0.07, wide), FRONT)
    reach = half_x * 0.62
    drop = rise * reach / half_x
    sweep(bm, [Vector((reach, arm_at, top - drop + 0.02)), Vector((0, arm_at, top + 0.025)), Vector((-reach, arm_at, top - drop + 0.02))], rect(0.06, wide), ALONG)
    for x in (reach, -reach):
        lathe(bm, Matrix.Translation((x, arm_at, top - drop - 0.01)), [(0.09, 0.0), (0.09, 0.03), (0.04, 0.07)], 6, smooth=False)
    lathe(bm, Matrix.Translation((0, length, top - 0.05)), [(0.10, 0.0), (0.10, 0.07), (0.05, 0.12)], 6, smooth=False)


def pinnacle(bm, x, y, foot, size=1.0):
    spire = [(0.10, 0.0), (0.10, 0.10), (0.13, 0.13), (0.09, 0.17), (0.03, 0.44), (0.055, 0.47), (0.055, 0.50), (0.008, 0.58)]
    grid(bm, [[Vector((x + r * size * math.cos(math.radians(45 + 90 * k)), y + r * size * math.sin(math.radians(45 + 90 * k)), foot + z * size)) for k in range(4)] for r, z in spire], 0,
         lambda c: Vector((c.x - x, c.y - y, 0.05)), closed=True, smooth=False)


# ---------------------------------------------------------------- капелла I: настоятель с посохом
def build_abbot(stone, detail, lid):
    chest(stone, detail, 1.10, 1.02, arcade(5, 2), 11)
    coped_lid(lid, 0.58, 1.16, 1.02, 0.24, 12)
    crown = 1.02 + 0.13
    ridge_cross(lid, 0.54, 1.12, crown, 0.24, 0.42)
    # Посох с завитком на скате, под ним трещина через крышку
    slope = slope_place(0.54, crown, 0.24)
    crook = spiral((0.62, 0.30), 20, -330, 0.52, 14, 1.2)
    bar(lid, [(-0.92, 0.30)] + [(p.x, p.y) for p in crook], 0.035, -0.01, 0.03, slope, 0)
    sigils.crack(detail, (-0.45, 0.02), 80, 0.62, 0.030, slope, 0.004, random.Random(5), 1)
    for x in (-0.50, 0.50):
        for y in (-1.08, 1.08):
            pinnacle(detail, x, y, 1.02, 0.9 if x * y < 0 else 0.98)


# ---------------------------------------------------------------- капелла II: вскрытая гробница
def build_open(stone, detail, lid, shards):
    rng = random.Random(21)
    top, half_y = 0.92, 1.10
    slab(stone, sigils.chipped(chamfered(-0.60, 0.60, half_y + 0.08, 0.06), rng, 0.30, 0.03, 0.4), [(0.0, 0.0), (0.0, 0.10), (-0.03, 0.13)], 0, bottom=False)
    slab(stone, chamfered(-DADO_X, DADO_X, half_y, 0.05), [(0.0, 0.12), (0.0, 0.36), (-0.07, 0.42)], 0, top=False, bottom=False)
    slab(stone, chamfered(-0.45, 0.45, half_y - 0.07, 0.04), [(0.0, 0.40), (0.0, top - 0.12), (0.05, top - 0.08), (0.07, top - 0.05), (0.07, top)], 0, top=False, bottom=False)
    # Борт с выбитым куском спереди и чёрное нутро
    rim, hollow = chamfered(-0.52, 0.52, half_y, 0.04), chamfered(-0.34, 0.34, half_y - 0.20, 0.04)
    for k in range(8):
        j = (k + 1) % 8
        add_face(stone, [Vector((*rim[k], top)), Vector((*rim[j], top)), Vector((*hollow[j], top)), Vector((*hollow[k], top))], UP, 0)
        inward = Vector((-(hollow[k][0] + hollow[j][0]), -(hollow[k][1] + hollow[j][1]), 0))
        add_face(stone, [Vector((*hollow[k], top)), Vector((*hollow[j], top)), Vector((*hollow[j], 0.22)), Vector((*hollow[k], 0.22))], inward, 1)
    add_face(stone, [Vector((*p, 0.22)) for p in hollow], UP, 1)
    for place, half in sides(0.45, half_y - 0.07):
        roundels(detail, place, half, 0.42, top - 0.12)
    # Крышка расколота: большая плита сползла вперёд и упёрлась в пол, малый кусок остался поперёк борта
    slide = Matrix.Translation((0.80, -0.16, 0.555)) @ Matrix.Rotation(math.radians(7), 4, "Z") @ Matrix.Rotation(math.radians(63), 4, "Y")
    broken(lid, [(-0.60, -0.98), (0.56, -0.92), (0.58, 0.58), (0.30, 0.74), (0.12, 0.58), (-0.18, 0.80), (-0.60, 0.66)], slide, 31, True)
    stay = Matrix.Translation((-0.06, 0.80, top + 0.075)) @ Matrix.Rotation(math.radians(-24), 4, "Z") @ Matrix.Rotation(math.radians(5), 4, "X")
    broken(lid, [(-0.56, -0.26), (-0.20, -0.36), (0.08, -0.16), (0.34, -0.30), (0.58, -0.12), (0.57, 0.36), (-0.56, 0.38)], stay, 32, False)
    rubble(shards, [(Vector((1.12, 0.86, 0)), 0.17), (Vector((0.84, 1.06, 0)), 0.11), (Vector((1.30, 0.62, 0)), 0.08), (Vector((0.98, 0.70, 0)), 0.07), (Vector((0.70, 1.28, 0)), 0.07)], 7)


def broken(bm, outline, matrix, seed, has_cross):
    """Осколок крышки: плита с рваным сколом, снаружи — остаток выпуклого креста."""
    import bmesh
    part = bmesh.new()
    rng = random.Random(seed)
    edge = sigils.chipped(outline, rng, 0.16, 0.05, 0.4)
    middle = Vector((sum(p[0] for p in edge) / len(edge), sum(p[1] for p in edge) / len(edge)))
    ring = lambda shrink, z: [Vector((middle.x + (p[0] - middle.x) * shrink, middle.y + (p[1] - middle.y) * shrink, z)) for p in edge]
    grid(part, [ring(0.96, -0.075), ring(1.0, -0.045), ring(1.0, 0.045), ring(0.94, 0.075)], 0, lambda c: Vector((c.x - middle.x, c.y - middle.y, 0)), closed=True, smooth=False)
    add_face(part, ring(0.96, -0.075), -UP, 0)
    add_face(part, ring(0.94, 0.075), UP, 0)
    if has_cross:
        block(part, (0.0, -0.18, 0.085), (0.11, 1.40, 0.05), 0.015)
        block(part, (0.0, -0.42, 0.080), (0.78, 0.11, 0.05), 0.015)
    part.transform(matrix)
    import bpy
    mesh = bpy.data.meshes.new("part")
    part.to_mesh(mesh)
    part.free()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


# ---------------------------------------------------------------- капелла III: алтарь со складнем
def build_altar(stone, detail, mensa, wings):
    slab(stone, chamfered(-0.40, 0.40, 1.00, 0.05), [(0.0, 0.0), (0.0, 0.44), (-0.03, 0.48)], 0, bottom=False)
    slab(stone, chamfered(-0.35, 0.35, 0.95, 0.05), [(0.0, 0.46), (0.0, 0.88), (0.05, 0.94)], 0, top=False, bottom=False)
    slab(mensa, sigils.chipped(chamfered(-0.44, 0.44, 1.05, 0.05), random.Random(3), 0.3, 0.03, 0.25), [(-0.03, 0.93), (0.0, 0.96), (0.0, 1.03), (-0.02, 1.05)], 0)
    for place, half in sides(0.35, 0.95):
        arcade(5, 1)(detail, place, half, 0.48, 0.92)
    # Предела и стрельчатая рама: середина пуста, за ней видна ниша реликвии
    block(mensa, (-0.24, 0, 1.12), (0.24, 1.50, 0.14), 0.02)
    back = turned_wall(-0.24, 0, 0)
    frame = Arch(0.40, 0.55, 1.78, 6, base=1.19)
    bar(detail, frame.curve(0.05), 0.09, -0.01, 0.06, back, 0)
    bar(detail, frame.curve(0.05), 0.09, -0.01, 0.06, turned_wall(-0.24, 0, 180), 0)
    bar(detail, foil_path((0.0, 1.86), 0.17, 0.17, [-15, 90, 195], 5, (-90, 270)), 0.05, -0.01, 0.04, back, 0)
    lathe(detail, Matrix.Translation((-0.24, 0, 2.38)), [(0.05, 0.0), (0.09, 0.05), (0.03, 0.10), (0.05, 0.16), (0.005, 0.30)], 6, smooth=False)
    for side in (-1, 1):
        wing(wings, side)


def wing(bm, side):
    """Створка складня: стрельчатая доска, раскрытая к молящемуся, с тёмными полями на месте соскобленных фигур."""
    hinge = Vector((-0.20, side * 0.47, 0))
    angle = math.radians(32)
    along = Vector((math.sin(angle), side * math.cos(angle), 0))
    out = Vector((math.cos(angle), -side * math.sin(angle), 0))
    place = lambda u, w, t: hinge + along * u + out * t + UP * w
    head = Arch(0.33, 0.52, 1.82, 6, base=1.20)
    outline = [(0.34 + u, w) for u, w in head.curve()]
    for t, facing in ((0.03, out), (-0.03, -out)):
        add_face(bm, [place(u, w, t) for u, w in outline], facing, 0)
    grid(bm, [[place(u, w, t) for u, w in outline] for t in (0.03, -0.03)], 0, lambda c: c - place(0.34, 1.75, 0), closed=True, smooth=False)
    front = lambda u, w, t: place(u, w, 0.03 + t)
    bar(bm, [(0.34 + u, w) for u, w in head.curve(-0.035)], 0.06, -0.005, 0.035, front, 1)
    blind = Arch(0.12, 0.18, 1.50, 4, base=1.28)
    for at in (0.20, 0.48):
        add_face(bm, [front(at + u, w, 0.004) for u, w in blind.curve()], out, 2)
        bar(bm, [(at + u, w) for u, w in blind.curve(0.01)], 0.03, -0.005, 0.022, front, 1)
    add_face(bm, [front(0.34 + 0.15 * x, 1.92 + 0.15 * y, 0.004) for x, y in ((1, 0), (0, 1.3), (-1, 0), (0, -1))], out, 2)
    # Кованые петли
    for w in (1.36, 1.74):
        bar(bm, [(-0.02, w), (0.22, w)], 0.035, 0.0, 0.03, front, 3)


def build_ledger(slab_mesh, detail):
    """Надгробная плита вровень с полом: процессионный крест, стёртый коленями."""
    slab(slab_mesh, sigils.chipped(chamfered(-0.95, 0.95, 0.46, 0.04), random.Random(8), 0.2, 0.03, 0.4), [(0.0, 0.0), (0.0, 0.010), (-0.012, 0.016)], 0, bottom=False)
    floor = lambda u, w, t: Vector((u, w, 0.016 + t))
    for path, closed in ([(-0.86, 0.37), (0.86, 0.37), (0.86, -0.37), (-0.86, -0.37)], True), ([(-0.70, 0.0), (0.18, 0.0)], False), (foil_path((0.42, 0.0), 0.12, 0.10, [0, 90, 180, 270], 4), True):
        bar(detail, path, 0.035, 0.0005, 0.003, floor, 0, closed=closed)
    sigils.crack(detail, (-0.22, -0.44), 78, 0.95, 0.022, floor, 0.0025, random.Random(4), 0)


# ---------------------------------------------------------------- капелла IV: рака на лазах
def build_shrine(stone, detail, dark, roof):
    """Высокая рака: под гробом сквозные лазы, через которые ползли паломники, над ним каменная сень."""
    half_x, half_y, deck = 0.50, 1.10, 1.02
    crawl = Arch(0.30, 0.34, 0.40, 5, base=0.0)
    for place, back in ((turned_wall(half_x, 0, 0), False), (turned_wall(-half_x, 0, 180), False)):
        pierced_panel(stone, -half_y, half_y, 0, deck, [(-0.48, crawl, 0.0), (0.48, crawl, 0.0)], place)
        for at in (-0.48, 0.48):
            bar(detail, [(at + u, w) for u, w in crawl.curve(0.05)], 0.09, -0.01, 0.06, place, 0)
        for u0, u1 in ((-half_y - 0.05, -0.86), (-0.10, 0.10), (0.86, half_y + 0.05)):
            beam(stone, u0, u1, [(-0.01, 0.20), (0.05, 0.16), (0.05, 0.0)], place, 0)
        beam(stone, -half_y - 0.06, half_y + 0.06, [(-0.01, deck - 0.12), (0.06, deck - 0.05), (0.06, deck + 0.03), (-0.02, deck + 0.05)], place, 0)
        for at in (-0.98, 0.0, 0.98):
            blind_roundel(detail, (at, 0.66), 0.10, lambda u, w, t, p=place: p(u, w, t * 0.35), 4)
    for sign in (-1, 1):
        place = turned_wall(0, sign * half_y, sign * 90)
        panel(stone, -half_x, half_x, 0, deck, place)
        blind_lancet(detail, 0.0, 0.32, 0.18, 0.56, 0.30, place, 0.07, 0.06, trefoil=True, steps=5)
        beam(stone, -half_x - 0.06, half_x + 0.06, [(-0.01, deck - 0.12), (0.06, deck - 0.05), (0.06, deck + 0.03), (-0.02, deck + 0.05)], place, 0)
        reveal(dark, crawl, turned_wall(0, 0, 0), half_x, -half_x, sign * 0.48)
    slab(stone, chamfered(-half_x, half_x, half_y, 0.02), [(0.0, deck), (0.0, deck + 0.045)], 0, bottom=False)
    # Гроб под сенью
    slab(detail, chamfered(-0.24, 0.24, 0.80, 0.05), [(0.02, deck + 0.04), (0.0, deck + 0.08), (0.0, deck + 0.24), (0.04, deck + 0.27), (-0.12, deck + 0.38)], 0, bottom=False)
    # Сень: столбики — простенки между арками
    top, spring = 2.16, 1.66
    long_arch, short_arch = Arch(0.44, 0.40, spring, 6, base=deck + 0.05), Arch(0.34, 0.40, spring, 6, base=deck + 0.05)
    x, y = 0.42, 1.02
    openings = [(-0.49, long_arch, 0.0), (0.49, long_arch, 0.0)]
    for angle in (0, 180):
        a = math.radians(angle)
        outer, inner = turned_wall(x * math.cos(a), 0, angle), turned_wall((x - 0.10) * math.cos(a), 0, angle)
        pierced_panel(roof, -y, y, deck + 0.05, top, openings, outer)
        pierced_panel(roof, -y, y, deck + 0.05, top, openings, inner, back=True)
        for at, arch, _ in openings:
            reveal(roof, arch, outer, 0.0, -0.10, at)
            bar(detail, [(at + u, w) for u, w in foil_path((0.0, spring + 0.04), 0.16, 0.18, [-15, 90, 195], 4, (-90, 270))], 0.05, -0.075, -0.02, outer, 0)
            # Вимперг над каждой аркой
            bar(detail, [(at - 0.48, top - 0.10), (at, top + 0.50), (at + 0.48, top - 0.10)], 0.07, -0.01, 0.05, outer, 0)
            add_face(roof, [outer(at - 0.46, top, 0.0), outer(at + 0.46, top, 0.0), outer(at, top + 0.46, 0.0)], FRONT * math.cos(a), 0)
            blind_roundel(detail, (at, top + 0.12), 0.11, lambda u, w, t, p=outer: p(u, w, t * 0.35), 4)
    for sign in (-1, 1):
        outer, inner = turned_wall(0, sign * y, sign * 90), turned_wall(0, sign * (y - 0.10), sign * 90)
        pierced_panel(roof, -x, x, deck + 0.05, top, [(0.0, short_arch, 0.0)], outer)
        pierced_panel(roof, -x, x, deck + 0.05, top, [(0.0, short_arch, 0.0)], inner, back=True)
        reveal(roof, short_arch, outer, 0.0, -0.10)
        add_face(roof, [outer(-x, top, 0.0), outer(x, top, 0.0), outer(0, 2.74, 0.0)], ALONG * sign, 0)
        bar(detail, [(-x - 0.04, top - 0.02), (0, 2.78), (x + 0.04, top - 0.02)], 0.07, -0.01, 0.05, outer, 0)
    ridge = 2.74
    for sign in (-1, 1):
        add_face(roof, [Vector((sign * (x + 0.06), -y, top - 0.06)), Vector((sign * (x + 0.06), y, top - 0.06)), Vector((0, y, ridge)), Vector((0, -y, ridge))], Vector((sign, 0, 1)), 0)
    add_face(dark, [Vector((sx * x, sy * y, top - 0.01)) for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1))], -UP, 0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pinnacle(detail, sx * x, sy * y, top - 0.04, 1.0)
    for k in range(9):
        at = -0.88 + 0.22 * k
        if k != 6:
            lathe(detail, Matrix.Translation((0, at, ridge - 0.02)), [(0.035, 0.0), (0.022, 0.05), (0.045, 0.08), (0.006, 0.15)], 4, smooth=False)


# ---------------------------------------------------------------- капелла V: гробница без имени под кованым шатром
def build_nameless(stone, detail, lid):
    chest(stone, detail, 1.10, 0.90, roundels, 51)
    rng = random.Random(52)
    outline = chamfered(-0.58, 0.58, 1.16, 0.06)
    slab(lid, sigils.chipped(outline, rng, 0.20, 0.04, 0.3), [(-0.05, 0.90), (0.0, 0.94), (0.0, 1.03), (-0.05, 1.07)], 0, bottom=False)
    top = lambda u, w, t: Vector((-w, u, 1.07 + t))
    bar(lid, [(-1.02, -0.42), (1.02, -0.42), (1.02, 0.42), (-1.02, 0.42)], 0.05, -0.005, 0.02, top, 0, closed=True)
    # Поле имени стёсано зубилом: косые борозды вместо букв
    face = turned_wall(DADO_X, 0, 0)
    bar(detail, [(-0.46, 0.17), (0.46, 0.17), (0.46, 0.39), (-0.46, 0.39)], 0.03, -0.005, 0.02, face, 0, closed=True)
    for spot in range(26):
        u, w = rng.uniform(-0.40, 0.40), rng.uniform(0.21, 0.35)
        length, lean = rng.uniform(0.05, 0.13), math.radians(rng.uniform(35, 75))
        du, dw = math.cos(lean) * length / 2, min(math.sin(lean) * length / 2, 0.05)
        add_face(detail, [face(u - du - 0.007, w - dw, 0.003), face(u - du + 0.007, w - dw, 0.003), face(u + du, w + dw, 0.003)], FRONT, 1)
    # Обломанный крест на крышке и трещина
    block(lid, (0.0, -0.10, 1.085), (0.11, 1.50, 0.06), 0.015)
    block(lid, (0.13, -0.48, 1.085), (0.32, 0.11, 0.06), 0.015)
    sigils.crack(detail, (0.30, -0.56), 96, 1.1, 0.034, top, 0.003, random.Random(9), 1)


def build_hearse(iron, spikes):
    """Кованый шатёр над гробом: рёбра-стрелы, конёк и шипы для свечей. Свечей давно нет."""
    half_x, half_y = 0.70, 1.26
    section = rect(0.034, 0.034)
    foot = 0.0
    for y in (-half_y, 0.0, half_y):
        arch = Arch(half_x, 1.05, 1.28, 7, base=foot).curve()
        sweep(iron, [Vector((u, y, w)) for u, w in arch], section, ALONG)
        lathe(iron, Matrix.Translation((0, y, 2.31)), [(0.05, 0.0), (0.07, 0.05), (0.03, 0.09), (0.05, 0.15), (0.004, 0.36)], 6)
        for x in (-half_x, half_x):
            lathe(iron, Matrix.Translation((x, y, 0)), [(0.065, 0.0), (0.065, 0.04), (0.035, 0.09)], 6)
            lathe(iron, Matrix.Translation((x, y, 1.24)), [(0.02, 0.0), (0.042, 0.03), (0.042, 0.06), (0.02, 0.09)], 6)
    sweep(iron, [Vector((0, -half_y, 2.33)), Vector((0, half_y, 2.33))], section, FRONT)
    for x in (-half_x, half_x):
        for z in (0.62, 1.28):
            sweep(iron, [Vector((x, -half_y, z)), Vector((x, half_y, z))], section, FRONT)
        # Завитки-стрелы между поясами, одна пара вырвана
        for k in range(6):
            y = -half_y + half_y * 2 * (k + 0.5) / 6
            if x > 0 and k == 4:
                continue
            for turn in (-1, 1):
                curl = spiral((0.0, 0.64), 90 - turn * 38, turn * 250, 0.72, 9, 2.0)
                sweep(iron, [Vector((x, y + p.x * 0.52, 0.64 + (p.y - 0.64) * 1.15)) for p in curl], circle(0.010, 4), FRONT, taper=0.6, smooth=True)
    for y in (-half_y, half_y):
        for z in (0.62, 1.28):
            sweep(iron, [Vector((-half_x, y, z)), Vector((half_x, y, z))], section, ALONG)
    prickets(spikes, [Vector((0, -half_y + half_y * 2 * (k + 0.5) / 8, 2.34)) for k in range(8)])
    prickets(spikes, [Vector((half_x, -half_y + half_y * 2 * k / 8, 1.29)) for k in range(1, 8) if k != 4])
    solid(iron)
    solid(spikes)


def prickets(bm, spots):
    for spot in spots:
        lathe(bm, Matrix.Translation(spot), [(0.012, 0.0), (0.045, 0.045), (0.048, 0.055), (0.009, 0.06), (0.002, 0.19)], 6)


# ---------------------------------------------------------------- лампада, полотнище, пустые ошейники
def links(bm, start, end, pitch=0.135, wide=0.034, long=0.088, wire=0.010):
    count = max(2, round((end - start).length / pitch))
    axis = (end - start).normalized()
    side = axis.cross(FRONT if abs(axis.x) < 0.9 else ALONG).normalized()
    for i in range(count):
        center = start.lerp(end, (i + 0.5) / count)
        flat = side if i % 2 else axis.cross(side).normalized()
        path = [center + flat * (wide * math.cos(a)) + axis * (long * math.sin(a)) for a in (math.tau * k / 6 for k in range(6))]
        sweep(bm, path, circle(wire, 3), axis.cross(flat), closed=True, smooth=True)


def build_lamp(iron, chain):
    """Погасшая лампада: ажурная корона и треснувшая чаша на трёх цепях. Начало координат — замок свода, чаша на 3.6 м ниже."""
    low = -3.75
    lathe(iron, Matrix.Translation((0, 0, -0.10)), [(0.10, 0.0), (0.05, 0.05), (0.03, 0.10)], 6)
    tilt = Matrix.Translation((0, 0, low)) @ Matrix.Rotation(math.radians(9), 4, "X")
    lathe(iron, tilt, [(0.008, -0.20), (0.035, -0.14), (0.02, -0.11), (0.10, -0.06), (0.17, 0.04), (0.19, 0.14)], 8, smooth=False)
    for z, r in ((0.15, 0.21), (0.31, 0.21)):
        ring = [tilt @ Vector((r * math.cos(math.tau * k / 16), r * math.sin(math.tau * k / 16), z)) for k in range(16)]
        sweep(iron, ring, rect(0.012, 0.028), tilt.to_3x3() @ UP, closed=True)
    for k in range(8):
        # Стрельчатые зубцы короны, один сломан
        if k == 5:
            continue
        a = math.tau * k / 8
        spot = tilt @ Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0.21, 0, 0))
        points = [spot @ Vector((0, y, z)) for y, z in ((-0.075, 0.31), (-0.06, 0.38), (0.0, 0.47), (0.06, 0.38), (0.075, 0.31))]
        sweep(iron, points, rect(0.012, 0.018), spot.to_3x3() @ FRONT)
        sweep(iron, [spot @ Vector((0, 0, 0.15)), spot @ Vector((0, 0, 0.31))], rect(0.012, 0.012), spot.to_3x3() @ FRONT)
    knot = Vector((0, 0, low + 0.95))
    lathe(iron, Matrix.Translation(knot), [(0.02, -0.04), (0.055, 0.0), (0.02, 0.05)], 6)
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        links(chain, tilt @ Vector((0.21 * math.cos(a), 0.21 * math.sin(a), 0.32)), knot, 0.10, 0.022, 0.066, 0.006)
    links(chain, knot, Vector((0, 0, -0.08)))
    solid(iron)
    solid(chain)


def cloth(bm, origin, width, drop, columns, rows, seed, fold=0.035, holes=0.06, ragged=0.45):
    """Рваное полотно на стене: складки сверху вниз, край висит лохмотьями. origin — левый верхний угол (y, z), висит вниз."""
    rng = random.Random(seed)
    tears = [1.0 - rng.random() ** 2 * ragged for _ in range(columns + 1)]
    phase = [rng.uniform(0, math.tau) for _ in range(3)]
    points = []
    for r in range(rows + 1):
        t = r / rows
        row = []
        for c in range(columns + 1):
            s = c / columns
            wave = math.sin(s * 15 + phase[0]) * 0.6 + math.sin(s * 27 + phase[1] + t * 1.5) * 0.4
            sag = 0.10 * math.sin(math.pi * s) * (1 - t)
            y = origin[0] + width * (s + 0.06 * math.sin(t * 3 + phase[2]) * t) * (1 - 0.10 * t) + rng.uniform(-0.006, 0.006)
            z = origin[1] - sag - drop * t * (1.0 if t < 0.5 else 1.0 - (1.0 - tears[c]) * (t - 0.5) * 2)
            row.append(Vector((0.055 + fold * (1 + wave) * (0.35 + 0.65 * t), y, z)))
        points.append(row)
    for r in range(rows):
        for c in range(columns):
            if r > rows * 0.35 and rng.random() < holes:
                continue
            quad = [points[r][c], points[r][c + 1], points[r + 1][c + 1], points[r + 1][c]]
            # Полотно видно с двух сторон: материал отсекает изнанку
            add_face(bm, quad, FRONT, 0, smooth=True)
            add_face(bm, [p - FRONT * 0.004 for p in quad], -FRONT, 0, smooth=True)


def build_drape(fabric, iron):
    """Траурное полотнище на пруте поперёк окна. Стена на x = 0, пол на нуле."""
    top = 4.02
    sweep(iron, [Vector((0.07, -0.68, top + 0.03)), Vector((0.07, 0.68, top - 0.02))], circle(0.014, 6), FRONT, smooth=True)
    for side in (-1, 1):
        block(iron, (0.035, side * 0.60, top), (0.09, 0.035, 0.06), 0.006)
    cloth(fabric, (-0.56, top), 1.10, 2.05, 16, 12, 5)
    solid(iron)


def open_collar(bands, locks, spot, radius=0.105, spread=62.0):
    """Раскрытый ошейник: две половины обруча на петле и язычок замка."""
    normal = spot.to_3x3() @ UP
    for side in (-1, 1):
        half = spot @ Matrix.Rotation(math.radians(side * spread / 2), 4, "Z") @ Matrix.Translation((0, -radius, 0))
        arc = [half @ Vector((side * radius * math.sin(a), radius * math.cos(a), 0)) for a in (math.radians(172) * k / 7 for k in range(8))]
        sweep(bands, arc, rect(0.012, 0.046), normal)
    lathe(locks, spot, [(0.012, -0.034), (0.012, 0.034)], 6)


def build_loose_collar(bands, locks):
    """Пустой ошейник на полу: цепь ещё держится за плиту в камне. Начало координат — середина плиты, стена на x = 0."""
    plate = [Vector((0.0, y, z)) for y, z in ((-0.05, -0.05), (0.0, -0.065), (0.05, -0.05), (0.05, 0.05), (0.0, 0.065), (-0.05, 0.05))]
    grid(locks, [plate, [p + FRONT * 0.014 for p in plate]], 0, lambda c: c, closed=True, smooth=False)
    add_face(locks, [p + FRONT * 0.014 for p in plate], FRONT, 0)
    path = [Vector((0.03, 0, -0.01)), Vector((0.13, 0.03, -0.17)), Vector((0.24, 0.06, -0.294)), Vector((0.42, 0.02, -0.296)), Vector((0.55, 0.10, -0.296))]
    for a, b in zip(path, path[1:]):
        links(locks, a, b, 0.062, 0.018, 0.040, 0.006)
    open_collar(bands, locks, Matrix.Translation((0.62, 0.14, -0.286)) @ Matrix.Rotation(math.radians(-70), 4, "Z"))
    solid(bands)
    solid(locks)


def build_chain_stone(stone, iron):
    """Приземистая каменная тумба у постамента: к ней прикована цепь «Покорного»."""
    slab(stone, sigils.chipped(chamfered(-0.17, 0.17, 0.17, 0.04), random.Random(2), 0.1, 0.03, 0.4), [(0.03, 0.0), (0.03, 0.08), (0.0, 0.12), (0.0, 0.40), (-0.05, 0.46)], 0, bottom=False)
    for w in (0.17, 0.41):
        ring = [Vector((0.178 * sx, 0.178 * sy, w)) for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1))]
        sweep(iron, ring, rect(0.012, 0.030), UP, closed=True)
    solid(iron)


# ---------------------------------------------------------------- ниши Трансепта: всё выше 1.95 м, вынос до 0.28 м
def wall_ring(iron, y, z, hang=0.0):
    """Кольцо в кладке: клин с ушком и само кольцо."""
    block(iron, (0.02, y, z), (0.05, 0.075, 0.075), 0.010)
    ring = [Vector((0.075 + 0.03 * math.sin(a), y + 0.085 * math.cos(a), z - 0.075 + 0.085 * math.sin(a))) for a in (math.tau * k / 12 for k in range(12))]
    sweep(iron, ring, circle(0.011, 5), Vector((1, 0, -0.35)).normalized(), closed=True, smooth=True)
    if hang > 0.0:
        links(iron, Vector((0.075, y, z - 0.16)), Vector((0.075, y, z - 0.16 - hang)), 0.07, 0.020, 0.045, 0.007)


BOARD = 0.115


def backing(stone, half, low, high, seed):
    """Гладкая каменная доска поверх глухих арок: чёрное железо читается только на светлом."""
    field = sigils.chipped([(-half, low), (half, low), (half, high), (-half, high)], random.Random(seed), 0.16, 0.035, 0.35)
    place = turned_wall(0, 0, 0)
    grid(stone, [[place(u, w, -0.02) for u, w in field], [place(u, w, BOARD) for u, w in field]], 0, lambda c: Vector((0, c.y, c.z - (low + high) / 2)), closed=True, smooth=False)
    add_face(stone, [place(u, w, BOARD) for u, w in field], FRONT, 0)


def before_board(*meshes):
    """Сдвигает предметы от стены на толщину доски."""
    for bm in meshes:
        for vert in bm.verts:
            vert.co.x += BOARD


def build_niche_collars(board, iron, bands):
    """Ряд пустых ошейников на крюках. Один крюк свободен."""
    backing(board, 0.98, 1.96, 2.92, 41)
    top = 2.72
    sweep(iron, [Vector((0.13, -0.86, top)), Vector((0.13, 0.86, top))], rect(0.028, 0.040), FRONT)
    for y in (-0.72, 0.0, 0.72):
        sweep(iron, [Vector((-0.01, y, top - 0.16)), Vector((0.07, y, top - 0.12)), Vector((0.13, y, top))], rect(0.030, 0.024), ALONG)
    for k in range(5):
        y = -0.68 + 0.34 * k
        hook = [Vector((0.13, y, top - 0.02)), Vector((0.13, y, top - 0.10)), Vector((0.16, y, top - 0.15)), Vector((0.20, y, top - 0.13)), Vector((0.21, y, top - 0.08))]
        sweep(iron, hook, circle(0.010, 5), ALONG, taper=0.6, smooth=True)
        if k == 3:
            continue
        drop = (0.10, 0.22, 0.05, 0, 0.16)[k]
        links(iron, Vector((0.17, y, top - 0.13)), Vector((0.17, y, top - 0.17 - drop)), 0.062, 0.018, 0.040, 0.006)
        spot = Matrix.Translation((0.17, y, top - 0.18 - drop)) @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(math.radians((80, 97, 90, 0, 102)[k]), 4, "Z")
        open_collar(bands, iron, spot, 0.10, 34.0)
    solid(iron)
    solid(bands)
    before_board(iron, bands)


def build_niche_bell(board, stone, iron, bronze):
    """Малый колокол без языка на каменной консоли, по бокам пустые кольца в кладке."""
    backing(board, 0.90, 1.96, 3.10, 42)
    corbel = [(-0.02, 2.62), (0.06, 2.62), (0.10, 2.70), (0.10, 2.76), (0.22, 2.84), (0.22, 2.93), (0.26, 2.95), (0.26, 3.03), (-0.02, 3.03)]
    beam(stone, -0.15, 0.15, corbel, turned_wall(0, 0, 0), 0)
    block(iron, (0.15, 0, 2.60), (0.045, 0.34, 0.05), 0.008)
    for y in (-0.06, 0.06):
        sweep(iron, [Vector((0.15, y, 2.60)), Vector((0.15, y, 2.86))], rect(0.018, 0.018), FRONT)
    profile = [(0.150, 0.0), (0.142, 0.025), (0.112, 0.085), (0.092, 0.17), (0.082, 0.235), (0.055, 0.268), (0.02, 0.28)]
    bell = Matrix.Translation((0.15, 0, 2.27)) @ Matrix.Rotation(math.radians(-7), 4, "X")
    forge.hoop(bronze, bell, profile + [(0.015, 0.25), (0.066, 0.225), (0.075, 0.17), (0.095, 0.085), (0.128, 0.01)], 16)
    lathe(iron, bell @ Matrix.Translation((0, 0, 0.27)), [(0.03, 0.0), (0.03, 0.05), (0.018, 0.08)], 6)
    wall_ring(iron, -0.62, 2.62, 0.38)
    wall_ring(iron, 0.62, 2.62)
    solid(iron)
    solid(bronze)
    before_board(stone, iron, bronze)


def build_niche_bindings(iron, fabric):
    """Кованый прут, густо обвязанный повязками с глаз."""
    top = 2.80
    sweep(iron, [Vector((0.12, -0.84, top - 0.02)), Vector((0.12, 0.84, top + 0.02))], circle(0.016, 6), FRONT, smooth=True)
    for y in (-0.78, 0.78):
        sweep(iron, [Vector((-0.01, y, top - 0.10)), Vector((0.06, y, top - 0.09)), Vector((0.12, y, top))], rect(0.030, 0.026), ALONG)
    rng = random.Random(17)
    for k in range(13):
        y = -0.70 + 1.40 * k / 12 + rng.uniform(-0.03, 0.03)
        lathe(fabric, Matrix.Translation((0.12, y - 0.028, top)) @ Matrix.Rotation(math.radians(-90), 4, "X"), [(0.026, 0.0), (0.036, 0.014), (0.036, 0.042), (0.026, 0.056)], 6)
        for tail in range(2):
            # Концы повязки: узкие ленты с заломами
            length, wide = rng.uniform(0.26, 0.78), rng.uniform(0.028, 0.040)
            sway, spread = rng.uniform(0, math.tau), rng.uniform(-0.09, 0.09)
            x0 = 0.12 + (0.030 if tail else -0.022)
            left, right = [], []
            for i in range(7):
                t = i / 6
                center = Vector((x0 + 0.018 * math.sin(sway + t * 7), y + spread * t, top - 0.02 - length * t))
                turn = sway * 0.4 + t * 1.3
                across = Vector((math.sin(turn) * 0.45, math.cos(turn) * 0.9, 0)) * wide * (1.0 if i < 6 else 0.35)
                left.append(center - across)
                right.append(center + across)
            for i in range(6):
                quad = [left[i], right[i], right[i + 1], left[i + 1]]
                add_face(fabric, quad, FRONT, 0, smooth=True)
                add_face(fabric, [p - FRONT * 0.004 for p in quad], -FRONT, 0, smooth=True)
    solid(iron)


def build_niche_reliquary(stone, detail, iron):
    """Старый реликварий-домик сполз на край треснувшей консоли, его держит последняя цепь. Рядом обломок масверка."""
    ledge = [(-0.02, 2.02), (0.08, 2.05), (0.14, 2.14), (0.24, 2.17), (0.27, 2.20), (0.27, 2.27), (-0.02, 2.27)]
    beam(stone, -0.58, 0.20, ledge, turned_wall(0, 0, 0), 0)
    beam(stone, 0.25, 0.52, [(t, w - 0.035) for t, w in ledge], turned_wall(0, 0, 0), 0)
    for y in (-0.44, 0.06):
        beam(stone, y - 0.06, y + 0.06, [(-0.02, 1.96), (0.05, 1.96), (0.11, 2.08), (0.13, 2.16), (-0.02, 2.16)], turned_wall(0, 0, 0), 0)
    lean = Matrix.Translation((0.135, -0.06, 2.285)) @ Matrix.Rotation(math.radians(-13), 4, "X")
    import bmesh
    import bpy
    house, carving = bmesh.new(), bmesh.new()
    slab(house, chamfered(-0.10, 0.10, 0.26, 0.015), [(0.02, 0.0), (0.02, 0.035), (0.0, 0.05), (0.0, 0.24), (0.02, 0.26)], 0)
    for sign in (-1, 1):
        add_face(house, [Vector((sign * 0.12, -0.28, 0.255)), Vector((sign * 0.12, 0.28, 0.255)), Vector((0, 0.25, 0.46)), Vector((0, -0.25, 0.46))], Vector((sign, 0, 0.6)), 0)
        add_face(house, [Vector((-0.12, sign * 0.28, 0.255)), Vector((0.12, sign * 0.28, 0.255)), Vector((0, sign * 0.25, 0.46))], ALONG * sign, 0)
    front = turned_wall(0.10, 0, 0)
    for k in range(4):
        blind_lancet(carving, -0.19 + 0.127 * k, 0.045, 0.07, 0.15, 0.06, front, 0.020, 0.018, steps=4)
    gable = lambda u, w, t: Vector((0.12 + t, u, w))
    bar(carving, [(-0.13, 0.25), (0.0, 0.50), (0.13, 0.25)], 0.028, -0.06, 0.012, gable, 0)
    add_face(carving, [gable(-0.12, 0.25, 0.0), gable(0.12, 0.25, 0.0), gable(0, 0.48, 0.0)], FRONT, 1)
    for y in (-0.24, -0.08, 0.08, 0.24):
        lathe(carving, Matrix.Translation((0, y, 0.45)), [(0.018, 0.0), (0.026, 0.03), (0.004, 0.08)], 4, smooth=False)
    for source, target in ((house, stone), (carving, detail)):
        source.transform(lean)
        mesh = bpy.data.meshes.new("part")
        source.to_mesh(mesh)
        source.free()
        target.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    # Обломок розетки прислонён к стене
    leaned = lambda u, w, t: Vector((0.05 + t + (2.55 - w) * 0.28, u + 0.40, w))
    bar(detail, [(0.15 * math.cos(a), 2.42 + 0.17 * math.sin(a)) for a in (math.radians(-60 + 250 * k / 9) for k in range(10))], 0.055, -0.03, 0.03, leaned, 0)
    bar(detail, foil_path((0.0, 2.42), 0.06, 0.06, [60, 150], 4), 0.030, -0.02, 0.02, leaned, 0)
    rubble(stone, [(Vector((0.17, 0.44, 2.235)), 0.07), (Vector((0.12, 0.30, 2.235)), 0.05), (Vector((0.18, -0.50, 2.27)), 0.06)], 13)
    wall_ring(iron, -0.42, 2.98)
    links(iron, Vector((0.08, -0.42, 2.82)), lean @ Vector((0.03, -0.25, 0.44)), 0.07, 0.020, 0.045, 0.007)
    solid(iron)


# ---------------------------------------------------------------- доска эпитафии на грани постамента
def build_epitaph(stone, trim):
    """Каменная доска 0.64 × 0.42 м поверх глухой арки. Середина доски — в начале координат, надпись ложится на x = 0.052."""
    place = turned_wall(0, 0, 0)
    field = sigils.chipped([(-0.32, -0.21), (0.32, -0.21), (0.32, 0.21), (-0.32, 0.21)], random.Random(6), 0.12, 0.02, 0.35)
    grid(stone, [[place(u, w, -0.02) for u, w in field], [place(u, w, 0.05) for u, w in field]], 0, lambda c: Vector((0, c.y, c.z)), closed=True, smooth=False)
    add_face(stone, [place(u, w, 0.05) for u, w in field], FRONT, 0)
    bar(trim, [(-0.295, -0.185), (0.295, -0.185), (0.295, 0.185), (-0.295, 0.185)], 0.026, 0.045, 0.066, place, 0, closed=True)
    for u in (-0.295, 0.295):
        for w in (-0.185, 0.185):
            lathe(trim, Matrix.Translation(place(u, w, 0.045)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.028, 0.0), (0.028, 0.022), (0.006, 0.034)], 6, smooth=False)


forge.clear()
M = plan.materials()
S, T, D, OAK, IRON, STEEL = (M[k] for k in ("STONE", "TRIM", "SHADE", "OAK", "IRON", "STEEL"))
SHROUD = forge.material("Shroud", 0.1)
plan.spaced({
    "act3_tomb_abbot": (build_abbot, {"Body": [S], "Detail": [T, D], "Lid": [T]}),
    "act3_tomb_open": (build_open, {"Body": [S, D], "Detail": [T, D], "Lid": [T], "Shards": [S]}),
    "act3_shrine_altar": (build_altar, {"Body": [S], "Detail": [T, D], "Mensa": [T], "Wings": [OAK, T, D, IRON]}),
    "act3_ledger": (build_ledger, {"Slab": [T], "Detail": [T, D]}),
    "act3_tomb_shrine": (build_shrine, {"Body": [S], "Detail": [T, D], "Dark": [D], "Roof": [S]}),
    "act3_tomb_nameless": (build_nameless, {"Body": [S], "Detail": [T, D], "Lid": [T]}),
    "act3_hearse": (build_hearse, {"Frame": [IRON], "Spikes": [STEEL]}),
    "act3_dead_lamp": (build_lamp, {"Lamp": [IRON], "Chain": [STEEL]}),
    "act3_drape": (build_drape, {"Cloth": [SHROUD], "Rod": [IRON]}),
    "act3_loose_collar": (build_loose_collar, {"Bands": [STEEL], "Locks": [IRON]}),
    "act3_chain_stone": (build_chain_stone, {"Body": [S], "Straps": [IRON]}),
    "act3_niche_collars": (build_niche_collars, {"Board": [T], "Iron": [IRON], "Bands": [STEEL]}),
    "act3_niche_bell": (build_niche_bell, {"Board": [T], "Corbel": [S], "Iron": [IRON], "Bell": [STEEL]}),
    "act3_niche_bindings": (build_niche_bindings, {"Iron": [IRON], "Cloth": [T]}),
    "act3_niche_reliquary": (build_niche_reliquary, {"Body": [S], "Detail": [T, D], "Iron": [IRON]}),
    "act3_epitaph": (build_epitaph, {"Plate": [T], "Frame": [T]}),
}, ROOT, "act3_chapels", 7.0)
