"""Торцевые стены нефа: западная с дверью крипты и порталами башен, восточная с порталом Врат, проход за Вратами.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_ends.blend и game/assets/models/nave_{west,east}_*.glb, nave_tower_grille.glb, nave_passage.glb.
Образцы: docs/refs/nave_emporia_plan.jpeg и nave_second_floor_cutaway.jpeg.
Оси как у стены бокового нефа: внутренняя грань на x = 0, +X смотрит в неф, u идёт по Y. Пол на нуле.
Торец собирается из трёх частей: средней против центрального нефа и двух боковых. Стыки прячут аркада и полуколонны.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import add_mesh, clear, export, lathe, material, new_collection, spiral, sweep
from gothic import (Arch, add_face, along_wall, bar, beam, blind_lancet, build_module, capital, circle_path, foil_path, grid, mirrored, moulding, shaft)

# Половины частей торца. Боковая встаёт на ось бокового нефа, x = 8.46 м от оси собора
CENTER_HALF = 4.6
AISLE_HALF = 3.34
CENTER_TOP = 15.7
AISLE_TOP = 11.6
# Подпружные арки сводов, примыкающие к торцу. Размеры те же, что в build_nave_bay.py
NAVE_VAULT = (4.2, 6.2, 9.2)
AISLE_VAULT = (3.27, 5.0, 5.6)
WALL_RIB = [(0.06, 0.24), (-0.10, 0.24), (-0.10, 0.16), (-0.17, 0.16), (-0.24, 0.12), (-0.31, 0.12), (-0.36, 0.05), (-0.36, -0.05)]

# Портал башни: 2.3 м в свету, капсуле Звонаря нужно 1.8 м
TOWER_HALF, TOWER_RISE, TOWER_SPRING = 1.15, 1.95, 2.55
TOWER_DEPTH = 0.62
CHAMBER_DEPTH = 2.3
# Проём под дверь крипты StairDoor
STAIR_HALF, STAIR_TOP = 2.2, 5.2
# Портал Врат Средокрестия: створки 5.0 × 6.2 м, над ними перемычка и тимпан
GATE_HALF, GATE_TOP, GATE_RISE = 2.5, 6.2, 3.3
# Проход за Вратами: створки распахиваются внутрь
PASSAGE_HALF, PASSAGE_LENGTH, PASSAGE_SPRING, PASSAGE_RISE = 3.2, 14.0, 6.4, 3.0

PLINTH = [(-0.01, 0.50), (0.05, 0.46), (0.10, 0.36), (0.10, 0.0)]
STRING = [(-0.01, 0.0), (0.10, 0.08), (0.14, 0.16), (0.14, 0.22), (-0.01, 0.34)]


def string_course(bm, u0, u1, z, place, mat=0):
    beam(bm, u0, u1, [(t, z + w) for t, w in STRING], place, mat)


def wall_around_arch(bm, half, top, arch, offset, place, mat=0):
    """Плоскость стены от -half до half с проёмом по арке. У арки есть base: проём начинается от пола."""
    front = place(0, 0, 1) - place(0, 0, 0)
    edge = arch.curve(offset)
    for u0, u1 in ((-half, edge[0][0]), (edge[-1][0], half)):
        add_face(bm, [place(u, w, 0) for u, w in ((u0, 0), (u1, 0), (u1, top), (u0, top))], front, mat)
    for a, b in zip(edge[1:-1], edge[2:-1]):
        add_face(bm, [place(*a, 0), place(*b, 0), place(b[0], top, 0), place(a[0], top, 0)], front, mat)


def jamb_shafts(bm, columns, spring, place):
    """Колонки в уступах портала: (сдвиг от оси, t, радиус), зеркально с двух сторон."""
    for u, t, radius in columns:
        rings = [(radius + 0.06, 0.0), (radius + 0.06, 0.22), (radius + 0.02, 0.28), (radius + 0.045, 0.34), (radius, 0.40)] + capital(radius, spring - 0.42, 0.40, 0.07)
        for side in (-1, 1):
            spot = place(side * u, 0, t)
            shaft(bm, spot.x, spot.y, 0.0, rings, 0, 6, 220.0)


def crocket(bm, root, tip, radius, place):
    """Краб: гранёный лист от стены к зрителю. root и tip — (u, w), остриё загнуто наружу."""
    ring = [place(root[0] + radius * x, root[1] + radius * y, -0.01) for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1))]
    point = place(*tip, 0.20)
    middle = sum(ring, Vector()) / 4
    for k in range(4):
        a, b = ring[k], ring[(k + 1) % 4]
        add_face(bm, [a, b, point], (a + b) / 2 - middle + place(0, 0, 0.02) - place(0, 0, 0), 0)


def fleuron(bm, u, w, size, place):
    """Крестоцвет: стебель из вершины арки, бутон и три гранёных лепестка."""
    bar(bm, [(u, w - size), (u, w + size * 1.2)], size * 0.42, -0.01, 0.13, place, 0)
    for du, dw in ((-1.0, 0.62), (1.0, 0.62), (0.0, 1.9)):
        crocket(bm, (u + du * size * 0.42, w + size * (0.45 if du else 1.15)), (u + du * size, w + dw * size), size * 0.46, place)


def dado(bm, u0, u1, place, step=1.36):
    """Глухая аркатура понизу: тот же рисунок, что под окнами боковых нефов."""
    count = max(1, round((u1 - u0) / step))
    step = (u1 - u0) / count
    for i in range(count):
        blind_lancet(bm, u0 + step * (i + 0.5), step / 2 - 0.06, 0.52, 1.22, min(0.92, step * 0.68), place, 0.14, 0.09)
    for i in range(count + 1):
        shaft(bm, 0.045, u0 + step * i, 0.0, [(0.085, 0.48), (0.05, 0.58), (0.05, 1.06), (0.09, 1.20), (0.09, 1.26)], 0, 4, 180.0)


# ---------------------------------------------------------------- запад: портал башни
def build_tower_portal(stone, trim, detail):
    place = along_wall()
    arch = Arch(TOWER_HALF, TOWER_RISE, TOWER_SPRING, 8, base=0.0)
    wall_around_arch(stone, AISLE_HALF, AISLE_TOP, arch, 0.75, place)
    moulding(trim, arch, [(0.75, 0.0), (0.70, 0.045), (0.62, 0.045), (0.58, 0.0), (0.58, -0.15), (0.42, -0.15), (0.38, -0.11), (0.32, -0.11), (0.29, -0.15),
                          (0.29, -0.30), (0.14, -0.30), (0.10, -0.26), (0.05, -0.27), (0.0, -0.38), (0.0, -TOWER_DEPTH)], place, 0, (0, -1, 0.5))
    jamb_shafts(trim, [(TOWER_HALF + 0.49, -0.06, 0.075), (TOWER_HALF + 0.20, -0.21, 0.07)], TOWER_SPRING, place)
    # Вимперг с трилистником и крестоцветом
    moulding(detail, Arch(TOWER_HALF, TOWER_RISE, TOWER_SPRING, 8, base=TOWER_SPRING - 0.3), [(0.94, -0.02), (0.91, 0.12), (0.81, 0.13), (0.75, -0.02)], place, 0, (0, -1, 0.2))
    for side in (-1, 1):
        bar(detail, [(side * 2.30, 3.05), (0.0, 7.05)], 0.20, -0.01, 0.17, place, 0)
        # Крабы по скатам
        for k in range(1, 6):
            u, w = side * 2.30 * (1 - k / 6), 3.05 + 4.0 * k / 6
            crocket(detail, (u + side * 0.05, w + 0.04), (u + side * 0.27, w + 0.18), 0.15, place)
        # Скат вимперга опирается на консоль
        shaft(detail, 0.0, side * 2.30, 0.0, [(0.02, 2.66), (0.07, 2.72), (0.10, 2.84), (0.17, 2.98), (0.17, 3.12), (0.02, 3.14)], 0, 6, 180.0)
    bar(detail, circle_path((0.0, 5.72), 0.40, 14), 0.12, -0.01, 0.10, place, 0, closed=True)
    add_face(detail, [place(u, w, 0.008) for u, w in circle_path((0.0, 5.72), 0.40, 14)], Vector((1, 0, 0)), 1)
    bar(detail, foil_path((0.0, 5.72), 0.17, 0.17, [90, 210, 330], 5), 0.08, -0.01, 0.07, place, 0, closed=True)
    fleuron(detail, 0.0, 7.16, 0.28, place)
    # Глухой четырёхлистник под сводом и узкие ниши по сторонам
    oculus = (0.0, 9.10)
    add_face(detail, [place(u, w, 0.008) for u, w in circle_path(oculus, 0.72, 18)], Vector((1, 0, 0)), 1)
    bar(detail, circle_path(oculus, 0.72, 18), 0.17, -0.01, 0.13, place, 0, closed=True)
    bar(detail, foil_path(oculus, 0.30, 0.27, [0, 90, 180, 270], 5), 0.12, -0.01, 0.09, place, 0, closed=True)
    for side in (-1, 1):
        blind_lancet(detail, side * 2.62, 0.34, 0.72, 2.0, 0.72, place, 0.12, 0.09)
        inner, outer = TOWER_HALF + 0.76, AISLE_HALF
        beam(trim, min(side * inner, side * outer), max(side * inner, side * outer), PLINTH, place, 0)
    wall_rib(trim, AISLE_VAULT, 9, place)
    # Камера за порталом: начало башни со столбом винтовой лестницы. Лестницу поставит Фаза 3А.3
    back = -TOWER_DEPTH - CHAMBER_DEPTH
    outline = Arch(TOWER_HALF + 0.35, TOWER_RISE + 0.3, TOWER_SPRING, 6, base=0.0).curve()
    grid(stone, [[place(u, w, t) for u, w in outline] for t in (-TOWER_DEPTH, back)], 0, lambda c: Vector((0, -c.y, 2.0 - c.z)), smooth=False)
    add_face(stone, [place(u, w, back) for u, w in outline], Vector((1, 0, 0)), 0)
    inner = arch.curve()
    ring_outer = Arch(TOWER_HALF + 0.35, TOWER_RISE + 0.3, TOWER_SPRING, 8, base=0.0).curve()
    grid(stone, [[place(u, w, -TOWER_DEPTH) for u, w in inner], [place(u, w, -TOWER_DEPTH) for u, w in ring_outer]], 0, lambda c: Vector((-1, 0, 0)), smooth=False)
    shaft(trim, back + 0.55, 0.0, 0.0, [(0.34, 0.0), (0.34, 0.24), (0.27, 0.32), (0.30, 0.40), (0.24, 0.48), (0.24, 4.9)], 0, 8, 240.0)


def wall_rib(bm, vault, steps, place):
    half, rise, spring = vault
    moulding(bm, Arch(half, rise, spring, steps), WALL_RIB, place, 0, (0, -1, 0.3))


# ---------------------------------------------------------------- запад: середина с дверью крипты
def build_west_center(stone, trim, detail):
    place = along_wall()
    front = Vector((1, 0, 0))
    for u0, u1 in ((-CENTER_HALF, -STAIR_HALF), (STAIR_HALF, CENTER_HALF)):
        add_face(stone, [place(u, w, 0) for u, w in ((u0, 0), (u1, 0), (u1, CENTER_TOP), (u0, CENTER_TOP))], front, 0)
    add_face(stone, [place(u, w, 0) for u, w in ((-STAIR_HALF, STAIR_TOP), (STAIR_HALF, STAIR_TOP), (STAIR_HALF, CENTER_TOP), (-STAIR_HALF, CENTER_TOP))], front, 0)
    for side in (-1, 1):
        beam(trim, min(side * 2.26, side * CENTER_HALF), max(side * 2.26, side * CENTER_HALF), PLINTH, place, 0)
        blind_lancet(detail, side * 3.05, 0.52, 0.80, 3.35, 1.05, place, 0.15, 0.11, trefoil=True)
    # Глухая галерея под розой: семь арок между двумя тягами
    string_course(trim, -CENTER_HALF, CENTER_HALF, 5.86, place)
    for i in range(7):
        blind_lancet(detail, (i - 3) * 1.12, 0.47, 6.42, 7.55, 0.82, place, 0.14, 0.12, trefoil=True)
    for i in range(8):
        shaft(detail, 0.05, (i - 3.5) * 1.12, 0.0, [(0.10, 6.20), (0.10, 6.34), (0.055, 6.44), (0.055, 7.36), (0.10, 7.50), (0.10, 7.56)], 0, 4, 180.0)
    string_course(trim, -CENTER_HALF, CENTER_HALF, 8.62, place)
    build_blind_rose(trim, detail, (0.0, 11.72), 2.42, place)
    wall_rib(trim, NAVE_VAULT, 11, place)


def build_blind_rose(trim, detail, center, radius, place):
    """Заложенная камнем роза. Настоящее окно откроет Фаза 3А.3."""
    ray = lambda r, a: (center[0] + r * math.cos(a), center[1] + r * math.sin(a))
    add_face(detail, [place(u, w, 0.008) for u, w in circle_path(center, radius, 32)], Vector((1, 0, 0)), 1)
    bar(trim, circle_path(center, radius, 32), 0.30, -0.01, 0.24, place, 0, closed=True)
    bar(detail, circle_path(center, radius - 0.24, 32), 0.12, -0.01, 0.14, place, 0, closed=True)
    bar(detail, circle_path(center, 0.50, 16), 0.15, -0.01, 0.17, place, 0, closed=True)
    bar(detail, foil_path(center, 0.20, 0.17, [0, 90, 180, 270], 4), 0.08, -0.01, 0.12, place, 0, closed=True)
    foil = radius - 0.62
    for k in range(12):
        a = math.tau * (k + 0.5) / 12
        bar(detail, [ray(0.54, a), ray(foil - 0.12, a)], 0.11, -0.01, 0.13, place, 0)
        a = math.tau * k / 12
        bar(detail, circle_path(ray(foil, a), 0.36, 9), 0.10, -0.01, 0.12, place, 0, closed=True)
        # Стрелка лепестка между спицами
        left, right = ray(foil - 0.52, a - math.tau / 26), ray(foil - 0.52, a + math.tau / 26)
        bar(detail, [left, ray(foil - 0.30, a), right], 0.08, -0.01, 0.10, place, 0)


# ---------------------------------------------------------------- восток: портал Врат
def build_east_center(stone, trim, detail):
    place = along_wall()
    front = Vector((1, 0, 0))
    arch = Arch(GATE_HALF, GATE_RISE, GATE_TOP, 11, base=0.0)
    wall_around_arch(stone, CENTER_HALF, CENTER_TOP, arch, 0.98, place)
    moulding(trim, arch, [(0.98, 0.0), (0.94, 0.05), (0.84, 0.05), (0.80, 0.0), (0.80, -0.16), (0.62, -0.16), (0.58, -0.11), (0.52, -0.11), (0.48, -0.16), (0.48, -0.32),
                          (0.30, -0.32), (0.26, -0.27), (0.20, -0.27), (0.16, -0.32), (0.16, -0.46), (0.06, -0.46), (0.0, -0.52), (0.0, -1.20)], place, 0, (0, -1, 0.5))
    jamb_shafts(trim, [(GATE_HALF + 0.70, -0.07, 0.085), (GATE_HALF + 0.38, -0.23, 0.08)], GATE_TOP, place)
    moulding(detail, Arch(GATE_HALF, GATE_RISE, GATE_TOP, 11, base=GATE_TOP - 0.35), [(1.20, -0.02), (1.16, 0.15), (1.04, 0.16), (0.98, -0.02)], place, 0, (0, -1, 0.2))
    fleuron(detail, 0.0, 10.88, 0.28, place)
    # Перемычка и тимпан: глухая роза и две стрельчатые ниши
    beam(trim, -GATE_HALF - 0.02, GATE_HALF + 0.02, [(-0.90, GATE_TOP), (-0.42, GATE_TOP), (-0.34, GATE_TOP + 0.06), (-0.34, GATE_TOP + 0.30), (-0.40, GATE_TOP + 0.36), (-0.52, GATE_TOP + 0.42)], place, 0)
    back = along_wall(-0.52)
    add_face(stone, [back(u, w, 0) for u, w in Arch(GATE_HALF, GATE_RISE, GATE_TOP, 11).curve(0.03)], front, 0)
    center = (0.0, GATE_TOP + 1.86)
    add_face(detail, [back(u, w, 0.008) for u, w in circle_path(center, 0.78, 20)], front, 1)
    bar(detail, circle_path(center, 0.78, 20), 0.18, -0.01, 0.16, back, 0, closed=True)
    bar(detail, foil_path(center, 0.34, 0.29, [0, 60, 120, 180, 240, 300], 4), 0.11, -0.01, 0.11, back, 0, closed=True)
    for side in (-1, 1):
        blind_lancet(detail, side * 1.42, 0.36, GATE_TOP + 0.55, GATE_TOP + 1.02, 0.62, back, 0.12, 0.11)
        beam(trim, min(side * 3.50, side * CENTER_HALF), max(side * 3.50, side * CENTER_HALF), PLINTH, place, 0)
        blind_lancet(detail, side * 3.86, 0.24, 7.0, 8.6, 0.62, place, 0.12, 0.10)
    # Глухой трифорий под сводом
    string_course(trim, -CENTER_HALF, CENTER_HALF, 11.52, place)
    for center_u, half, spring, rise in ((0.0, 0.62, 13.20, 1.10), (-1.45, 0.52, 12.85, 0.92), (1.45, 0.52, 12.85, 0.92)):
        blind_lancet(detail, center_u, half, 12.0, spring, rise, place, 0.15, 0.13, trefoil=True)


# ---------------------------------------------------------------- восток: торец бокового нефа
def build_east_aisle(stone, trim, detail):
    """Заложенное окно в трансепт: тот же рисунок, что у окон боковых нефов."""
    place = along_wall()
    front = Vector((1, 0, 0))
    add_face(stone, [place(u, w, 0) for u, w in ((-AISLE_HALF, 0), (AISLE_HALF, 0), (AISLE_HALF, AISLE_TOP), (-AISLE_HALF, AISLE_TOP))], front, 0)
    beam(trim, -AISLE_HALF, AISLE_HALF, PLINTH, place, 0)
    dado(detail, -2.72, 2.72, place)
    half, sill, spring, rise = 1.55, 2.85, 5.55, 2.62
    arch = Arch(half, rise, spring, 9, base=sill)
    add_face(detail, [place(u, w, 0.008) for u, w in arch.curve()], front, 1)
    moulding(trim, arch, [(0.40, -0.02), (0.36, 0.13), (0.26, 0.14), (0.20, 0.07), (0.10, 0.07), (0.05, 0.10), (0.0, 0.0)], place, 0, (0, -1, 0.3))
    beam(trim, -half - 0.46, half + 0.46, [(-0.01, sill + 0.02), (0.18, sill - 0.12), (0.18, sill - 0.24), (0.06, sill - 0.34), (-0.01, sill - 0.36)], place, 0)
    lancet = Arch(half / 2, 1.14, spring - 0.30, 7)
    bar(detail, [(0, sill), (0, spring - 0.30)], 0.17, -0.01, 0.11, place, 0)
    for side in (-1, 1):
        bar(detail, [(side * half / 2 + u, w) for u, w in lancet.curve(-0.02)], 0.15, -0.01, 0.10, place, 0)
        bar(detail, [(side * half / 2 + u, w) for u, w in foil_path((0.0, spring + 0.02), 0.27, 0.28, [-15, 90, 195], 5, (-100, 280))], 0.11, -0.01, 0.07, place, 0)
    rose = (0.0, spring + 1.27)
    bar(detail, circle_path(rose, 0.62, 18), 0.16, -0.01, 0.11, place, 0, closed=True)
    bar(detail, foil_path(rose, 0.27, 0.24, [0, 90, 180, 270], 5), 0.11, -0.01, 0.08, place, 0, closed=True)


# ---------------------------------------------------------------- проход за Вратами
def build_passage(stone, trim, detail):
    """Сводчатый проход к средокрестию. Здесь +Y — от Врат вглубь, x — поперёк, начало координат в проёме Врат."""
    arch = Arch(PASSAGE_HALF, PASSAGE_RISE, PASSAGE_SPRING, 7, base=0.0)
    axis = lambda c: Vector((-c.x, 0, 4.0 - c.z))
    rows = [[Vector((u, y, w)) for u, w in arch.curve()] for y in (0.42, PASSAGE_LENGTH)]
    grid(stone, rows, 0, axis, smooth=True)
    ends = lambda y: (lambda u, w, t: Vector((-u, y - t, w)))
    # Обратная сторона торцевой стены вокруг Врат и дальняя стена
    near = lambda u, w, t: Vector((u, 0.42 + t, w))
    for u0, u1, w0, w1 in ((-PASSAGE_HALF, -GATE_HALF, 0.0, GATE_TOP), (GATE_HALF, PASSAGE_HALF, 0.0, GATE_TOP), (-PASSAGE_HALF, PASSAGE_HALF, GATE_TOP, PASSAGE_SPRING + PASSAGE_RISE)):
        add_face(stone, [near(u, w, 0) for u, w in ((u0, w0), (u1, w0), (u1, w1), (u0, w1))], Vector((0, 1, 0)), 0)
    far = ends(PASSAGE_LENGTH)
    add_face(stone, [far(u, w, 0) for u, w in arch.curve()], Vector((0, -1, 0)), 0)
    blind_lancet(detail, 0.0, 1.35, 0.0, 3.4, 2.3, far, 0.30, 0.22, steps=9)
    blind_lancet(detail, -0.55, 0.42, 0.55, 3.0, 0.75, far, 0.12, 0.14, trefoil=True)
    blind_lancet(detail, 0.55, 0.42, 0.55, 3.0, 0.75, far, 0.12, 0.14, trefoil=True)
    bar(detail, circle_path((0.0, 4.35), 0.45, 14), 0.14, -0.01, 0.16, far, 0, closed=True)
    fleuron(detail, 0.0, 6.35, 0.26, far)
    open_arch = Arch(PASSAGE_HALF, PASSAGE_RISE, PASSAGE_SPRING, 7)
    for y in (3.9, 7.2, 10.5, 13.75):
        moulding(trim, open_arch, mirrored([(0.05, 0.24), (-0.10, 0.24), (-0.16, 0.14), (-0.30, 0.10)]), lambda u, w, t, s=y: Vector((u, s + t, w)), 0, (0, -1, 0))
        for side in (-1, 1):
            shaft(trim, side * (PASSAGE_HALF - 0.05), y, 180.0 if side > 0 else 0.0,
                  [(0.27, 0.0), (0.27, 0.30), (0.20, 0.38), (0.23, 0.46), (0.17, 0.54)] + capital(0.17, PASSAGE_SPRING - 0.55, 0.55, 0.13), 0, 6, 200.0)
    for side in (-1, 1):
        beam(trim, 0.42, PASSAGE_LENGTH, PLINTH, lambda u, w, t, s=side: Vector((s * (PASSAGE_HALF - t), u, w)), 0)


# ---------------------------------------------------------------- решётка башенного портала
def build_grille(collection, iron, plate):
    """Створка кованой решётки. Ось петель — начало координат, вторая створка та же, повёрнутая на 180° вокруг вертикали."""
    width = TOWER_HALF - 0.02
    arch = Arch(TOWER_HALF, TOWER_RISE, TOWER_SPRING, 10)
    head = lambda x: arch.spring + math.sqrt(max(arch.radius ** 2 - (arch.shift + TOWER_HALF - x) ** 2, 0.0))  # высота арки на расстоянии x от петель
    frame, detail = bmesh.new(), bmesh.new()
    across = Vector((0, 1, 0))
    point = lambda x, z, y=0.0: Vector((x, y, z))
    rectangle = [(-0.032, -0.032), (0.032, -0.032), (0.032, 0.032), (-0.032, 0.032)]
    curve = [point(x, head(x) - 0.05) for x in (0.05, 0.12, 0.25, 0.42, 0.62, 0.84, width - 0.03)]
    sweep(frame, [point(0.05, 0.06), point(0.05, TOWER_SPRING)] + curve[1:] + [point(width - 0.03, 0.06)], rectangle, across, closed=True)
    # Прутья с шишками, пояса из полосы
    for k in range(1, 6):
        x = 0.05 + (width - 0.08) * k / 6
        lathe(frame, Matrix.Translation(point(x, 0.0)), [(0.024, 0.06), (0.024, 1.18), (0.042, 1.24), (0.024, 1.30), (0.024, head(x) - 0.06)], 8)
    for z in (0.32, 1.02, 1.46, 2.52):
        sweep(frame, [point(0.05, z), point(width - 0.03, z)], [(-0.035, -0.028), (0.035, -0.028), (0.035, 0.028), (-0.035, 0.028)], across)
    # Завитки в среднем поясе и под аркой
    for k in range(6):
        x = 0.05 + (width - 0.08) * (k + 0.5) / 6
        for up in (1, -1):
            points = [point(p.x, p.y) for p in spiral((x - 0.055, 1.24 - up * 0.17), 90 * up, -330 * up, 0.42, 9)]
            sweep(detail, points, [(-0.011, -0.016), (0.011, -0.016), (0.011, 0.016), (-0.011, 0.016)], across)
    for k in range(5):
        x = 0.05 + (width - 0.08) * (k + 1) / 6
        z = 2.78
        if head(x) > z + 0.30:
            lathe(detail, Matrix.Translation(point(x, z)), [(0.024, 0.0), (0.060, 0.07), (0.024, 0.20), (0.012, 0.26)], 6)
    # Засов и личина замка у смыкания створок
    for y in (-0.035, 0.035):
        face = [point(width - 0.20, 1.10, y), point(width - 0.01, 1.10, y), point(width - 0.01, 1.38, y), point(width - 0.10, 1.44, y), point(width - 0.20, 1.38, y)]
        lathe(detail, Matrix.Translation(point(width - 0.10, 1.24, y)) @ Matrix.Rotation(math.radians(90 if y < 0 else -90), 4, "X"), [(0.055, 0.0), (0.055, 0.02), (0.030, 0.035)], 8)
        slab_mesh(detail, face, 0.014 if y > 0 else -0.014)
    add_mesh(collection, "GrilleBars", frame, iron)
    add_mesh(collection, "GrilleDetail", detail, plate)


def slab_mesh(bm, outline, thickness):
    """Пластина по контуру в плоскости XZ, толщина вдоль Y."""
    a = [bm.verts.new(p) for p in outline]
    b = [bm.verts.new(p + Vector((0, thickness, 0))) for p in outline]
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(len(a)):
        j = (i + 1) % len(a)
        bm.faces.new((a[j], a[i], b[i], b[j]))


clear()
STONE, TRIM, SHADE = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3)
IRON = material("Iron", 0.1)
WALLS = lambda name: {name + "Wall": [STONE], name + "Trim": [TRIM], name + "Detail": [TRIM, SHADE]}
result = {
    "nave_west_center": build_module(ROOT, "nave_west_center", build_west_center, WALLS("West")),
    "nave_west_tower": build_module(ROOT, "nave_west_tower", build_tower_portal, WALLS("Tower")),
    "nave_east_center": build_module(ROOT, "nave_east_center", build_east_center, WALLS("East")),
    "nave_east_aisle": build_module(ROOT, "nave_east_aisle", build_east_aisle, WALLS("Transept")),
    "nave_passage": build_module(ROOT, "nave_passage", build_passage, WALLS("Passage")),
}
grille = new_collection("nave_tower_grille")
build_grille(grille, IRON, IRON)
result["nave_tower_grille"] = export(grille, Path(ROOT) / "game/assets/models/nave_tower_grille.glb")
for i, collection in enumerate(bpy.context.scene.collection.children):
    for obj in collection.objects:
        obj.location.y = i * 14.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_ends.blend"))
