"""Акт V: собор снаружи от земли до желоба: боковой неф с окнами, подножие лестничной башенки, трансепт, западный фасад, башни и апсида.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act5_cathedral.py
Сохраняет assets_raw/models/act5_cathedral.blend и game/assets/models/act5_{aisle_bay,aisle_bay_turret,pier_foot,transept_foot,west_front,tower_west,tower_south,apse}.glb.
Верх собора берётся из модулей Акта IV (build_act4_roof.py, build_act4_tower.py). Начало координат — ось конька на уровне желоба, 21 м от земли; у башен и фасада — земля.
"""
import math
import random
import sys
from pathlib import Path

from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
from act3_plan import engaged_shaft, lancet_window
from act4_plan import BELFRY_WALL, INNER, box, box_at
from act5_plan import UP, gablet, hood, plinth, portal, rose_window, weathering
from build_act4_roof import BAY, DROP, FACE, HALF_TRANSEPT, M, PIER, RISE, ROOF_LEAD, SHELL, TRANSEPT_REACH, slope_sheet
from build_act4_tower import pinnacle
from gothic import (Arch, add_face, along_wall, balustrade, bar, beam, blind_lancet, circle_path, grid, moulding, panel, pierced_panel, slab, stone_block, string_course, turned_wall)

ROOT = TOOLS.parents[1]
GROUND = -21.0                  # земля от желоба
EAVE = -13.2                    # карниз бокового нефа
AISLE = PIER - 0.9              # наружная плоскость бокового нефа, как в build_act4_roof.aisle_roof
SILL = 0.45                     # порог двери башенки над землёй
SIDE_DOOR = Arch(0.60, 0.75, 1.40, 6, base=0.0)   # створка act4_yard_door.glb


def aisle_shell(lead, trim, wall):
    """Общее для травей бокового нефа: кровля, карниз и цоколь. Кровля и карниз те же, что у act4_aisle_roof."""
    slope_sheet(lead, PIER - 1.0, EAVE, FACE, -10.6, 0.0, BAY, 7)
    beam(trim, -BAY / 2, BAY / 2, [(0.0, -13.7), (0.16, -13.4), (0.20, EAVE), (0.20, -13.0), (-0.1, -12.95)], wall, 0)
    plinth(trim, -BAY / 2, BAY / 2, wall, GROUND, 1.0)


def aisle_bay(lead, stone, trim, tracery, glass, leading):
    """Травея южного бокового нефа: двухчастное окно с розеткой между контрфорсами. Y от 0 до BAY, +X наружу."""
    wall = turned_wall(AISLE, BAY / 2, 0.0)
    aisle_shell(lead, trim, wall)
    window = lancet_window(trim, tracery, glass, leading, wall, 0.0, 1.28, GROUND + 2.5, GROUND + 4.9, 1.75, 7)
    pierced_panel(stone, -BAY / 2, BAY / 2, GROUND - 0.2, EAVE, [window], wall)
    hood(trim, 0.0, window[1], wall)
    string_course(trim, -BAY / 2, BAY / 2, GROUND + 1.72, wall)


