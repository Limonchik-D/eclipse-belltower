"""Готическая травея нефа: пучковая колонна, арка аркады, своды центрального и бокового нефов, стена с окном, пристенная полуколонна.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_bay.blend и восемь файлов game/assets/models/nave_*.glb. Образцы: docs/refs/cathedral_cutaway.jpeg, nave_emporia_plan.jpeg.
Шаг травеи 8 м. У всех модулей пол на нуле, сторона Центрального нефа — +X, вдоль нефа идёт ось Y (в Godot это -Z).
Правая половина нефа — те же модули, повёрнутые на 180°. Тени мелочи выключены в *.glb.import.
Прутья и рёбра толще настоящих: контуры манга-постобработки съедают у каждого по 1–2 пикселя с обеих сторон.
"""
import math
from pathlib import Path

import bpy
from mathutils import Vector

from forge import clear, material
from gothic import (GALLERY_FLOOR, GALLERY_SPRING, VAULT_SPRING, WALL_TOP, Arch, add_face, along_wall, bar, beam, build_module, capital, chamfered,
                    circle_path, foil_path, grid, mirrored, moulding, shaft, slab)

HALF_BAY = 4.0
PIER_X = 4.8  # ось колонны от оси нефа

# Колонна. Коллайдер 1.9 × 1.9 м: ствол и база в него вписаны
PLINTH_HALF = 1.0
BASE_Z = 0.42
MAJOR = (0.60, 0.20)  # вынос и радиус полуколонок по осям
MINOR = (0.66, 0.13)  # то же по диагоналям
ARCADE_SPRING = 5.6
UPPER_SHAFTS = [(0.64, 0.0, 0.17), (0.50, 0.26, 0.11), (0.50, -0.26, 0.11)]

# Аркада: стена между центральным и боковым нефом
WALL_HALF = 0.42
ARCADE_HALF = 3.28
ARCADE_RISE = 4.6
ARCADE_STEPS = 12

# Свод. Все рёбра выходят из одной точки над полуколонками
VAULT_HALF_X = 4.2
TRANSVERSE_RISE, FORMERET_RISE, DIAGONAL_RISE = 6.2, 5.3, 6.5
VAULT_STEPS = 11
WEB_ROWS = 4
# Верх стенок над подпружными арками: высота на оси колонны и уклон к коньку
ROOF_UNDER = (WALL_TOP - 0.28, 0.424)

# Свод бокового нефа. Начало координат то же, что у стены: x = 0 — её внутренняя грань, x = AISLE_SPAN — грань аркады.
# Щека вдоль аркады идёт сразу над бровкой её архивольта, поэтому отдельного ребра там нет
AISLE_SPAN = 6.48
AISLE_SPRING = 5.6
AISLE_TRANSVERSE_RISE, AISLE_FORMERET_RISE, AISLE_DIAGONAL_RISE = 5.0, 5.5, 5.8
AISLE_VAULT_STEPS = 9

# Стена бокового нефа: внутренняя грань на x = 0
AISLE_WALL_DEPTH = 0.6
AISLE_WALL_TOP = GALLERY_FLOOR
WINDOW_HALF = 1.95
WINDOW_SILL = 2.85
WINDOW_SPRING = 6.30
WINDOW_RISE = 3.25
WINDOW_STEPS = 10
TRACERY_X = -0.30
GLASS_X = -0.44


