"""Винтовые лестницы западных башен: шахта, столб, ступени, пальмовый свод и гладкая коллизия под ступенями.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_towers.blend и game/assets/models/tower_stair_{n,s}.glb. Образец: docs/refs/nave_emporia_plan.jpeg.
Начало координат — ось башни на уровне пола нефа, +Y смотрит на неф. Северная и южная башни зеркальны.
Угол считается от направления на неф в сторону трибуны. Меш TowerCol-colonly при импорте в Godot становится коллайдером.
"""
import math
from pathlib import Path

import bpy
from mathutils import Vector

from forge import clear, material
from gothic import (GALLERY_FLOOR, Arch, add_face, balustrade, bar, blind_lancet, build_module, grid, moulding)

RADIUS, NEWEL = 3.1, 1.0
# Марш: начало за порталом, два витка, конец у площадки над порталом
START, END = 30.0, 698.0
STEPS = 61
LANDING = (-22.0, 112.0)
SOFFIT = 0.34
# Под первым витком до этой высоты кладка сплошная, дальше остаётся карман под лестницей
MASS_HEIGHT = 3.0
VAULT_BASE, VAULT_RISE = GALLERY_FLOOR + 3.85, 1.55
# Проёмы: портал из нефа, дверь эмпоры над ним, дверь трибуны сбоку. Размеры те же, что в build_nave_ends.py и build_nave_gallery.py
PORTAL = Arch(1.15, 1.95, 2.55, 8, base=0.0)
GALLERY_DOOR = Arch(1.15, 1.60, GALLERY_FLOOR + 1.90, 8, base=GALLERY_FLOOR)
TRIBUNE_DOOR = Arch(1.00, 1.45, GALLERY_FLOOR + 1.85, 8, base=GALLERY_FLOOR)
PANEL = 1.6  # полуширина куска стены с проёмом
# Окна-щели в наружных стенах башни: угол витка, на котором окно видно со ступеней
SLITS = (180.0, 270.0, 540.0, 625.0)
# Глухие ниши в стене. Мелкие нарочно: коллизия шахты — цельный цилиндр, и глубокая ниша обещала бы место, куда не войти
POCKETS = (225.0, 502.0)
POCKET_HALF, POCKET_SPRING, POCKET_RISE, POCKET_DEPTH, POCKET_PANEL = 0.80, 1.75, 0.90, 0.28, 1.0
HELIX_STEP = 5.0
# Шаг граней коллизии стены и столба: излом 4° скольжению не мешает
COL_STEP = 4.0
UP = Vector((0, 0, 1))


def ramp(angle):
    return GALLERY_FLOOR * (angle - START) / (END - START)


def spread(a, b, step):
    count = max(1, math.ceil(abs(b - a) / step))
    return [a + (b - a) * k / count for k in range(count + 1)]


