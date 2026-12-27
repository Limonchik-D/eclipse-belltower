"""Размеры Акта V, общие для генераторов build_act5_*.py: южный двор, ограда, дорога и собор снаружи.

Офлайн-инструмент, в рантайм не входит. План описан в docs/architecture/05_STAGE3_ACT5_PLAN.md.
Начало координат мира то же, что в Акте IV: ось колокольни на земле, поэтому узлы собора стоят в обеих сценах одинаково.
Godot (x, y, z) = Blender (x, -y, z вверх): юг — +X, восток — +Y в Blender и -Z в Godot.
"""
import math

from mathutils import Vector

from act3_plan import engaged_shaft
from act4_plan import box_at
from gothic import Arch, add_face, bar, beam, circle_path, foil_path, grid, moulding

UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))

# Двор в осях мира Blender. Порог дренажной арки (56, 41) — тот же, что у Roof/Courtyard Акта IV: 10.7 узла Roof плюс 45.3
ARCH_SILL = (56.0, 41.0)
FENCE_X = 56.0                  # внутренняя грань южной ограды
WALL, THICK = 3.6, 1.1          # глухая ограда: высота и толщина, как в build_act4_beats.py
YARD_EAST = 62.0                # внутренняя грань восточной ограды
AISLE_X = 23.2                  # наружная стена бокового нефа
PITCH = 4.0                     # шаг столбов кованой ограды
IRON_X = 56.55                  # ось кованой ограды
IRON_START, IRON_END = 23.6, -4.4   # от глухой стены до юго-западного угла (Y Blender)
GATE_X = 37.15                  # ось ворот в западной ограде
GATE_HALF, GATE_SPRING, GATE_RISE, GATE_PIER = 1.9, 3.0, 2.5, 4.3   # проём и наружный край пилонов
PLINTH_TOP = 0.95               # цоколь кованой ограды
IRON_TOP = 3.05                 # острия пик


def hood(bm, center, arch, place, reach=0.44, width=0.15, depth=0.17, mat=0):
    """Бровка над окном или порталом: каменный валик отводит дождь."""
    bar(bm, [(center + u, w) for u, w in Arch(-arch.half_curve()[0][0], arch.half_curve()[-1][1] - arch.spring, arch.spring, 8).curve(reach)], width, -0.01, depth, place, mat)


def plinth(bm, u0, u1, place, base=0.0, height=1.0, mat=0):
    """Цоколь стены: плоское тело с двумя скосами. Низ уходит на 20 см под землю."""
    beam(bm, u0, u1, [(0.24, base - 0.2), (0.24, base + height * 0.62), (0.12, base + height * 0.76), (0.12, base + height * 0.90), (0.0, base + height)], place, mat)


def planks(oak, iron, place, u0, u1, top_at, t, count, hinge=1):
    """Дощатая створка портала: доски до линии top_at(u), три поперечины и кованые полосы. hinge: 1 — петли у u0, -1 — у u1."""
    width = (u1 - u0) / count
    front = place(0, 0, 1) - place(0, 0, 0)
    for i in range(count):
        a, b = u0 + width * i, u0 + width * (i + 1)
        line = [(a, 0.03, t), (b, 0.03, t), (b, top_at(b), t), (a, top_at(a), t)]
        add_face(oak, [place(*p) for p in line], front, 0)
        # Шов между досками — тонкая накладка
        if i:
            box_at(oak, place, a, top_at(a) / 2, t + 0.02, (0.035, top_at(a) - 0.06, 0.04))
    for w in (0.45, 1.75, 2.9):
        if w < min(top_at(u0), top_at(u1)) - 0.2:
            start, end = (u0, u1) if hinge > 0 else (u1, u0)
            bar(iron, [(start, w), (start + (end - start) * 0.5, w), (start + (end - start) * 0.88, w)], 0.10, t + 0.02, t + 0.07, place, 0)
            for s in (-1, 1):
                tip = start + (end - start) * 0.80
                k = 1 if end > start else -1
                bar(iron, [(tip, w), (tip + k * 0.07, w + s * 0.09), (tip + k * 0.03, w + s * 0.17), (tip - k * 0.05, w + s * 0.15)], 0.035, t + 0.02, t + 0.055, place, 0)