def aisle_bay_turret(lead, stone, trim, tracery, glass, leading, dark):
    """Травея с подножием лестничной башенки: гранёный выступ с дверью во двор, площадка и три ступени на юг."""
    wall = turned_wall(AISLE, BAY / 2, 0.0)
    aisle_shell(lead, trim, wall)
    panel(stone, -BAY / 2, BAY / 2, GROUND - 0.2, EAVE, wall)
    for u in (-2.2, 2.2):
        blind_lancet(trim, u, 0.30, GROUND + 2.2, GROUND + 5.0, 0.6, wall, 0.12, 0.10, trefoil=True)
    # Половина восьмигранника у стены: дверь — в южной грани
    apothem, center = 1.75, Vector((AISLE, BAY / 2, 0))
    half = apothem * math.tan(math.pi / 8)
    top = GROUND + 4.3
    for angle in (-90.0, -45.0, 0.0, 45.0, 90.0):
        a = math.radians(angle)
        face = turned_wall(center.x + apothem * math.cos(a), center.y + apothem * math.sin(a), angle)
        u0, u1 = -half, half
        if angle == -90.0:
            u0, u1 = 0.0, half
        elif angle == 90.0:
            u0, u1 = -half, 0.0
        if angle == 0.0:
            up = lambda u, w, t, f=face: f(u, w + GROUND + SILL, t)
            pierced_panel(stone, -half, half, -SILL - 0.2, top - GROUND - SILL, [(0.0, SIDE_DOOR, 0.0)], up)
            moulding(trim, SIDE_DOOR, [(0.13, 0.0), (0.12, 0.07), (0.05, 0.07), (0.02, 0.0), (0.0, -0.05)], up, 0, (0, -1, 0.5))
            curve = SIDE_DOOR.curve()
            middle = up(0.0, SIDE_DOOR.spring * 0.7, -0.2)
            grid(stone, [[up(u, w, t) for u, w in curve] for t in (-0.05, -0.55)], 0, lambda c, m=middle: Vector((0, m.y - c.y, m.z - c.z)), smooth=False)
            add_face(dark, [up(u * 1.02, w, -0.54) for u, w in curve], Vector((1, 0, 0)), 0)
            add_face(stone, [up(u, 0.0, t) for u, t in ((-0.6, -0.56), (0.6, -0.56), (0.6, 0.0), (-0.6, 0.0))], UP, 0)
        else:
            panel(stone, u0, u1, GROUND - 0.2, top, face)
            plinth(trim, u0, u1, face, GROUND, 0.9)
            if abs(angle) == 45.0:
                blind_lancet(trim, 0.0, 0.36, GROUND + 1.5, GROUND + 3.0, 0.65, face, 0.10, 0.09, trefoil=True)
        # Углы восьмигранника: выступ t продолжает грань на t * tan(22.5°), иначе между соседними гранями щель
        beam(trim, u0 - (0.067 if u0 else 0), u1 + (0.067 if u1 else 0), [(0.0, top - 0.35), (0.09, top - 0.22), (0.16, top - 0.05), (0.16, top + 0.06), (0.0, top + 0.12)], face, 0)
        # Каменный шатёр прислонён к стене
        p, q, tip = face(u0 - (0.058 if u0 else 0), top + 0.04, 0.14), face(u1 + (0.058 if u1 else 0), top + 0.04, 0.14), Vector((AISLE + 0.02, center.y, top + 1.9))
        add_face(trim, [p, q, tip], (p + q) / 2 - center + UP - Vector((0, 0, top)), 0)
    # Площадка и ступени; по сторонам низкие щёки со скошенным верхом
    front = AISLE + apothem
    x0, half_y = front - 0.02, 1.15
    levels = [(1.25, SILL), (1.59, SILL - 0.15), (1.93, SILL - 0.30)]
    before = 0.0
    for reach, height in levels:
        box(trim, (x0 + before, center.y - half_y, GROUND - 0.2), (x0 + reach, center.y + half_y, GROUND + height), 0, skip=((0, 0, -1), (-1, 0, 0), (0, 1, 0), (0, -1, 0)))
        before = reach
    for s in (-1, 1):
        y0, y1 = sorted((center.y + s * half_y, center.y + s * (half_y + 0.30)))
        box(stone, (x0 - 0.6, y0, GROUND - 0.2), (x0 + 2.05, y1, GROUND + 0.72), 0, skip=((0, 0, -1), (-1, 0, 0)))
        box(trim, (x0 - 0.6, y0 - 0.05, GROUND + 0.72), (x0 + 2.10, y1 + 0.05, GROUND + 0.84), 0, skip=((-1, 0, 0),))


