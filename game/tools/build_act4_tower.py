"""Акт IV: модули башни-колокольни, ярусы 1–4.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act4_tower.py
Сохраняет assets_raw/models/act4_tower.blend и game/assets/models/act4_*.glb.
Стены — модули с лицом на x = 0 в сторону +X, как в build_nave_bay.py. Полы, марши и рама колокола стоят в осях башни (act4_plan.py).
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import lancet_window
from act4_plan import *
from forge import circle, hoop, lathe, rect, sweep
from gothic import (Arch, add_face, along_wall, balustrade, bar, beam, blind_lancet, capital, circle_path, crocket, dado, foil_path, grid, moulding, panel,
                    pierced_panel, reveal, rubble, shaft, slab, string_course, turned_wall)

ROOT = TOOLS.parents[1]
DOWN, UP = Vector((0, 0, -1)), Vector((0, 0, 1))
CLEAR = TIER - SLAB          # от пола до низа перекрытия
WALL_MOULD = [(0.30, 0.0), (0.27, 0.05), (0.20, 0.05), (0.17, 0.0), (0.17, -0.10), (0.08, -0.10), (0.05, -0.07), (0.0, -0.18)]
GATE_MOULD = [(0.50, 0.0), (0.46, 0.06), (0.37, 0.06), (0.33, 0.0), (0.33, -0.14), (0.19, -0.14), (0.15, -0.09), (0.09, -0.10), (0.0, -0.26)]


# ---------------------------------------------------------------- стены ярусов 1–3
# Глухие простенки под главными балками (u = ±2.18): ни окон, ни аркатуры, в них упираются раскосы
PIER_IN, PIER_OUT = 1.85, 2.55
RAIL_TOP = FLIGHT + 1.05     # поручень на угловой площадке


def upper_arcade(trim, place, spans):
    """Глухая аркатура верхней половины стены и две тяги-карниза."""
    string_course(trim, -INNER, INNER, 3.42, place)
    string_course(trim, -INNER, INNER, CLEAR - 0.40, place)
    for u0, u1 in spans:
        arcade(trim, place, u0, u1, 3.95, 0.80)


def arcade(trim, place, u0, u1, sill, rise):
    count = max(1, round((u1 - u0) / 1.15))
    step = (u1 - u0) / count
    for i in range(count):
        blind_lancet(trim, u0 + step * (i + 0.5), step / 2 - 0.12, sill, 5.95 - rise, rise, place, 0.13, 0.10, trefoil=True)


def niche_opening(deep, trim, place, u, left=NICHE_POCKET, right=NICHE_POCKET):
    """Ниша-укрытие: узкий стрельчатый проём, а за косяками она шире, там игрока не видно. left и right — карманы вбок.
    Нутро — отдельный меш: свет молний на него не действует."""
    arch = Arch(NICHE_HALF, NICHE_RISE, NICHE_SPRING, 7, base=0.0)
    view = lambda a, w, t: place(u + a, w, t)
    front = place(0, 0, 1) - place(0, 0, 0)
    side = place(1, 0, 0) - place(0, 0, 0)
    a0, a1 = -NICHE_HALF - left, NICHE_HALF + right
    # Порог заходит под профиль откоса: тот отступает вглубь стены, и у его подножия не должно быть пустоты
    sill = NICHE_HALF + 0.30
    moulding(trim, arch, WALL_MOULD, view, 0, (0, -1, 0.5))
    reveal(deep, arch, view, -NICHE_JAMB, -0.18)
    pierced_panel(deep, a0, a1, 0, NICHE_TOP, [(0.0, arch, 0.0)], view, 0, -NICHE_JAMB, back=True)
    add_face(deep, [view(a, 0.0, t) for a, t in ((-sill, -NICHE_JAMB), (sill, -NICHE_JAMB), (sill, 0.0), (-sill, 0.0))], UP, 0)
    for w, normal in ((0.0, UP), (NICHE_TOP, -UP)):
        add_face(deep, [view(a, w, t) for a, t in ((a0, -NICHE_DEPTH), (a1, -NICHE_DEPTH), (a1, -NICHE_JAMB), (a0, -NICHE_JAMB))], normal, 0)
    for a, normal in ((a0, side), (a1, -side)):
        add_face(deep, [view(a, w, t) for w, t in ((0.0, -NICHE_DEPTH), (NICHE_TOP, -NICHE_DEPTH), (NICHE_TOP, -NICHE_JAMB), (0.0, -NICHE_JAMB))], normal, 0)
    add_face(deep, [view(a, w, -NICHE_DEPTH) for a, w in ((a0, 0.0), (a1, 0.0), (a1, NICHE_TOP), (a0, NICHE_TOP))], front, 0)
    string = [(t - NICHE_DEPTH, w) for t, w in ((-0.01, 1.62), (0.05, 1.66), (0.05, 1.74), (-0.01, 1.78))]
    beam(deep, u + a0, u + a1, string, place, 0)
    return (u, arch, 0.30)


def wall_plain(stone, trim, tracery, glass, lead):
    """Стена с узким окном: сторона нижнего марша A и глухая сторона C яруса 3."""
    place = along_wall()
    window = lancet_window(trim, tracery, glass, lead, place, -3.4, 0.34, 4.55, 5.45, 0.62, 6)
    pierced_panel(stone, -INNER, INNER, 0, CLEAR, [window], place)
    upper_arcade(trim, place, [(-PIER_IN, PIER_IN)])
    # У верха марша поручень доходит до 4.55 м: аркатура там стоит выше него
    arcade(trim, place, PIER_OUT, 5.0, RAIL_TOP + 0.25, 0.62)


def wall_flight(stone, trim, tracery, glass, lead):
    """Сторона B, вдоль неё марш поднимается сквозь верхнюю половину стены. Кладка глухая: свет даёт одна бойница, выше поручня. Над ступенями идёт наклонная тяга."""
    place = along_wall()
    slit = lancet_window(trim, tracery, glass, lead, place, -3.4, 0.24, RAIL_TOP + 0.50, 5.60, 0.44, 6)
    pierced_panel(stone, -INNER, INNER, 0, CLEAR, [slit], place)
    string_course(trim, -INNER, INNER, 3.42, place)
    # Карниз упирается в наклонную тягу и продолжается за верхом марша
    skirt = 0.24
    string_course(trim, -INNER, (CLEAR - 0.40 - skirt - FLIGHT) / SLOPE - CORNER, CLEAR - 0.40, place)
    string_course(trim, CORNER + 0.2, INNER, CLEAR - 0.40, place)
    string_course(trim, -CORNER, (CLEAR - skirt - FLIGHT) / SLOPE - CORNER, skirt, sloped(place, SLOPE, FLIGHT + FLIGHT / 2))


def wall_niche(stone, trim, tracery, glass, lead, deep):
    """Стена с нишей посередине и двумя узкими окнами: сторона механизма D."""
    place = along_wall()
    openings = [lancet_window(trim, tracery, glass, lead, place, -3.4, 0.34, 4.35, 5.45, 0.62, 6), niche_opening(deep, trim, place, 0.0),
                lancet_window(trim, tracery, glass, lead, place, 3.4, 0.34, 4.35, 5.45, 0.62, 6)]
    pierced_panel(stone, -INNER, INNER, 0, CLEAR, openings, place)
    upper_arcade(trim, place, [(-PIER_IN, PIER_IN)])
    for u0, u1 in ((-5.2, -1.4), (1.4, 5.2)):
        dado(trim, u0, u1, place)


def wall_niche_side(stone, trim, tracery, glass, lead, deep):
    """Сторона C ярусов 2 и 3: ниша ближе к выходу с лестницы."""
    place = along_wall()
    openings = [niche_opening(deep, trim, place, -2.1), lancet_window(trim, tracery, glass, lead, place, 3.4, 0.34, 4.35, 5.45, 0.62, 6)]
    pierced_panel(stone, -INNER, INNER, 0, CLEAR, openings, place)
    upper_arcade(trim, place, [(-4.9, -PIER_OUT), (-PIER_IN, PIER_IN)])
    dado(trim, -0.7, 5.2, place)


def wall_gate(stone, trim, tracery, glass, lead, deep):
    """Сторона C яруса 1: портал из собора и ниша рядом с ним."""
    place = along_wall()
    arch = Arch(GATE_HALF, GATE_RISE, GATE_SPRING, 9, base=0.0)
    moulding(trim, arch, GATE_MOULD, place, 0, (0, -1, 0.5))
    reveal(stone, arch, place, -WALL, -0.26)
    add_face(stone, [place(a, 0.0, t) for a, t in ((-GATE_HALF, -WALL - 2.6), (GATE_HALF, -WALL - 2.6), (GATE_HALF, 0.0), (-GATE_HALF, 0.0))], UP, 0)
    # Подножие откоса врат: профиль отступает вглубь, под ним тоже камень
    for s in (-1, 1):
        add_face(stone, [place(a, 0.0, t) for a, t in ((s * GATE_HALF, -0.30), (s * (GATE_HALF + 0.50), -0.30), (s * (GATE_HALF + 0.50), 0.0), (s * GATE_HALF, 0.0))], UP, 0)
    pierced_panel(stone, -INNER, INNER, 0, CLEAR, [(0.0, arch, 0.50), niche_opening(deep, trim, place, 3.7, left=0.0)], place)
    string_course(trim, 2.3, INNER, 3.42, place)
    string_course(trim, -INNER, -2.3, 3.42, place)
    dado(trim, -5.2, -2.35, place)
    for u in (-4.6, -3.45, 3.45, 4.6):
        blind_lancet(trim, u, 0.45, 3.95, 5.15, 0.80, place, 0.13, 0.10, trefoil=True)


def corner(stone, trim):
    """Пучок тяг во внутреннем углу башни, капитель под балками. Угол — в начале координат, зал в сторону +X +Y."""
    for x, y, radius, facing in ((0.17, 0.17, 0.17, 45.0), (0.42, 0.06, 0.09, 90.0), (0.06, 0.42, 0.09, 0.0)):
        foot = [(radius + 0.08, 0.0), (radius + 0.08, 0.24), (radius + 0.03, 0.31), (radius + 0.055, 0.37), (radius, 0.44)]
        ring = [(radius, 3.44), (radius + 0.05, 3.50), (radius + 0.05, 3.60), (radius, 3.66)]
        shaft(trim, x, y, facing, foot + ring + capital(radius, CLEAR - 0.75, 0.42, 0.10), 0, 6, 250.0)
    slab(stone, [(0.0, 0.0), (0.62, 0.0), (0.62, 0.22), (0.22, 0.62), (0.0, 0.62)], [(0.0, CLEAR - 0.33), (0.04, CLEAR - 0.26), (0.04, CLEAR)], 0, top=False)


# ---------------------------------------------------------------- полы
RING = [(-SHAFT, -INNER, INNER, -SHAFT), (-SHAFT, SHAFT, INNER, INNER), (SHAFT, -SHAFT, INNER, SHAFT), (-STAIR, -CORNER, -SHAFT, CORNER),
        (-INNER, -INNER, -SHAFT, -CORNER), (-INNER, CORNER, -SHAFT, INNER)]


def under_beams(oak, iron, low):
    """Главные балки вокруг колодца, лаги между ними и раскосы к глухим простенкам стен. Над открытой полосой у стены B балок нет: под ней поднимается марш."""
    z = -SLAB - 0.17
    main, strip = SHAFT + 0.18, -STAIR + 0.11
    for s in (-1, 1):
        timber(oak, (s * main, -INNER, z), (s * main, INNER, z), 0.34, 0.36, mat=0)
        timber(oak, (strip, s * main, z), (INNER, s * main, z), 0.30, 0.30, mat=0)
    for x in (2.95, 3.85, 4.75):
        for y0, y1 in ((-SHAFT, SHAFT), (-INNER, -SHAFT - 0.3), (SHAFT + 0.3, INNER)):
            timber(oak, (x, y0, z + 0.06), (x, y1, z + 0.06), 0.14, 0.18)
    for y in (2.95, 3.85, 4.75):
        for s in (-1, 1):
            timber(oak, (-SHAFT, s * y, z + 0.06), (SHAFT, s * y, z + 0.06), 0.14, 0.18)
    timber(oak, (strip, -INNER, z + 0.04), (strip, INNER, z + 0.04), 0.20, 0.24, caps=False)
    for s in (-1, 1):
        for k in (-1, 1):
            timber(oak, (s * main, k * (INNER + 0.06), z - 1.33), (s * main, k * (INNER - 1.55), z - 0.12), 0.18, 0.20, mat=0)
        timber(oak, (INNER + 0.06, s * main, z - 1.33), (INNER - 1.55, s * main, z - 0.12), 0.18, 0.20, mat=0)
    # Кованые башмаки на глухой кладке: в них сидят концы балок и раскосов
    for s in (-1, 1):
        for low, high in ((z - 0.24, z - 0.17), (z - 1.52, z - 1.17)):
            for k in (-1, 1):
                box(iron, (s * main - 0.17, min(k * INNER, k * (INNER - 0.09)), low), (s * main + 0.17, max(k * INNER, k * (INNER - 0.09)), high), 0)
            box(iron, (INNER - 0.09, s * main - 0.17, low), (INNER, s * main + 0.17, high), 0)
    for x in (-1, 1):
        for y in (-1, 1):
            hub = Vector((x * main, y * main, z))
            for axis in ((1, 0, 0), (0, 1, 0)):
                step = Vector(axis) * 0.30
                timber(iron, hub - step - UP * 0.19, hub + step - UP * 0.19, 0.12, 0.025, caps=True)


def tier_floor(stone, trim, oak, iron):
    """Каменный настил яруса 2 с бортиком вокруг колодца. Полоса вдоль B открыта: под ней поднимается марш."""
    for x0, y0, x1, y1 in RING:
        box(stone, (x0, y0, -SLAB), (x1, y1, 0.0), 0, skip=())
    lip = [(-0.06, -SLAB), (0.0, -SLAB - 0.02), (0.09, -0.22), (0.09, 0.05), (0.05, 0.10), (-0.13, 0.10), (-0.15, 0.0)]
    for angle in (0.0, 90.0, 180.0, 270.0):
        a = math.radians(angle)
        beam(trim, -SHAFT - 0.05, SHAFT + 0.05, lip, turned_wall(-SHAFT * math.cos(a), -SHAFT * math.sin(a), angle), 0)
    under_beams(oak, iron, 0.0)


def rotten_floor(stone, oak, dark, iron):
    """Ветхий настил подмостей: отдельные доски со щелями, часть надломлена. Сквозь щели видна пропасть.
    Stone — пояс кладки за торцами досок: стены ярусов кончаются под настилом и начинаются над ним."""
    rng = random.Random(7)
    for side in SIDES:
        # Порожек в 5 см: из ниш пояс видно и сзади
        place = side_place(side, 0.0)
        rows = [[place(u, w, t) for t, w in ((-0.012, -SLAB - 0.05), (-0.012, 0.05), (-0.10, 0.05), (-0.10, -SLAB - 0.05))] for u in (-INNER - 0.05, INNER + 0.05)]
        middle = sum(rows[0] + rows[1], Vector()) / 8
        across = place(0, 0, 1) - place(0, 0, 0)
        grid(stone, rows, 0, lambda c, m=middle, t=across: t * (c - m).dot(t) / 0.04 + UP * (c.z - m.z) / (SLAB / 2 + 0.04), closed=True, smooth=False)
    for x0, y0, x1, y1 in RING:
        along_x = (x1 - x0) > (y1 - y0) * 1.05
        length, width = (x1 - x0, y1 - y0) if along_x else (y1 - y0, x1 - x0)
        count = round(width / 0.30)
        step = width / count
        for i in range(count):
            side = -width / 2 + step * (i + 0.5)
            a, b = -length / 2, length / 2
            cuts = [(a, b)]
            if length > 3.0 and rng.random() < 0.6:
                gap = rng.uniform(-length * 0.3, length * 0.3)
                cuts = [(a, gap - rng.uniform(0.02, 0.11)), (gap, b)]
            for p, q in cuts:
                tilt = rng.uniform(-0.012, 0.012)
                z = -0.045 + rng.uniform(-0.010, 0.0)
                middle = Vector(((x0 + x1) / 2, (y0 + y1) / 2, z))
                axis, cross = (Vector((1, 0, 0)), Vector((0, 1, 0))) if along_x else (Vector((0, 1, 0)), Vector((1, 0, 0)))
                board(oak if rng.random() < 0.62 else dark, middle + axis * p + cross * side + UP * tilt, middle + axis * q + cross * side - UP * tilt, step - rng.uniform(0.022, 0.075), 0.075)
    under_beams(oak, iron, 0.0)


def mitred(bm, half, section, place):
    """Сторона квадратного оклада: на углах рёбра сходятся под 45°. section — (вылет наружу, высота)."""
    rows = [[place(s * (half + t), w, -t) for t, w in section] for s in (-1, 1)]
    for (p, q), (r, u) in zip(zip(rows[0], rows[0][1:]), zip(rows[1], rows[1][1:])):
        middle = (p + q + r + u) / 4
        hub = place(0.0, 0.16, half * 0.0 + 0.47)
        add_face(bm, [p, r, u, q], middle - Vector((hub.x, hub.y, 0.10)), 0)


def ground_floor(stone, trim):
    """Плиты яруса 1 и каменный оклад колодца: внизу сходятся цепи противовесов."""
    box(stone, (-INNER, -INNER, -0.3), (INNER, INNER, 0.0), 0, skip=((0, 0, -1), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0)))
    # Оклад: ступень и бортик, внутри плиты на уровне пола — сюда рухнет колокол
    ring = [(-0.05, 0.0), (-0.05, 0.13), (-0.08, 0.16), (-0.30, 0.16), (-0.30, 0.29), (-0.33, 0.32), (-0.62, 0.32), (-0.65, 0.29), (-0.65, 0.0)]
    for angle in (0.0, 90.0, 180.0, 270.0):
        a = math.radians(angle)
        mitred(trim, SHAFT, ring, turned_wall(-SHAFT * math.cos(a), -SHAFT * math.sin(a), angle))


# ---------------------------------------------------------------- марши
def stone_steps(stone, trim, place, base, solid):
    """Каменный марш вдоль стены, замкнутое тело: проступь с валиком, подступёнок, оба бока и низ. place: u — по ходу, t — от стены внутрь зала.
    solid — кладка до пола, иначе снизу наклонная плита толщиной 0.4 м."""
    width, run, rise = INNER - STAIR, 2 * CORNER / STEPS, FLIGHT / STEPS
    front = place(0, 0, 1) - place(0, 0, 0)
    back = place(0, 0, 0) - place(1, 0, 0)
    across = lambda u0, w0, u1, w1: [place(u0, w0, 0), place(u1, w1, 0), place(u1, w1, width), place(u0, w0, width)]
    bottom = lambda i: 0.0 if solid else base + rise * i - 0.40
    for i in range(STEPS):
        u, w = -CORNER + run * i, base + rise * (i + 1)
        add_face(stone, across(u - 0.03, w, u + run, w), UP, 0)
        add_face(trim, across(u - 0.03, w, u - 0.03, w - 0.05), back, 0)
        add_face(trim, across(u - 0.03, w - 0.05, u, w - 0.05), DOWN, 0)
        add_face(trim, across(u, w - 0.05, u, w - rise), back, 0)
        add_face(stone, across(u, bottom(i), u + run, bottom(i + 1)), DOWN, 0)
        for t, out in ((0.0, -1), (width, 1)):
            add_face(stone, [place(u, bottom(i), t), place(u + run, bottom(i + 1), t), place(u + run, w, t), place(u, w, t)], front * out, 0)
            add_face(trim, [place(u - 0.03, w - 0.05, t), place(u, w - 0.05, t), place(u, w, t), place(u - 0.03, w, t)], front * out, 0)
    if not solid:
        add_face(stone, across(-CORNER, base - 0.40, -CORNER, base), back, 0)
    add_face(stone, across(CORNER, bottom(STEPS), CORNER, base + FLIGHT), -back, 0)


def stair_stone(stone, trim, rail):
    """Марши яруса 1: A — от пола до площадки в углу AB, B — от площадки до пола яруса 2."""
    a, b = side_place("A"), side_place("B")
    width = INNER - STAIR
    stone_steps(stone, trim, a, 0.0, True)
    stone_steps(stone, trim, b, FLIGHT, False)
    # Угловая площадка на глухом столпе с аркатурой
    box(stone, (-INNER, -INNER, 0.0), (-CORNER, -CORNER, FLIGHT), 0)
    for place in (turned_wall(-CORNER, -INNER + 1.0, 0.0), turned_wall(-INNER + 1.0, -CORNER, 90.0)):
        blind_lancet(trim, 0.0, 0.62, 0.35, 2.1, 0.85, place, 0.15, 0.10, trefoil=True)
        beam(trim, -1.0, 1.0, [(0.0, FLIGHT - 0.34), (0.06, FLIGHT - 0.22), (0.08, FLIGHT - 0.06), (0.05, FLIGHT), (0.0, FLIGHT)], place, 0)
    side = side_place("A", width)
    for i in range(4):
        u = 2.6 - 1.55 * i
        height = (u + CORNER) * SLOPE
        if height > 1.35:
            blind_lancet(trim, u, 0.52, 0.30, height - 0.85, 0.62, side, 0.13, 0.09)
    for name, base in (("A", 0.0), ("B", FLIGHT)):
        balustrade(rail, -CORNER, CORNER, sloped(side_place(name, width - 0.12), SLOPE, base + FLIGHT / 2))
    # Столбы: в них упираются торцы перил у начала марша, на углу площадки и наверху, где марш встречает ограду
    newel(rail, CORNER + 0.10, -3.82, 0.0, 0.19)
    newel(rail, -3.72, -3.72, FLIGHT, 0.28, 0.42)
    newel(rail, -3.70, CORNER + 0.10, TIER, 0.30, half_y=0.19)


def newel(stone, x, y, base, half, corbel=0.0, half_y=None):
    """Каменный столб балюстрады: база, стержень, навершие. corbel — на сколько он спускается ниже пола и там сходит на нет."""
    half_y = half_y or half
    foot = [(-half * 0.6, -corbel), (0.0, -corbel * 0.45)] if corbel else [(0.02, 0.0)]
    levels = foot + [(0.02, 0.20), (-0.02, 0.26), (-0.02, 0.88), (0.03, 0.95), (0.03, 1.08), (-half * 0.55, 1.24)]
    slab(stone, [(x - half, y - half_y), (x + half, y - half_y), (x + half, y + half_y), (x - half, y + half_y)], [(grow, base + w) for grow, w in levels], 0)


def rail_post(stone):
    """Угловой столб ограды колодца: закрывает стык двух балюстрад."""
    newel(stone, 0.0, 0.0, 0.0, 0.21)


def oak_steps(oak, iron, place, base, seed):
    """Дубовый марш: две косоуры, проступи, подступёнки, сплошная подшивка снизу и перила со стороны зала."""
    width, run, rise = INNER - STAIR, 2 * CORNER / STEPS, FLIGHT / STEPS
    rng = random.Random(seed)
    ramp = sloped(place, SLOPE, base + FLIGHT / 2)
    for t in (0.10, width - 0.10):
        timber(oak, ramp(-CORNER - 0.02, -0.22, t), ramp(CORNER + 0.02, -0.22, t), 0.14, 0.36)
    for i in range(STEPS):
        u, w = -CORNER + run * (i + 0.5), base + rise * (i + 1)
        board(oak, place(u - 0.01, w - 0.035 + rng.uniform(-0.006, 0), 0.0), place(u - 0.01, w - 0.035, width), run + 0.03 - rng.uniform(0, 0.03), 0.07)
        riser = u - run / 2 + 0.03
        board(oak, place(riser, w - 0.07 - (rise - 0.07) / 2, 0.0), place(riser, w - 0.07 - (rise - 0.07) / 2, width), rise - 0.05, 0.035, up=place(1, 0, 0) - place(0, 0, 0))
    # Подшивка: доски вдоль марша внахлёст, сквозь ступени снизу ничего не просвечивает
    for k in range(6):
        t, drop = width * (k + 0.5) / 6, -0.41 - 0.018 * (k % 2)
        joint = rng.uniform(-1.6, 1.6)
        for a, b in ((-CORNER, joint), (joint, CORNER)):
            board(oak, ramp(a, drop, t), ramp(b, drop, t), width / 6 + 0.02, 0.03)
    oak_rail(oak, iron, -CORNER + 0.1, CORNER - 0.1, sloped(place_at(place, width - 0.09), SLOPE, base + FLIGHT / 2), 0.97, seed)


def place_at(place, t0):
    return lambda u, w, t: place(u, w, t + t0)


def landing(oak, iron):
    """Дубовая площадка в углу AB на столбах с раскосами."""
    z = FLIGHT
    for i in range(7):
        y = -INNER + 2.0 / 7 * (i + 0.5)
        board(oak, (-INNER, y, z - 0.04), (-CORNER, y, z - 0.04), 0.27, 0.08)
    for x in (-INNER + 0.2, -CORNER - 0.15):
        timber(oak, (x, -INNER, z - 0.24), (x, -CORNER, z - 0.24), 0.24, 0.30)
    timber(oak, (-INNER, -CORNER - 0.13, z - 0.26), (-CORNER, -CORNER - 0.13, z - 0.26), 0.20, 0.30)
    post = Vector((-CORNER - 0.15, -CORNER - 0.13, 0.0))
    timber(oak, post, post + UP * (z - 0.40), 0.30, 0.30, up=(1, 0, 0))
    timber(oak, post + Vector((-0.02, 0, z - 1.5)), post + Vector((-1.15, 0, z - 0.42)), 0.16, 0.18)
    timber(oak, post + Vector((0, -0.02, z - 1.5)), post + Vector((0, -1.15, z - 0.42)), 0.16, 0.18)
    for h in (0.10, z - 1.55, z - 0.55):
        slab(iron, [(post.x - 0.165, post.y - 0.165), (post.x + 0.165, post.y - 0.165), (post.x + 0.165, post.y + 0.165), (post.x - 0.165, post.y + 0.165)], [(0, h), (0, h + 0.09)], 0)


def stair_oak_b(oak, iron):
    """Марш B с площадкой AB: на ярусе 2 он начинается в воздухе, пока трап поднят."""
    landing(oak, iron)
    oak_steps(oak, iron, side_place("B"), FLIGHT, 11)
    # Столб на внутреннем углу площадки: между перилами двух маршей не остаётся щели
    timber(oak, (-3.70, -3.70, FLIGHT), (-3.70, -3.70, FLIGHT + 1.16), 0.26, 0.26, up=(1, 0, 0))
    slab(iron, [(-3.835, -3.835), (-3.565, -3.835), (-3.565, -3.565), (-3.835, -3.565)], [(0, FLIGHT + 0.86), (0, FLIGHT + 0.95)], 0)


def stair_oak_a(oak, iron):
    oak_steps(oak, iron, side_place("A"), 0.0, 23)


# ---------------------------------------------------------------- перила и пропсы
def rail_stone(length):
    return lambda stone: balustrade(stone, -length / 2, length / 2, along_wall())


def rail_oak(length):
    return lambda oak, iron: oak_rail(oak, iron, -length / 2 + 0.06, length / 2 - 0.06, along_wall(), 0.97, int(length * 10))


def edge_beam(oak, iron):
    """Там, где перила сгнили: брус вдоль края высотой 0.4 м и обломки столбиков."""
    place = along_wall()
    timber(oak, place(-SHAFT, 0.20, 0), place(SHAFT, 0.20, 0), 0.26, 0.40)
    for u, h, lean in ((-1.95, 0.85, 0.03), (-0.62, 0.62, -0.05), (0.71, 0.56, 0.07), (1.95, 0.92, 0.0)):
        timber(oak, place(u, 0.0, 0.17), place(u + lean, h, 0.17), 0.11, 0.11, up=(1, 0, 0))
    for u in (-1.35, 0.05, 1.4):
        box_at(iron, place, u, 0.20, 0.0, (0.07, 0.42, 0.285))


def deck_threshold(oak, iron):
    """Порог проёма, которым звонарь выходит на настил: брус вдоль края колодца высотой 0.4 м в двух хомутах. Перешагнуть его может только высокий."""
    place = along_wall()
    timber(oak, place(-0.98, 0.20, 0), place(0.98, 0.20, 0), 0.24, 0.40)
    for u in (-0.72, 0.72):
        box_at(iron, place, u, 0.20, 0.0, (0.07, 0.42, 0.265))


def lumber(oak, dark, iron):
    """Штабель брёвен и досок у стены: за ним можно спрятаться. Высота 2.6 м, лицо в +X."""
    rng = random.Random(5)
    for level in range(9):
        z = 0.15 + level * 0.275
        for i in range(3 if level % 2 == 0 else 2):
            y = -0.95 + (0.95 if level % 2 == 0 else 1.9) * i
            if level % 2 == 0:
                timber(oak if rng.random() < 0.6 else dark, (0.06, y + rng.uniform(-0.06, 0.06), z), (0.98, y + rng.uniform(-0.06, 0.06), z), 0.30, 0.26)
        if level % 2 == 1:
            for x in (0.18, 0.52, 0.86):
                timber(oak if rng.random() < 0.6 else dark, (x + rng.uniform(-0.03, 0.03), -1.25 + rng.uniform(-0.12, 0.1), z), (x + rng.uniform(-0.03, 0.03), 1.25 + rng.uniform(-0.1, 0.12), z), 0.28, 0.27)
    for y, lean in ((-0.7, 0.10), (-0.35, -0.06), (0.25, 0.04), (0.8, -0.12)):
        board(dark, (1.32 + rng.uniform(0, 0.12), y, 0.0), (1.02, y + lean, 2.55 + rng.uniform(-0.3, 0.15)), 0.24, 0.05, up=(1, 0, 0.1))
    for x in (0.06, 1.0):
        sweep(iron, [Vector((x, -0.15, 0.03)), Vector((x + 0.02, 0.0, 1.3)), Vector((x, 0.12, 2.5))], rect(0.05, 0.012), Vector((1, 0, 0)))


def gate_leaf(sign):
    """Створка врат изнутри: дубовые доски, поперечины и кованые жиковины. Петля — в начале координат, лицо в +X."""
    def build(oak, iron):
        arch = Arch(GATE_HALF - 0.02, GATE_RISE, GATE_SPRING, 24, base=0.0)
        curve = arch.half_curve()
        top_at = lambda u: next((w0 + (w1 - w0) * (u - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(curve, curve[1:]) if u0 <= u <= u1), GATE_SPRING)
        width = GATE_HALF - 0.03
        place = lambda a, w, t: Vector((t, sign * -a, w))      # a — от петли к середине
        count = 6
        for i in range(count):
            a0, a1 = 0.02 + width * i / count, 0.02 + width * (i + 1) / count - 0.012
            tops = [top_at(-GATE_HALF + 0.02 + a) for a in (a0, a1)]
            for t, out in ((0.05, 1), (-0.05, -1)):
                add_face(oak, [place(a0, 0.03, t), place(a1, 0.03, t), place(a1, tops[1], t), place(a0, tops[0], t)], Vector((out, 0, 0)), 0)
            for a, dy in ((a0, sign), (a1, -sign)):
                h = tops[0] if a == a0 else tops[1]
                add_face(oak, [place(a, 0.03, 0.05), place(a, h, 0.05), place(a, h, -0.05), place(a, 0.03, -0.05)], Vector((0, dy, 0)), 0)
        for w in (0.55, 2.0, 3.3):
            timber(oak, place(0.04, w, 0.10), place(width - 0.06, w, 0.10), 0.10, 0.20)
        timber(oak, place(0.12, 0.66, 0.095), place(width - 0.14, 1.90, 0.095), 0.07, 0.17)
        timber(oak, place(0.12, 2.12, 0.095), place(width - 0.14, 3.20, 0.095), 0.07, 0.17)
        for w in (0.55, 2.0, 3.3, 4.4):
            reach = min(width - 0.12, 1.45 if w < 4 else 0.95)
            t = 0.165 if w < 4 else 0.065
            path = [place(-0.02, w, t), place(reach * 0.5, w, t), place(reach, w, t)]
            sweep(iron, path, rect(0.085, 0.022), Vector((1, 0, 0)), taper=0.55)
            for s in (-1, 1):
                curl = [place(reach - 0.10 + a, w + s * b, t) for a, b in ((0.0, 0.0), (0.09, 0.07), (0.10, 0.16), (0.02, 0.20), (-0.05, 0.15))]
                sweep(iron, curl, rect(0.032, 0.018), Vector((1, 0, 0)), taper=0.6)
            for a in (0.18, 0.55, 0.95):
                if a < reach - 0.1:
                    lathe(iron, Matrix.Translation(place(a, w, t + 0.008)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.030, 0.0), (0.024, 0.016), (0.008, 0.026)], 6)
        if sign > 0:
            hoop(iron, Matrix.Translation(place(width - 0.22, 1.28, 0.10)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.085 + 0.013 * math.cos(b), 0.013 * math.sin(b)) for b in (math.tau * k / 6 for k in range(6))], 12)
    return build


# ---------------------------------------------------------------- звонница
OPEN_HALF, OPEN_SILL, OPEN_SPRING, OPEN_RISE = 1.2, 1.1, 5.0, 2.4
CROWN_AT = TOP


def lining(trim, arch, view, scale=1.0):
    """Тыл профилей сквозного проёма: с другой стороны стены за откосом виден камень, а не изнанка тяг."""
    back = [(0.0, -0.18), (0.17, -0.105), (0.30, 0.0)]
    moulding(trim, arch, [(o * scale, t) for o, t in back], view, 0, (0, 0.4, -1))
    moulding(trim, arch, [(o * scale, -BELFRY_WALL - t) for o, t in back], view, 0, (0, 0.4, 1))


def bell_opening(stone, trim, tracery, oak, place, u, seed, half=OPEN_HALF):
    """Проём звонницы: откосы, средник с розеткой и обломанные жалюзи. Сквозь него видно небо и крышу."""
    rng = random.Random(seed)
    arch = Arch(half, OPEN_RISE * half / OPEN_HALF, OPEN_SPRING, 8, base=OPEN_SILL)
    view = lambda a, w, t: place(u + a, w, t)
    for face, profile in ((0.0, WALL_MOULD), (-BELFRY_WALL, [(o, -BELFRY_WALL - t) for o, t in WALL_MOULD])):
        moulding(trim, arch, profile, view, 0, (0, -1, 0.5 if face == 0.0 else -0.5))
    lining(trim, arch, view)
    reveal(stone, arch, view, -BELFRY_WALL + 0.18, -0.18)
    # Отливы с обеих сторон, между ними подоконник во всю толщу стены
    for out, t0 in ((1, 0.0), (-1, -BELFRY_WALL)):
        sill = [(-0.30, 0.09), (0.10, 0.01), (0.10, -0.08), (0.02, -0.18), (-0.30, -0.18)]
        slope = lambda a, w, t, k=out, base=t0: view(a, w, base + k * t)
        beam(trim, -half - 0.36, half + 0.36, [(t, OPEN_SILL + w) for t, w in sill], slope, 0)
    add_face(stone, [view(a, OPEN_SILL + 0.0905, t) for a, t in ((-half, -BELFRY_WALL + 0.295), (half, -BELFRY_WALL + 0.295), (half, -0.295), (-half, -0.295))], UP, 0)
    t0, t1 = -0.86, -0.54
    middle = (t0 + t1) / 2
    for sign in (1, -1):
        b = middle + (t1 - middle)
        view = lambda a, w, t, k=sign: place(u + a, w, middle + (t - middle) * k)
        bar(tracery, [(0, OPEN_SILL), (0, OPEN_SPRING - 0.1)], 0.17, middle, b, view, 0)
        for s in (-1, 1):
            light = Arch(half / 2, half * 0.75, OPEN_SPRING - 0.1, 5)
            bar(tracery, [(s * half / 2 + p, w) for p, w in light.curve(-0.03)], 0.13, middle, b, view, 0)
        rose = (0.0, OPEN_SPRING + arch_rise(half) * 0.44)
        bar(tracery, circle_path(rose, half * 0.34, 14), 0.13, middle, b, view, 0, closed=True)
        bar(tracery, foil_path(rose, half * 0.16, half * 0.14, [0, 90, 180, 270], 3), 0.07, middle, b, view, 0, closed=True)
    view = lambda a, w, t: place(u + a, w, t)
    # Жалюзи: в каждом свету дубовая коробка из двух стоек и порога, доски врезаны в стойки. Половина выбита ветром, обломки держатся за откос
    for s in (-1, 1):
        for a, thick in ((0.115, 0.07), (half - 0.02, 0.10)):
            timber(oak, view(s * a, OPEN_SILL - 0.02, middle), view(s * a, OPEN_SPRING + 0.05, middle), thick, 0.36, up=place(0, 0, 1) - place(0, 0, 0))
        timber(oak, view(s * 0.09, OPEN_SILL + 0.05, middle), view(s * (half + 0.03), OPEN_SILL + 0.05, middle), 0.36, 0.08)
        for k in range(6):
            if rng.random() < 0.52:
                continue
            w, sag = 1.9 + k * 0.56, rng.choice((0.0, 0.0, 0.0, 0.22, -0.18))
            inner = 0.11 if rng.random() >= 0.3 else half * 0.48
            board(oak, view(s * (half + 0.02), w, middle), view(s * inner, w + sag, middle), 0.42, 0.045, up=place(0, 0.80, 0.60) - place(0, 0, 0))
    return (u, arch, 0.30)


def arch_rise(half):
    return OPEN_RISE * half / OPEN_HALF


def belfry_shell(stone, trim, openings):
    """Обе стороны стены звонницы, карнизы и верхняя аркатура."""
    place = along_wall()
    back = lambda u, w, t: place(u, w, -BELFRY_WALL - t)
    pierced_panel(stone, -INNER, INNER, 0, TOP, openings, place)
    pierced_panel(stone, -INNER, INNER, 0, TOP, openings, place, t=-BELFRY_WALL, back=True)
    string_course(trim, -INNER, INNER, 0.62 if len(openings) == 2 else 7.9, place)
    string_course(trim, -INNER, INNER, 8.55, back)
    string_course(trim, -INNER, INNER, 0.55 if len(openings) == 2 else 8.0, back)
    count = 9
    for i in range(count):
        u = -INNER + 2 * INNER / count * (i + 0.5)
        blind_lancet(trim, u, 0.40, 8.95, 9.35, 0.42, back, 0.12, 0.10, steps=4)


def belfry_wall(stone, trim, tracery, oak):
    place = along_wall()
    belfry_shell(stone, trim, [bell_opening(stone, trim, tracery, oak, place, u, seed) for u, seed in ((-2.45, 3), (2.45, 8))])
    for u in (-4.95, 0.0, 4.95):
        shaft(trim, 0.03, u, 0.0, [(0.0, 0.0), (0.17, 0.0), (0.17, 0.24), (0.10, 0.34), (0.10, 6.2)] + capital(0.10, 6.2, 0.36, 0.08), 0, 5, 190.0)


ROOF_DOOR = (4.3, 0.70, 2.05, 1.05)   # ось вдоль стены C, полуширина, пята и подъём


def belfry_wall_door(stone, trim, tracery, oak):
    """Восточная стена C: два проёма на крышу и дверь на свинцовый желоб."""
    place = along_wall()
    openings = [bell_opening(stone, trim, tracery, oak, place, u, seed) for u, seed in ((-2.95, 14), (0.95, 21))]
    center, half, spring, rise = ROOF_DOOR
    arch = Arch(half, rise, spring, 6, base=0.0)
    view = lambda a, w, t: place(center + a, w, t)
    moulding(trim, arch, [(o * 0.9, t) for o, t in WALL_MOULD], view, 0, (0, -1, 0.5))
    moulding(trim, arch, [(o * 0.9, -BELFRY_WALL - t) for o, t in WALL_MOULD], view, 0, (0, -1, -0.5))
    lining(trim, arch, view, 0.9)
    reveal(stone, arch, view, -BELFRY_WALL + 0.18, -0.18)
    add_face(stone, [view(a, 0.0, t) for a, t in ((-half - 0.27, -BELFRY_WALL), (half + 0.27, -BELFRY_WALL), (half + 0.27, 0.0), (-half - 0.27, 0.0))], UP, 0)
    belfry_shell(stone, trim, openings + [(center, arch, 0.27)])


def pinnacle(trim, tracery, x, y, z, size, height):
    """Пинакль: квадратная башенка со щипцами, гранёный шатёр с краббами и крестоцвет."""
    s = size / 2
    square = lambda r: [(x - r, y - r), (x + r, y - r), (x + r, y + r), (x - r, y + r)]
    body = height * 0.42
    slab(trim, square(s), [(0.06, z), (0.06, z + 0.12), (0.0, z + 0.20), (0.0, z + body)], 0)
    slab(trim, square(s), [(0.0, z + body - 0.10), (0.08, z + body - 0.02), (0.08, z + body + 0.05), (0.0, z + body + 0.10)], 0)
    for angle in (0, 90, 180, 270):
        a = math.radians(angle)
        side = turned_wall(x + s * math.cos(a), y + s * math.sin(a), angle)
        blind_lancet(tracery, 0.0, s * 0.55, z + body * 0.24, z + body * 0.62, s * 0.8, side, s * 0.22, s * 0.16, steps=4)
        # Щипец со своей двускатной кровлей, уходящей в шатёр: замкнутый клин
        peak = z + body + size * 0.85
        left, right, top, end = side(-s, z + body, s * 0.18), side(s, z + body, s * 0.18), side(0, peak, s * 0.18), side(0, peak, -s)
        middle = (left + right + top + end) / 4
        for corners in ((left, right, top), (left, top, end), (right, top, end), (left, right, end)):
            add_face(trim, corners, sum(corners, Vector()) / 3 - middle, 0)
        bar(tracery, [(-s, z + body), (0, peak), (s, z + body)], s * 0.22, s * 0.10, s * 0.34, side, 0, back=True)
    ring = lambda r, h: [Vector((x + r * math.cos(math.tau * (k + 0.5) / 8), y + r * math.sin(math.tau * (k + 0.5) / 8), h)) for k in range(8)]
    tip = z + height
    grid(trim, [ring(s * 0.92, z + body + 0.05), ring(s * 0.05, tip - height * 0.05)], 0, lambda c: Vector((c.x - x, c.y - y, 0.1)), closed=True, smooth=False)
    # Краббы по рёбрам и крестоцвет
    for k in range(0, 8, 2):
        a = math.tau * (k + 0.5) / 8
        for j in range(1, 5):
            f = j / 5.4
            r, h = s * (0.92 - 0.87 * f), z + body + 0.05 + (height * 0.95 - body) * f
            out = Vector((math.cos(a), math.sin(a), 0))
            p = Vector((x, y, h)) + out * r
            size_k = s * 0.24 * (1 - f * 0.5)
            quad = [p - UP * size_k * 0.7, p + out * size_k * 1.2 + UP * size_k * 0.2, p + out * size_k * 0.7 + UP * size_k * 1.2, p + UP * size_k * 0.8]
            crocket(tracery, quad, size_k * 0.25, 0.4)
    lathe(tracery, Matrix.Translation((x, y, tip - height * 0.06)), [(s * 0.10, 0.0), (s * 0.30, height * 0.012), (s * 0.12, height * 0.03), (s * 0.24, height * 0.045), (s * 0.02, height * 0.075)], 6, smooth=False)


def belfry_corner(stone, trim, tracery):
    """Угол звонницы: внутри пучок тяг, снаружи диагональный контрфорс в три уступа. Угол зала — в начале координат, зал в сторону +X +Y."""
    w = BELFRY_WALL
    box(stone, (-w, -w, 0.0), (0.0, 0.0, TOP), 0, skip=((1, 0, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1)))
    for x, y, radius, facing in ((0.15, 0.15, 0.15, 45.0), (0.38, 0.06, 0.08, 90.0), (0.06, 0.38, 0.08, 0.0)):
        shaft(trim, x, y, facing, [(radius + 0.08, 0.0), (radius + 0.08, 0.24), (radius + 0.03, 0.31), (radius, 0.40)] + capital(radius, 8.3, 0.46, 0.11), 0, 7, 300.0)
    for direction in (0, 1):
        for depth, z0, z1 in ((0.95, -2.0, 3.2), (0.65, 3.2, 6.6), (0.35, 6.6, 9.2)):
            low, high = (-w - 0.08, -w - depth), (-w + 0.92, -w)
            if direction:
                low, high = low[::-1], high[::-1]
            box(stone, (*low, z0), (*high, z1), 0, skip=((0, 0, -1),))
            # Скат уступа
            a = [Vector((low[0] - 0.05, low[1] - 0.05, z1)), Vector((high[0] + (0 if direction else 0.05), low[1] - 0.05, z1)), Vector((high[0] + (0 if direction else 0.05), high[1] + (0.05 if direction else 0), z1)), Vector((low[0] - 0.05, high[1] + (0.05 if direction else 0), z1))]
            rise = [0.0, 0.0, 0.38, 0.38] if not direction else [0.0, 0.38, 0.38, 0.0]
            top = [p + UP * (0.07 + r) for p, r in zip(a, rise)]
            add_face(trim, top, UP + (Vector((0, -1, 0)) if not direction else Vector((-1, 0, 0))), 0)
            center = sum(a, Vector()) / 4
            for i in range(4):
                j = (i + 1) % 4
                add_face(trim, [a[i] - UP * 0.08, a[j] - UP * 0.08, top[j], top[i]], (a[i] + a[j]) / 2 - center, 0)
            add_face(trim, [p - UP * 0.08 for p in a], DOWN, 0)
        face = turned_wall(-w + 0.42, -w - 0.95, 270.0) if not direction else turned_wall(-w - 0.95, -w + 0.42, 180.0)
        blind_lancet(trim, 0.0, 0.30, 0.6, 2.2, 0.55, face, 0.11, 0.09, trefoil=True)


def tower_crown(stone, trim, tracery):
    """Плоский верх башни: карниз, ажурный парапет и угловые пинакли. Своего шпиля у колокольни нет."""
    r = INNER + BELFRY_WALL
    slab(trim, [(-r, -r), (r, -r), (r, r), (-r, r)], [(0.0, -0.35), (0.12, -0.22), (0.12, -0.12), (0.30, 0.02), (0.34, 0.10), (0.34, 0.24), (0.10, 0.34)], 0)
    for angle in (0, 90, 180, 270):
        a = math.radians(angle)
        side = turned_wall((r + 0.05) * math.cos(a), (r + 0.05) * math.sin(a), angle)
        rail = lambda u, w, t, s=side: s(u, 0.30 + w * 1.35, t)
        balustrade(tracery, -r + 0.7, r - 0.7, rail, 0, step=0.92)
        pinnacle(trim, tracery, *(side(0, 0, 0).xy), 0.30, 0.55, 3.4)
    for x in (-1, 1):
        for y in (-1, 1):
            pinnacle(trim, tracery, x * (r - 0.05), y * (r - 0.05), 0.0, 1.45, 7.2)
            for dx, dy in ((1, 0), (0, 1)):
                pinnacle(trim, tracery, x * (r + 0.05 - dx * 1.25), y * (r + 0.05 - dy * 1.25), 0.25, 0.42, 3.0)


def belfry_roof(oak, dark, iron):
    """Потолок звонницы: дубовые фермы и настил под плоской кровлей. Начало — пол звонницы."""
    z = TOP - 0.75
    for x in (-3.6, -1.2, 1.2, 3.6):
        timber(oak, (x, -INNER, z), (x, INNER, z), 0.30, 0.36)
        for s in (-1, 1):
            timber(oak, (x, s * INNER, z - 1.7), (x, s * (INNER - 1.9), z - 0.14), 0.20, 0.22)
    for i in range(12):
        y = -INNER + 2 * INNER / 12 * (i + 0.5)
        board(dark if i % 3 else oak, (-INNER, y, z + 0.24), (INNER, y, z + 0.24), 0.86, 0.06)
    # Чёрный пол над досками: сквозь их щели снизу не видно неба
    add_face(dark, [Vector((x, y, z + 0.30)) for x, y in ((-INNER, -INNER), (INNER, -INNER), (INNER, INNER), (-INNER, INNER))], DOWN, 0)
    for y in (-2.3, 2.3):
        timber(oak, (-INNER, y, z - 0.30), (INNER, y, z - 0.30), 0.26, 0.28)
    for x in (-3.6, -1.2, 1.2, 3.6):
        for y in (-2.3, 2.3):
            timber(iron, (x - 0.2, y, z - 0.45), (x + 0.2, y, z - 0.45), 0.31, 0.025)


# ---------------------------------------------------------------- рама и ярмо колокола
AXIS_Z = 4.15           # ось качания над полом звонницы
POST = 2.19
POST_NORTH = 1.84       # северная ферма сдвинута к колодцу: между перилами и полосой марша проходит игрок


PIN_Z = AXIS_Z - 1.52   # штифт проходит сквозь серьгу под ободом маховика


def frame_x(side):
    return POST if side > 0 else -POST_NORTH


def bell_frame(oak, iron):
    """Дубовая рама над колодцем: четыре столба, обвязка, раскосы крест-накрест и подшипники ярма на западной и восточной фермах."""
    for x in (-1, 1):
        for y in (-1, 1):
            timber(oak, (frame_x(x), y * POST, 0.0), (frame_x(x), y * POST, 6.3), 0.36, 0.36, up=(1, 0, 0))
            for h in (0.06, 2.2, AXIS_Z - 0.55, 6.0):
                c = (frame_x(x), y * POST)
                slab(iron, [(c[0] - 0.19, c[1] - 0.19), (c[0] + 0.19, c[1] - 0.19), (c[0] + 0.19, c[1] + 0.19), (c[0] - 0.19, c[1] + 0.19)], [(0, h), (0, h + 0.10)], 0)
        # Фермы вдоль оси Y несут подшипники
        timber(oak, (frame_x(x), -POST - 0.25, AXIS_Z - 0.42), (frame_x(x), POST + 0.25, AXIS_Z - 0.42), 0.34, 0.40)
        for s in (-1, 1):
            timber(oak, (frame_x(x), s * (POST - 0.12), 1.35), (frame_x(x), s * 0.25, AXIS_Z - 0.60), 0.20, 0.24)
            timber(oak, (frame_x(s) - s * 0.12, x * POST, 4.75), (s * 0.55, x * POST, 6.05), 0.18, 0.22)
        timber(oak, (-POST_NORTH - 0.25, x * POST, 6.12), (POST + 0.25, x * POST, 6.12), 0.32, 0.38)
        timber(oak, (frame_x(x), -POST - 0.25, 6.12), (frame_x(x), POST + 0.25, 6.12), 0.32, 0.38)
        if x > 0:
            # Ригель под маховиком: на нём проушина главного штифта, до неё достают топором с настила
            timber(oak, (frame_x(x), -POST, PIN_Z - 0.61), (frame_x(x), POST, PIN_Z - 0.61), 0.30, 0.30)
        # Подшипник: чугунная подушка со щеками и болтами
        slab(iron, [(frame_x(x) - 0.21, -0.32), (frame_x(x) + 0.21, -0.32), (frame_x(x) + 0.21, 0.32), (frame_x(x) - 0.21, 0.32)], [(0.0, AXIS_Z - 0.23), (0.0, AXIS_Z - 0.10), (-0.06, AXIS_Z - 0.05)], 0)
        for y in (-0.17, 0.17):
            box(iron, (frame_x(x) - 0.13, y - 0.05, AXIS_Z - 0.12), (frame_x(x) + 0.13, y + 0.05, AXIS_Z + 0.13))
        hoop(iron, Matrix.Translation((frame_x(x) - 0.09, 0, AXIS_Z)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.10, 0.0), (0.16, 0.0), (0.16, 0.18), (0.10, 0.18)], 10)


def headstock(oak, iron):
    """Дубовая балка-хомут колокола: ось качания в начале координат, вдоль X. Скобы обнимают корону колокола."""
    timber(oak, (-1.42, 0, 0.02), (1.72, 0, 0.02), 0.52, 0.56, chamfer=0.12)
    timber(oak, (-1.18, 0, 0.44), (1.18, 0, 0.44), 0.42, 0.34, chamfer=0.16)
    for s in (-1, 1):
        lathe(iron, Matrix.Translation((1.70 if s > 0 else -1.40, 0, 0)) @ Matrix.Rotation(math.radians(90 * s), 4, "Y"), [(0.30, 0.0), (0.30, 0.06), (0.13, 0.09), (0.095, 0.14), (0.095, 0.66), (0.05, 0.69)], 10)
    for x in (-0.52, -0.18, 0.18, 0.52):
        # Кованая скоба: по бокам балки вниз, крюк под корону
        loop = [Vector((x, y, z)) for y, z in ((0.10, -0.92), (0.24, -0.80), (0.30, -0.50), (0.30, 0.40), (0.23, 0.63), (0.0, 0.66), (-0.23, 0.63), (-0.30, 0.40), (-0.30, -0.50), (-0.24, -0.80), (-0.10, -0.92))]
        sweep(iron, loop, rect(0.032, 0.10), Vector((1, 0, 0)))
    for x in (-1.25, 1.25):
        sweep(iron, [Vector((x, y, z)) for y, z in ((0.275, -0.275), (0.275, 0.315), (-0.275, 0.315), (-0.275, -0.275))], rect(0.025, 0.12), Vector((1, 0, 0)), closed=True)


def flywheel(oak, iron):
    """Маховик колокола: дубовый обод с желобом под верёвку, восемь спиц и ступица. Ось вдоль X, начало — в центре."""
    turn = Matrix.Rotation(math.radians(90), 4, "Y")
    R = 1.42
    hoop(oak, Matrix.Translation((-0.09, 0, 0)) @ turn, [(R - 0.17, 0.0), (R, 0.0), (R - 0.06, 0.06), (R - 0.06, 0.12), (R, 0.18), (R - 0.17, 0.18)], 32, smooth=False)
    for k in range(8):
        a = math.tau * k / 8
        d = Vector((0, math.cos(a), math.sin(a)))
        timber(oak, d * 0.16, d * (R - 0.12), 0.10, 0.12, up=(1, 0, 0))
        joint = d * (R - 0.10)
        side = Vector((0, -d.z, d.y))
        timber(iron, joint - side * 0.16 + Vector((0.10, 0, 0)), joint + side * 0.16 + Vector((0.10, 0, 0)), 0.09, 0.02, up=(1, 0, 0))
    # Серьга с прорезью под ободом: в ней ходит штифт, колокол качается в пределах прорези
    low = PIN_Z - AXIS_Z
    box(iron, (-0.05, -0.19, low + 0.07), (0.04, 0.19, low + 0.17))
    box(iron, (-0.05, -0.19, low - 0.15), (0.04, 0.19, low - 0.07))
    for s in (-1, 1):
        box(iron, (-0.05, min(s * 0.12, s * 0.19), low - 0.07), (0.04, max(s * 0.12, s * 0.19), low + 0.07))
        timber(iron, (0.045, s * 0.15, low + 0.10), (0.045, s * 0.20, low + 0.36), 0.05, 0.02, up=(1, 0, 0))
    lathe(iron, Matrix.Translation((-0.17, 0, 0)) @ turn, [(0.13, 0.0), (0.24, 0.02), (0.24, 0.10), (0.20, 0.13), (0.20, 0.21), (0.24, 0.24), (0.24, 0.32), (0.13, 0.34)], 12)


def lock_pin(iron, steel):
    """Фиксирующий штифт колокола: клиновой стержень с кольцом. В Фазе 5Б его выбивают топором. Начало — у входа в проушину, острие в -X."""
    turn = Matrix.Rotation(math.radians(-90), 4, "Y")
    lathe(steel, turn, [(0.055, -0.10), (0.055, 0.30), (0.042, 0.52), (0.012, 0.60)], 8, smooth=False)
    lathe(iron, turn, [(0.085, -0.17), (0.100, -0.15), (0.100, -0.09), (0.060, -0.07)], 8, smooth=False)
    hoop(iron, Matrix.Translation((0.27, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "X"), [(0.105 + 0.016 * math.cos(b), 0.016 * math.sin(b)) for b in (math.tau * k / 6 for k in range(6))], 14)


def lock_bracket(iron):
    """Проушина штифта на раме: две щеки с отверстием и упор маховика. Начало — ось штифта, рама в -Y."""
    for x in (-0.16, -0.36):
        hoop(iron, Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.062, 0.0), (0.135, 0.0), (0.135, 0.07), (0.062, 0.07)], 10, smooth=False)
        box(iron, (x, -0.42, -0.09), (x + 0.07, -0.10, 0.09))
    box(iron, (-0.42, -0.46, -0.16), (-0.04, -0.40, 0.16))


def counterweight(stone, iron):
    """Каменный противовес в кованой клети: узкий и высокий, чтобы на ветру не доставал до перил колодца. Начало — в проушине наверху."""
    h, cage = 0.27, 0.30
    slab(stone, [(-h, -h), (h, -h), (h, h), (-h, h)], [(-0.07, -2.45), (0.0, -2.36), (0.0, -0.58), (-0.08, -0.46)], 0)
    for z in (-2.24, -1.46, -0.72):
        r = h + 0.012
        slab(iron, [(-r, -r), (r, -r), (r, r), (-r, r)], [(0.0, z), (0.015, z + 0.02), (0.015, z + 0.10), (0.0, z + 0.12)], 0)
    for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        out = Vector((x, y, 0))
        path = [out * 0.02 + UP * -0.14, out * 0.17 + UP * -0.34, out * cage + UP * -0.54, out * cage + UP * -2.38, out * 0.18 + UP * -2.50]
        sweep(iron, path, rect(0.028, 0.09), Vector((-y, x, 0)))
    hoop(iron, Matrix.Translation((0, 0, -0.06)) @ Matrix.Rotation(math.radians(90), 4, "X"), [(0.085 + 0.024 * math.cos(b), 0.024 * math.sin(b)) for b in (math.tau * k / 6 for k in range(6))], 12)
    lathe(iron, Matrix.Translation((0, 0, -0.30)), [(0.05, 0.0), (0.09, 0.04), (0.09, 0.10), (0.04, 0.15)], 8)


def roof_door(oak, iron):
    """Дверь со звонницы на свинцовую крышу: одна створка."""
    door_leaf(oak, iron, *ROOF_DOOR[1:])


def door_leaf(oak, iron, half, spring, rise, low=0.45, high=1.75):
    """Дощатая створка в кованых полосах. Петля — в начале координат, полотно вдоль +Y, лицо в +X. low и high — высоты поперечин."""
    curve = Arch(half - 0.02, rise, spring, 24, base=0.0).curve()
    width = 2 * half - 0.04
    top_at = lambda a: next((w0 + (w1 - w0) * (a - half - u0) / (u1 - u0) for (u0, w0), (u1, w1) in zip(curve[1:], curve[2:]) if u0 <= a - half <= u1 and u1 > u0), spring)
    place = lambda a, w, t: Vector((t, a, w))
    for i in range(5):
        a0, a1 = 0.02 + width * i / 5, 0.02 + width * (i + 1) / 5 + (0.002 if i < 4 else 0.0)
        # Доска — замкнутый брусок. Соседние заходят друг в друга на 2 мм: щели нет, шов рисуют снятые фаски
        edge = [(a0, 0.030), (a0 + 0.012, 0.04), ((a0 + a1) / 2, 0.04), (a1 - 0.012, 0.04), (a1, 0.030)]
        ring = [(a, t) for a, t in edge] + [(a, -t) for a, t in edge[::-1]]
        center = place((a0 + a1) / 2, 0.0, 0.0)
        rows = [[place(a, 0.02, t) for a, t in ring], [place(a, top_at(a), t) for a, t in ring]]
        grid(oak, rows, 0, lambda c, m=center: Vector((c.x * 8.0, c.y - m.y, 0.0)), closed=True, smooth=False)
        for (a, t), (b, r) in zip(edge, edge[1:]):
            for heights, out in (((top_at(a), top_at(b)), UP), ((0.02, 0.02), DOWN)):
                add_face(oak, [place(a, heights[0], t), place(b, heights[1], r), place(b, heights[1], -r), place(a, heights[0], -t)], out, 0)
    for t in (0.075, -0.075):
        for w in (low, high):
            timber(oak, place(0.06, w, t), place(width - 0.02, w, t), 0.07, 0.17)
        timber(oak, place(0.12, low + 0.10, t), place(width - 0.08, high - 0.09, t), 0.06, 0.14)
        for w in (low, high):
            sweep(iron, [place(-0.01, w, t * 1.65), place(width * 0.45, w, t * 1.65), place(width * 0.86, w, t * 1.65)], rect(0.07, 0.018), Vector((1, 0, 0)), taper=0.5)
        hoop(iron, Matrix.Translation(place(width - 0.16, 1.12, t * 1.25)) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(0.07 + 0.011 * math.cos(b), 0.011 * math.sin(b)) for b in (math.tau * k / 6 for k in range(6))], 12)


def bell_rope(rope):
    """Верёвка звонаря: привязана к языку колокола и кончается под губой, у рук звонаря: узел и растрёпанный конец. Начало — у языка."""
    rng = random.Random(3)
    points = [Vector((0.012 * math.sin(k * 0.9), 0.010 * math.sin(k * 0.7 + 1), -0.31 * k)) for k in range(3)]
    sweep(rope, points, circle(0.026, 6), Vector((0.3, 1, 0)).normalized(), smooth=True)
    end = points[-1]
    lathe(rope, Matrix.Translation(end), [(0.024, -0.05), (0.052, -0.01), (0.052, 0.05), (0.024, 0.09)], 6)
    for k in range(6):
        a = math.tau * k / 6
        sweep(rope, [end + UP * 0.03, end + Vector((0.03 * math.cos(a), 0.03 * math.sin(a), -0.10)), end + Vector((0.07 * math.cos(a), 0.07 * math.sin(a), -0.17 - rng.uniform(0, 0.12)))], circle(0.010, 3), Vector((0, 1, 0)), taper=0.4)


def rope_coil(rope):
    """Бухта срезанной верёвки у ног Предшественника: он забрал её наверх, чтобы никто больше не звонил."""
    rng = random.Random(8)
    points = []
    for k in range(112):
        a = math.tau * k / 22
        r = 0.27 - 0.055 * (k / 22 % 3) + rng.uniform(-0.006, 0.006)
        points.append(Vector((r * math.cos(a), r * math.sin(a), 0.028 + 0.020 * (k / 22) + rng.uniform(0, 0.004))))
    points += [Vector((0.42, -0.10, 0.03)), Vector((0.62, 0.02, 0.028)), Vector((0.80, -0.06, 0.028))]
    sweep(rope, points, circle(0.027, 6), UP, smooth=True)


def note(paper, ink, iron):
    """Лист с предупреждением: край завернулся, приколот к доске гвоздём. Лежит лицом вверх, низ листа — к -Y."""
    w, h = 0.17, 0.25
    lift = lambda u, v: 0.006 + 0.05 * max(0.0, v / h - 0.62) ** 2 * 4 + 0.012 * max(0.0, abs(u) / (w / 2) - 0.6)
    point = lambda u, v, up=0.0: Vector((u, v - h / 2, lift(u, v) + up))
    us, vs = [w * (i / 6 - 0.5) for i in range(7)], [h * j / 8 for j in range(9)]
    grid(paper, [[point(u, v) for u in us] for v in vs], 0, lambda c: UP, closed=False, smooth=True)
    rng = random.Random(4)
    for row in range(8):
        v, u = h * (0.86 - 0.095 * row), -w * 0.40
        while u < w * (0.36 if row < 7 else 0.05):
            step = rng.uniform(0.012, 0.03)
            end = min(u + step, w * 0.42)
            a, b = point(u, v, 0.002), point(end, v + rng.uniform(-0.002, 0.002), 0.002)
            add_face(ink, [a, b, b + Vector((0, 0.007, 0)), a + Vector((0, 0.007, 0))], UP, 0)
            u = end + 0.007
    lathe(iron, Matrix.Translation((0, h * 0.42, 0.0)), [(0.004, 0.0), (0.004, 0.022), (0.011, 0.024), (0.006, 0.032)], 6)


forge.clear()
M = plan.materials()
DARK = forge.material("OakDark", 0.3)
WALLS = {"Stone": [M["STONE"], M["SHADE"]], "Trim": [M["TRIM"], M["SHADE"]], "Tracery": [M["TRACERY"]], "Glass": [M["GLASS"]], "Lead": [M["TRIM"], M["SHADE"], M["LEAD"]]}
HIDING = {**WALLS, "Niche": [M["STONE"], M["SHADE"]]}
OAK = {"Oak": [M["OAK"]], "Iron": [M["IRON"]]}
OAKS = {"Oak": [M["OAK"]], "OakDark": [DARK], "Iron": [M["IRON"]]}
STONES = {"Stone": [M["STONE"]], "Trim": [M["TRIM"], M["SHADE"]]}
BELFRY = {"Stone": [M["STONE"], M["SHADE"]], "Trim": [M["TRIM"], M["SHADE"]], "Tracery": [M["TRACERY"]], "Louvres": [M["OAK"]]}
MODULES = {
    "act4_wall_plain": (wall_plain, WALLS),
    "act4_wall_flight": (wall_flight, WALLS),
    "act4_wall_niche": (wall_niche, HIDING),
    "act4_wall_niche_side": (wall_niche_side, HIDING),
    "act4_wall_gate": (wall_gate, HIDING),
    "act4_corner": (corner, {"Stone": [M["TRIM"]], "Trim": [M["TRIM"]]}),
    "act4_ground_floor": (ground_floor, {"Stone": [M["STONE"]], "Trim": [M["TRIM"]]}),
    "act4_tier_floor": (tier_floor, {"Stone": [M["STONE"]], "Trim": [M["TRIM"]], **OAK}),
    "act4_tier_floor_rotten": (rotten_floor, {"Stone": [M["STONE"]], **OAKS}),
    "act4_stair_stone": (stair_stone, {**STONES, "Rail": [M["TRIM"]]}),
    "act4_stair_oak_a": (stair_oak_a, OAK),
    "act4_stair_oak_b": (stair_oak_b, OAK),
    "act4_rail_stone_4": (rail_stone(4.0), {"Rail": [M["TRIM"]]}),
    "act4_rail_stone_7": (rail_stone(7.0), {"Rail": [M["TRIM"]]}),
    "act4_rail_stone_2": (rail_stone(1.8), {"Rail": [M["TRIM"]]}),
    "act4_rail_post": (rail_post, {"Rail": [M["TRIM"]]}),
    "act4_rail_oak_4": (rail_oak(4.0), OAK),
    "act4_rail_oak_7": (rail_oak(7.0), OAK),
    "act4_rail_oak_2": (rail_oak(1.8), OAK),
    "act4_edge_beam": (edge_beam, OAK),
    "act4_deck_threshold": (deck_threshold, OAK),
    "act4_lumber": (lumber, OAKS),
    "act4_gate_leaf_l": (gate_leaf(1), OAK),
    "act4_gate_leaf_r": (gate_leaf(-1), OAK),
    "act4_belfry_wall": (belfry_wall, BELFRY),
    "act4_belfry_wall_door": (belfry_wall_door, BELFRY),
    "act4_belfry_corner": (belfry_corner, {**STONES, "Tracery": [M["TRACERY"]]}),
    "act4_belfry_roof": (belfry_roof, OAKS),
    "act4_tower_crown": (tower_crown, {**STONES, "Tracery": [M["TRACERY"]]}),
    "act4_bell_frame": (bell_frame, OAK),
    "act4_bell_headstock": (headstock, OAK),
    "act4_bell_flywheel": (flywheel, OAK),
    "act4_bell_pin": (lock_pin, {"Iron": [M["IRON"]], "Steel": [M["STEEL"]]}),
    "act4_bell_bracket": (lock_bracket, {"Iron": [M["IRON"]]}),
    "act4_roof_door": (roof_door, OAK),
    "act4_bell_rope": (bell_rope, {"Rope": [DARK]}),
    "act4_rope_coil": (rope_coil, {"Rope": [DARK]}),
    "act4_note": (note, {"Paper": [M["TRIM"]], "Ink": [M["GLASS"]], "Iron": [M["IRON"]]}),
    "act4_counterweight": (counterweight, {"Stone": [M["STONE"]], "Iron": [M["IRON"]]}),
}

if __name__ == "__main__":
    plan.spaced(MODULES, ROOT, "act4_tower", 24.0)
