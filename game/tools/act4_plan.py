"""Размеры Акта IV, общие для генераторов build_act4_*.py: башня-колокольня, звонница и крыша нефа.

Офлайн-инструмент, в рантайм не входит. План описан в docs/architecture/04_STAGE3_ACT4_PLAN.md.
Начало координат — ось башни на полу яруса. Стороны по ходу подъёма: A — запад, B — север, C — восток (вход), D — юг (механизм).
Godot (x, y, z) = Blender (x, -y, z вверх): восток в Blender — это +Y.
"""
import math
import random

from mathutils import Vector

from gothic import add_face, grid, turned_wall

INNER = 5.5            # половина зала
SHAFT = 2.0            # половина колодца
STAIR = 3.7            # от оси до внутреннего края марша
CORNER = 3.5           # марш идёт от -CORNER до CORNER, дальше угловая площадка
TIER = 7.0             # высота яруса
FLIGHT = TIER / 2      # подъём одного марша
SLAB = 0.35
WALL = 2.2             # толщина стен башни
TOP = 10.0             # высота звонницы от её пола до парапета
BELFRY_WALL = 1.4
STEPS = 18
SLOPE = FLIGHT / (2 * CORNER)

NICHE_HALF, NICHE_SPRING, NICHE_RISE, NICHE_DEPTH = 0.95, 1.75, 1.05, 1.95
NICHE_JAMB, NICHE_POCKET, NICHE_TOP = 0.45, 1.15, 2.86  # толщина косяка, карман за ним вбок и потолок ниши
GATE_HALF, GATE_SPRING, GATE_RISE = 1.7, 3.4, 2.5

# Сторона → (x, y, угол) для turned_wall. Вдоль стены: A — к северу, B — к востоку, C — к югу, D — к западу
SIDES = {"A": (0.0, -INNER, 90.0), "B": (-INNER, 0.0, 0.0), "C": (0.0, INNER, -90.0), "D": (INNER, 0.0, 180.0)}


def side_place(side, inset=0.0):
    """Место точки (u, w, t) у стены; inset отодвигает плоскость от стены внутрь зала."""
    x, y, angle = SIDES[side]
    a = math.radians(angle)
    return turned_wall(x + math.cos(a) * inset, y + math.sin(a) * inset, angle)


def sloped(place, slope, base=0.0):
    """То же место, но пол поднимается вдоль u: балясины стоят прямо, поручень идёт за маршем."""
    return lambda u, w, t: place(u, w + base + slope * u, t)


def timber(bm, a, b, width, height, up=(0, 0, 1), mat=0, chamfer=0.18, caps=True):
    """Тёсаный брус от a до b со снятыми фасками. height — вдоль up."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    side = axis.cross(Vector(up)).normalized()
    top = side.cross(axis).normalized()
    c = min(width, height) * chamfer
    w, h = width / 2, height / 2
    section = [(-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c)]
    rows = [[p + side * x + top * y for x, y in section] for p in (a, b)]
    middle = (a + b) / 2
    grid(bm, rows, mat, lambda c0: (c0 - middle) - axis * (c0 - middle).dot(axis), closed=True, smooth=False)
    if caps:
        add_face(bm, rows[0], -axis, mat)
        add_face(bm, rows[1], axis, mat)


def board(bm, a, b, width, thick, up=(0, 0, 1), mat=0):
    """Доска: шесть граней без фасок."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    side = axis.cross(Vector(up)).normalized()
    top = side.cross(axis).normalized()
    w, h = width / 2, thick / 2
    ends = [[p + side * x + top * y for x, y in ((-w, -h), (w, -h), (w, h), (-w, h))] for p in (a, b)]
    middle = (a + b) / 2
    grid(bm, ends, mat, lambda c: (c - middle) - axis * (c - middle).dot(axis), closed=True, smooth=False)
    add_face(bm, ends[0], -axis, mat)
    add_face(bm, ends[1], axis, mat)


def box(bm, low, high, mat=0, skip=()):
    """Прямой камень между двумя углами. skip — нормали граней, которых никто не видит."""
    low, high = Vector(low), Vector(high)
    p = lambda i, j, k: Vector((high.x if i else low.x, high.y if j else low.y, high.z if k else low.z))
    for normal, corners in (((1, 0, 0), ((1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1))), ((-1, 0, 0), ((0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1))),
                            ((0, 1, 0), ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1))), ((0, -1, 0), ((0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1))),
                            ((0, 0, 1), ((0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1))), ((0, 0, -1), ((0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)))):
        if normal not in skip:
            add_face(bm, [p(*c) for c in corners], Vector(normal), mat)


def oak_rail(oak, iron, u0, u1, place, step=0.95, seed=1):
    """Дубовые перила 1.05 м: столбики, поручень, средняя жердь и раскосы. Кованые хомуты на столбиках."""
    rng = random.Random(seed)
    count = max(1, round((u1 - u0) / step))
    step = (u1 - u0) / count
    for i in range(count + 1):
        u = u0 + step * i
        timber(oak, place(u, 0, 0), place(u, 1.03, 0), 0.11, 0.11, up=place(1, 0, 0) - place(0, 0, 0))
    timber(oak, place(u0 - 0.05, 1.05, 0), place(u1 + 0.05, 1.05, 0), 0.13, 0.09)
    timber(oak, place(u0, 0.55, 0.0), place(u1, 0.55, 0.0), 0.05, 0.10)
    for i in range(count):
        a, b = (0.12, 0.95) if i % 2 else (0.95, 0.12)
        if rng.random() > 0.2:
            board(oak, place(u0 + step * i + 0.04, a, 0.035), place(u0 + step * (i + 1) - 0.04, b, 0.035), 0.09, 0.03, up=place(0, 0, 1) - place(0, 0, 0))
    for i in range(count + 1):
        u = u0 + step * i
        box_at(iron, place, u, 0.90, 0.0, (0.135, 0.07, 0.135))


def box_at(bm, place, u, w, t, size, mat=0):
    """Небольшой прямой брусок в координатах стены: size — вдоль u, w и t."""
    rows = [[place(u + a * size[0] / 2, w + b * size[1] / 2, t + side * size[2] / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for side in (-1, 1)]
    middle = place(u, w, t)
    axis = place(0, 0, 1) - place(0, 0, 0)
    grid(bm, rows, mat, lambda c: (c - middle) - axis * (c - middle).dot(axis), closed=True, smooth=False)
    add_face(bm, rows[0], -axis, mat)
    add_face(bm, rows[1], axis, mat)