def pier_foot(stone, trim, tracery):
    """Низ устоя аркбутана: цоколь, ниша на южном лице и тяга над ней. Ось — как у act4_flyer."""
    deep, wide = 1.55, 0.55
    outline = [(PIER - deep, -wide), (PIER + deep, -wide), (PIER + deep, wide), (PIER - deep, wide)]
    slab(trim, outline, [(0.20, GROUND - 0.2), (0.20, GROUND + 0.62), (0.10, GROUND + 0.76), (0.10, GROUND + 0.90), (0.0, GROUND + 1.0)], 0, top=False, bottom=False)
    slab(trim, outline, [(0.0, GROUND + 5.1), (0.10, GROUND + 5.18), (0.13, GROUND + 5.32), (0.0, GROUND + 5.48)], 0, top=False, bottom=False)
    south = turned_wall(PIER + deep, 0.0, 0.0)
    blind_lancet(trim, 0.0, 0.32, GROUND + 1.7, GROUND + 3.9, 0.62, south, 0.13, 0.11, trefoil=True)
    # Второй уступ и его щипец
    second = turned_wall(PIER + 1.25, 0.0, 0.0)
    for s in (-1, 1):
        side = turned_wall(PIER, s * wide, 90.0 * s)
        blind_lancet(trim, 0.35 * s, 0.42, GROUND + 6.2, GROUND + 8.3, 0.7, side, 0.13, 0.09, trefoil=True)
    blind_lancet(trim, 0.0, 0.30, -10.0, -7.6, 0.6, second, 0.12, 0.10, trefoil=True)


def transept_foot(stone, trim, tracery, glass, oak, iron):
    """Южный рукав трансепта ниже кровли: портал под вимпергом, аркатура, угловые контрфорсы и стекло розы. Начало — ось Средокрестия на уровне желоба."""
    end = turned_wall(TRANSEPT_REACH, 0.0, 0.0)
    ground = lambda u, w, t: end(u, w + GROUND, t)
    height = 21.0 - DROP
    # Порог вровень с верхней ступенью: двери стоят на камне, а не над землёй
    sill = 0.24
    door = portal(stone, trim, tracery, oak, iron, ground, 0.0, 1.25, 2.9, 2.0, 0.9, 2, base=sill)
    box(trim, (TRANSEPT_REACH - 0.95, -1.88, GROUND - 0.35), (TRANSEPT_REACH, 1.88, GROUND + sill), 0, skip=((1, 0, 0), (0, 0, -1)))
    pierced_panel(stone, -HALF_TRANSEPT, HALF_TRANSEPT, 0.0, height, [door], ground)
    gablet(trim, tracery, ground, 0.0, 2.5, 4.1, 3.6)
    for u0, u1 in ((-HALF_TRANSEPT, -2.0), (2.0, HALF_TRANSEPT)):
        plinth(trim, u0, u1, ground)
        string_course(trim, u0, u1, 5.4, ground)
    for u in (-3.55, 3.55):
        blind_lancet(trim, u, 0.62, 1.7, 3.9, 0.95, ground, 0.17, 0.12, trefoil=True)
    for k in range(8):
        u = -4.55 + 1.3 * k
        if abs(u) > 1.0:
            blind_lancet(trim, u, 0.46, 6.3, 7.7, 0.62, ground, 0.12, 0.10, trefoil=True)
    beam(trim, -HALF_TRANSEPT, HALF_TRANSEPT, [(0.0, height - 0.25), (0.14, height - 0.12), (0.22, height + 0.06), (0.22, height + 0.18), (0.0, height + 0.34)], ground, 0)
    # Стекло и спицы в розе Акта IV: её обвод уже стоит на стене
    rose = lambda u, w, t: end(u, w, t + 0.31)
    rose_window(trim, tracery, glass, rose, (0.0, -4.2), 2.50, 12)
    # Боковина обода до самой стены: снизу, со ступеней портала, за него видно
    hub = rose(0.0, -4.2, 0.0)
    rim = [[rose(u, w, t) for u, w in circle_path((0.0, -4.2), 2.92, 32)] for t in (-0.32, 0.0)]
    grid(trim, rim, 0, lambda c: (c - hub) - Vector((c - hub).dot(rose(0, 0, 1) - rose(0, 0, 0)) * (rose(0, 0, 1) - rose(0, 0, 0))), closed=True)
    # Боковые стенки от крыши бокового нефа до торца
    for s in (-1, 1):
        side = turned_wall(0.0, s * HALF_TRANSEPT, 90.0 * s)
        # Заходит за стену бокового нефа: в углу между ними не остаётся щели
        reach = (AISLE - 1.6, TRANSEPT_REACH)
        u0, u1 = sorted(-s * x for x in reach)
        panel(stone, u0, u1, GROUND - 0.2, -DROP, side)
        plinth(trim, u0, u1, side, GROUND)
        # Угловой контрфорс в два уступа
        y0, y1 = sorted((s * (HALF_TRANSEPT - 0.95), s * (HALF_TRANSEPT + 0.15)))
        for deep, z0, z1 in ((1.45, GROUND - 0.2, GROUND + 6.4), (0.95, GROUND + 6.4, GROUND + 11.2)):
            box(stone, (TRANSEPT_REACH, y0, z0), (TRANSEPT_REACH + deep, y1, z1), 0, skip=((-1, 0, 0), (0, 0, -1), (0, 0, 1)))
            weathering(trim, TRANSEPT_REACH - 0.0, TRANSEPT_REACH + deep, y0, y1, z1, 0.55, (1, 0))
            blind_lancet(trim, 0.0, 0.32, z0 + 1.6, z1 - 1.7, 0.6, turned_wall(TRANSEPT_REACH + deep, (y0 + y1) / 2, 0.0), 0.12, 0.10, trefoil=True)
        slab(trim, [(TRANSEPT_REACH, y0), (TRANSEPT_REACH + 1.45, y0), (TRANSEPT_REACH + 1.45, y1), (TRANSEPT_REACH, y1)], [(0.18, GROUND - 0.2), (0.18, GROUND + 0.62), (0.0, GROUND + 0.9)], 0, top=False, bottom=False)
    for k in range(2):
        box(trim, (TRANSEPT_REACH, -2.1 + 0.3 * k, GROUND - 0.35), (TRANSEPT_REACH + 0.75 - 0.34 * k, 2.1 - 0.3 * k, GROUND + 0.12 * (k + 1)), 0, skip=((-1, 0, 0), (0, 0, -1)))


