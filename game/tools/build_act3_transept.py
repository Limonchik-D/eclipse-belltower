"""Акт III: Средокрестие, рукава Трансепта и верх западной стены.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_transept.py
Сохраняет assets_raw/models/act3_transept.blend и game/assets/models/act3_*.glb. Размеры — в act3_plan.py.
Повторы в сцене ссылаются на один и тот же меш, поэтому рисуются одним вызовом.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import AISLE_SPRING, AISLE_TOP, ARCADE_RISE, BAY, HIGH_CROWN, HIGH_HALF, HIGH_VAULT, PORTAL, TOP, blind_roundel, engaged_shaft, lancet_window
from gothic import (PLINTH, WIDE_RIB, Arch, add_face, along_wall, bar, beam, blind_lancet, capital, chamfered, circle_path, foil_path, grid, jamb_shafts,
                    mirrored, moulding, panel, pierced_panel, reveal, rib_place, shaft, slab, string_course, vault_cell, wall_rib)

ROOT = TOOLS.parents[1]
FRONT = Vector((1, 0, 0))
SPRING = HIGH_VAULT[2]
REACH = HIGH_HALF + 0.2      # стены рукава заходят друг за друга в углах

# Пилон 2.2 × 2.2 м, арка средокрестия толщиной 1.2 м
PIER_BASE = 0.56
CROSSING = Arch(3.95, 5.9, SPRING, 12)
CROSSING_PROFILE = [(0.50, 0.60), (0.30, 0.60), (0.27, 0.65), (0.20, 0.65), (0.17, 0.60), (0.17, 0.42), (0.05, 0.42), (0.02, 0.46), (-0.04, 0.46), (-0.07, 0.40),
                    (-0.07, 0.22), (-0.18, 0.14)]
# Боковая стена рукава: арка в проход и ниша. Отсчёт от середины рукава, + к торцу
AISLE_ARCH = Arch(1.5, ARCADE_RISE, AISLE_SPRING, 9, base=0.0)
AISLE_U = -1.95
SIDE_DEPTH = 1.02
NICHE = Arch(1.3, 1.65, 2.9, 7, base=0.0)
NICHE_U, NICHE_DEPTH = 2.35, 2.4
# Торец: портал, остеклённая галерея, роза
DOOR = Arch(1.7, 2.8, 3.4, 9, base=0.0)
DOOR_T = -0.62               # плоскость створок
ROSE, ROSE_RADIUS = (0.0, 14.95), 2.75


# ---------------------------------------------------------------- пилон Средокрестия
def build_pier(stone, trim):
    slab(stone, chamfered(-1.10, 1.10, 1.10, 0.42), [(0.0, 0.0), (0.0, 0.34), (-0.06, 0.42), (-0.06, PIER_BASE)], 0, bottom=False)
    core = [(0.84 * math.cos(math.radians(22.5 + 45 * k)), 0.84 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    grid(stone, [[Vector((x, y, z)) for x, y in core] for z in (PIER_BASE, 5.0, 10.0, SPRING - 0.2)], 1, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    pilaster = [(-0.62, -0.62), (0.62, -0.62), (0.62, 0.62), (-0.62, 0.62)]
    grid(stone, [[Vector((x, y, z)) for x, y in pilaster] for z in (SPRING - 0.02, TOP - 0.3)], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    # Четыре мощные полуколонки по осям, по две тяги у каждой и тяга на диагонали
    columns = []
    for k in range(4):
        columns += [(0.74, 0.27, 90.0 * k, 7), (0.80, 0.115, 90.0 * k + 27, 5), (0.80, 0.115, 90.0 * k - 27, 5), (0.80, 0.15, 90.0 * k + 45, 5)]
    for distance, radius, angle, segments in columns:
        rings = [(radius + 0.10, PIER_BASE), (radius + 0.10, PIER_BASE + 0.10), (radius + 0.03, PIER_BASE + 0.17), (radius + 0.06, PIER_BASE + 0.25), (radius, PIER_BASE + 0.33)]
        # Кольца-перевязки на высоте пят аркады и галереи
        for w in (4.4, 11.2):
            rings += [(radius, w - 0.10), (radius + 0.05, w - 0.05), (radius + 0.05, w + 0.05), (radius, w + 0.10)]
        a = math.radians(angle)
        shaft(trim, distance * math.cos(a), distance * math.sin(a), angle, rings + capital(radius, SPRING - 0.85, 0.65, 0.12), 0, segments)
    slab(trim, chamfered(-1.12, 1.12, 1.12, 0.42), [(0.08, SPRING - 0.26), (0.0, SPRING - 0.17), (0.0, SPRING - 0.06), (0.04, SPRING)], 0)


def build_crossing_arch(trim):
    """Подпружная арка между пилонами. u — от пилона к пилону, толщина по x."""
    moulding(trim, CROSSING, mirrored(CROSSING_PROFILE), along_wall(), 0, (0, -1, 0))


def build_square_vault(web, ribs):
    """Ячейка 8.4 × 8.4 м: Средокрестие и оба рукава."""
    h = HIGH_HALF
    vault_cell(web, ribs, [(h, h), (-h, h), (-h, -h), (h, -h)], (0, 0), SPRING, HIGH_CROWN, [(HIGH_VAULT[1], False)] * 4, 11, bulge=0.18, size=1.12)


def build_bay_vault(web, ribs):
    """Ячейка 8.4 × 4.2 м: западные травеи и Хоры. Вдоль собора идёт ось Y."""
    h, b = HIGH_HALF, BAY / 2
    vault_cell(web, ribs, [(h, b), (-h, b), (-h, -b), (h, -b)], (0, 0), SPRING, HIGH_CROWN, [(HIGH_VAULT[1], False), (5.3, True)] * 2, 10, bulge=0.12)


def build_high_rib(trim):
    """Подпружная арка главного свода между травеями: пролёт по x."""
    moulding(trim, Arch(*HIGH_VAULT, 11), mirrored(WIDE_RIB), rib_place((0, 0), (1, 0)), 0, (0, -1, 0))


# ---------------------------------------------------------------- боковая стена рукава
def side_wall(sign):
    def build(stone, trim, detail, niche, tracery, glass):
        place = along_wall()
        aisle, hollow = sign * AISLE_U, sign * NICHE_U
        openings = sorted([(aisle, AISLE_ARCH, 0.42), (hollow, NICHE, 0.42)], key=lambda o: o[0])
        pierced_panel(stone, -REACH, REACH, 0, 7.7, openings, place)
        at = lambda center: (lambda u, w, t: place(center + u, w, t))
        # Арка в боковой проход, отделана с двух сторон
        moulding(trim, AISLE_ARCH, PORTAL, at(aisle), 0, (0, -1, 0.5))
        reveal(stone, AISLE_ARCH, place, -0.20, -SIDE_DEPTH + 0.20, aisle)
        back = lambda u, w, t: place(aisle - u, w, -SIDE_DEPTH - t)
        moulding(trim, AISLE_ARCH, PORTAL, back, 0, (0, -1, 0.5))
        behind = lambda u, w, t: place(u, w, -SIDE_DEPTH + t)
        outer, inner = sorted((sign * -4.4, sign * -0.15))
        pierced_panel(stone, outer, inner, 0, AISLE_TOP, [(aisle, AISLE_ARCH, 0.42)], behind, back=True)
        # Ниша — отдельный меш: молния её не освещает, и укрытие читается чёрным
        moulding(trim, NICHE, PORTAL, at(hollow), 0, (0, -1, 0.5))
        jamb_shafts_at(trim, hollow, 1.3 + 0.21, 2.9)
        reveal(niche, NICHE, place, -0.20, -NICHE_DEPTH, hollow)
        add_face(niche, [place(hollow + u, w, -NICHE_DEPTH) for u, w in NICHE.curve()], FRONT, 0)
        deep = lambda u, w, t: place(hollow + u, w, -NICHE_DEPTH + t)
        for side in (-1, 1):
            blind_lancet(niche, side * 0.58, 0.42, 0.55, 2.35, 0.75, deep, 0.10, 0.07, trefoil=True)
        # Глухой трифорий и окно
        string_course(trim, -REACH, REACH, 7.55, place)
        panel(stone, -REACH, REACH, 7.7, 11.2, place)
        for i in range(6):
            blind_lancet(detail, (i - 2.5) * 1.36, 0.54, 8.25, 10.05, 0.92, place, 0.14, 0.11, trefoil=True)
        for i in range(7):
            shaft(detail, 0.05, (i - 3) * 1.36, 0.0, [(0.10, 7.95), (0.10, 8.12), (0.055, 8.24), (0.055, 9.82), (0.10, 9.98), (0.10, 10.06)], 0, 4, 180.0)
        string_course(trim, -REACH, REACH, 11.05, place)
        window = lancet_window(trim, tracery, glass, detail, place, 0.0, 1.75, 12.2, 14.9, 2.7)
        pierced_panel(stone, -REACH, REACH, 11.2, TOP, [window], place)
        for side in (-1, 1):
            blind_lancet(detail, side * 2.85, 0.46, 12.2, 14.3, 0.85, place, 0.13, 0.11, trefoil=True)
        wall_rib(trim, HIGH_VAULT, 11, place)
        # Цоколь между проёмами
        spans = [(-REACH, openings[0][0] - 1.95 + (0.0 if openings[0][1] is AISLE_ARCH else 0.2)),
                 (openings[0][0] + (1.92 if openings[0][1] is AISLE_ARCH else 1.72), openings[1][0] - (1.92 if openings[1][1] is AISLE_ARCH else 1.72)),
                 (openings[1][0] + (1.92 if openings[1][1] is AISLE_ARCH else 1.72), REACH)]
        for u0, u1 in spans:
            if u1 - u0 > 0.05:
                beam(trim, u0, u1, PLINTH, place, 0)
    return build


def jamb_shafts_at(bm, center, reach, spring):
    for side in (-1, 1):
        engaged_shaft(bm, Vector((-0.04, center + side * reach, 0)), 0.0, 0.065, spring)


# ---------------------------------------------------------------- торец рукава
def build_end(stone, trim, detail, tracery, glass):
    place = along_wall()
    pierced_panel(stone, -REACH, REACH, 0, 7.7, [(0.0, DOOR, 0.95)], place)
    moulding(trim, DOOR, [(0.95, 0.0), (0.91, 0.05), (0.81, 0.05), (0.77, 0.0), (0.77, -0.15), (0.60, -0.15), (0.56, -0.10), (0.50, -0.10), (0.46, -0.15), (0.46, -0.30),
                          (0.29, -0.30), (0.25, -0.25), (0.19, -0.25), (0.15, -0.30), (0.15, -0.44), (0.05, -0.44), (0.0, -0.50), (0.0, -1.0)], place, 0, (0, -1, 0.5))
    jamb_shafts(trim, [(1.7 + 0.68, -0.06, 0.08), (1.7 + 0.37, -0.21, 0.075)], 3.4, place)
    moulding(detail, Arch(1.7, 2.8, 3.4, 9, base=3.1), [(1.15, -0.02), (1.11, 0.13), (1.00, 0.14), (0.95, -0.02)], place, 0, (0, -1, 0.2))
    for side in (-1, 1):
        blind_lancet(detail, side * 3.55, 0.50, 0.85, 4.1, 1.0, place, 0.15, 0.11, trefoil=True)
        blind_roundel(detail, (side * 3.35, 6.45), 0.48, place)
        beam(trim, min(side * 2.67, side * REACH), max(side * 2.67, side * REACH), PLINTH, place, 0)
    string_course(trim, -REACH, REACH, 7.55, place)
    # Остеклённая галерея: пять ланцетов под розой
    windows = [lancet_window(trim, tracery, glass, detail, place, (i - 2) * 1.62, 0.46, 8.35, 9.95, 0.85, 5) for i in range(5)]
    pierced_panel(stone, -REACH, REACH, 7.7, 11.2, windows, place)
    string_course(trim, -REACH, REACH, 11.05, place)
    build_rose(stone, trim, tracery, glass, detail, place)
    wall_rib(trim, HIGH_VAULT, 11, place)


def build_rose(stone, trim, tracery, glass, detail, place):
    """Роза торца: восемь колёс с четырёхлистниками вокруг ступицы, лучи-колонки между ними."""
    spot = lambda r, a: (ROSE[0] + r * math.cos(a), ROSE[1] + r * math.sin(a))
    rim = ROSE_RADIUS + 0.42

    def to_edge(a):
        c, s = math.cos(a), math.sin(a)
        reach = REACH / abs(c) if abs(c) > 1e-6 else 1e9
        lift = (TOP - ROSE[1]) / s if s > 1e-6 else ((11.2 - ROSE[1]) / s if s < -1e-6 else 1e9)
        return spot(min(reach, lift), a)

    corners = [math.atan2(w - ROSE[1], u) for u, w in ((REACH, TOP), (-REACH, TOP), (-REACH, 11.2), (REACH, 11.2))]
    angles = sorted({round(a % math.tau, 6) for a in [math.tau * k / 40 for k in range(40)] + corners})
    for a, b in zip(angles, angles[1:] + [angles[0] + math.tau]):
        add_face(stone, [place(*p, 0) for p in (spot(rim, a), to_edge(a), to_edge(b), spot(rim, b))], FRONT, 0)
    profile = [(0.47, -0.03), (0.42, 0.0), (0.38, 0.07), (0.28, 0.07), (0.24, 0.0), (0.24, -0.12), (0.14, -0.12), (0.10, -0.07), (0.04, -0.08), (0.0, -0.40)]
    axis = place(*ROSE, 0)
    grid(trim, [[place(*spot(ROSE_RADIUS + o, math.tau * k / 40), t) for o, t in profile] for k in range(41)], 0, lambda c: (axis - c) + FRONT * 0.9)
    add_face(glass, [place(u, w, -0.40) for u, w in circle_path(ROSE, ROSE_RADIUS + 0.02, 40)], FRONT, 0)
    t0, t1 = -0.36, -0.17
    bar(tracery, circle_path(ROSE, ROSE_RADIUS - 0.04, 40), 0.17, t0, t1, place, 0, closed=True)
    bar(tracery, circle_path(ROSE, 0.62, 18), 0.18, t0, t1, place, 0, closed=True)
    bar(tracery, foil_path(ROSE, 0.28, 0.21, [60 * k for k in range(6)], 4), 0.09, t0, t1 - 0.04, place, 0, closed=True)
    wheel, orbit = 0.70, 1.86
    for k in range(8):
        a = math.tau * k / 8
        bar(tracery, circle_path(spot(orbit, a), wheel, 16), 0.14, t0, t1 - 0.01, place, 0, closed=True)
        turn = math.degrees(a)
        bar(tracery, foil_path(spot(orbit, a), wheel * 0.45, wheel * 0.39, [turn + 90 * j for j in range(4)], 4), 0.09, t0, t1 - 0.04, place, 0, closed=True)
        # Луч-колонка между колёсами и трилистник у обода
        half = a + math.tau / 16
        bar(tracery, [spot(0.68, half), spot(1.62, half)], 0.13, t0, t1, place, 0)
        for r in (0.78, 1.56):
            bar(tracery, [spot(r - 0.05, half), spot(r + 0.05, half)], 0.20, t0, t1 + 0.02, place, 0)
        turn = math.degrees(half)
        bar(tracery, foil_path(spot(2.38, half), 0.10, 0.10, [turn - 120, turn, turn + 120], 4), 0.06, t0, t1 - 0.05, place, 0, closed=True)
        bar(detail, [spot(1.0, half - 0.32), spot(1.0, half + 0.32)], 0.035, -0.40, -0.35, place, 2)


# ---------------------------------------------------------------- западная стена выше глухой галереи
def build_west_upper(stone, trim, detail):
    """Продолжает nave_west_center с отметки 11.6 м. За стеной — Неф, поэтому окна здесь глухие."""
    place = along_wall()
    panel(stone, -REACH - 0.2, REACH + 0.2, 11.6, TOP, place)
    blind_lancet(detail, 0.0, 1.35, 12.2, 15.6, 2.35, place, 0.22, 0.16, steps=9)
    for side in (-1, 1):
        blind_lancet(detail, side * 0.66, 0.54, 12.45, 15.1, 0.95, place, 0.13, 0.12, trefoil=True)
        blind_lancet(detail, side * 2.55, 0.68, 12.2, 14.5, 1.25, place, 0.17, 0.13, trefoil=True)
    blind_roundel(detail, (0.0, 16.62), 0.46, along_wall(0.01), 6)
    string_course(trim, -REACH, REACH, 11.6, place)
    wall_rib(trim, HIGH_VAULT, 11, place)


forge.clear()
M = plan.materials()
S, T, D = M["STONE"], M["TRIM"], M["SHADE"]
SIDE = {"Wall": [S], "Trim": [T], "Detail": [T, D, M["LEAD"]], "Niche": [S, D], "Tracery": [M["TRACERY"]], "Glass": [M["GLASS"]]}
plan.spaced({
    "act3_crossing_pier": (build_pier, {"Core": [S, D], "Shafts": [T]}),
    "act3_crossing_arch": (build_crossing_arch, {"Arch": [T]}),
    "act3_vault_square": (build_square_vault, {"VaultWeb": [S], "Ribs": [T]}),
    "act3_vault_bay": (build_bay_vault, {"VaultWeb": [S], "Ribs": [T]}),
    "act3_high_rib": (build_high_rib, {"Ribs": [T]}),
    "act3_transept_side_l": (side_wall(1), SIDE),
    "act3_transept_side_r": (side_wall(-1), SIDE),
    "act3_transept_end": (build_end, {"Wall": [S], "Trim": [T], "Detail": [T, D, M["LEAD"]], "Tracery": [M["TRACERY"]], "Glass": [M["GLASS"]]}),
    "act3_west_upper": (build_west_upper, {"Wall": [S], "Trim": [T], "Detail": [T, D]}),
}, ROOT, "act3_transept")
