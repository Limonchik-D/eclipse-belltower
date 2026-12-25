"""Второй ярус нефа: эмпоры с нишами, западная трибуна с Окном-Розой, восточный трифорий, завал и Ниша Послушника.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_gallery.blend и game/assets/models/: gallery_*, tribune_*, east_triforium (.glb).
Образцы: docs/refs/nave_emporia_plan.jpeg, nave_second_floor_cutaway.jpeg, «вид Эмпор.jpeg».
У всех модулей ноль высоты — пол эмпор (11.6 м от пола нефа). Стены: грань на x = 0, +X смотрит на зрителя, u идёт по Y.
Лестничные башни собирает build_nave_towers.py, столбы между арками входят в nave_pier.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import clear, hoop, lathe, material, sweep
from gothic import (GALLERY_FLOOR, GALLERY_SPRING, PLINTH, VAULT_SPRING, WALL_TOP, Arch, add_face, along_wall, balustrade, bar, beam, beam_log, blind_lancet,
                    build_module, capital, chamfered, circle_path, dado, foil_path, grid, jamb_shafts, mirrored, moulding, rubble, shaft, slab, stone_block, string_course,
                    wall_around_arch, wall_rib)

HALF_BAY = 4.0
TOP = WALL_TOP - GALLERY_FLOOR
FRONT = Vector((1, 0, 0))
UP = Vector((0, 0, 1))

# Аркада эмпор: полупролёт как у нижней, столбы между арками 1.45 м
WALL_HALF = 0.42
ARCADE = Arch(3.28, 3.50, GALLERY_SPRING, 10)
SUB_HALF, SUB_RISE = 1.52, 1.78

# Свод эмпоры: x = 0 — наружная стена, x = SPAN — грань аркады
SPAN = 6.48
TRANSVERSE_RISE, FORMERET_RISE, DIAGONAL_RISE = 3.85, 4.35, 5.25
VAULT_STEPS, WEB_ROWS = 8, 3
WALL_HEIGHT = 7.2
END_HALF = 3.34

# Ниша-укрытие (У) в наружной стене
NICHE_HALF, NICHE_RISE, NICHE_SPRING, NICHE_DEPTH = 1.30, 1.75, 1.75, 1.35
# Камера Послушника: узкая кладовая за решёткой. Сдвиг середины лаза, проём лаза и глубина хода за ним
NOVICE_HALF, NOVICE_RISE, NOVICE_SPRING, NOVICE_DEPTH = 1.45, 1.95, 1.75, 4.35
NOVICE_HOLE, NOVICE_HOLE_ARCH, NOVICE_PASSAGE = -0.75, Arch(0.40, 0.40, 1.00, 5, base=0.0), 0.55
# Кольцо под замок на левом откосе: 28 см за плоскостью решётки. Её ось — GRILLE_T в build_novice_props.py
NOVICE_RING_T, NOVICE_RING_W = -0.60, 1.25

# Башня за западным торцом: её ось и радиус шахты, как в build_nave_towers.py
TOWER_AXIS, TOWER_RADIUS = 4.0, 3.1
DOOR = Arch(1.15, 1.60, 1.90, 8, base=0.0)
# Трибуна: стена к башне стоит в 4.08 м от оси лестницы
TRIBUNE_HALF, TRIBUNE_DEPTH, TRIBUNE_AXIS = 4.38, 8.0, 4.08
SIDE_DOOR = Arch(1.00, 1.45, 1.85, 8, base=0.0)
NAVE_VAULT = (4.2, 6.2, VAULT_SPRING - GALLERY_FLOOR)
ROSE, ROSE_RADIUS = (0.0, 4.95), 2.90

# Восточный трифорий: проход в толще стены
TRIFORIUM_WALL, TRIFORIUM_BACK, TRIFORIUM_HALF = 0.60, 2.02, 7.55
LANCET_STEP = 1.62
LANCET = Arch(0.66, 1.25, 2.05, 6, base=0.0)
EAST_DOOR = Arch(0.78, 0.98, 1.76, 7, base=0.0)  # вершина ниже пяты свода прохода
EAST_DOOR_SHIFT = 1.88  # ось двери от оси эмпоры к нефу


def shifted(place, du):
    return lambda u, w, t: place(u + du, w, t)


def pane(bm, points, place, t, mat, facing=FRONT):
    add_face(bm, [place(u, w, t) for u, w in points], facing, mat)


def tunnel(bm, arch, place, t0, t1, mat=0):
    """Откос проёма от t0 вглубь до t1. t1 — число или функция от u."""
    end = t1 if callable(t1) else lambda u: t1
    outline = arch.curve()
    middle = place(0, arch.spring * 0.7, 0)
    axis = place(0, 0, 1) - place(0, 0, 0)

    def inward(c):
        v = middle - c
        return v - axis * v.dot(axis)

    grid(bm, [[place(u, w, t0) for u, w in outline], [place(u, w, end(u)) for u, w in outline]], mat, inward, smooth=False)


# ---------------------------------------------------------------- аркада эмпор
ARCHIVOLT = [(0.40, 0.42), (0.28, 0.42), (0.255, 0.455), (0.21, 0.455), (0.19, 0.42), (0.19, 0.30), (0.09, 0.30), (0.07, 0.24), (0.0, 0.14)]
HOOD = [(0.56, 0.40), (0.53, 0.52), (0.46, 0.53), (0.40, 0.40)]


def build_arcade(stone, trim, tracery):
    """Стена второго яруса с одной аркой. Арку делят тонкая колонка и две малые арки с четырёхлистником: их видно с обеих сторон."""
    place = along_wall()
    moulding(trim, ARCADE, ARCHIVOLT + [(o, -t) for o, t in reversed(ARCHIVOLT)], place, 0, (0, -1, 0))
    edge = ARCADE.curve(0.40)
    for side in (1, -1):
        for a, b in zip(edge, edge[1:]):
            add_face(stone, [place(*a, side * WALL_HALF), place(*b, side * WALL_HALF), place(b[0], TOP, side * WALL_HALF), place(a[0], TOP, side * WALL_HALF)],
                     Vector((side, 0, 0)), 0)
        moulding(trim, ARCADE, [(o, side * t) for o, t in HOOD], place, 0, (0, -1, side * 0.2))
        view = along_wall() if side > 0 else (lambda u, w, t: Vector((-t, u, w)))
        for center in (-1, 1):
            sub = Arch(SUB_HALF, SUB_RISE, GALLERY_SPRING - 0.15, 7)
            bar(tracery, [(center * 1.62 + u, w) for u, w in sub.curve(0.03)], 0.17, 0.0, 0.12, view, 0)
        eye = (0.0, 4.35)
        bar(tracery, circle_path(eye, 0.72, 18), 0.17, 0.0, 0.12, view, 0, closed=True)
        bar(tracery, foil_path(eye, 0.31, 0.28, [0, 90, 180, 270], 5), 0.12, 0.0, 0.09, view, 0, closed=True)
    # Средняя колонка
    slab(trim, chamfered(-0.21, 0.21, 0.21, 0.06), [(0.0, 0.0), (0.0, 0.16)], 0, bottom=False)
    shaft(trim, 0, 0, 0, [(0.17, 0.16), (0.17, 0.22), (0.12, 0.28), (0.14, 0.33), (0.105, 0.38)] + capital(0.105, GALLERY_SPRING - 0.55, 0.36, 0.08), 0, 8, 360.0)
    slab(trim, chamfered(-0.21, 0.21, 0.21, 0.06), [(0.0, GALLERY_SPRING - 0.19), (0.0, GALLERY_SPRING - 0.08)], 0)


def build_balustrade(trim):
    """Парапет одной травеи, от столба до столба. Стоит у наружного края плиты, перед средней колонкой: отсюда видна середина нефа."""
    balustrade(trim, -3.32, 3.32, along_wall())


# ---------------------------------------------------------------- свод эмпоры
RIB = [(0.05, 0.17), (-0.11, 0.17), (-0.24, 0.08)]
WIDE_RIB = [(0.06, 0.22), (-0.10, 0.22), (-0.10, 0.15), (-0.18, 0.15), (-0.27, 0.09), (-0.32, 0.04)]


def rib_place(origin, direction):
    direction = Vector((*direction, 0)).normalized()
    side = Vector((-direction.y, direction.x, 0))
    return lambda u, w, t: Vector((*origin, 0)) + direction * u + side * t + Vector((0, 0, w))


def vault_arches():
    half = SPAN / 2
    return (Arch(half + 0.03, TRANSVERSE_RISE, GALLERY_SPRING, VAULT_STEPS), Arch(HALF_BAY, FORMERET_RISE, GALLERY_SPRING, VAULT_STEPS),
            Arch(math.hypot(half + 0.03, HALF_BAY), DIAGONAL_RISE, GALLERY_SPRING, VAULT_STEPS))


def vault_webs(web, broken):
    transverse, formeret, diagonal = vault_arches()
    half = SPAN / 2
    middle, eye = Vector((half, 0, 0)), Vector((half, 0, GALLERY_SPRING))
    for sx in (-1, 1):
        for sy in (-1, 1):
            out = Vector((sx * (half + 0.03), sy * HALF_BAY, 0)).normalized()
            ridge = [middle + Vector((out.x * -u, out.y * -u, w)) for u, w in diagonal.half_curve()]
            walls = ([middle + Vector((-sx * u, sy * HALF_BAY, w)) for u, w in transverse.half_curve()],
                     [middle + Vector((sx * (half + 0.03), -sy * u, w)) for u, w in formeret.half_curve()])
            for which, wall in enumerate(walls):
                rows = []
                for i, (a, b) in enumerate(zip(wall, ridge)):
                    # Обрушена распалубка у наружной стены: кладка держится только у пят
                    if broken and sx < 0 and which == 1 and i > 4:
                        break
                    bulge = 0.12 * i / VAULT_STEPS
                    rows.append([a.lerp(b, k / WEB_ROWS) + Vector((0, 0, bulge * math.sin(math.pi * k / WEB_ROWS))) for k in range(WEB_ROWS + 1)])
                if broken and sx < 0 and which == 1:
                    # Рваный край кладки
                    rows[-1] = [p + Vector((0, 0, dz)) for p, dz in zip(rows[-1], (0.0, 0.28, -0.22, 0.10))]
                grid(web, rows, 0, lambda c: eye - c)


def vault_boss(ribs, apex, size=0.75, sides=12, petals=6):
    center = SPAN / 2
    ring = lambda r, z: [Vector((center + r * size * math.cos(math.tau * k / sides), r * size * math.sin(math.tau * k / sides), apex + z * size)) for k in range(sides)]
    boss = [(0.18, -0.50), (0.24, -0.46), (0.44, -0.46), (0.56, -0.38), (0.56, -0.26), (0.46, -0.20), (0.46, 0.0)]
    grid(ribs, [ring(r, z) for r, z in boss], 0, lambda c: Vector((c.x - center, c.y, -0.2)), closed=True)
    add_face(ribs, ring(0.18, -0.50), -UP, 0)
    for k in range(petals):
        a = math.tau * k / petals
        x, y = center + 0.33 * size * math.cos(a), 0.33 * size * math.sin(a)
        petal = [Vector((x + 0.10 * size * math.cos(b), y + 0.10 * size * math.sin(b), apex - 0.455 * size)) for b in (math.tau * j / 6 for j in range(6))]
        for j in range(6):
            add_face(ribs, [petal[j], petal[(j + 1) % 6], Vector((x, y, apex - 0.55 * size))], -UP, 0)


def build_vault(web, ribs, broken=False):
    _, formeret, diagonal = vault_arches()
    half = SPAN / 2
    vault_webs(web, broken)
    for side in (-1, 1):
        moulding(ribs, diagonal, mirrored(RIB), rib_place((half, 0), (half, side * HALF_BAY)), 0, (0, -1, 0))
    for x, sign in ((0.0, 1), (SPAN, -1)):
        moulding(ribs, formeret, [(0.05, 0.16), (-0.08, 0.16), (-0.18, 0.06), (-0.18, -0.04)], lambda u, w, t, x=x, s=sign: Vector((x + s * t, u, w)), 0, (0, -1, 0))
    vault_boss(ribs, GALLERY_SPRING + DIAGONAL_RISE)


def build_broken_vault(web, ribs, wood, dark):
    """Свод травеи с завалом: распалубка у наружной стены обвалилась, над дырой видны стропила и тёмный настил крыши."""
    build_vault(web, ribs, broken=True)
    roof = lambda x: 8.05 + 0.30 * x
    for y in (-3.4, -2.3, -1.2, -0.1, 1.0, 2.1, 3.2):
        sweep(wood, [Vector((-0.5, y, roof(-0.5) - 0.16)), Vector((4.2, y, roof(4.2) - 0.16))], [(-0.09, -0.13), (0.09, -0.13), (0.09, 0.13), (-0.09, 0.13)], Vector((0, 1, 0)))
    for x in (0.7, 2.6):
        sweep(wood, [Vector((x, -HALF_BAY, roof(x) - 0.42)), Vector((x, HALF_BAY, roof(x) - 0.42))], [(-0.13, -0.11), (0.13, -0.11), (0.13, 0.11), (-0.13, 0.11)], Vector((1, 0, 0)))
    add_face(dark, [Vector((x, y, roof(x))) for x, y in ((-0.6, -4.1), (4.6, -4.1), (4.6, 4.1), (-0.6, 4.1))], -UP, 0)
    # Стенки чердака закрывают щели между кровлей и сводом
    add_face(dark, [Vector((-0.55, y, z)) for y, z in ((-4.1, 5.5), (4.1, 5.5), (4.1, roof(-0.55)), (-4.1, roof(-0.55)))], FRONT, 0)
    for y in (-4.05, 4.05):
        add_face(dark, [Vector((x, y, z)) for x, z in ((-0.6, 5.5), (4.6, 5.5), (4.6, roof(4.6)), (-0.6, roof(-0.6)))], Vector((0, -y, 0)), 0)
    add_face(dark, [Vector((4.6, y, z)) for y, z in ((-4.1, 6.9), (4.1, 6.9), (4.1, roof(4.6)), (-4.1, roof(4.6)))], -FRONT, 0)


def build_rib(rib):
    arch = vault_arches()[0]
    moulding(rib, arch, mirrored(WIDE_RIB), rib_place((SPAN / 2, 0), (1, 0)), 0, (0, -1, 0))


def build_respond(stone, trim):
    """Пристенная полуколонна эмпоры на границе травей."""
    slab(stone, chamfered(-0.30, 0.52, 0.50, 0.18), [(0.0, 0.0), (0.0, 0.20), (-0.04, 0.26), (-0.04, 0.32)], 0, bottom=False)
    slab(stone, [(-0.20, -0.38), (0.14, -0.38), (0.14, 0.38), (-0.20, 0.38)], [(0.0, 0.30), (0.0, GALLERY_SPRING - 0.18)], 0, top=False, bottom=False)
    for x, y, radius in ((0.24, 0.0, 0.16), (0.14, 0.24, 0.10), (0.14, -0.24, 0.10)):
        base = [(radius + 0.07, 0.32), (radius + 0.07, 0.38), (radius + 0.02, 0.42), (radius + 0.045, 0.47), (radius, 0.52)]
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.30)), base + capital(radius, GALLERY_SPRING - 0.60, 0.42, 0.08), 0)
    slab(trim, chamfered(-0.30, 0.52, 0.46, 0.17), [(-0.06, GALLERY_SPRING - 0.20), (0.0, GALLERY_SPRING - 0.14), (0.0, GALLERY_SPRING - 0.05), (-0.03, GALLERY_SPRING)], 0)


# ---------------------------------------------------------------- наружная стена с нишей
NICHE_MOULD = [(0.42, 0.0), (0.38, 0.05), (0.30, 0.05), (0.27, 0.0), (0.27, -0.08), (0.17, -0.08), (0.13, -0.04), (0.07, -0.05), (0.0, -0.16)]


def wall_shell(stone, trim, niche, arch, depth, outer=0.25):
    """Общее для обеих стен: плоскость с проёмом, архивольт и пол ниши. Ниша — отдельный меш: молния её не освещает, и укрытие читается чёрным."""
    place = along_wall()
    wall_around_arch(stone, HALF_BAY, WALL_HEIGHT, arch, 0.42, place)
    moulding(trim, arch, NICHE_MOULD, place, 0, (0, -1, 0.5))
    half = arch.curve()[-1][0]
    add_face(niche, [place(u, 0, t) for u, t in ((-half, -0.15), (half, -0.15), (half, -depth), (-half, -depth))], UP, 0)
    threshold(niche, place, half + 0.42, -0.16)
    edge = arch.curve(0.42)[-1][0]
    for side in (-1, 1):
        beam(trim, min(side * edge, side * HALF_BAY), max(side * edge, side * HALF_BAY), PLINTH, place, 0)
        jamb = (arch.shift - arch.radius)
        # Тонкая тяга в уступе архивольта
        shaft(trim, -0.02, side * (-jamb + 0.22), 0.0, [(0.10, 0.0), (0.10, 0.18), (0.065, 0.26), (0.065, arch.spring - 0.34), (0.10, arch.spring - 0.10), (0.10, arch.spring)], 0, 6, 220.0)
    # Крыша и тыл: в игре не видны, закрывают стену для облёта в редакторе
    for z, normal in ((WALL_HEIGHT, UP),):
        add_face(stone, [Vector((x, y, z)) for x, y in ((0, -HALF_BAY), (0, HALF_BAY), (-depth - outer, HALF_BAY), (-depth - outer, -HALF_BAY))], normal, 0)
    add_face(stone, [Vector((-depth - outer, y, z)) for y, z in ((-HALF_BAY, 0), (HALF_BAY, 0), (HALF_BAY, WALL_HEIGHT), (-HALF_BAY, WALL_HEIGHT))], -FRONT, 0)
    return place


def threshold(bm, place, half, t):
    """Пол под уступами откоса: проём на полу шире, чем в глубине."""
    add_face(bm, [place(u, 0, d) for u, d in ((-half, 0), (half, 0), (half, t), (-half, t))], UP, 0)


def oculus(trim, tracery, glass, place, center, radius):
    pane(glass, circle_path(center, radius, 20), place, 0.012, 0)
    bar(trim, circle_path(center, radius + 0.08, 20), 0.22, -0.01, 0.14, place, 0, closed=True)
    bar(tracery, foil_path(center, radius * 0.46, radius * 0.40, [0, 60, 120, 180, 240, 300], 4), 0.09, 0.0, 0.09, place, 0, closed=True)
    bar(tracery, circle_path(center, radius * 0.20, 8), 0.07, 0.0, 0.08, place, 0, closed=True)


def build_wall(stone, trim, niche, tracery, glass, detail):
    arch = Arch(NICHE_HALF, NICHE_RISE, NICHE_SPRING, 8, base=0.0)
    place = wall_shell(stone, trim, niche, arch, NICHE_DEPTH)
    tunnel(niche, arch, place, -0.16, -NICHE_DEPTH)
    pane(niche, arch.curve(), place, -NICHE_DEPTH, 0)
    back = along_wall(-NICHE_DEPTH)
    # Двухчастное окно в глубине ниши
    window = Arch(0.62, 0.92, 2.05, 6, base=0.95)
    pane(glass, window.curve(), back, 0.02, 0)
    bar(trim, window.curve(0.05), 0.16, 0.0, 0.11, back, 0)
    beam(trim, -0.78, 0.78, [(0.0, 1.00), (0.15, 0.92), (0.15, 0.82), (0.0, 0.74)], back, 0)
    bar(tracery, [(0, 0.95), (0, 2.05)], 0.11, 0.0, 0.09, back, 0)
    for side in (-1, 1):
        light = Arch(0.31, 0.44, 2.00, 4)
        bar(tracery, [(side * 0.31 + u, w) for u, w in light.curve(-0.01)], 0.09, 0.0, 0.08, back, 0)
    bar(tracery, circle_path((0.0, 2.58), 0.17, 8), 0.07, 0.0, 0.07, back, 0, closed=True)
    for w in (1.30, 1.65, 2.00):
        beam(detail, -0.60, 0.60, [(0.02, w + 0.018), (0.05, w), (0.02, w - 0.018)], back, 1)
    oculus(trim, tracery, glass, place, (0.0, 4.98), 0.62)
    # Маска-консоль над нишей: гранёный клюв под тягой
    string_course(trim, -3.45, 3.45, 3.92, place)


# Ряды свода камеры по глубине и выпавшие клетки (ряд, пролёт арки): пролом справа от замка свода, над балкой
CELL_ROWS = [-0.16, -0.62, -1.15, -1.60, -1.95, -2.28, -2.60, -2.92, -3.22, -3.75, -4.35]
CELL_BREACH = {(4, 10), (4, 11), (5, 10), (5, 11), (5, 12), (5, 13), (6, 9), (6, 10), (6, 11), (6, 12), (6, 13), (7, 9), (7, 10), (7, 11), (7, 12)}


def breached_vault(niche, dark, wood, arch, place):
    """Стены и свод камеры одним коробом. Клетки CELL_BREACH выпали: края рваные, над ними тёмный чердак и обломанные стропила."""
    rng = random.Random(23)
    outline = arch.curve()
    torn = {(r + dr, k + dk) for r, k in CELL_BREACH for dr in (0, 1) for dk in (0, 1)}
    middle = place(0, NOVICE_SPRING, 0)
    points = {}
    for r, t in enumerate(CELL_ROWS):
        for k, (u, w) in enumerate(outline):
            shake = Vector((rng.uniform(-0.11, 0.11), 0, 0)) if (r, k) in torn else Vector()
            points[r, k] = place(u, w, t) + shake
    outward = lambda p: Vector((0, p.y - middle.y, p.z - middle.z)).normalized() * 0.34
    for r in range(len(CELL_ROWS) - 1):
        for k in range(len(outline) - 1):
            quad = [(r, k), (r, k + 1), (r + 1, k + 1), (r + 1, k)]
            center = sum((points[c] for c in quad), Vector()) / 4
            if (r, k) not in CELL_BREACH:
                add_face(niche, [points[c] for c in quad], -outward(center), 0)
                continue
            # Излом кладки по краю пролома
            for (dr, dk), (a, b) in zip(((0, -1), (-1, 0), (0, 1), (1, 0)), ((quad[0], quad[3]), (quad[0], quad[1]), (quad[1], quad[2]), (quad[3], quad[2]))):
                if (r + dr, k + dk) not in CELL_BREACH:
                    edge = (points[a] + points[b]) / 2
                    add_face(niche, [points[a], points[b], points[b] + outward(points[b]), points[a] + outward(points[a])], center - edge, 0)
    # Чердак над проломом: стенки стоят на своде и внутрь камеры не свисают
    left, right, near, far, top = -0.75, 1.75, -1.45, -3.75, 5.10
    ridge = [(left, 3.32)] + [(u, w + 0.04) for u, w in arch.curve(0.02) if u > left and w > 1.8] + [(right, 1.80)]
    for t, facing in ((near, -FRONT), (far, FRONT)):
        for (ua, wa), (ub, wb) in zip(ridge, ridge[1:]):
            add_face(dark, [place(ua, wa, t), place(ub, wb, t), place(ub, top, t), place(ua, top, t)], facing, 0)
    for u, low, facing in ((left, 3.32, 1), (right, 1.80, -1)):
        add_face(dark, [place(u, low, near), place(u, low, far), place(u, top, far), place(u, top, near)], Vector((0, facing, 0)), 0)
    add_face(dark, [place(u, top, t) for u, t in ((left, near), (right, near), (right, far), (left, far))], -UP, 0)
    beam_log(wood, place(-0.60, 4.02, -2.05), place(1.65, 3.92, -2.18), 0.20, 14)
    beam_log(wood, place(1.60, 3.55, -2.98), place(0.62, 3.98, -2.86), 0.20, 9)


def storage_shelves(wood, detail, place):
    """Две доски на каменных консолях вдоль левой стены и то, что на них осталось: здесь хранили утварь эмпор."""
    side = lambda u, w, t: place(-NOVICE_HALF + t, w, u)
    for w, u0, u1 in ((1.18, -2.95, -1.60), (1.66, -3.05, -1.50)):
        beam(wood, u0, u1, [(0.0, w), (0.25, w), (0.25, w - 0.045), (0.0, w - 0.045)], side, 0)
        for u in (u0 + 0.18, u1 - 0.18):
            beam(detail, u - 0.05, u + 0.05, [(0.0, w - 0.046), (0.19, w - 0.046), (0.17, w - 0.09), (0.0, w - 0.20)], side, 0)
    jug = [(0.045, 0.0), (0.075, 0.05), (0.080, 0.11), (0.040, 0.18), (0.034, 0.21), (0.050, 0.235)]
    stick = [(0.050, 0.0), (0.046, 0.015), (0.014, 0.035), (0.020, 0.09), (0.012, 0.14), (0.034, 0.165), (0.016, 0.168), (0.014, 0.24)]
    for u, w, profile in ((-1.85, 1.18, jug), (-2.72, 1.18, stick), (-1.78, 1.66, stick), (-2.20, 1.66, jug), (-2.88, 1.66, jug)):
        lathe(detail, Matrix.Translation(side(u, w, 0.12)), profile, 10)
    # Лежащий кувшин
    lathe(detail, Matrix.Translation(side(-2.28, 1.262, 0.13)) @ Matrix.Rotation(math.radians(84), 4, "X"), jug, 10)


def build_novice_wall(stone, trim, niche, wood, iron, dark, detail, inner_trim, inner_detail):
    """Камера Послушника: узкая сводчатая кладовая за решёткой, пролом в своде, кольцо под замок на левом откосе и низкий служебный лаз.

    Балка, решётка, замок и обломки у створки — отдельные предметы: tools/build_novice_props.py. Здесь только то, что не движется.
    inner_* — то, что внутри камеры: отдельные меши, чтобы молния их не освещала."""
    arch = Arch(NOVICE_HALF, NOVICE_RISE, NOVICE_SPRING, 9, base=0.0)
    place = wall_shell(stone, trim, niche, arch, NOVICE_DEPTH, 1.6)
    back = along_wall(-NOVICE_DEPTH)
    string_course(trim, -3.45, 3.45, 4.12, place)
    # Глухой четырёхлистник вместо окна: этот угол темнее остальных
    eye = (0.0, 5.10)
    pane(detail, circle_path(eye, 0.60, 18), place, 0.008, 1)
    bar(detail, circle_path(eye, 0.60, 18), 0.17, -0.01, 0.13, place, 0, closed=True)
    bar(detail, foil_path(eye, 0.25, 0.23, [0, 90, 180, 270], 5), 0.11, -0.01, 0.09, place, 0, closed=True)
    breached_vault(niche, dark, wood, arch, place)
    storage_shelves(wood, inner_detail, place)
    # Подпружные арки: одна перед полками, вторая у задней стены
    for t in (-1.15, -3.75):
        moulding(inner_trim, arch, [(0.02, 0.11), (-0.08, 0.11), (-0.13, 0.05), (-0.13, -0.05), (-0.08, -0.11), (0.02, -0.11)], lambda u, w, d, t=t: place(u, w, t + d), 0, (0, -1, 0))
    # Задняя стена вокруг лаза
    hole = [(NOVICE_HOLE + u, w) for u, w in NOVICE_HOLE_ARCH.curve()]
    head = NOVICE_SPRING + NOVICE_RISE
    for u0, u1 in ((-NOVICE_HALF, hole[0][0]), (hole[-1][0], NOVICE_HALF)):
        pane(niche, [(u0, 0), (u1, 0), (u1, head), (u0, head)], back, 0, 0)
    for a, b in zip(hole[1:-1], hole[2:-1]):
        pane(niche, [a, b, (b[0], head), (a[0], head)], back, 0, 0)
    # Лаз: тесный ход, в который взрослый проходит согнувшись, дальше темнота. Грубая перемычка без профиля
    door = shifted(back, NOVICE_HOLE)
    tunnel(niche, NOVICE_HOLE_ARCH, door, 0.0, -NOVICE_PASSAGE)
    add_face(niche, [door(u, 0, t) for u, t in ((-0.40, 0), (0.40, 0), (0.40, -NOVICE_PASSAGE), (-0.40, -NOVICE_PASSAGE))], UP, 0)
    pane(dark, NOVICE_HOLE_ARCH.curve(), door, -NOVICE_PASSAGE + 0.002, 0)
    bar(inner_trim, NOVICE_HOLE_ARCH.curve(0.06), 0.15, 0.0, 0.09, door, 0)
    # Покосившаяся решётка лаза висит на одной петле у левой стены
    lean = Matrix.Translation(door(-0.47, 0.05, 0.12)) @ Matrix.Rotation(math.radians(-82.0), 4, "Z") @ Matrix.Rotation(math.radians(-7.0), 4, "X") @ Matrix.Rotation(math.radians(4.0), 4, "Y")
    for k in range(5):
        lathe(iron, lean @ Matrix.Translation((0, 0.06 + 0.16 * k, 0)), [(0.013, 0.0), (0.013, 1.16), (0.024, 1.19), (0.003, 1.28)], 8)
    for z in (0.14, 0.62, 1.08):
        sweep(iron, [lean @ Vector((0, 0.02, z)), lean @ Vector((0, 0.74, z))], [(-0.018, -0.014), (0.018, -0.014), (0.018, 0.014), (-0.018, 0.014)], FRONT)
    # Кованая плашка и кольцо под замок, в ладонь размером: рука достаёт их сквозь разогнутые прутья
    jamb = Matrix.Translation(place(-NOVICE_HALF, NOVICE_RING_W + 0.055, NOVICE_RING_T)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    lathe(iron, jamb, [(0.062, 0.0), (0.062, 0.012), (0.050, 0.020), (0.020, 0.024), (0.015, 0.096), (0.022, 0.102), (0.0, 0.110)], 10)
    ring = Matrix.Translation(place(-NOVICE_HALF + 0.085, NOVICE_RING_W, NOVICE_RING_T)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    hoop(iron, ring, [(0.066 + 0.009 * math.cos(math.tau * k / 8), 0.009 * math.sin(math.tau * k / 8)) for k in range(8)], 12)
    # Обломки свода под проломом и у стен. Клин под створкой — в novice_cell_grille.glb
    rubble(inner_detail, [(place(1.18, 0, -3.95), 0.30), (place(0.92, 0, -4.12), 0.18), (place(1.22, 0, -3.42), 0.20), (place(0.10, 0, -4.15), 0.16), (place(0.62, 0, -1.62), 0.13),
                    (place(1.15, 0, -1.75), 0.22), (place(-1.20, 0, -2.05), 0.20), (place(-1.10, 0, -2.75), 0.14)], 31)
    rubble(detail, [(place(-1.86, 0, 0.20), 0.20), (place(1.74, 0, 0.26), 0.24)], 32)


# ---------------------------------------------------------------- завал
def build_collapse(stone, pebbles, wood, detail):
    """Завал травеи 2 Южной эмпоры. x = 0 — грань наружной стены, проход остаётся со стороны парапета: x больше 5.

    Ядро у стены выше человека и глухое: за ним честно не видно. Остальные обломки ниже пояса и укрытием не кажутся."""
    rng = random.Random(7)
    big = [((4.25, -0.60, 0.0), (1.05, 0.95, 0.74), 24, 6), ((4.15, 0.72, 0.0), (1.00, 1.05, 0.66), -13, -7), ((3.25, -1.75, 0.0), (1.05, 0.90, 0.62), -26, 8),
           ((3.15, 1.85, 0.0), (0.95, 0.95, 0.58), 33, -5), ((0.75, -2.1, 0.0), (1.25, 1.00, 0.85), 14, 5), ((0.70, 0.2, 0.0), (1.15, 1.35, 1.00), -9, 7), ((0.90, 2.3, 0.0), (1.30, 0.95, 0.80), 23, -4),
           ((2.15, -1.2, 0.0), (1.10, 0.90, 0.70), -31, 6), ((2.25, 1.2, 0.0), (1.05, 1.10, 0.75), 17, -8), ((3.35, 0.0, 0.0), (0.85, 0.75, 0.55), 38, 5),
           ((0.95, -0.9, 0.86), (0.95, 0.85, 0.62), 41, 12), ((0.85, 1.25, 0.90), (0.90, 0.75, 0.60), -22, -14), ((1.55, 0.2, 0.72), (0.80, 0.70, 0.52), 8, 19),
           ((0.70, 0.35, 1.36), (1.15, 1.20, 0.62), 29, -8), ((0.72, -1.55, 1.30), (0.95, 0.95, 0.60), -12, 9),
           ((0.62, -0.45, 1.86), (1.05, 1.15, 0.62), 12, 7), ((0.55, 0.95, 1.92), (0.80, 0.70, 0.46), -35, -6)]
    for center, size, turn, tilt in big:
        matrix = Matrix.Translation(Vector(center) + Vector((0, 0, size[2] * 0.46))) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X")
        stone_block(stone, matrix, size, rng)
    # Кусок рухнувшей нервюры с профилем: узнаётся, откуда упал камень
    for origin, heading, lift, count in ((Vector((2.9, -2.3, 0.0)), 62, 5, 4), (Vector((1.4, 2.9, 0.0)), -28, 9, 3)):
        rib = Arch(4.0, 4.4, 0.0, 9).half_curve()[5:6 + count]
        place = rib_place((origin.x, origin.y), (math.cos(math.radians(heading)), math.sin(math.radians(heading))))
        base = rib[0]
        rows = [[place(u - base[0], origin.z + (w - base[1]) * math.sin(math.radians(lift * 3)) + 0.12 - o, t) for o, t in mirrored(RIB)] for u, w in rib]
        # Нижний конец утоплен в пол на 2 см, верхний лёг на камень
        drop = min(p.z for row in rows for p in row) + 0.02
        rows = [[p - UP * drop for p in row] for row in rows]
        grid(detail, rows, 0, lambda c: UP, closed=True, smooth=False)
        for row, out in ((rows[0], -1), (rows[-1], 1)):
            add_face(detail, row, Vector((math.cos(math.radians(heading)), math.sin(math.radians(heading)), 0)) * out, 0)
    # Дубовые балки кровли легли накрест на камни
    beam_log(wood, Vector((0.35, -3.1, 2.55)), Vector((3.95, 0.9, 0.20)), 0.32, 2)
    beam_log(wood, Vector((0.30, 2.7, 2.15)), Vector((3.75, -1.7, 0.18)), 0.28, 3)
    beam_log(wood, Vector((1.10, -3.3, 0.115)), Vector((3.60, -3.05, 0.10)), 0.24, 4)
    small = [(Vector((4.62, -1.45, 0)), 0.22), (Vector((4.55, 1.65, 0)), 0.24), (Vector((2.95, 2.3, 0)), 0.32), (Vector((5.02, 0.15, 0)), 0.15), (Vector((3.35, 3.0, 0)), 0.20),
             (Vector((4.10, 2.1, 0)), 0.13), (Vector((4.20, -2.0, 0)), 0.12), (Vector((2.45, -2.9, 0)), 0.28), (Vector((1.95, 3.35, 0)), 0.26), (Vector((4.35, 0.6, 0)), 0.10)]
    rubble(pebbles, small, 12)


# ---------------------------------------------------------------- торцы эмпор
def build_west_end(stone, trim, detail):
    """Западный торец эмпоры: дверь в лестничную башню."""
    place = along_wall()
    wall_around_arch(stone, END_HALF, WALL_HEIGHT, DOOR, 0.60, place)
    moulding(trim, DOOR, [(0.60, 0.0), (0.56, 0.05), (0.48, 0.05), (0.44, 0.0), (0.44, -0.14), (0.28, -0.14), (0.24, -0.10), (0.18, -0.10), (0.14, -0.14), (0.14, -0.28), (0.0, -0.34)],
             place, 0, (0, -1, 0.5))
    jamb_shafts(trim, [(DOOR.radius - DOOR.shift + 0.35, -0.06, 0.07)], DOOR.spring, place)
    shaft_wall = lambda u: math.sqrt(TOWER_RADIUS ** 2 - u * u) - TOWER_AXIS
    tunnel(stone, DOOR, place, -0.34, shaft_wall)
    passage_floor(stone, DOOR, place, shaft_wall)
    for side in (-1, 1):
        beam(trim, min(side * 1.75, side * END_HALF), max(side * 1.75, side * END_HALF), PLINTH, place, 0)
        blind_lancet(detail, side * 2.45, 0.32, 0.75, 1.85, 0.68, place, 0.12, 0.09, trefoil=True)
    string_course(trim, -2.9, 2.9, 4.05, place)
    end_oculus(detail, place)
    wall_rib(trim, (SPAN / 2 + 0.03, TRANSVERSE_RISE, GALLERY_SPRING), VAULT_STEPS, place)


def passage_floor(stone, arch, place, end):
    """Пол дверного проёма до круглой шахты."""
    points = arch.curve()
    half = -points[0][0]
    steps = [-half + 2 * half * k / 6 for k in range(7)]
    for a, b in zip(steps, steps[1:]):
        add_face(stone, [place(a, 0, 0), place(b, 0, 0), place(b, 0, end(b)), place(a, 0, end(a))], UP, 0)
        # Полоса под гранёным краем круглой площадки, на 2 мм ниже неё
        add_face(stone, [place(a, -0.002, end(a) + 0.02), place(b, -0.002, end(b) + 0.02), place(b, -0.002, end(b) - 0.05), place(a, -0.002, end(a) - 0.05)], UP, 0)
    threshold(stone, place, half + 0.60, -0.40)


def end_oculus(detail, place):
    eye = (0.0, 5.02)
    pane(detail, circle_path(eye, 0.52, 18), place, 0.008, 1)
    bar(detail, circle_path(eye, 0.52, 18), 0.16, -0.01, 0.12, place, 0, closed=True)
    bar(detail, foil_path(eye, 0.21, 0.20, [90, 210, 330], 5), 0.10, -0.01, 0.09, place, 0, closed=True)


def build_east_end(stone, trim, detail, hand):
    """Восточный торец эмпоры: узкая дверь в трифорий сдвинута к нефу. hand: сторона нефа по оси u."""
    place = along_wall()
    door = shifted(place, hand * EAST_DOOR_SHIFT)
    edge = EAST_DOOR.curve(0.40)
    left, right = hand * EAST_DOOR_SHIFT + edge[0][0], hand * EAST_DOOR_SHIFT + edge[-1][0]
    for u0, u1 in ((-END_HALF, left), (right, END_HALF)):
        pane(stone, [(u0, 0), (u1, 0), (u1, WALL_HEIGHT), (u0, WALL_HEIGHT)], place, 0, 0)
    for a, b in zip(edge[1:-1], edge[2:-1]):
        pane(stone, [a, b, (b[0], WALL_HEIGHT), (a[0], WALL_HEIGHT)], door, 0, 0)
    moulding(trim, EAST_DOOR, [(0.40, 0.0), (0.36, 0.05), (0.28, 0.05), (0.24, 0.0), (0.24, -0.12), (0.12, -0.12), (0.08, -0.08), (0.0, -0.18)], door, 0, (0, -1, 0.5))
    tunnel(stone, EAST_DOOR, door, -0.18, -TRIFORIUM_WALL)
    threshold(stone, door, 0.78 + 0.40, -0.20)
    for u0, u1 in ((-END_HALF, left), (right, END_HALF)):
        if u1 - u0 > 0.05:
            beam(trim, u0, u1, PLINTH, place, 0)
    # Заложенное окно в глухой половине
    blank = -hand * 1.05
    blind_lancet(detail, blank, 0.92, 0.80, 2.05, 1.40, place, 0.17, 0.12, steps=8)
    for side in (-1, 1):
        blind_lancet(detail, blank + side * 0.43, 0.37, 0.80, 1.95, 0.62, place, 0.10, 0.08, trefoil=True)
    string_course(trim, -2.9, 2.9, 4.05, place)
    end_oculus(detail, place)
    wall_rib(trim, (SPAN / 2 + 0.03, TRANSVERSE_RISE, GALLERY_SPRING), VAULT_STEPS, place)


# ---------------------------------------------------------------- западная трибуна
def build_rose_wall(stone, trim, tracery, glass, detail):
    """Западная стена трибуны с Окном-Розой: двенадцать лучей-колонок, стрельчатые головы лепестков и венец из четырёхлистников."""
    place = along_wall()
    half = TRIBUNE_HALF + 0.1
    rim = circle_path(ROSE, ROSE_RADIUS + 0.42, 48)
    # Плоскость стены вокруг круга: каждый сектор тянется до рамки
    box = lambda a: _box_ray(a, half, TOP)
    corner_angles = [math.atan2(w - ROSE[1], u) for u, w in ((half, TOP), (-half, TOP), (-half, 0), (half, 0))]
    angles = sorted({round(a % math.tau, 6) for a in [math.tau * k / 48 for k in range(48)] + corner_angles})
    for a, b in zip(angles, angles[1:] + [angles[0] + math.tau]):
        inner = [(ROSE[0] + (ROSE_RADIUS + 0.42) * math.cos(x), ROSE[1] + (ROSE_RADIUS + 0.42) * math.sin(x)) for x in (a, b)]
        pane(stone, [inner[0], box(a), box(b), inner[1]], place, 0, 0)
    # Глубокий профилированный откос
    profile = [(0.47, -0.03), (0.42, 0.0), (0.38, 0.07), (0.28, 0.07), (0.24, 0.0), (0.24, -0.12), (0.14, -0.12), (0.10, -0.07), (0.04, -0.08), (0.0, -0.40)]
    rows = [[place(ROSE[0] + (ROSE_RADIUS + o) * math.cos(x), ROSE[1] + (ROSE_RADIUS + o) * math.sin(x), t) for o, t in profile] for x in (math.tau * k / 48 for k in range(49))]
    axis = place(*ROSE, 0)
    grid(trim, rows, 0, lambda c: (axis - c) + FRONT * 0.9)
    pane(glass, circle_path(ROSE, ROSE_RADIUS + 0.02, 48), place, -0.40, 0)
    build_rose_tracery(tracery, detail, along_wall(-0.36))
    # Глухая галерея под розой и пояс
    dado(detail, -TRIBUNE_HALF + 0.75, TRIBUNE_HALF - 0.75, place, 0.92)
    beam(trim, -half, half, PLINTH, place, 0)
    # Четырёхлистники в пазухах над углами
    for side in (-1, 1):
        for w, r in ((2.02, 0.34),):
            spot = (side * 3.42, w)
            pane(detail, circle_path(spot, r, 14), place, 0.008, 1)
            bar(detail, circle_path(spot, r, 14), 0.12, -0.01, 0.10, place, 0, closed=True)
            bar(detail, foil_path(spot, r * 0.42, r * 0.38, [0, 90, 180, 270], 4), 0.07, -0.01, 0.07, place, 0, closed=True)
        # Угловой пучок под пяту главного свода
        spring = NAVE_VAULT[2]
        for x, y, radius in ((0.16, 4.12, 0.16), (0.14, 3.82, 0.09), (0.44, 4.26, 0.09)):
            shaft(trim, x, side * y, side * -45.0, [(radius + 0.06, 0.0), (radius + 0.06, 0.20), (radius, 0.30)] + capital(radius, spring - 0.60, 0.46, 0.08), 0, 6, 250.0)
        slab(trim, [(-0.05, side * 4.45), (0.62, side * 4.45), (0.62, side * 4.10), (0.32, side * 3.62), (-0.05, side * 3.62)], [(0.0, spring - 0.14), (0.0, spring)], 0)
    wall_rib(trim, NAVE_VAULT, 11, place)


def _box_ray(angle, half, top):
    """Точка на границе прямоугольника стены по лучу из центра розы."""
    c, s = math.cos(angle), math.sin(angle)
    reach = min([half / abs(c)] if abs(c) > 1e-6 else [1e9])
    vertical = (top - ROSE[1]) / s if s > 1e-6 else (-ROSE[1] / s if s < -1e-6 else 1e9)
    d = min(reach, vertical)
    return (ROSE[0] + d * c, ROSE[1] + d * s)


def build_rose_tracery(tracery, detail, place):
    ray = lambda r, a: (ROSE[0] + r * math.cos(a), ROSE[1] + r * math.sin(a))
    count = 12
    step = math.tau / count
    # Ступица с шестилистником
    bar(tracery, circle_path(ROSE, 0.52, 20), 0.17, 0.0, 0.20, place, 0, closed=True)
    bar(tracery, foil_path(ROSE, 0.23, 0.17, [0, 60, 120, 180, 240, 300], 4), 0.08, 0.0, 0.14, place, 0, closed=True)
    ring = 2.30
    for k in range(count):
        a = step * k
        # Луч-колонка с базой и капителью
        bar(tracery, [ray(0.58, a), ray(1.62, a)], 0.13, 0.0, 0.18, place, 0)
        for r in (0.68, 1.56):
            bar(tracery, [ray(r - 0.05, a), ray(r + 0.05, a)], 0.21, 0.0, 0.20, place, 0)
        # Стрельчатая голова лепестка между лучами
        middle = a + step / 2
        head = [ray(1.60, a), ray(1.78, a + step * 0.10), ray(1.94, a + step * 0.28), ray(2.04, middle), ray(1.94, a + step * 0.72), ray(1.78, a + step * 0.90), ray(1.60, a + step)]
        bar(tracery, head, 0.12, 0.0, 0.17, place, 0)
        # Трилистник в голове лепестка
        turn = math.degrees(middle)
        bar(tracery, foil_path(ray(1.60, middle), 0.13, 0.12, [turn - 120, turn, turn + 120], 4), 0.06, 0.0, 0.10, place, 0, closed=True)
        # Венец: круги с четырёхлистниками на осях лучей
        center = ray(ring + 0.10, a)
        bar(tracery, circle_path(center, 0.46, 14), 0.12, 0.0, 0.17, place, 0, closed=True)
        turn = math.degrees(a)
        bar(tracery, foil_path(center, 0.19, 0.17, [turn, turn + 90, turn + 180, turn + 270], 4), 0.07, 0.0, 0.11, place, 0, closed=True)
        # Свинцовые дуги в лепестках
        bar(detail, [ray(1.10, a + step * f) for f in (0.0, 0.5, 1.0)], 0.035, 0.0, 0.04, place, 2)
    bar(tracery, circle_path(ROSE, ROSE_RADIUS - 0.03, 48), 0.16, 0.0, 0.20, place, 0, closed=True)


def build_tribune_side(stone, trim, detail):
    """Стена между трибуной и лестничной башней с дверью. u = 0 — ось двери, вдоль стены 8 м."""
    place = along_wall()
    wall_around_arch(stone, HALF_BAY, TOP, SIDE_DOOR, 0.55, place)
    moulding(trim, SIDE_DOOR, [(0.55, 0.0), (0.51, 0.05), (0.43, 0.05), (0.39, 0.0), (0.39, -0.13), (0.24, -0.13), (0.20, -0.09), (0.14, -0.09), (0.10, -0.13), (0.10, -0.26), (0.0, -0.32)],
             place, 0, (0, -1, 0.5))
    jamb_shafts(trim, [(1.0 + 0.31, -0.05, 0.065)], SIDE_DOOR.spring, place)
    shaft_wall = lambda u: math.sqrt(TOWER_RADIUS ** 2 - u * u) - TRIBUNE_AXIS
    tunnel(stone, SIDE_DOOR, place, -0.32, shaft_wall)
    passage_floor(stone, SIDE_DOOR, place, shaft_wall)
    for side in (-1, 1):
        beam(trim, min(side * 1.6, side * HALF_BAY), max(side * 1.6, side * HALF_BAY), PLINTH, place, 0)
        blind_lancet(detail, side * 2.32, 0.42, 0.75, 2.15, 0.85, place, 0.13, 0.10, trefoil=True)
    string_course(trim, -3.4, 3.4, 4.05, place)
    # Глухое окно под щековой аркой свода
    blind_lancet(detail, 0.0, 1.25, 4.62, 5.35, 1.62, place, 0.18, 0.13, steps=8)
    for side in (-1, 1):
        blind_lancet(detail, side * 0.58, 0.48, 4.62, 5.20, 0.70, place, 0.11, 0.09, trefoil=True)
    bar(detail, circle_path((0.0, 6.12), 0.30, 12), 0.10, -0.01, 0.10, place, 0, closed=True)


def build_tribune_pier(stone, trim, detail):
    """Каменный устой у парапета трибуны, 1.3 × 1.1 м и 3.2 м высотой: щипцы с нишами и пинакль. За ним прячутся от вспышки."""
    half_x, half_y = 0.55, 0.65
    slab(stone, [(-half_x, -half_y), (half_x, -half_y), (half_x, half_y), (-half_x, half_y)],
         [(0.08, 0.0), (0.08, 0.26), (0.0, 0.36), (0.0, 2.26)], 0, top=False, bottom=False)
    slab(trim, [(-half_x, -half_y), (half_x, -half_y), (half_x, half_y), (-half_x, half_y)], [(0.0, 2.22), (0.09, 2.30), (0.09, 2.38), (-0.04, 2.48)], 0)
    sides = [(Vector((half_x, 0, 0)), Vector((0, 1, 0)), half_y), (Vector((-half_x, 0, 0)), Vector((0, -1, 0)), half_y),
             (Vector((0, half_y, 0)), Vector((-1, 0, 0)), half_x), (Vector((0, -half_y, 0)), Vector((1, 0, 0)), half_x)]
    for center, along, width in sides:
        out = center.normalized()
        face = lambda u, w, t, c=center, a=along, o=out: c + a * u + o * t + UP * w
        blind_lancet(detail, 0.0, width - 0.20, 0.55, 1.45, (width - 0.20) * 1.35, face, 0.10, 0.07, trefoil=True)
        # Щипец над карнизом
        gable = [(-width, 2.44), (width, 2.44), (0.0, 2.44 + width * 1.35)]
        add_face(stone, [face(u, w, 0.02) for u, w in gable], out, 0)
        bar(trim, [gable[0], gable[2], gable[1]], 0.13, -0.10, 0.09, face, 0)
    # Пинакль с крестоцветом
    spire = [(0.34, 2.46), (0.34, 2.72), (0.40, 2.78), (0.30, 2.84), (0.07, 3.42), (0.13, 3.47), (0.13, 3.53), (0.03, 3.66)]
    grid(stone, [[Vector((r * math.cos(math.radians(45 + 90 * k)), r * math.sin(math.radians(45 + 90 * k)), z)) for k in range(4)] for r, z in spire], 0,
         lambda c: Vector((c.x, c.y, 0.05)), closed=True, smooth=False)


def build_tribune_balustrade(trim):
    """Парапет трибуны: три звена между столбами нефа и устоями. Вдоль u — поперёк нефа."""
    place = along_wall()
    for u0, u1 in ((-4.06, -3.72), (-2.28, 2.28), (3.72, 4.06)):
        balustrade(trim, u0, u1, place)


# ---------------------------------------------------------------- восточный трифорий
def build_triforium(stone, trim, detail):
    """Проход в толще восточной стены: пять стрельчатых проёмов с колонками, парапет, глухая стена с нишами за спиной. Пол на нуле."""
    place = along_wall()
    half = 4.6
    centers = [(i - 2) * LANCET_STEP for i in range(5)]
    edges = LANCET.curve(0.0)
    jamb = edges[-1][0]
    inner = along_wall(-TRIFORIUM_WALL)
    # Две грани стены: к нефу и в проход. Проход шире средней части, там стена продолжается за столбами
    for view, facing, reach, top in ((place, FRONT, half, TOP), (inner, -FRONT, EAST_DOOR_INNER, 4.6)):
        for i, center in enumerate(centers):
            for a, b in zip(edges[1:-1], edges[2:-1]):
                pane(stone, [(center + a[0], a[1]), (center + b[0], b[1]), (center + b[0], top), (center + a[0], top)], view, 0, 0, facing)
        spans = [(-reach, centers[0] - jamb)] + [(centers[i] + jamb, centers[i + 1] - jamb) for i in range(4)] + [(centers[4] + jamb, reach)]
        for u0, u1 in spans:
            pane(stone, [(u0, 0), (u1, 0), (u1, top), (u0, top)], view, 0, 0, facing)
    for center in centers:
        view = shifted(place, center)
        tunnel(stone, LANCET, view, 0.0, -TRIFORIUM_WALL)
        bar(trim, LANCET.curve(0.06), 0.15, -0.01, 0.10, view, 0)
        # Лопасти растут из откосов проёма: за масверком пусто, опереться больше не на что
        foil = foil_path((0.0, LANCET.spring + 0.18), 0.30, 0.36, [-15, 90, 195], 6, (-10, 190))
        bar(trim, foil, 0.10, -0.30, -0.20, view, 0)
        # Обратная сторона: из прохода масверк видно вблизи
        bar(trim, foil, 0.10, -0.30, -0.20, lambda u, w, t, front=view: front(-u, w, -0.60 - t), 0)
        balustrade(trim, center - jamb, center + jamb, along_wall(-0.30), 0, 0.44)
    # Колонки на простенках
    for i in range(6):
        u = (i - 2.5) * LANCET_STEP
        shaft(trim, 0.03, u, 0.0, [(0.16, 0.0), (0.16, 0.16), (0.11, 0.24), (0.13, 0.30), (0.095, 0.36)] + capital(0.095, LANCET.spring - 0.42, 0.40, 0.08), 0, 6, 220.0)
    # Над аркадой: тяга, глухая роза и две ниши под главным сводом
    string_course(trim, -4.3, 4.3, 3.62, place)
    eye = (0.0, 5.65)
    pane(detail, circle_path(eye, 1.18, 28), place, 0.008, 1)
    bar(trim, circle_path(eye, 1.18, 28), 0.24, -0.01, 0.19, place, 0, closed=True)
    bar(detail, foil_path(eye, 0.62, 0.36, [60 * k for k in range(6)], 5), 0.13, -0.01, 0.12, place, 0, closed=True)
    bar(detail, circle_path(eye, 0.26, 12), 0.10, -0.01, 0.12, place, 0, closed=True)
    for side in (-1, 1):
        blind_lancet(detail, side * 2.12, 0.42, 4.22, 5.15, 0.80, place, 0.13, 0.11, trefoil=True)
    build_triforium_passage(stone, trim, detail)


EAST_DOOR_INNER = 8.46 - EAST_DOOR_SHIFT - 0.78


def build_triforium_passage(stone, trim, detail):
    """Задняя стена, торцы, пол и стрельчатый свод прохода. Вдоль u от торца до торца."""
    back = along_wall(-TRIFORIUM_BACK)
    spring = 2.75
    end = TRIFORIUM_HALF
    pane(stone, [(-end, 0), (end, 0), (end, spring), (-end, spring)], back, 0, 0)
    width = TRIFORIUM_BACK - TRIFORIUM_WALL
    arch = Arch(width / 2, 0.95, spring, 5)
    cross = lambda u: [Vector((-TRIFORIUM_WALL - width / 2 + x, u, w)) for x, w in arch.curve()]
    middle = Vector((-TRIFORIUM_WALL - width / 2, 0, 0))
    grid(stone, [cross(u) for u in (-end, -4.05, 4.05, end)], 0, lambda c: Vector((middle.x - c.x, 0, 1.5 - c.z)), smooth=True)
    for side in (-1, 1):
        points = [(-TRIFORIUM_BACK, 0), (-TRIFORIUM_WALL, 0)] + [(p.x, p.z) for p in reversed(cross(0))]
        add_face(stone, [Vector((x, side * end, z)) for x, z in points], Vector((0, -side, 0)), 0)
        # Стена прохода за дверью в эмпору, со стороны нефа
        u0, u1 = sorted((side * (8.46 - EAST_DOOR_SHIFT + 0.78), side * end))
        if u1 - u0 > 0.01:
            add_face(stone, [Vector((-TRIFORIUM_WALL, u, w)) for u, w in ((u0, 0), (u1, 0), (u1, spring), (u0, spring))], -FRONT, 0)
        # Над дверью
        door = shifted(along_wall(-TRIFORIUM_WALL), side * (8.46 - EAST_DOOR_SHIFT))
        edge = EAST_DOOR.curve()
        for a, b in zip(edge[1:-1], edge[2:-1]):
            pane(stone, [a, b, (b[0], 4.6), (a[0], 4.6)], door, 0, 0, -FRONT)
    add_face(stone, [Vector((x, y, 0)) for x, y in ((0.0, -4.6), (0.0, 4.6), (-TRIFORIUM_WALL, 4.6), (-TRIFORIUM_WALL, -4.6))], UP, 0)
    add_face(stone, [Vector((x, y, 0)) for x, y in ((-TRIFORIUM_WALL, -end), (-TRIFORIUM_WALL, end), (-TRIFORIUM_BACK, end), (-TRIFORIUM_BACK, -end))], UP, 0)
    for side in (-1, 1):
        u = side * (8.46 - EAST_DOOR_SHIFT)
        add_face(stone, [Vector((x, y, 0)) for x, y in ((0.0, u - 0.78), (0.0, u + 0.78), (-TRIFORIUM_WALL, u + 0.78), (-TRIFORIUM_WALL, u - 0.78))], UP, 0)
    # Рёбра свода и глухие ниши
    for u in (-5.7, -4.05, -2.43, -0.81, 0.81, 2.43, 4.05, 5.7):
        moulding(trim, arch, [(0.03, 0.10), (-0.07, 0.10), (-0.12, 0.05), (-0.12, -0.05), (-0.07, -0.10), (0.03, -0.10)],
                 lambda x, w, t, s=u: Vector((-TRIFORIUM_WALL - width / 2 + x, s + t, w)), 0, (0, -1, 0))
        shaft(trim, -TRIFORIUM_BACK, u, 0.0, [(0.02, spring - 0.34), (0.08, spring - 0.26), (0.13, spring - 0.08), (0.13, spring)], 0, 5, 180.0)
        shaft(trim, -TRIFORIUM_WALL, u, 180.0, [(0.02, spring - 0.34), (0.08, spring - 0.26), (0.13, spring - 0.08), (0.13, spring)], 0, 5, 180.0)
    for i in range(-4, 5):
        blind_lancet(detail, i * LANCET_STEP, 0.46, 0.62, 1.70, 0.72, back, 0.10, 0.07, trefoil=True)


# ---------------------------------------------------------------- пол
def build_floor(stone):
    """Плита пола одной травеи эмпоры: x от наружной стены до грани аркады, с бортиком под парапетом."""
    x1 = SPAN + 2 * WALL_HALF
    add_face(stone, [Vector((x, y, 0)) for x, y in ((0, -HALF_BAY), (x1, -HALF_BAY), (x1, HALF_BAY), (0, HALF_BAY))], UP, 0)


def build_tribune_floor(stone, trim):
    half = TRIBUNE_HALF + 0.05
    add_face(stone, [Vector((x, y, 0)) for x, y in ((-0.05, -half), (TRIBUNE_DEPTH + 0.02, -half), (TRIBUNE_DEPTH + 0.02, half), (-0.05, half))], UP, 0)
    # Профилированный край плиты над западной стеной нефа
    beam(trim, -half, half, [(-0.02, 0.0), (0.10, -0.03), (0.14, -0.10), (0.05, -0.20), (-0.02, -0.24)], along_wall(TRIBUNE_DEPTH), 0)


clear()
STONE, TRIM, SHADE = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3)
TRACERY, GLASS, LEAD = material("Tracery", 0.6), material("Glass", 0.02), material("Lead", 0.05)
OAK, IRON = material("Oak", 0.3), material("Iron", 0.1)
MODULES = {
    "gallery_arcade": (build_arcade, {"UpperSpandrel": [STONE], "UpperArchivolt": [TRIM], "ArcadeTracery": [TRIM]}),
    "gallery_balustrade": (build_balustrade, {"Balustrade": [TRIM]}),
    "gallery_vault": (build_vault, {"GalleryWeb": [STONE], "GalleryRibs": [TRIM]}),
    "gallery_vault_broken": (build_broken_vault, {"GalleryWeb": [STONE], "GalleryRibs": [TRIM], "Rafters": [OAK], "RoofDark": [SHADE]}),
    "gallery_rib": (build_rib, {"GalleryRib": [TRIM]}),
    "gallery_respond": (build_respond, {"RespondCore": [STONE], "RespondShafts": [TRIM]}),
    "gallery_wall": (build_wall, {"Wall": [STONE], "Reveal": [TRIM], "Niche": [STONE], "Tracery": [TRACERY], "Glass": [GLASS], "WallDetail": [TRIM, LEAD]}),
    "gallery_wall_novice": (build_novice_wall, {"Wall": [STONE], "Reveal": [TRIM], "Niche": [STONE], "Beams": [OAK], "Irons": [IRON], "Hole": [GLASS], "WallDetail": [TRIM, SHADE], "InnerTrim": [TRIM], "InnerDetail": [TRIM]}),
    "gallery_floor": (build_floor, {"Floor": [STONE]}),
    "gallery_collapse": (build_collapse, {"Blocks": [STONE], "Rubble": [STONE], "Beams": [OAK], "FallenRibs": [TRIM]}),
    "gallery_west_end": (build_west_end, {"GableWall": [STONE], "GableTrim": [TRIM], "GableDetail": [TRIM, SHADE]}),
    "gallery_east_end_n": (lambda s, t, d: build_east_end(s, t, d, 1), {"GableWall": [STONE], "GableTrim": [TRIM], "GableDetail": [TRIM, SHADE]}),
    "gallery_east_end_s": (lambda s, t, d: build_east_end(s, t, d, -1), {"GableWall": [STONE], "GableTrim": [TRIM], "GableDetail": [TRIM, SHADE]}),
    "tribune_rose": (build_rose_wall, {"RoseWall": [STONE], "RoseTrim": [TRIM], "Tracery": [TRACERY], "Glass": [GLASS], "RoseDetail": [TRIM, SHADE, LEAD]}),
    "tribune_side": (build_tribune_side, {"SideWall": [STONE], "SideTrim": [TRIM], "SideDetail": [TRIM, SHADE]}),
    "tribune_pier": (build_tribune_pier, {"PierCore": [STONE], "PierTrim": [TRIM], "PierDetail": [TRIM, SHADE]}),
    "tribune_balustrade": (build_tribune_balustrade, {"Balustrade": [TRIM]}),
    "tribune_floor": (build_tribune_floor, {"Floor": [STONE], "FloorTrim": [TRIM]}),
    "east_triforium": (build_triforium, {"TriforiumWall": [STONE], "TriforiumTrim": [TRIM], "TriforiumDetail": [TRIM, SHADE]}),
}
# Замкнутые тела: их нормали считает Blender, остальные грани повёрнуты вручную
SOLID = {"Beams", "Irons", "Blocks", "Rafters"}


def closed_first(build, parts):
    """Перед сборкой меша выравнивает нормали замкнутых тел."""
    names = [name for name in parts]

    def run(*meshes):
        build(*meshes)
        for name, bm in zip(names, meshes):
            if name in SOLID:
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return run


result = {name: build_module(ROOT, name, closed_first(build, parts), parts) for name, (build, parts) in MODULES.items()}
# В .blend модули стоят рядом, а не друг в друге
for i, collection in enumerate(bpy.context.scene.collection.children):
    for obj in collection.objects:
        obj.location.y = i * 18.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_gallery.blend"))