def west_front(stone, trim, tracery, glass, oak, iron):
    """Средняя часть западного фасада между башнями: глубокий портал, галерея ниш, большая роза и аркатура. Начало — земля под осью конька, плоскость y = -6.95: стекло розы встаёт перед щипцом Акта IV."""
    front = turned_wall(0.0, -6.95, -90.0)
    half = 3.85
    door = portal(stone, trim, tracery, oak, iron, front, 0.0, 1.75, 3.6, 2.7, 1.7, 4)
    pierced_panel(stone, -half, half, 0.0, 9.0, [door], front)
    gablet(trim, tracery, front, 0.0, 3.3, 5.0, 4.4)
    # Галерея: ниши со статуарными столбиками и балюстрада над ними
    panel(stone, -half, half, 9.0, 11.0, front)
    for k in range(7):
        blind_lancet(trim, -3.24 + 1.08 * k, 0.40, 9.3, 10.0, 0.55, front, 0.13, 0.14, trefoil=True)
    for z in (8.95, 10.75):
        string_course(trim, -half, half, z, front)
    balustrade(tracery, -half + 0.05, half - 0.05, lambda u, w, t: front(u, 11.05 + w * 0.85, t + 0.12), 0, step=0.85)
    # Роза
    center, radius = (0.0, 15.2), 2.95
    ring = [(center[0] + (radius + 0.42) * math.cos(math.tau * k / 32), center[1] + (radius + 0.42) * math.sin(math.tau * k / 32)) for k in range(32)]
    outer = [(-half, 11.0), (half, 11.0), (half, 19.0), (-half, 19.0)]
    out = front(0, 0, 1) - front(0, 0, 0)
    # Стена вокруг круга: каждый отрезок обвода тянется к своей стороне прямоугольника
    def edge(u, w):
        du, dw = u - center[0], w - center[1]
        k = min((half / abs(du)) if abs(du) > 1e-6 else 1e9, ((19.0 - center[1]) if dw > 0 else (center[1] - 11.0)) / abs(dw) if abs(dw) > 1e-6 else 1e9)
        return center[0] + du * k, center[1] + dw * k
    for k in range(32):
        a, b = ring[k], ring[(k + 1) % 32]
        c, d = edge(*b), edge(*a)
        corners = [front(*p, 0) for p in (a, b, c, d)]
        add_face(stone, corners, out, 0)
        for corner in outer:
            # Угол прямоугольника попадает внутрь отрезка: закрываем его треугольником
            lo, hi = sorted((math.atan2(d[1] - center[1], d[0]), math.atan2(c[1] - center[1], c[0])))
            at = math.atan2(corner[1] - center[1], corner[0])
            if hi - lo < 1.0 and lo + 1e-4 < at < hi - 1e-4:
                add_face(stone, [front(*d, 0), front(*c, 0), front(*corner, 0)], out, 0)
    rose_window(trim, tracery, glass, front, center, radius, 16)
    for u, w in ((-3.2, 18.35), (3.2, 18.35), (-3.2, 12.05), (3.2, 12.05)):
        bar(tracery, [(u + 0.30 * math.cos(math.tau * k / 10), w + 0.30 * math.sin(math.tau * k / 10)) for k in range(10)], 0.09, -0.01, 0.12, front, 0, closed=True)
    # Аркатура под щипцом
    panel(stone, -half, half, 19.0, 21.9, front)
    string_course(trim, -half, half, 18.95, front)
    for k in range(6):
        blind_lancet(trim, -3.15 + 1.26 * k, 0.48, 19.5, 20.6, 0.62, front, 0.13, 0.12, trefoil=True)
    beam(trim, -half, half, [(0.0, 21.5), (0.14, 21.62), (0.22, 21.8), (0.22, 21.95), (-0.4, 22.05)], front, 0)
    for u0, u1 in ((-half, -2.95), (2.95, half)):
        plinth(trim, u0, u1, front)
    for k in range(3):
        box(trim, (-3.6 + 0.3 * k, -6.95 - 1.5 + 0.38 * k, -0.2), (3.6 - 0.3 * k, -6.95, 0.13 * (k + 1)), 0, skip=((0, 1, 0), (0, 0, -1)))