# ---------------------------------------------------------------- колонна
def build_pier(stone, trim):
    square = chamfered(-PLINTH_HALF, PLINTH_HALF, PLINTH_HALF, 0.36)
    slab(stone, square, [(0.0, 0.0), (0.0, 0.26), (0.05, 0.32), (0.05, BASE_Z)], 0, bottom=False)
    core = [(0.60 * math.cos(math.radians(22.5 + 45 * k)), 0.60 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    grid(stone, [[Vector((x, y, z)) for x, y in core] for z in (BASE_Z, ARCADE_SPRING - 0.2)], 1, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    # Ствол между полуколонками тёмный: швы кладки в узких щелях рябили бы. Над арками опора продолжается лопаткой до крыши
    pilaster = [(-0.46, -0.5), (0.46, -0.5), (0.46, 0.5), (-0.46, 0.5)]
    grid(stone, [[Vector((x, y, z)) for x, y in pilaster] for z in (ARCADE_SPRING - 0.02, WALL_TOP - 0.02)], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    for k in range(8):
        distance, radius = MAJOR if k % 2 == 0 else MINOR
        angle = 45.0 * k
        base = [(radius + 0.10, BASE_Z), (radius + 0.10, BASE_Z + 0.07), (radius + 0.03, BASE_Z + 0.12), (radius + 0.06, BASE_Z + 0.18), (radius, BASE_Z + 0.24)]
        shaft(trim, distance * math.cos(math.radians(angle)), distance * math.sin(math.radians(angle)), angle,
              base + capital(radius, 4.82, 0.56, 0.115), 0)
    abacus = chamfered(-0.92, 0.92, 0.92, 0.34)
    slab(trim, abacus, [(0.08, 5.34), (0.0, 5.42), (0.0, 5.54), (0.04, ARCADE_SPRING)], 0)
    for x, y, radius in UPPER_SHAFTS:
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.25)), [(radius + 0.05, ARCADE_SPRING), (radius + 0.05, 5.68), (radius, 5.76)]
              + capital(radius, VAULT_SPRING - 0.65, 0.50, 0.10), 0)
    slab(trim, chamfered(0.30, 0.97, 0.46, 0.18), [(0.06, VAULT_SPRING - 0.2), (0.0, VAULT_SPRING - 0.14), (0.0, VAULT_SPRING - 0.05), (0.03, VAULT_SPRING)], 0)
    build_gallery_pier(stone, trim)


def build_gallery_pier(stone, trim):
    """Ярус эмпор: пучковый столб 1.45 м между арками. Коллайдер 1.5 × 1.5 м. Сторону нефа держат сквозные тяги под главный свод."""
    floor, spring = GALLERY_FLOOR, GALLERY_FLOOR + GALLERY_SPRING
    slab(stone, chamfered(-0.75, 0.75, 0.75, 0.26), [(0.0, floor), (0.0, floor + 0.20), (-0.04, floor + 0.26), (-0.04, floor + 0.32)], 0, bottom=False)
    core = [(0.52 * math.cos(math.radians(22.5 + 45 * k)), 0.52 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    grid(stone, [[Vector((x, y, z)) for x, y in core] for z in (floor + 0.3, spring - 0.15)], 1, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    for k in range(1, 8):
        distance, radius = (0.50, 0.17) if k % 2 == 0 else (0.55, 0.11)
        angle = math.radians(45.0 * k)
        base = [(radius + 0.07, floor + 0.32), (radius + 0.07, floor + 0.38), (radius + 0.02, floor + 0.42), (radius + 0.045, floor + 0.47), (radius, floor + 0.52)]
        shaft(trim, distance * math.cos(angle), distance * math.sin(angle), 45.0 * k, base + capital(radius, spring - 0.60, 0.42, 0.09), 0)
    slab(trim, chamfered(-0.70, 0.70, 0.70, 0.26), [(0.06, spring - 0.20), (0.0, spring - 0.14), (0.0, spring - 0.05), (0.03, spring)], 0)


# ---------------------------------------------------------------- аркада
ARCHIVOLT = [(0.50, 0.42), (0.36, 0.42), (0.335, 0.455), (0.295, 0.455), (0.27, 0.42), (0.27, 0.31), (0.16, 0.31), (0.135, 0.335),
             (0.095, 0.335), (0.07, 0.30), (0.07, 0.21), (0.0, 0.14)]
HOOD = [(0.70, 0.40), (0.66, 0.53), (0.58, 0.54), (0.50, 0.40)]


def build_arcade(stone, trim, detail):
    place = along_wall()
    arch = Arch(ARCADE_HALF, ARCADE_RISE, ARCADE_SPRING, ARCADE_STEPS)
    moulding(trim, arch, ARCHIVOLT + [(o, -t) for o, t in reversed(ARCHIVOLT)], place, 0, (0, -1, 0))
    for side in (1, -1):
        edge = arch.curve(0.50)
        for a, b in zip(edge, edge[1:]):
            add_face(stone, [place(*a, side * WALL_HALF), place(*b, side * WALL_HALF), place(b[0], GALLERY_FLOOR, side * WALL_HALF),
                             place(a[0], GALLERY_FLOOR, side * WALL_HALF)], Vector((side, 0, 0)), 0)
        moulding(detail, arch, [(o, side * t) for o, t in HOOD], place, 0, (0, -1, side * 0.2))
    # Тяга над аркой отмечает пол эмпор: выше стоит модуль gallery_arcade
    beam(detail, -3.52, 3.52, [(0.40, GALLERY_FLOOR - 0.40), (0.50, GALLERY_FLOOR - 0.30), (0.56, GALLERY_FLOOR - 0.20), (0.56, GALLERY_FLOOR - 0.06), (0.40, GALLERY_FLOOR)], place, 0)


# ---------------------------------------------------------------- свод
RIB = [(0.05, 0.20), (-0.12, 0.20), (-0.27, 0.10)]
WIDE_RIB = [(0.06, 0.24), (-0.10, 0.24), (-0.10, 0.16), (-0.17, 0.16), (-0.24, 0.12), (-0.31, 0.12), (-0.36, 0.05)]


def rib_place(origin, direction):
    direction = Vector((*direction, 0)).normalized()
    side = Vector((-direction.y, direction.x, 0))
    return lambda u, w, t: Vector((*origin, 0)) + direction * u + side * t + Vector((0, 0, w))


def vault_webs(web, center_x, half_x, spring, arches, steps, crown):
    """Четыре распалубки между подпружными, щековыми и диагональными дугами. arches — (transverse, formeret, diagonal)."""
    transverse, formeret, diagonal = arches
    middle = Vector((center_x, 0, 0))
    eye = Vector((center_x, 0, spring))
    for sx in (-1, 1):
        for sy in (-1, 1):
            out = Vector((sx * half_x, sy * HALF_BAY, 0)).normalized()
            ridge = [middle + Vector((out.x * -u, out.y * -u, w)) for u, w in diagonal.half_curve()]
            walls = ([middle + Vector((-sx * u, sy * HALF_BAY, w)) for u, w in transverse.half_curve()],
                     [middle + Vector((sx * half_x, -sy * u, w)) for u, w in formeret.half_curve()])
            for wall in walls:
                rows = []
                for i, (a, b) in enumerate(zip(wall, ridge)):
                    # Распалубка чуть выгнута вверх, как настоящая кладка
                    bulge = crown * i / steps
                    rows.append([a.lerp(b, k / WEB_ROWS) + Vector((0, 0, bulge * math.sin(math.pi * k / WEB_ROWS))) for k in range(WEB_ROWS + 1)])
                grid(web, rows, 0, lambda c: eye - c)


def vault_boss(ribs, center_x, apex, size, sides, petals):
    """Замковый камень: диск с валиком и розетка из лепестков."""
    ring = lambda r, z, n: [Vector((center_x + r * size * math.cos(math.tau * k / n), r * size * math.sin(math.tau * k / n), apex + z * size)) for k in range(n)]
    boss = [(0.18, -0.50), (0.24, -0.46), (0.44, -0.46), (0.56, -0.38), (0.56, -0.26), (0.46, -0.20), (0.46, 0.0)]
    grid(ribs, [ring(r, z, sides) for r, z in boss], 0, lambda c: Vector((c.x - center_x, c.y, -0.2)), closed=True)
    add_face(ribs, ring(0.18, -0.50, sides), Vector((0, 0, -1)), 0)
    for k in range(petals):
        a = math.tau * k / petals
        x, y = center_x + 0.33 * size * math.cos(a), 0.33 * size * math.sin(a)
        petal = [Vector((x + 0.10 * size * math.cos(b), y + 0.10 * size * math.sin(b), apex - 0.455 * size)) for b in (math.tau * j / 6 for j in range(6))]
        for j in range(6):
            add_face(ribs, [petal[j], petal[(j + 1) % 6], Vector((x, y, apex - 0.55 * size))], Vector((0, 0, -1)), 0)


def build_vault(web, ribs, ends):
    transverse = Arch(VAULT_HALF_X, TRANSVERSE_RISE, VAULT_SPRING, VAULT_STEPS)
    formeret = Arch(HALF_BAY, FORMERET_RISE, VAULT_SPRING, VAULT_STEPS)
    diagonal = Arch(math.hypot(VAULT_HALF_X, HALF_BAY), DIAGONAL_RISE, VAULT_SPRING, VAULT_STEPS)
    vault_webs(web, 0.0, VAULT_HALF_X, VAULT_SPRING, (transverse, formeret, diagonal), VAULT_STEPS, 0.16)
    for side in (-1, 1):
        moulding(ribs, diagonal, mirrored(RIB), rib_place((0, 0), (VAULT_HALF_X, side * HALF_BAY)), 0, (0, -1, 0))
        # Щековое ребро: полупрофиль у стены аркады
        moulding(ribs, formeret, [(0.05, 0.20), (0.05, -0.15), (-0.10, -0.15), (-0.22, -0.04), (-0.22, 0.20)],
                 lambda u, w, t, s=side: Vector((s * (VAULT_HALF_X + t), u, w)), 0, (0, -1, 0))
    vault_boss(ribs, 0.0, VAULT_SPRING + DIAGONAL_RISE, 1.0, 16, 8)
    # Подпружные арки по краям ячейки и стенка над ними. Соседняя травея прячет лишнюю
    for bm, sy in zip(ends, (-1, 1)):
        moulding(bm, transverse, mirrored(WIDE_RIB), rib_place((0, sy * HALF_BAY), (1, 0)), 0, (0, -1, 0))
        line = [p for p in transverse.curve(0.05)]
        for side in (-1, 1):
            y = sy * HALF_BAY + side * 0.2
            for (u0, w0), (u1, w1) in zip(line, line[1:]):
                top = [Vector((u, y, ROOF_UNDER[0] + ROOF_UNDER[1] * (PIER_X - abs(u)) + 0.2)) for u in (u1, u0)]
                add_face(bm, [Vector((u0, y, w0)), Vector((u1, y, w1)), *top], Vector((0, side, 0)), 1)


def build_aisle_vault(web, ribs):
    """Крестовый свод бокового нефа. Подпружные арки между травеями — отдельный модуль nave_aisle_rib."""
    half = AISLE_SPAN / 2
    transverse = Arch(half + 0.03, AISLE_TRANSVERSE_RISE, AISLE_SPRING, AISLE_VAULT_STEPS)
    formeret = Arch(HALF_BAY, AISLE_FORMERET_RISE, AISLE_SPRING, AISLE_VAULT_STEPS)
    diagonal = Arch(math.hypot(half + 0.03, HALF_BAY), AISLE_DIAGONAL_RISE, AISLE_SPRING, AISLE_VAULT_STEPS)
    vault_webs(web, half, half + 0.03, AISLE_SPRING, (transverse, formeret, diagonal), AISLE_VAULT_STEPS, 0.12)
    for side in (-1, 1):
        moulding(ribs, diagonal, mirrored(RIB), rib_place((half, 0), (half, side * HALF_BAY)), 0, (0, -1, 0))
    moulding(ribs, formeret, [(0.05, 0.16), (-0.08, 0.16), (-0.18, 0.06), (-0.18, -0.04)], lambda u, w, t: Vector((t, u, w)), 0, (0, -1, 0))
    vault_boss(ribs, half, AISLE_SPRING + AISLE_DIAGONAL_RISE, 0.8, 12, 6)


def build_aisle_rib(rib):
    """Подпружная арка бокового нефа от стены до аркады, на границе травей: y = 0."""
    arch = Arch(AISLE_SPAN / 2 + 0.03, AISLE_TRANSVERSE_RISE, AISLE_SPRING, AISLE_VAULT_STEPS)
    moulding(rib, arch, mirrored(WIDE_RIB), rib_place((AISLE_SPAN / 2, 0), (1, 0)), 0, (0, -1, 0))


# ---------------------------------------------------------------- опоры сводов у стены
def build_respond(stone, trim):
    """Пристенная полуколонна на границе травей: лопатка и пучок из трёх тяг. x = 0 — внутренняя грань стены."""
    slab(stone, chamfered(-0.30, 0.66, 0.60, 0.22), [(0.0, 0.0), (0.0, 0.26), (-0.05, 0.32), (-0.05, BASE_Z)], 0, bottom=False)
    slab(stone, [(-0.20, -0.46), (0.20, -0.46), (0.20, 0.46), (-0.20, 0.46)], [(0.0, BASE_Z - 0.02), (0.0, 5.36)], 0, top=False, bottom=False)
    for x, y, radius in ((0.32, 0.0, 0.19), (0.20, 0.29, 0.12), (0.20, -0.29, 0.12)):
        base = [(radius + 0.09, BASE_Z), (radius + 0.09, BASE_Z + 0.07), (radius + 0.03, BASE_Z + 0.12), (radius + 0.05, BASE_Z + 0.18), (radius, BASE_Z + 0.24)]
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.30)), base + capital(radius, 4.82, 0.56, 0.10), 0)
    slab(trim, chamfered(-0.30, 0.66, 0.56, 0.20), [(-0.08, 5.34), (0.0, 5.42), (0.0, 5.54), (-0.04, AISLE_SPRING)], 0)


def build_corbel(trim):
    """Консоль под пятой свода в углу у торцевой стены: абака, гранёная чаша и шишка."""
    slab(trim, chamfered(-0.30, 0.56, 0.52, 0.20), [(-0.08, 5.34), (0.0, 5.42), (0.0, 5.54), (-0.04, AISLE_SPRING)], 0)
    shaft(trim, 0.0, 0.0, 0.0, [(0.02, 4.42), (0.10, 4.46), (0.14, 4.56), (0.09, 4.66), (0.17, 4.74), (0.17, 4.80), (0.22, 5.00), (0.34, 5.20), (0.46, 5.36)], 0, 8, 180.0)


# ---------------------------------------------------------------- стена бокового нефа
REVEAL = [(0.36, 0.0), (0.33, 0.035), (0.28, 0.035), (0.25, 0.0), (0.25, -0.10), (0.15, -0.10), (0.12, -0.075), (0.08, -0.075), (0.05, -0.11), (0.0, -0.36)]
WINDOW_HOOD = [(0.58, -0.02), (0.55, 0.10), (0.47, 0.11), (0.40, -0.02)]


def build_wall(stone, trim, tracery, glass, detail):
    place = along_wall()
    arch = Arch(WINDOW_HALF, WINDOW_RISE, WINDOW_SPRING, WINDOW_STEPS, base=WINDOW_SILL)
    face = Vector((1, 0, 0))
    edge = arch.curve(0.36)
    left, right = edge[0][0], edge[-1][0]
    sill = WINDOW_SILL - 0.30
    for u0, u1 in ((-HALF_BAY, left), (right, HALF_BAY)):
        add_face(stone, [place(u, w, 0) for u, w in ((u0, 0), (u1, 0), (u1, AISLE_WALL_TOP), (u0, AISLE_WALL_TOP))], face, 0)
    add_face(stone, [place(u, w, 0) for u, w in ((left, 0), (right, 0), (right, sill), (left, sill))], face, 0)
    for a, b in zip(edge[1:-1], edge[2:-1]):
        add_face(stone, [place(*a, 0), place(*b, 0), place(b[0], AISLE_WALL_TOP, 0), place(a[0], AISLE_WALL_TOP, 0)], face, 0)
    # Наружная грань и торцы: в игре не видны, закрывают стену от света и для облёта в редакторе
    slab_corners = [(-HALF_BAY, 0), (HALF_BAY, 0), (HALF_BAY, AISLE_WALL_TOP), (-HALF_BAY, AISLE_WALL_TOP)]
    add_face(stone, [place(u, w, -AISLE_WALL_DEPTH) for u, w in slab_corners], -face, 0)
    for u in (-HALF_BAY, HALF_BAY):
        add_face(stone, [place(u, 0, 0), place(u, AISLE_WALL_TOP, 0), place(u, AISLE_WALL_TOP, -AISLE_WALL_DEPTH), place(u, 0, -AISLE_WALL_DEPTH)], Vector((0, u, 0)), 0)
    # Откосы, бровка, скошенный подоконник, цоколь
    # Профиль откоса уходит за подоконный отлив: иначе в нижних углах окна остаётся щель
    moulding(trim, Arch(WINDOW_HALF, WINDOW_RISE, WINDOW_SPRING, WINDOW_STEPS, base=sill), REVEAL, place, 0, (0, -1, 0.5))
    # Бровка обрывается у пят арки на подвесках
    hood = Arch(WINDOW_HALF, WINDOW_RISE, WINDOW_SPRING, WINDOW_STEPS, base=WINDOW_SPRING - 0.35)
    moulding(detail, hood, WINDOW_HOOD, place, 0, (0, -1, 0.2))
    beam(trim, left - 0.12, right + 0.12, [(GLASS_X, WINDOW_SILL + 0.10), (0.02, sill + 0.06), (0.13, sill), (0.13, sill - 0.08), (0.05, sill - 0.16), (-0.02, sill - 0.18)], place, 0)
    beam(stone, -HALF_BAY, HALF_BAY, [(-0.01, 0.50), (0.05, 0.46), (0.10, 0.36), (0.10, 0.0)], place, 0)
    # Масверк: два ланцета с трилистниками и роза-четырёхлистник над ними
    t0, t1 = TRACERY_X - 0.10, TRACERY_X + 0.06
    # Пропорции ланцета подобраны, чтобы круг касался обеих дуг и рамы
    lancet_half = WINDOW_HALF / 2
    lancet = Arch(lancet_half, 1.42, WINDOW_SPRING - 0.35, 8)
    rose = (0.0, WINDOW_SPRING + 1.58)
    bar(tracery, arch.curve(-0.06), 0.24, t0, t1, place, 0)
    bar(tracery, [(0, WINDOW_SILL), (0, WINDOW_SPRING - 0.35)], 0.22, t0, t1, place, 0)
    for side in (-1, 1):
        center = side * lancet_half
        bar(tracery, [(center + u, w) for u, w in lancet.curve(-0.02)], 0.20, t0, t1 - 0.01, place, 0)
        bar(tracery, [(center + u, w) for u, w in foil_path((0.0, WINDOW_SPRING + 0.06), 0.35, 0.36, [-15, 90, 195], 7, (-100, 280))],
            0.14, t0, t1 - 0.03, place, 0)
        # Свинцовый переплёт стекла
        for z in (3.55, 4.25, 4.95, 5.65):
            beam(detail, center - lancet_half + 0.06, center + lancet_half - 0.06, [(GLASS_X, z + 0.018), (GLASS_X + 0.03, z), (GLASS_X, z - 0.018)], place, 1)
        for u in (center - 0.28, center + 0.28):
            bar(detail, [(u, WINDOW_SILL), (u, WINDOW_SPRING + 0.35)], 0.036, GLASS_X, GLASS_X + 0.03, place, 1)
    bar(tracery, circle_path(rose, 0.79, 24), 0.21, t0, t1, place, 0, closed=True)
    bar(tracery, foil_path(rose, 0.35, 0.31, [0, 90, 180, 270], 7), 0.15, t0, t1 - 0.03, place, 0, closed=True)
    add_face(glass, [place(u, w, GLASS_X) for u, w in arch.curve(0.02)], face, 0)
    # Глухая аркатура под окном: пять стрельчатых арочек на тонких колонках
    step = 1.36
    niche = Arch(step / 2 - 0.05, 0.92, 1.22, 6)
    for i in range(5):
        center = (i - 2) * step
        add_face(detail, [place(center + u, w, 0.008) for u, w in [(-niche.radius + niche.shift, 0.5)] + niche.curve() + [(niche.radius - niche.shift, 0.5)]], face, 2)
        bar(detail, [(center + u, w) for u, w in niche.curve(0.03)], 0.15, -0.01, 0.09, place, 0)
    for i in range(6):
        u = (i - 2.5) * step
        shaft(detail, 0.045, u, 0.0, [(0.085, 0.48), (0.05, 0.58), (0.05, 1.06), (0.09, 1.20), (0.09, 1.26)], 0, 4, 180.0)


clear()
STONE, TRIM, SHADE = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3)
TRACERY, GLASS, LEAD = material("Tracery", 0.6), material("Glass", 0.02), material("Lead", 0.05)
result = {
    "nave_pier": build_module(ROOT, "nave_pier", build_pier, {"Core": [STONE, SHADE], "Shafts": [TRIM]}),
    "nave_arcade": build_module(ROOT, "nave_arcade", build_arcade, {"Spandrel": [STONE], "Archivolt": [TRIM], "ArcadeDetail": [TRIM]}),
    "nave_vault": build_module(ROOT, "nave_vault", build_vault, {"Web": [STONE], "Ribs": [TRIM], "EndSouth": [TRIM, STONE], "EndNorth": [TRIM, STONE]}),
    "nave_aisle_vault": build_module(ROOT, "nave_aisle_vault", build_aisle_vault, {"AisleWeb": [STONE], "AisleRibs": [TRIM]}),
    "nave_aisle_rib": build_module(ROOT, "nave_aisle_rib", build_aisle_rib, {"AisleRib": [TRIM]}),
    "nave_respond": build_module(ROOT, "nave_respond", build_respond, {"RespondCore": [STONE], "RespondShafts": [TRIM]}),
    "nave_corbel": build_module(ROOT, "nave_corbel", build_corbel, {"Corbel": [TRIM]}),
    "nave_aisle_wall": build_module(ROOT, "nave_aisle_wall", build_wall, {"Wall": [STONE], "Reveal": [TRIM], "Tracery": [TRACERY], "Glass": [GLASS],
                                                                          "WallDetail": [TRIM, LEAD, SHADE]}),
}
# В .blend модули стоят рядом, а не друг в друге
for i, collection in enumerate(bpy.context.scene.collection.children):
    for obj in collection.objects:
        obj.location.y = i * 10.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_bay.blend"))