def portal(stone, trim, tracery, oak, iron, place, center, half, spring, rise, depth, orders=3, base=0.0, facing=0.0, doors=2):
    """Глубокий стрельчатый портал: уступчатые архивольты, колонки в косяках, тимпан с масверком и закрытые дубовые двери.
    Возвращает проём для pierced_panel. facing — угол стены в градусах, как у turned_wall."""
    view = lambda u, w, t: place(center + u, w, t)
    step = 0.30
    reach = orders * step
    arch = Arch(half, rise, spring, 9, base=base)
    profile = [(reach + 0.02, 0.0), (reach - 0.03, 0.07), (reach - 0.13, 0.07)]
    for k in range(orders):
        inner, back = reach - step * (k + 1), -depth * (k + 1) / orders
        profile += [(inner + 0.12, back + depth / orders - 0.02), (inner + 0.12, back + 0.10), (inner + 0.05, back + 0.14), (inner, back + 0.06)]
    profile.append((0.0, -depth))
    moulding(trim, arch, profile, view, 0, (0, -1, 0.5))
    for k in range(orders):
        out, back = reach - step * k - 0.12, -depth * (k + 0.5) / orders
        for s in (-1, 1):
            spot = view(s * (half + out - 0.06), base, back)
            engaged_shaft(trim, spot, facing + s * 35.0, 0.075, spring, base, 0.34, 0.06)
    # Стена за дверями, перемычка и тимпан
    front = place(0, 0, 1) - place(0, 0, 0)
    back = -depth + 0.02
    lintel = spring - 0.25
    add_face(stone, [view(u, w, back) for u, w in arch.curve(0.02)], front, 0)
    beam(trim, -half - 0.02, half + 0.02, [(back, lintel - 0.14), (back + 0.16, lintel - 0.10), (back + 0.16, lintel + 0.14), (back, lintel + 0.20)], view, 0)
    rose = (0.0, spring + rise * 0.40)
    bar(tracery, circle_path(rose, half * 0.36, 16), 0.12, back, back + 0.14, view, 0, closed=True)
    bar(tracery, foil_path(rose, half * 0.17, half * 0.14, [0, 90, 180, 270], 4), 0.07, back, back + 0.11, view, 0, closed=True)
    top = lintel - 0.16
    shifted = lambda u, w, t: view(u, w + base, t)
    if doors == 2:
        beam(trim, -0.16, 0.16, [(back, base), (back + 0.26, base), (back + 0.26, lintel - 0.12), (back, lintel - 0.12)], view, 0)
        planks(oak, iron, shifted, -half + 0.02, -0.18, lambda u: top - base, back + 0.06, 4, 1)
        planks(oak, iron, shifted, 0.18, half - 0.02, lambda u: top - base, back + 0.06, 4, -1)
    else:
        planks(oak, iron, shifted, -half + 0.02, half - 0.02, lambda u: top - base, back + 0.06, 6, 1)
    return (center, arch, reach)