HALF_TOWER = INNER + BELFRY_WALL


def tower_buttress(stone, trim, u, top=None, seed=1):
    """Контрфорс угла башни в три уступа, те же размеры, что в build_act4_roof.tower_flank. top — выше этой отметки он обрушен."""
    stages = ((1.7, -0.2, 9.0), (1.3, 9.0, 16.0), (0.95, 16.0, 19.1))
    for deep, z0, z1 in stages:
        if top is not None and z0 >= top:
            break
        broken = top is not None and top < z1
        high = top if broken else z1
        # Спинка нужна: у угла башни контрфорс выступает за стену на 8 см, и со двора в эту щель было бы видно насквозь
        box(stone, (0.0, u - 0.58, z0), (deep, u + 0.58, high), 0, skip=((0, 0, -1), (0, 0, 1)))
        if broken:
            # Рваный верх: кладка ступенями, камни сидят в теле контрфорса
            rng = random.Random(seed)
            add_face(stone, [Vector((x, y, high)) for x, y in ((0.0, u - 0.58), (deep, u - 0.58), (deep, u + 0.58), (0.0, u + 0.58))], UP, 0)
            for i in range(4):
                for j in range(3):
                    tall = rng.uniform(0.25, 0.5) + max(0.0, 1.5 - 0.62 * i) * rng.uniform(0.6, 1.0)
                    size = (deep / 4 + 0.02, 0.40, tall)
                    stone_block(stone, Matrix.Translation((deep * (i + 0.5) / 4, u - 0.39 + 0.39 * j, high + tall / 2 - 0.08)), size, rng)
            break
        weathering(trim, 0.0, deep, u - 0.58, u + 0.58, z1, 0.60, (1, 0))
        face = turned_wall(deep, u, 0.0)
        blind_lancet(trim, 0.0, 0.34, max(z0, 0.0) + 1.6, z1 - 1.5, 0.62, face, 0.13, 0.11, trefoil=True)
    slab(trim, [(0.0, u - 0.58), (1.7, u - 0.58), (1.7, u + 0.58), (0.0, u + 0.58)], [(0.20, -0.2), (0.20, 0.62), (0.10, 0.80), (0.0, 1.0)], 0, top=False, bottom=False)


