"""Акт III: Хоры, боковые проходы, полукружие, Деамбулаторий и капеллы.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act3_choir.py
Сохраняет assets_raw/models/act3_choir.blend и game/assets/models/act3_*.glb. Размеры — в act3_plan.py.

Начало координат модулей кольца:
    act3_apse_bay, act3_chapel — середина стены у пола, +X смотрит к центру полукружия;
    act3_ambulatory_vault — центр ячейки, +X смотрит от центра наружу;
    act3_apse_vault — центр полукружия, +X смотрит на восток;
    act3_chapel_side* — середина боковой стены капеллы, +X внутрь капеллы;
    act3_chapel_passage — излом прохода на границе двух капелл, +X наружу.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act3_plan import (AISLE_CROWN, AISLE_RISE, AISLE_SPRING, AISLE_TOP, ARCADE_RISE, ARCHIVOLT, BAY, HALF_SECTOR, HIGH_VAULT, INNER_CHORD, OUTER_CHORD,
                       PORTAL, RING_INNER, RING_OUTER, TOP, WALL_HALF, blind_roundel, engaged_shaft, lancet_window)
from gothic import (PLINTH, WIDE_RIB, Arch, add_face, along_wall, balustrade, bar, beam, blind_lancet, capital, chamfered, dado, grid, mirrored, moulding,
                    panel, pierced_panel, reveal, rib_place, scaled, shaft, slab, string_course, turned_wall, vault_cell)

ROOT = TOOLS.parents[1]
FRONT = Vector((1, 0, 0))
SPRING = HIGH_VAULT[2]
APSE_CROWN = HIGH_VAULT[1]    # рёбра полукружия сходятся в вершине подпружной арки

# Капелла: вход — плоскость x = 0, внутрь идёт -X
CHAPEL_DOOR = Arch(1.4, 2.5, 3.7, 9, base=0.0)
CHAPEL_WALL = 0.9
CHAPEL_HALF, CHAPEL_STRAIGHT = 2.5, 3.1
CHAPEL_SPRING, CHAPEL_CROWN = 3.7, 3.25
CHAPEL_TOP = 6.95
SIDE_HALF = (CHAPEL_STRAIGHT - CHAPEL_WALL) / 2
SIDE_X = (CHAPEL_STRAIGHT + CHAPEL_WALL) / 2
PASSAGE = Arch(0.8, 0.95, 2.0, 6, base=0.0)


# ---------------------------------------------------------------- колонна Хоров и полукружия
def build_pier(stone, trim):
    base = 0.40
    slab(stone, chamfered(-0.70, 0.70, 0.70, 0.26), [(0.0, 0.0), (0.0, 0.24), (-0.05, 0.30), (-0.05, base)], 0, bottom=False)
    core = [(0.42 * math.cos(math.radians(22.5 + 45 * k)), 0.42 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    grid(stone, [[Vector((x, y, z)) for x, y in core] for z in (base, AISLE_SPRING - 0.15)], 1, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    pilaster = [(-0.45, -0.40), (0.45, -0.40), (0.45, 0.40), (-0.45, 0.40)]
    grid(stone, [[Vector((x, y, z)) for x, y in pilaster] for z in (AISLE_SPRING - 0.02, TOP - 0.3)], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    for k in range(8):
        distance, radius = (0.42, 0.155) if k % 2 == 0 else (0.47, 0.10)
        a = math.radians(45.0 * k)
        rings = [(radius + 0.08, base), (radius + 0.08, base + 0.06), (radius + 0.02, base + 0.11), (radius + 0.05, base + 0.17), (radius, base + 0.22)]
        shaft(trim, distance * math.cos(a), distance * math.sin(a), 45.0 * k, rings + capital(radius, 3.76, 0.44, 0.09), 0)
    slab(trim, chamfered(-0.66, 0.66, 0.66, 0.24), [(0.06, AISLE_SPRING - 0.20), (0.0, AISLE_SPRING - 0.14), (0.0, AISLE_SPRING - 0.05), (0.03, AISLE_SPRING)], 0)
    # Тяги к пяте главного свода, только со стороны Хоров
    for x, y, radius in ((0.50, 0.0, 0.14), (0.42, 0.21, 0.085), (0.42, -0.21, 0.085)):
        ring = [(radius, 11.12), (radius + 0.04, 11.17), (radius + 0.04, 11.25), (radius, 11.30)]
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.25)), [(radius + 0.05, AISLE_SPRING), (radius + 0.05, 4.48), (radius, 4.56)] + ring + capital(radius, SPRING - 0.60, 0.46, 0.09), 0, 5)
    slab(trim, chamfered(0.28, 0.76, 0.36, 0.14), [(0.05, SPRING - 0.18), (0.0, SPRING - 0.12), (0.0, SPRING - 0.04), (0.03, SPRING)], 0)


# ---------------------------------------------------------------- травея: аркада, трифорий, окно
def high_bay(half, arch_half, lancets, window_half):
    """Стена между двумя колоннами на всю высоту. +X — в Хоры, -X — в боковой проход. Парапет строится, если для него передан меш."""
    def build(stone, trim, detail, tracery, glass, *parapet):
        place = along_wall()
        face = along_wall(WALL_HALF)
        arch = Arch(arch_half, ARCADE_RISE, AISLE_SPRING, 9, base=AISLE_SPRING)
        moulding(trim, Arch(arch_half, ARCADE_RISE, AISLE_SPRING, 9), ARCHIVOLT + [(o, -t) for o, t in reversed(ARCHIVOLT)], place, 0, (0, -1, 0))
        for t, top, back in ((WALL_HALF, 7.7, False), (-WALL_HALF, AISLE_TOP, True)):
            edge = arch.curve(0.42)[1:-1]
            for a, b in zip(edge, edge[1:]):
                add_face(stone, [place(*a, t), place(*b, t), place(b[0], top, t), place(a[0], top, t)], FRONT * (-1 if back else 1), 0)
            for side in (-1, 1):
                if half - edge[-1][0] > 0.02:
                    panel(stone, min(side * edge[-1][0], side * half), max(side * edge[-1][0], side * half), AISLE_SPRING, top, place, 0, t, back)
        string_course(trim, -half, half, 7.55, face)
        panel(stone, -half, half, 7.7, 11.2, face)
        step = (half - 0.42) * 2 / lancets
        for i in range(lancets):
            blind_lancet(detail, (i - (lancets - 1) / 2) * step, step / 2 - 0.10, 8.2, 10.05, step * 0.72, face, 0.13, 0.10, trefoil=True)
        for i in range(lancets + 1):
            shaft(detail, WALL_HALF + 0.04, (i - lancets / 2) * step, 0.0, [(0.09, 7.95), (0.09, 8.10), (0.05, 8.20), (0.05, 9.82), (0.09, 9.98), (0.09, 10.06)], 0, 4, 180.0)
        string_course(trim, -half, half, 11.05, face)
        window = lancet_window(trim, tracery, glass, detail, face, 0.0, window_half, 12.1, 14.9, window_half * 1.75)
        pierced_panel(stone, -half, half, 11.2, TOP, [window], face)
        for bm in parapet:
            balustrade(bm, -half + 0.45, half - 0.45, place)
    return build


# ---------------------------------------------------------------- своды
def build_aisle_vault(web, ribs):
    """Ячейка бокового прохода 4.2 × 4.2 м, центр на оси прохода."""
    h = BAY / 2
    vault_cell(web, ribs, [(h, h), (-h, h), (-h, -h), (h, -h)], (0, 0), AISLE_SPRING, AISLE_CROWN, [(AISLE_RISE, False), (AISLE_RISE, True)] * 2, 8, size=0.72, bulge=0.08)


def build_aisle_rib(trim):
    """Подпружная арка прохода, пролёт по x. Она же — лучевая арка Деамбулатория."""
    moulding(trim, Arch(2.09, AISLE_RISE, AISLE_SPRING, 8), mirrored(scaled(WIDE_RIB, 0.9)), rib_place((0, 0), (1, 0)), 0, (0, -1, 0))


AMBULATORY_CENTER = 7.0


def build_ambulatory_vault(web, ribs):
    """Сектор 36° между колоннами кольца и простенками капелл."""
    inner, outer = INNER_CHORD + WALL_HALF, OUTER_CHORD
    slope = math.tan(HALF_SECTOR)
    x0, x1 = inner - AMBULATORY_CENTER, outer - AMBULATORY_CENTER
    corners = [(x1, outer * slope), (x0, inner * slope), (x0, -inner * slope), (x1, -outer * slope)]
    vault_cell(web, ribs, corners, (0, 0), AISLE_SPRING, 3.52, [(AISLE_RISE, False), (AISLE_RISE, True), (AISLE_RISE, False), (2.95, True)], 8, size=0.72, bulge=0.08)


def build_apse_vault(web, ribs):
    """Свод полукружия: шесть рёбер сходятся над статуей. Запад открыт — там подпружная арка Хоров."""
    radius = (INNER_CHORD - 0.24) / math.cos(HALF_SECTOR)
    angles = [math.radians(a) for a in (90, 54, 18, -18, -54, -90)]
    corners = [(radius * math.cos(a), radius * math.sin(a)) for a in angles]
    corners[0], corners[-1] = (0.0, 4.2), (0.0, -4.2)
    vault_cell(web, ribs, corners, (0, 0), SPRING, APSE_CROWN, [(5.0, True)] * 5 + [None], 10, bulge=0.12)


# ---------------------------------------------------------------- наружная стена прохода
def build_respond(stone, trim):
    """Пристенный пучок: ставится на границе травей и в изломах кольца."""
    base = 0.40
    slab(stone, chamfered(-0.30, 0.40, 0.44, 0.16), [(0.0, 0.0), (0.0, 0.24), (-0.04, 0.30), (-0.04, base)], 0, bottom=False)
    slab(stone, [(-0.30, -0.32), (0.10, -0.32), (0.10, 0.32), (-0.30, 0.32)], [(0.0, base - 0.02), (0.0, AISLE_SPRING - 0.15)], 0, top=False, bottom=False)
    for x, y, radius in ((0.18, 0.0, 0.13), (0.10, 0.20, 0.085), (0.10, -0.20, 0.085)):
        rings = [(radius + 0.07, base), (radius + 0.07, base + 0.06), (radius + 0.02, base + 0.10), (radius + 0.04, base + 0.15), (radius, base + 0.20)]
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.22)), rings + capital(radius, 3.80, 0.42, 0.08), 0, 5)
    slab(trim, chamfered(-0.30, 0.40, 0.40, 0.15), [(0.05, AISLE_SPRING - 0.18), (0.0, AISLE_SPRING - 0.13), (0.0, AISLE_SPRING - 0.04), (0.03, AISLE_SPRING)], 0)


def build_aisle_wall(stone, trim, detail, tracery, glass):
    place = along_wall()
    half = BAY / 2
    window = lancet_window(trim, tracery, glass, detail, place, 0.0, 1.05, 2.65, 4.45, 1.75)
    pierced_panel(stone, -half, half, 0, AISLE_TOP, [window], place)
    dado(detail, -1.62, 1.62, place, 1.08)
    beam(trim, -half, half, PLINTH, place, 0)


def build_aisle_end(stone, trim, detail):
    """Западный торец прохода. За ним Неф, поэтому окно глухое и молнию не пропускает."""
    place = along_wall()
    half = BAY / 2
    pierced_panel(stone, -half, half, 0, AISLE_TOP, [], place)
    for side in (-1, 1):
        blind_lancet(detail, side * 0.56, 0.44, 2.45, 4.1, 0.85, place, 0.12, 0.10, trefoil=True)
    blind_roundel(detail, (0.0, 5.75), 0.50, place, 4)
    dado(detail, -1.62, 1.62, place, 1.08)
    beam(trim, -half, half, PLINTH, place, 0)


NICHE = Arch(0.95, 1.2, 2.6, 7, base=0.0)
NICHE_DEPTH = 1.9


def build_aisle_niche(stone, trim, detail, niche):
    """Та же травея с нишей-укрытием вместо окна."""
    place = along_wall()
    half = BAY / 2
    pierced_panel(stone, -half, half, 0, AISLE_TOP, [(0.0, NICHE, 0.42)], place)
    moulding(trim, NICHE, PORTAL, place, 0, (0, -1, 0.5))
    reveal(niche, NICHE, place, -0.20, -NICHE_DEPTH)
    add_face(niche, [place(u, w, -NICHE_DEPTH) for u, w in NICHE.curve()], FRONT, 0)
    blind_lancet(niche, 0.0, 0.56, 0.55, 2.0, 0.95, along_wall(-NICHE_DEPTH), 0.11, 0.07, trefoil=True)
    for side in (-1, 1):
        engaged_shaft(trim, Vector((-0.04, side * 1.16, 0)), 0.0, 0.06, 2.6)
        beam(trim, min(side * 1.40, side * half), max(side * 1.40, side * half), PLINTH, place, 0)
    blind_roundel(detail, (0.0, 5.35), 0.56, place, 6)


# ---------------------------------------------------------------- капелла
def facet(angle):
    """Грань апсиды капеллы: угол от оси. Возвращает место её стены."""
    a, reach = math.radians(angle), CHAPEL_HALF * math.cos(HALF_SECTOR)
    return turned_wall(-CHAPEL_STRAIGHT - reach * math.cos(a), reach * math.sin(a), -angle)


def build_chapel(stone, trim, detail, tracery, glass, web, ribs):
    """Капелла без боковых стен: входная арка, пять граней апсиды, веерный свод."""
    place = along_wall()
    edge = OUTER_CHORD * math.tan(HALF_SECTOR)
    pierced_panel(stone, -edge, edge, 0, AISLE_TOP, [(0.0, CHAPEL_DOOR, 0.62)], place)
    moulding(trim, CHAPEL_DOOR, [(0.62, 0.0), (0.58, 0.05), (0.49, 0.05), (0.45, 0.0), (0.45, -0.12), (0.30, -0.12), (0.26, -0.07), (0.20, -0.07), (0.16, -0.12), (0.16, -0.24),
                                 (0.05, -0.24), (0.0, -0.32)], place, 0, (0, -1, 0.5))
    moulding(detail, Arch(1.4, 2.5, 3.7, 9, base=3.4), [(0.80, -0.02), (0.76, 0.10), (0.67, 0.11), (0.62, -0.02)], place, 0, (0, -1, 0.2))
    reveal(stone, CHAPEL_DOOR, place, -0.32, -CHAPEL_WALL + 0.20)
    inside = lambda u, w, t: Vector((-CHAPEL_WALL - t, -u, w))
    moulding(trim, CHAPEL_DOOR, PORTAL, inside, 0, (0, -1, 0.5))
    pierced_panel(stone, -CHAPEL_HALF, CHAPEL_HALF, 0, CHAPEL_TOP, [(0.0, CHAPEL_DOOR, 0.42)], along_wall(-CHAPEL_WALL), back=True)
    for side in (-1, 1):
        engaged_shaft(trim, Vector((-0.02, side * 1.76, 0)), 0.0, 0.085, 3.7)
        engaged_shaft(trim, Vector((-0.17, side * 1.60, 0)), 0.0, 0.065, 3.7)
        beam(trim, min(side * 2.04, side * edge), max(side * 2.04, side * edge), PLINTH, place, 0)
    corners = [(-CHAPEL_WALL, CHAPEL_HALF), (-CHAPEL_STRAIGHT, CHAPEL_HALF)]
    for angle in (54, 18, -18, -54):
        a = math.radians(angle)
        corners.append((-CHAPEL_STRAIGHT - CHAPEL_HALF * math.cos(a), CHAPEL_HALF * math.sin(a)))
    corners += [(-CHAPEL_STRAIGHT, -CHAPEL_HALF), (-CHAPEL_WALL, -CHAPEL_HALF)]
    half = CHAPEL_HALF * math.sin(HALF_SECTOR)
    for angle in (72, 36, 0, -36, -72):
        wall = facet(angle)
        if abs(angle) < 50:
            window = lancet_window(trim, tracery, glass, detail, wall, 0.0, 0.40, 1.75, 3.75, 0.95, 5)
            pierced_panel(stone, -half, half, 0, CHAPEL_TOP, [window], wall)
        else:
            panel(stone, -half, half, 0, CHAPEL_TOP, wall)
            blind_lancet(detail, 0.0, 0.46, 1.65, 3.70, 0.90, wall, 0.13, 0.10, trefoil=True)
        for side in (-1, 1):
            blind_lancet(detail, side * 0.35, 0.27, 0.52, 0.98, 0.32, wall, 0.09, 0.07, steps=4)
        beam(trim, -half, half, PLINTH, wall, 0)
    # Тонкие тяги под каждым ребром веера
    center = Vector((-2.8, 0.0))
    for x, y in corners:
        inward = (center - Vector((x, y))).normalized()
        engaged_shaft(trim, Vector((x + inward.x * 0.07, y + inward.y * 0.07, 0)), math.degrees(math.atan2(inward.y, inward.x)), 0.08, CHAPEL_SPRING)
    vault_cell(web, ribs, corners, center, CHAPEL_SPRING, CHAPEL_CROWN, [(2.35, True)] + [(1.95, True)] * 5 + [(2.35, True), (2.9, True)], 7, rows=3, size=0.55, bulge=0.05)


def build_side(stone, trim, detail):
    """Глухая боковая стена капеллы."""
    place = along_wall()
    panel(stone, -SIDE_HALF, SIDE_HALF, 0, CHAPEL_TOP, place)
    blind_lancet(detail, 0.0, 0.74, 0.62, 3.0, 1.25, place, 0.15, 0.12)
    for side in (-1, 1):
        blind_lancet(detail, side * 0.35, 0.29, 0.75, 2.75, 0.52, place, 0.09, 0.08, trefoil=True)
    beam(trim, -SIDE_HALF, SIDE_HALF, PLINTH, place, 0)


def build_side_door(stone, trim, detail):
    """Боковая стена с проходом в соседнюю капеллу."""
    place = along_wall()
    pierced_panel(stone, -SIDE_HALF, SIDE_HALF, 0, CHAPEL_TOP, [(0.0, PASSAGE, 0.20)], place)
    moulding(trim, PASSAGE, [(0.20, 0.0), (0.18, 0.05), (0.11, 0.05), (0.07, 0.0), (0.0, -0.06)], place, 0, (0, -1, 0.5))
    blind_roundel(detail, (0.0, 4.25), 0.46, place)


def build_passage(stone, trim):
    """Проход сквозь простенок с изломом на 36°: от стены одной капеллы до стены другой."""
    c, s = math.cos(HALF_SECTOR), math.sin(HALF_SECTOR)
    reach = OUTER_CHORD + SIDE_X
    start = Vector((reach * c + CHAPEL_HALF * s, -reach * s + CHAPEL_HALF * c))
    elbow = start.x + math.tan(HALF_SECTOR) * -start.y
    start.x -= elbow
    curve = PASSAGE.curve()
    first, bend = [], []
    for u, w in curve:
        # Стена прохода идёт поперёк капеллы до плоскости излома y = 0
        p = Vector((start.x + c * u, start.y - s * u))
        first.append(Vector((*p, w)))
        bend.append(Vector((p.x + math.tan(HALF_SECTOR) * -p.y, 0.0, w)))
    last = [Vector((p.x, -p.y, p.z)) for p in first]
    grid(stone, [first, bend, last], 0, lambda p: Vector((-p.x, 0, 1.5 - p.z)), smooth=False)
    moulding(trim, Arch(0.8 / c, 0.95, 2.0, 6, base=0.0), mirrored([(0.03, 0.12), (-0.05, 0.12), (-0.10, 0.06)]), rib_place((0, 0), (1, 0)), 0, (0, -1, 0))
    print("PASSAGE elbow radius", round(elbow, 4))


forge.clear()
M = plan.materials()
S, T, D, L = M["STONE"], M["TRIM"], M["SHADE"], M["LEAD"]
WALL = {"Wall": [S], "Trim": [T], "Detail": [T, D, L], "Tracery": [M["TRACERY"]], "Glass": [M["GLASS"]]}
CHORD_HALF = RING_INNER * math.sin(HALF_SECTOR)
plan.spaced({
    "act3_choir_pier": (build_pier, {"Core": [S, D], "Shafts": [T]}),
    "act3_choir_bay": (high_bay(BAY / 2, 1.5, 3, 1.05), WALL),
    "act3_apse_bay": (high_bay(CHORD_HALF, 0.88, 2, 0.78), WALL | {"Parapet": [T]}),
    "act3_aisle_vault": (build_aisle_vault, {"VaultWeb": [S], "Ribs": [T]}),
    "act3_aisle_rib": (build_aisle_rib, {"Ribs": [T]}),
    "act3_ambulatory_vault": (build_ambulatory_vault, {"VaultWeb": [S], "Ribs": [T]}),
    "act3_apse_vault": (build_apse_vault, {"VaultWeb": [S], "Ribs": [T]}),
    "act3_aisle_respond": (build_respond, {"Core": [S], "Shafts": [T]}),
    "act3_aisle_wall": (build_aisle_wall, WALL),
    "act3_aisle_end": (build_aisle_end, {"Wall": [S], "Trim": [T], "Detail": [T, D]}),
    "act3_aisle_niche": (build_aisle_niche, {"Wall": [S], "Trim": [T], "Detail": [T, D], "Niche": [S, D]}),
    "act3_chapel": (build_chapel, WALL | {"VaultWeb": [S], "Ribs": [T]}),
    "act3_chapel_side": (build_side, {"Wall": [S], "Trim": [T], "Detail": [T, D]}),
    "act3_chapel_side_door": (build_side_door, {"Wall": [S], "Trim": [T], "Detail": [T, D]}),
    "act3_chapel_passage": (build_passage, {"Wall": [S], "Trim": [T]}),
}, ROOT, "act3_choir", 14.0)