def tower(hand):
    """hand = 1 — южная башня (трибуна в сторону -X), -1 — северная."""
    def spot(angle, r, z):
        a = math.radians(angle)
        return Vector((-hand * math.sin(a) * r, math.cos(a) * r, z))

    def outward(c):
        return Vector((c.x, c.y, 0))

    def on_wall(center):
        """Место (u, w, t) на стене шахты: u по дуге, t внутрь."""
        return lambda u, w, t: spot(center + math.degrees(u / RADIUS), RADIUS - t, w)

    def chord(center):
        """То же для куска с проёмом: u — по прямой, чтобы откос двери сошёлся с плоским порталом."""
        return lambda u, w, t: spot(center + math.degrees(math.asin(u / RADIUS)), RADIUS - t, w)

    def pierced(bm, center, arches, top, panel=PANEL, sill=None):
        """Кусок стены шахты шириной 2 × panel с проёмами один над другим. sill — порог проёма, если он идёт по уклону марша."""
        place = chord(center)
        edge = [u for u, _ in arches[0].curve()[1:-1]]
        us = spread(-panel, edge[0], 0.4)[:-1] + edge + spread(edge[-1], panel, 0.4)[1:]
        inside = -spot(center, 1.0, 0.0)
        for a, b in zip(us, us[1:]):
            floor_a = floor_b = 0.0
            for arch in arches:
                heights = {round(u, 5): w for u, w in arch.curve()[1:-1]}
                span = arch.curve()[-1][0]
                head = lambda u: arch.spring + math.sqrt(max(arch.radius ** 2 - (abs(u) + arch.shift) ** 2, 0.0))
                if max(abs(a), abs(b)) <= span + 1e-4:
                    base_a, base_b = (sill(a), sill(b)) if sill else (arch.base, arch.base)
                    if base_a > floor_a + 1e-4 or base_b > floor_b + 1e-4:
                        add_face(bm, [place(a, floor_a, 0), place(b, floor_b, 0), place(b, base_b, 0), place(a, base_a, 0)], inside, 0)
                    floor_a, floor_b = head(a), head(b)
            add_face(bm, [place(a, floor_a, 0), place(b, floor_b, 0), place(b, top, 0), place(a, top, 0)], inside, 0)

    def pocket_arch(center):
        floor = ramp(center)
        return Arch(POCKET_HALF, POCKET_RISE, floor + POCKET_SPRING, 5, base=floor - 0.6)

    pocket_reach = math.degrees(math.asin(POCKET_HALF / RADIUS))

    def outer(a, b):
        """Наружный край марша между углами a и b: у кармана пол продолжается в него."""
        deep = any(a < center + pocket_reach and b > center - pocket_reach for center in POCKETS)
        return RADIUS + (POCKET_DEPTH + 0.05 if deep else 0.02)

    def wall(bm, top):
        half = math.degrees(math.asin(PANEL / RADIUS))
        pierced(bm, 0.0, [PORTAL, GALLERY_DOOR], top)
        pierced(bm, 90.0, [TRIBUNE_DOOR], top)
        edge = math.degrees(math.asin(POCKET_PANEL / RADIUS))
        solid = [half, 90.0 - half, 90.0 + half]
        for center in sorted(POCKETS, key=lambda x: x % 360.0):
            arch = pocket_arch(center)
            along = lambda u: center + math.degrees(math.asin(u / RADIUS))
            pierced(bm, center, [arch], top, POCKET_PANEL, lambda u: ramp(along(u)) - 0.15)
            place = chord(center)
            curve = arch.curve()
            middle = place(0, arch.spring, -POCKET_DEPTH / 2)
            grid(bm, [[place(u, w, t) for u, w in curve] for t in (0.0, -POCKET_DEPTH)], 0, lambda c: middle - c)
            add_face(bm, [place(u, w, -POCKET_DEPTH) for u, w in curve], -spot(center, 1.0, 0.0), 0)
            solid += [center % 360.0 - edge, center % 360.0 + edge]
        solid.append(360.0 - half)
        for a, b in zip(solid[::2], solid[1::2]):
            angles = spread(a, b, 8.0)
            grid(bm, [[spot(x, RADIUS, z) for x in angles] for z in (0.0, top)], 0, lambda c: -outward(c), smooth=True)

    def smooth_wall(bm, top):
        """Стена для коллизии: ровный цилиндр, открыты только двери. Ниши, щели и откосы игрока не цепляют."""
        half = math.degrees(math.asin(PANEL / RADIUS))
        pierced(bm, 0.0, [PORTAL, GALLERY_DOOR], top)
        pierced(bm, 90.0, [TRIBUNE_DOOR], top)
        for a, b in ((half, 90.0 - half), (90.0 + half, 360.0 - half)):
            grid(bm, [[spot(x, RADIUS, z) for x in spread(a, b, COL_STEP)] for z in (0.0, top)], 0, lambda c: -outward(c), smooth=True)

    def helix_strip(bm, a, b, inner, outer, facing, mat=0, smooth=True, step=HELIX_STEP):
        """Винтовая лента. inner и outer — функции угла, дающие точки её краёв."""
        grid(bm, [[inner(x), outer(x)] for x in spread(a, b, step)], mat, lambda c: facing, smooth=smooth)

    def sector(bm, a, b, z, facing, mat=0):
        for p, q in zip(spread(a, b, 8.0), spread(a, b, 8.0)[1:]):
            add_face(bm, [spot(p, NEWEL, z), spot(p, RADIUS, z), spot(q, RADIUS, z), spot(q, NEWEL, z)], facing, mat)

    mass_end = START + (MASS_HEIGHT + SOFFIT) / GALLERY_FLOOR * (END - START)

    def radial(bm, angle, z0, z1, toward):
        """Плоскость от столба до стены под углом angle. toward — в какую сторону по ходу лестницы она смотрит."""
        facing = (spot(angle + 1.0, 1.0, 0) - spot(angle, 1.0, 0)) * toward
        add_face(bm, [spot(angle, NEWEL - 0.02, z0), spot(angle, RADIUS + 0.02, z0), spot(angle, RADIUS + 0.02, z1), spot(angle, NEWEL - 0.02, z1)], facing, 0)

    def body(bm):
        """Общее для камня и коллизии: низ марша, площадка, пол, кладка под первым витком."""
        helix_strip(bm, mass_end, END, lambda x: spot(x, NEWEL, ramp(x) - SOFFIT), lambda x: spot(x, RADIUS, ramp(x) - SOFFIT), -UP)
        radial(bm, mass_end, 0.0, MASS_HEIGHT, 1)
        sector(bm, LANDING[0], LANDING[1], GALLERY_FLOOR, UP)
        sector(bm, LANDING[0], LANDING[1], GALLERY_FLOOR - SOFFIT, -UP)
        radial(bm, LANDING[1], GALLERY_FLOOR - SOFFIT, GALLERY_FLOOR, 1)

    def passage(bm, center, arch, reach):
        """Коллизия проёма в толще стены: пол заподлицо с площадкой, откосы и свод от шахты до грани зала."""
        out, side = spot(center, 1.0, 0), spot(center + 90.0, 1.0, 0)
        near = lambda u, w: out * math.sqrt(RADIUS ** 2 - u * u) + side * u + UP * w
        far = lambda u, w: out * reach + side * u + UP * w
        curve = arch.curve()
        middle = out * (RADIUS + reach) / 2 + UP * arch.spring
        grid(bm, [[near(u, w) for u, w in curve], [far(u, w) for u, w in curve]], 0, lambda c: middle - c)
        half = curve[-1][0]
        for a, b in zip(spread(-half, half, 0.4), spread(-half, half, 0.4)[1:]):
            add_face(bm, [near(a, arch.base), near(b, arch.base), far(b, arch.base), far(a, arch.base)], UP, 0)

    def build(steps, core, shaft_wall, trim, tracery, glass, detail, col):
        # ---- ступени: подступёнок, валик и проступь
        rise, sweep = GALLERY_FLOOR / STEPS, (END - START) / STEPS
        for i in range(STEPS):
            a, b = START + i * sweep, START + (i + 1) * sweep
            top = (i + 0.5) * rise
            low = max(top - rise, 0.0)
            nose = a - 0.9
            forward = spot(a - 1.0, 1.0, 0) - spot(a, 1.0, 0)
            r0, r1 = NEWEL - 0.02, outer(a, b)
            add_face(steps, [spot(a, r0, low), spot(a, r1, low), spot(a, r1, top - 0.05), spot(a, r0, top - 0.05)], forward, 0)
            if top > 0.05:
                add_face(steps, [spot(a, r0, top - 0.05), spot(a, r1, top - 0.05), spot(nose, r1, top - 0.05), spot(nose, r0, top - 0.05)], -UP, 1)
                add_face(steps, [spot(nose, r0, top - 0.05), spot(nose, r1, top - 0.05), spot(nose, r1, top - 0.012), spot(nose, r0, top - 0.012)], forward, 1)
            middle = (a + b) / 2
            for p, q in ((nose + 0.5, middle), (middle, b)):
                add_face(steps, [spot(p, r0, top), spot(p, r1, top), spot(q, r1, top), spot(q, r0, top)], UP, 0)
            add_face(steps, [spot(nose, r0, top - 0.012), spot(nose, r1, top - 0.012), spot(nose + 0.5, r1, top), spot(nose + 0.5, r0, top)], UP, 1)
        add_face(steps, [spot(END, NEWEL, GALLERY_FLOOR - rise / 2), spot(END, RADIUS, GALLERY_FLOOR - rise / 2), spot(END, RADIUS, GALLERY_FLOOR), spot(END, NEWEL, GALLERY_FLOOR)],
                 spot(END - 1.0, 1.0, 0) - spot(END, 1.0, 0), 0)
        # ---- камень
        body(core)
        for p, q in zip(spread(0.0, 360.0, 8.0), spread(0.0, 360.0, 8.0)[1:]):
            add_face(core, [spot(p, NEWEL, 0.012), spot(p, RADIUS + 0.02, 0.012), spot(q, RADIUS + 0.02, 0.012), spot(q, NEWEL, 0.012)], UP, 0)
        portal_floor = [(-1.15, 3.75), (1.15, 3.75), (1.15, 2.8), (-1.15, 2.8)]
        add_face(core, [Vector((x, y, 0.012)) for x, y in portal_floor], UP, 0)
        around = spread(0.0, 360.0, 22.5)[:-1]
        grid(core, [[spot(x, r, z) for x in around] for r, z in ((NEWEL + 0.12, 0.0), (NEWEL + 0.12, 0.34), (NEWEL, 0.46), (NEWEL, VAULT_BASE - 0.75))], 0, outward, closed=True)
        # Кладка заходит за пяту свода: их граням не сойтись точно
        wall(shaft_wall, VAULT_BASE + 0.25)
        # ---- профили: капитель столба, поручень на столбе, тяга по стене, кромка марша
        grid(trim, [[spot(x, r, VAULT_BASE + z) for x in around] for r, z in ((NEWEL, -0.80), (NEWEL + 0.09, -0.74), (NEWEL + 0.09, -0.66), (NEWEL + 0.01, -0.60), (NEWEL + 0.07, -0.30), (NEWEL + 0.24, -0.08), (NEWEL + 0.24, 0.0))],
             0, outward, closed=True)
        for radius, sign, lift in ((NEWEL, 1, 0.92), (RADIUS, -1, 0.98)):
            profile = [(0.0, -0.10), (0.07, -0.05), (0.10, 0.0), (0.07, 0.05), (0.0, 0.08)]
            stops = [(START, END)]
            if radius == RADIUS:
                # Поручень на стене прерывается у проёмов и карманов
                gaps = [POCKETS[0] - 18, POCKETS[0] + 18, 336.0, 384.0, POCKETS[1] - 18, POCKETS[1] + 18]
                ends = [START + 2, *gaps, END - 2]
                stops = list(zip(ends[::2], ends[1::2]))
            for a, b in stops:
                rows = [[spot(x, radius + sign * t, ramp(x) + lift + w) for t, w in profile] for x in spread(a, b, HELIX_STEP)]
                grid(trim, rows, 0, lambda c, s=sign: outward(c) * s)
        rows = [[spot(x, NEWEL + t, ramp(x) - SOFFIT + w) for t, w in ((0.0, -0.16), (0.09, -0.10), (0.12, 0.0))] for x in spread(mass_end, END, HELIX_STEP)]
        grid(trim, rows, 0, lambda c: outward(c) - UP)
        rows = [[spot(x, RADIUS - t, ramp(x) - SOFFIT + w) for t, w in ((0.0, -0.16), (0.09, -0.10), (0.12, 0.0))] for x in spread(mass_end, END, HELIX_STEP)]
        grid(trim, rows, 0, lambda c: -outward(c) - UP)
        # Рёбра под маршем: сходятся к столбу, как у веерного свода
        for x in spread(mass_end + 14.0, END - 8.0, 22.0):
            rows = [[spot(x + d / r * 57.3, r, ramp(x + d / r * 57.3) - SOFFIT - h) for d, h in ((-0.07, -0.01), (-0.04, 0.08), (0.04, 0.08), (0.07, -0.01))] for r in (NEWEL, 2.0, RADIUS)]
            grid(trim, rows, 0, lambda c: -UP, smooth=False)
        # ---- пальмовый свод: кольцевая распалубка и нервюры от столба к стене
        middle, width = (NEWEL + RADIUS) / 2, (RADIUS - NEWEL) / 2
        arch = Arch(width, VAULT_RISE, VAULT_BASE, 5)
        curve = arch.curve()
        grid(shaft_wall, [[spot(x, middle + u, w) for u, w in curve] for x in spread(0.0, 360.0, 12.0)], 0,
             lambda c: Vector((0, 0, VAULT_BASE)) + outward(c).normalized() * middle - c)
        for k in range(10):
            x = 36.0 * k + 18.0
            along = (spot(x + 90, 1.0, 0))
            place = lambda u, w, t, x=x, along=along: spot(x, middle + u, w) + along * t
            moulding(trim, arch, [(0.04, 0.13), (-0.10, 0.12), (-0.20, 0.05), (-0.20, -0.05), (-0.10, -0.12), (0.04, -0.13)], place, 0, (0, -1, 0))
        ring = [(middle - 0.09, 0.03), (middle - 0.06, -0.14), (middle + 0.06, -0.14), (middle + 0.09, 0.03)]
        grid(trim, [[spot(x, r, VAULT_BASE + VAULT_RISE + z) for r, z in ring] for x in spread(0.0, 360.0, 12.0)], 0, lambda c: -UP)
        # ---- окна-щели
        for angle in SLITS:
            place = on_wall(angle)
            sill = ramp(angle) + 1.35
            light = Arch(0.24, 0.42, sill + 1.25, 5, base=sill)
            add_face(glass, [place(u, w, 0.015) for u, w in light.curve()], -spot(angle, 1.0, 0), 0)
            bar(tracery, light.curve(0.05), 0.15, -0.02, 0.12, place, 0)
            bar(tracery, light.curve(0.21), 0.10, -0.02, 0.06, place, 0)
            for w in (sill + 0.35, sill + 0.70, sill + 1.05):
                bar(detail, [(-0.24, w), (0.24, w)], 0.035, 0.0, 0.05, place, 2)
        # ---- глухие ниши: на кладке под маршем и на стене у площадки
        facing = (spot(mass_end + 1.0, 1.0, 0) - spot(mass_end, 1.0, 0)).normalized()
        across = (spot(mass_end, 1.0, 0)).normalized()
        flat = lambda u, w, t: across * ((NEWEL + RADIUS) / 2 + u) + UP * w + facing * t
        blind_lancet(detail, 0.0, 0.62, 0.45, 1.55, 0.95, flat, 0.13, 0.10, trefoil=True)
        blind_lancet(detail, 0.0, 0.42, GALLERY_FLOOR + 0.55, GALLERY_FLOOR + 1.85, 0.72, on_wall(45.0), 0.12, 0.09, trefoil=True)
        for center in POCKETS:
            place = chord(center)
            floor = ramp(center)
            blind_lancet(detail, 0.0, 0.34, floor + 0.75, floor + 1.55, 0.55, lambda u, w, t, p=place: p(u, w, t - POCKET_DEPTH), 0.11, 0.08, trefoil=True)
            moulding(trim, pocket_arch(center), [(0.20, 0.0), (0.16, 0.05), (0.08, 0.05), (0.04, 0.0), (0.0, -0.06)], place, 0, (0, -1, 0.5))
        # ---- парапет на свободном крае площадки
        edge = LANDING[1] - 2.5
        out, side = spot(edge, 1.0, 0), spot(edge + 90, 1.0, 0)
        balustrade(trim, NEWEL + 0.02, RADIUS - 0.02, lambda u, w, t: out * u + side * t + UP * (w + GALLERY_FLOOR), 0, 0.5)
        # ---- коллизия: гладкий пандус вместо ступеней, стены, столб, площадка, парапет
        body(col)
        smooth_wall(col, VAULT_BASE)
        rings = [NEWEL - 0.05, 1.4, 1.85, 2.3, 2.7, RADIUS + 0.02]
        # Кольца по радиусу: иначе вместо гладкого винта выйдут чередующиеся крутые и пологие треугольники
        for r0, r1 in zip(rings, rings[1:]):
            helix_strip(col, START, END, lambda x: spot(x, r0, ramp(x)), lambda x: spot(x, r1, ramp(x)), UP, step=COL_STEP)
        for p, q in zip(spread(0.0, 360.0, 8.0), spread(0.0, 360.0, 8.0)[1:]):
            add_face(col, [spot(p, 0.4, 0.0), spot(p, RADIUS, 0.0), spot(q, RADIUS, 0.0), spot(q, 0.4, 0.0)], UP, 0)
        for center, arch, reach in ((0.0, PORTAL, 3.6), (0.0, GALLERY_DOOR, 4.0), (90.0, TRIBUNE_DOOR, 4.08)):
            passage(col, center, arch, reach)
        grid(col, [[spot(x, NEWEL, z) for x in spread(0.0, 360.0, COL_STEP)[:-1]] for z in (0.0, VAULT_BASE)], 0, outward, closed=True)

    return build


clear()
STONE, TRIM, SHADE = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3)
TRACERY, GLASS, LEAD = material("Tracery", 0.6), material("Glass", 0.02), material("Lead", 0.05)
PARTS = {"Steps": [STONE, TRIM], "Core": [STONE], "ShaftWall": [STONE], "StairTrim": [TRIM], "Tracery": [TRACERY], "Glass": [GLASS],
         "StairDetail": [TRIM, SHADE, LEAD], "TowerCol-colonly": [STONE]}
result = {name: build_module(ROOT, name, tower(hand), PARTS) for name, hand in (("tower_stair_n", -1), ("tower_stair_s", 1))}
for i, collection in enumerate(bpy.context.scene.collection.children):
    for obj in collection.objects:
        obj.location.x = i * 10.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_towers.blend"))