def tower_side(stone, trim, tracery, glass, leading, oak, iron, has_portal, broken=None):
    """Сторона западной башни от земли до звонницы, лицо в +X. Уступы, тяги и верхние ниши — как у act4_tower_flank."""
    place = along_wall()
    half = HALF_TOWER
    if has_portal:
        door = portal(stone, trim, tracery, oak, iron, place, 0.0, 1.35, 3.1, 2.3, 1.3, 3)
        pierced_panel(stone, -half, half, -0.2, 6.75, [door], place)
        gablet(trim, tracery, place, 0.0, 2.7, 4.2, 3.6)
        spans = ((-half, -2.35), (2.35, half))
        for k in range(2):
            box(trim, (0.0, -2.7 + 0.3 * k, -0.2), (0.95 - 0.38 * k, 2.7 - 0.3 * k, 0.13 * (k + 1)), 0, skip=((-1, 0, 0), (0, 0, -1)))
    else:
        window = lancet_window(trim, tracery, glass, leading, place, 0.0, 1.05, 2.3, 4.0, 1.5, 7)
        pierced_panel(stone, -half, half, -0.2, 6.75, [window], place)
        hood(trim, 0.0, window[1], place)
        spans = ((-half, half),)
    for u0, u1 in spans:
        plinth(trim, u0, u1, place)
    for u in (-3.7, 3.7):
        blind_lancet(trim, u, 0.80, 1.8, 4.3, 1.2, place, 0.20, 0.13, trefoil=True)
    # Второй ярус: большое двухчастное окно и ниши
    window = lancet_window(trim, tracery, glass, leading, place, 0.0, 1.45, 8.2, 11.0, 2.0, 7)
    pierced_panel(stone, -half, half, 6.75, 13.75, [window], place)
    hood(trim, 0.0, window[1], place)
    for u in (-3.7, 3.7):
        blind_lancet(trim, u, 0.80, 8.0, 11.2, 1.3, place, 0.22, 0.14, trefoil=True)
    # Третий: частая аркатура под звонницей
    panel(stone, -half, half, 13.75, 21.0, place)
    for u in (-3.9, -1.3, 1.3, 3.9):
        blind_lancet(trim, u, 0.85, 14.8, 17.6, 1.3, place, 0.22, 0.14, trefoil=True)
        for s in (-1, 1):
            engaged_shaft(trim, place(u + s * 1.12, 14.0, 0.05), 0.0, 0.07, 18.6, 14.0)
    for z in (6.6, 13.6, 19.9):
        string_course(trim, -half, half, z, place)
    # Консоль под угловым контрфорсом звонницы: он выступает из стены с высоты 19 м
    for s in (-1, 1):
        u0, u1 = sorted((s * 5.94, s * (half + 0.12)))
        box(trim, (0.0, u0, 18.72), (1.0, u1, 19.02), 0, skip=((-1, 0, 0),))
    for u in (-half + 0.5, half - 0.5):
        tower_buttress(stone, trim, u, broken if broken and u < 0 else None)


def tower_south(stone, trim, tracery, glass, leading, oak, iron):
    """Южная сторона юго-западной башни. Верх её западного контрфорса обрушен: из этой кладки сложен завал в воротах."""
    tower_side(stone, trim, tracery, glass, leading, oak, iron, False, 9.6)
    # Рана на стене там, где контрфорс держался: выбитые камни
    rng = random.Random(12)
    u = -HALF_TOWER + 0.5
    for k in range(13):
        z = 11.0 + 0.62 * k
        for j in range(2):
            if rng.random() < 0.78:
                size = (rng.uniform(0.22, 0.55) * (1.0 - k / 26), rng.uniform(0.42, 0.62), rng.uniform(0.34, 0.52))
                stone_block(stone, Matrix.Translation((size[0] * 0.3, u - 0.27 + 0.54 * j + rng.uniform(-0.05, 0.05), z)), size, rng)


CHOIR_SECTOR = 36.0