def gablet(trim, tracery, place, center, half, foot, height, t=0.10):
    """Вимперг: острый каменный щипец над порталом с глухой розеткой и крестоцветом."""
    line = [(center - half, foot), (center, foot + height), (center + half, foot)]
    bar(trim, line, 0.24, -0.02, t + 0.16, place, 0)
    radius = half * 0.26
    middle = (center, foot + height * 0.44)
    bar(tracery, circle_path(middle, radius, 14), 0.10, -0.01, t + 0.06, place, 0, closed=True)
    bar(tracery, foil_path(middle, radius * 0.46, radius * 0.40, [0, 90, 180, 270], 4), 0.06, -0.01, t + 0.03, place, 0, closed=True)
    for f in (0.30, 0.52, 0.74):
        for s in (-1, 1):
            u, w = center + s * half * (1 - f), foot + height * f
            box_at(tracery, place, u + s * 0.13, w + 0.12, t + 0.02, (0.16, 0.20, 0.14))
    tip = foot + height
    for w, size in ((tip + 0.18, 0.12), (tip + 0.42, 0.34), (tip + 0.62, 0.12)):
        box_at(trim, place, center, w, t * 0.5, (size, 0.24, min(size, 0.2)))


def rose_window(trim, tracery, glass, place, center, radius, spokes=12, t0=-0.30):
    """Круглое окно-роза: откос, тёмное стекло, спицы с арочками и сердцевина-многолистник."""
    front = place(0, 0, 1) - place(0, 0, 0)
    hub = place(*center, 0)
    ring = lambda r, t: [place(u, w, t) for u, w in circle_path(center, r, 32)]
    add_face(glass, ring(radius + 0.02, t0), front, 0)
    rows = [ring(radius + d, t) for d, t in ((0.42, 0.0), (0.38, 0.12), (0.22, 0.12), (0.16, 0.02), (0.10, -0.06), (0.0, t0))]
    grid(trim, rows, 0, lambda c: (hub - c).normalized() + front * 1.4, closed=True)
    bar(tracery, circle_path(center, radius * 0.24, 16), radius * 0.05, t0, t0 + 0.20, place, 0, closed=True)
    bar(tracery, foil_path(center, radius * 0.12, radius * 0.085, [k * 60 for k in range(6)], 3), radius * 0.025, t0, t0 + 0.14, place, 0, closed=True)
    at = lambda a, r: (center[0] + r * math.sin(a), center[1] + r * math.cos(a))
    for k in range(spokes):
        a = math.tau * k / spokes
        bar(tracery, [at(a, radius * 0.25), at(a, radius * 0.74)], radius * 0.045, t0, t0 + 0.18, place, 0)
        half = math.tau / spokes / 2
        # Арочка между спицами и глазок над ней
        bar(tracery, [at(a, radius * 0.70), at(a + half * 0.45, radius * 0.84), at(a + half, radius * 0.90), at(a + half * 1.55, radius * 0.84), at(a + half * 2, radius * 0.70)], radius * 0.04, t0, t0 + 0.17, place, 0)
        bar(tracery, circle_path(at(a + half, radius * 0.62), radius * 0.075, 8), radius * 0.022, t0, t0 + 0.12, place, 0, closed=True)
        bar(tracery, [at(a, radius * 0.74), at(a, radius * 1.01)], radius * 0.035, t0, t0 + 0.15, place, 0)


def weathering(bm, x0, x1, y0, y1, z, rise, toward, mat=0, grow=0.07):
    """Скат уступа контрфорса: каменная плита со свесом, её верх поднимается к стене. toward — направление от стены (dx, dy)."""
    base = [(x0 - grow, y0 - grow), (x1 + grow, y0 - grow), (x1 + grow, y1 + grow), (x0 - grow, y1 + grow)]
    center = Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    low = [Vector((x, y, z - 0.10)) for x, y in base]
    mid = [Vector((x, y, z + 0.04)) for x, y in base]
    top = [p + UP * (rise if (p - center).dot(Vector((*toward, 0))) < 0 else 0.0) for p in mid]
    add_face(bm, low, DOWN, mat)
    for i in range(4):
        j = (i + 1) % 4
        out = (low[i] + low[j]) / 2 - center - UP * (z - 0.10)
        corners = [low[i], low[j], top[j], top[i]]
        add_face(bm, corners, Vector((out.x, out.y, 0)), mat)
    add_face(bm, top, UP + Vector((*toward, 0)) * 0.3, mat)