def apse(lead, stone, trim, tracery, glass, leading):
    """Восточное полукружие: стена хора с окнами, гранёная кровля и низкий деамбулаторий. Начало — ось последней травеи на уровне желоба, полукружие уходит в +Y."""
    half_angle = math.radians(CHOIR_SECTOR / 2)
    low_circle, high_circle = AISLE / math.cos(half_angle), FACE / math.cos(half_angle)
    ring = lambda r, k, z: Vector((r * math.cos(math.radians(CHOIR_SECTOR * k)), r * math.sin(math.radians(CHOIR_SECTOR * k)), z))
    tip = Vector((0, 0, RISE))
    for k in range(5):
        angle = CHOIR_SECTOR * (k + 0.5)
        a = math.radians(angle)
        # Высокая стена. Грани начинаются от прямых стен хора, поэтому радиус вершин — FACE
        for r, z0, z1, half, sill, spring, rise in ((FACE, -DROP, -0.02, 1.0, -8.6, -4.2, 1.8), (AISLE, GROUND - 0.2, EAVE, 1.28, GROUND + 2.5, GROUND + 4.9, 1.75)):
            apothem, reach = r * math.cos(half_angle), r * math.sin(half_angle)
            wall = turned_wall(apothem * math.cos(a), apothem * math.sin(a), angle)
            window = lancet_window(trim, tracery, glass, leading, wall, 0.0, half, sill, spring, rise, 6)
            pierced_panel(stone, -reach, reach, z0, z1, [window], wall)
            if r == FACE:
                beam(trim, -reach, reach, [(0.0, -1.10), (0.10, -0.95), (0.10, -0.80), (0.30, -0.42), (0.34, -0.26), (0.34, -0.10), (0.05, 0.02), (-0.4, 0.02)], wall, 0)
                balustrade(tracery, -reach + 0.35, reach - 0.35, lambda u, w, t, f=wall: f(u, w, t - 0.15), 0, step=0.74)
            else:
                hood(trim, 0.0, window[1], wall)
                plinth(trim, -reach, reach, wall, GROUND, 1.0)
                string_course(trim, -reach, reach, GROUND + 1.72, wall)
                beam(trim, -reach, reach, [(0.0, -13.7), (0.16, -13.4), (0.20, EAVE), (0.20, -13.0), (-0.1, -12.95)], wall, 0)
        # Кровли: шатёр полукружия и скат деамбулатория
        p, q = ring(5.6, k, 0.02), ring(5.6, k + 1, 0.02)
        add_face(lead, [p, q, tip], (p + q) / 2 + UP * 6, 0)
        add_face(lead, [ring(FACE, k, 0.0), ring(FACE, k + 1, 0.0), q, p], UP, 0)
        low = [ring(AISLE - 0.1, k, EAVE), ring(AISLE - 0.1, k + 1, EAVE), ring(FACE, k + 1, -10.6), ring(FACE, k, -10.6)]
        add_face(lead, low, (low[0] + low[1]) / 2 + UP * 30, 0)
        for f in (0.2, 0.4, 0.6, 0.8):
            for lines in ((p.lerp(q, f), tip), (low[0].lerp(low[1], f), low[3].lerp(low[2], f))):
                foot, head = lines
                along = (head - foot).normalized()
                side = (q - p).normalized() * 0.05
                normal = side.cross(along)
                normal = (normal if normal.z > 0 else -normal).normalized() * 0.055
                grid(lead, [[c - side, c - side * 0.7 + normal, c + side * 0.7 + normal, c + side] for c in (foot, head)], 0, lambda c, n=normal: n, smooth=False)
        if k:
            at = ring(FACE - 0.15, k, 0)
            pinnacle(trim, tracery, at.x, at.y, -0.05, 0.74, 3.9)


LEADING = [M["TRIM"], M["SHADE"], M["LEAD"]]
WINDOWED = {**SHELL, "Glass": [M["GLASS"]], "Leading": LEADING}
DOORS = {"Oak": [M["OAK"]], "Iron": [M["IRON"]]}
MODULES = {
    "act5_aisle_bay": (aisle_bay, {"Lead": [ROOF_LEAD], **WINDOWED}),
    "act5_aisle_bay_turret": (aisle_bay_turret, {"Lead": [ROOF_LEAD], **WINDOWED, "Dark": [M["GLASS"]]}),
    "act5_pier_foot": (pier_foot, SHELL),
    "act5_transept_foot": (transept_foot, {**SHELL, "Glass": [M["GLASS"]], **DOORS}),
    "act5_west_front": (west_front, {**SHELL, "Glass": [M["GLASS"]], **DOORS}),
    "act5_tower_west": (lambda *parts: tower_side(*parts, True), {**WINDOWED, **DOORS}),
    "act5_tower_south": (tower_south, {**WINDOWED, **DOORS}),
    "act5_apse": (apse, {"Lead": [ROOF_LEAD], **WINDOWED}),
}

if __name__ == "__main__":
    plan.spaced(MODULES, ROOT, "act5_cathedral", 40.0)
