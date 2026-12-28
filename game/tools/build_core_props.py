"""Фонарь игрока, решётка-порткулис и камень Крипты: пучковая опора, ребро свода, саркофаг, обломки, висячая цепь.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_core_props.py                    всё
    blender --background --factory-startup --python game/tools/build_core_props.py -- gothic_lantern  только названное
Сохраняет assets_raw/models/core_props.blend (только при полной сборке) и game/assets/models/*.glb.
Все тела замкнуты: у каждого ребра ровно две грани, иначе сборка падает.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge
from forge import add_empty, block, circle, hoop, lathe, prism, rect, sweep
from gothic import Arch, chamfered, crocket, slab

ROOT = TOOLS.parents[1]
V = lambda *p: Vector(p)
UP = Vector((0, 0, 1))
ALONG_Y = Matrix.Rotation(-math.pi / 2, 4, "X")
AT = Matrix.Translation


def solid(collection, name, bm, materials, parent=None, location=(0, 0, 0), sharp_angle=38.0):
    """Меш из замкнутых тел: лица наружу, дуги гладкие, рёбра профилей острые."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    loose = [e for e in bm.edges if not e.is_manifold]
    assert not loose, "%s: незамкнутых рёбер %d, первое у %s" % (name, len(loose), loose[0].verts[0].co[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True
    obj = forge.add_mesh(collection, name, bm, materials[0], location, parent)
    for mat in materials[1:]:
        obj.data.materials.append(mat)
    obj.data.set_sharp_from_angle(angle=math.radians(sharp_angle))
    return obj


def link(bm, matrix, length, width, wire, section):
    """Кованое звено из восьми отрезков: длинная ось Z, плоскость XZ. length и width — снаружи, wire — половина толщины прута."""
    bend = width / 2 - wire
    straight = length / 2 - wire - bend
    path = [V(bend * math.cos(a), 0, math.copysign(straight, s) + bend * math.sin(a))
            for s, start in ((1, 0.0), (-1, math.pi)) for a in (start + math.pi * k / 3 for k in range(4))]
    first = len(bm.verts)
    sweep(bm, path, section, V(0, 1, 0), closed=True)
    bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts[first:])


# ---------------------------------------------------------------- фонарь
# Начало координат — в кольце подвеса. На эти числа опираются player.gd (шторка, пламя), FloorLantern.tscn и кровь в manga_viewmodel:
# стойки post_a и post_b, кольцо выше ring_bottom, звенья ниже chain_top.
CAGE = 0.078                      # радиус круга, на котором стоят шесть стоек
CAGE_TOP, CAGE_BOTTOM = -0.146, -0.302
HINGE = (-0.068, -0.039, -0.225)  # ось шторки, она же стойка post_b
FORGED = rect(0.0076, 0.0076)
HEX = Matrix.Rotation(math.pi / 6, 4, "Z")
# Нижний край ажурной плиты над окном: левая половина стрельчатого трилистника, (u, z)
TREFOIL = [(-0.0305, -0.208), (-0.0275, -0.189), (-0.0175, -0.1835), (-0.0100, -0.1890), (-0.0145, -0.1740), (0.0, -0.1555)]


def cage_point(k, radius=CAGE):
    a = math.pi / 6 + k * math.pi / 3
    return V(radius * math.cos(a), radius * math.sin(a), 0)


def build_lantern(collection):
    root = add_empty(collection, "LanternRoot")
    bm = bmesh.new()
    for k in range(6):
        link(bm, AT((0, 0, 0.059 + 0.035 * k)) @ Matrix.Rotation(math.pi / 2 * ((k + 1) % 2), 4, "Z"), 0.050, 0.028, 0.0038, FORGED)
    # Прут квадратный: боковые грани звена ловят блик, и цепь читается в темноте
    solid(collection, "LanternChain", bm, [IRON], root)

    bm = bmesh.new()
    # Кольцо подвеса и серьга, на которой висит навершие
    hoop(bm, AT((0, 0, 0.015)) @ ALONG_Y, [(0.032 + x, z) for x, z in rect(0.0100, 0.0110)], 12)
    link(bm, AT((0, 0, -0.0265)) @ Matrix.Rotation(math.pi / 2, 4, "Z"), 0.044, 0.026, 0.0038, FORGED)
    # Ступенчатая шестигранная крышка с вогнутыми скатами и навершием
    lathe(bm, HEX, [(0.074, -0.151), (0.098, -0.149), (0.098, -0.141), (0.088, -0.137), (0.086, -0.129), (0.054, -0.110), (0.031, -0.086), (0.018, -0.066),
                    (0.021, -0.061), (0.013, -0.055), (0.004, -0.043)], 6)
    for k in range(6):
        out = cage_point(k, 1.0)
        # Крабб на ребре крышки и пинакль на углу карниза
        crocket(bm, [out * 0.050 + UP * -0.112, out * 0.066 + UP * -0.114, out * 0.074 + UP * -0.099, out * 0.052 + UP * -0.097], 0.0038, 0.6)
        lathe(bm, AT(out * 0.0915) @ Matrix.Rotation(math.atan2(out.y, out.x), 4, "Z"), [(0.0065, -0.143), (0.0095, -0.129), (0.0015, -0.101)], 4)
        lathe(bm, AT(cage_point(k)), [(0.0085, CAGE_BOTTOM + 0.0005), (0.0085, CAGE_TOP - 0.0005)], 8)
        # Окно: плита с трилистником между стойками
        a, b = cage_point(k), cage_point(k + 1)
        middle, along = (a + b) / 2, (b - a).normalized()
        edge = TREFOIL + [(-u, z) for u, z in reversed(TREFOIL[:-1])]
        part = bmesh.new()
        prism(part, [(-0.0365, -0.208), *edge, (0.0365, -0.208), (0.0365, -0.1465), (-0.0365, -0.1465)], -0.0026, 0.0026)
        join(bm, part, AT(middle) @ Matrix.Rotation(math.atan2(along.y, along.x), 4, "Z"))
    # Чаша: поддон, гранёное дно и капля
    lathe(bm, HEX, [(0.002, -0.406), (0.013, -0.393), (0.007, -0.381), (0.026, -0.367), (0.050, -0.359), (0.084, -0.329), (0.086, -0.321),
                    (0.098, -0.317), (0.098, -0.304), (0.088, -0.2985)], 6)
    # Держатель фитиля
    lathe(bm, Matrix.Identity(4), [(0.020, -0.3005), (0.030, -0.283), (0.022, -0.280), (0.011, -0.276), (0.008, -0.262)], 8)
    solid(collection, "LanternBody", bm, [IRON], root, sharp_angle=50.0)

    bm = bmesh.new()
    lathe(bm, Matrix.Identity(4), [(0.012, -0.262), (0.028, -0.250), (0.034, -0.232), (0.030, -0.208), (0.019, -0.184), (0.008, -0.162), (0.0015, -0.146)], 10)
    solid(collection, "LanternCore", bm, [FLAME], root)

    # Шторка закрывает два окна со стороны игрока. Складка идёт по передней стойке, петли надеты на стойку post_b
    pivot = add_empty(collection, "ShutterPivot", HINGE, root)
    bm = bmesh.new()
    plan = lambda apothem: [V(*(p.xy - V(*HINGE[:2]))) for p in (cage_point(k, apothem / math.cos(math.pi / 6)) for k in (3, 4, 5))]
    for inner, outer, low, high in ((0.0790, 0.0830, -0.074, 0.074), (0.0825, 0.0865, -0.066, -0.052), (0.0825, 0.0865, 0.052, 0.066)):
        outline = plan(inner) + plan(outer)[::-1]
        rings = [[bm.verts.new((*p, z)) for p in outline] for z in (low, high)]
        for i in range(6):
            bm.faces.new((rings[0][i], rings[0][(i + 1) % 6], rings[1][(i + 1) % 6], rings[1][i]))
        for ring in rings:
            for quad in ((0, 1, 4, 5), (1, 2, 3, 4)):
                bm.faces.new([ring[i] for i in quad])
    folds = plan(0.0830)
    for a, b in zip(folds, folds[1:]):
        # Накладная стрелка на каждой створке
        middle, along = (a + b) / 2, (b - a).normalized()
        out = V(along.y, -along.x, 0)
        arch = Arch(0.022, 0.036, -0.002, 2, base=-0.042)
        path = [V(*(middle + along * u), w) + out * 0.001 for u, w in arch.curve()]
        sweep(bm, path, rect(0.005, 0.005), out)
    for z in (-0.059, 0.059):
        hoop(bm, AT((0, 0, z)), [(0.0092, -0.008), (0.0135, -0.008), (0.0135, 0.008), (0.0092, 0.008)], 8)
    end = folds[-1]
    lathe(bm, AT((end.x - 0.012, end.y - 0.004, 0)) @ Matrix.Rotation(-math.pi / 6, 4, "Z") @ ALONG_Y.inverted(), [(0.003, 0.0), (0.007, 0.008), (0.002, 0.014)], 8)
    solid(collection, "LanternShutter", bm, [IRON], pivot)


def join(bm, part, matrix):
    """Переносит тело part в bm."""
    bmesh.ops.transform(part, matrix=matrix, verts=part.verts)
    mesh = bpy.data.meshes.new("part")
    part.to_mesh(mesh)
    part.free()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


# ---------------------------------------------------------------- решётка
GATE_HALF = 2.0          # половина проёма
GATE_TOP = 4.29
RAILS = (0.45, 1.35, 2.25, 3.15, 4.05)
CHAIN_X = -0.16          # цепь уходит в кладку над этой точкой: ChainPort в Act1_Crypt.tscn


def build_portcullis(collection):
    bars, trim = bmesh.new(), bmesh.new()
    xs = [-1.5 + 0.5 * k for k in range(7)]
    spear = [(0.002, -0.05), (0.052, 0.10), (0.030, 0.19), (0.036, 0.22)]
    for x in xs:
        lathe(bars, AT((x, 0, 0)), spear + [(0.036, GATE_TOP - 0.02)], 8)
    for side in (-1, 1):
        # Стойки рамы ходят в пазах стены
        block(bars, (side * (GATE_HALF - 0.055), 0, (0.20 + GATE_TOP) / 2), (0.15, 0.13, GATE_TOP - 0.20), 0.0)
        lathe(bars, AT((side * (GATE_HALF - 0.065), 0, 0)), [(0.002, -0.05), (0.066, 0.12), (0.045, 0.21)], 8)
    for z in RAILS:
        height = 0.15 if z in (RAILS[0], RAILS[-1]) else 0.10
        sweep(bars, [V(-GATE_HALF - 0.09, -0.028, z), V(GATE_HALF + 0.09, -0.028, z)],
              [(-height / 2, -0.034), (height / 2, -0.034), (height / 2, 0.022), (height / 2 - 0.014, 0.036), (-height / 2 + 0.014, 0.036), (-height / 2, 0.022)], V(0, -1, 0))
        for x in xs:
            # Скоба держит прут на поперечине, спереди её стягивает гранёная заклёпка
            block(trim, (x, 0.0, z), (0.10, 0.145, 0.055), 0.0)
            bmesh.ops.create_cone(trim, cap_ends=True, segments=4, radius1=0.030, radius2=0.0, depth=0.034, matrix=AT((x, -0.088, z)) @ ALONG_Y.inverted())
    # Проушины: за среднюю тянет цепь, она стоит точно под горловиной
    for x in (CHAIN_X, -1.25, 1.25):
        block(trim, (x, 0, GATE_TOP - 0.10), (0.13, 0.10, 0.14), 0.0)
        hoop(trim, AT((x, 0, GATE_TOP + 0.03)) @ ALONG_Y, [(0.062 + u, w) for u, w in circle(0.018, 5)], 8)
    solid(collection, "PortcullisBars", bars, [GATE], sharp_angle=50.0)
    solid(collection, "PortcullisTrim", trim, [GATE])


# ---------------------------------------------------------------- опора и ребро свода
# Общие для них отметки. Потолок Крипты двускатный: RoofSlopeLeft и RoofSlopeRight в Act1_Crypt.tscn
COLUMN_X = 3.5
WALL_X = 5.0
IMPOST_HALF = 0.55       # плечо опоры над абакой, из него выходят обе арки
SPRING = 3.12            # верх абаки
RISE = 3.62               # стрела большой арки: заметно острее полукруга
RIDGE, SLOPE = 7.30, math.tan(math.radians(30))
SINK = 0.12              # на сколько камень заходит в потолок


def ceiling(x):
    return RIDGE - SLOPE * abs(x)


def cluster(grow):
    """План пучка: по осям толстые колонки, по диагоналям тонкие. Возвращает точки (x, y) по кругу, последняя точка колонки — край паза."""
    points = []
    for k in range(8):
        facing = k * math.pi / 4
        radius, count = ((0.165, 5), (0.105, 4))[k % 2]
        center = Vector((math.cos(facing), math.sin(facing))) * (0.395 if k % 2 == 0 else 0.43)
        for i in range(count):
            a = facing + math.radians(-100 + 200 * i / (count - 1))
            points.append(center + Vector((math.cos(a), math.sin(a))) * (radius + grow))
    return points


GROOVES = (4, 8, 13, 17, 22, 26, 31, 35)


def build_column(collection):
    stone, shafts, leaves = bmesh.new(), bmesh.new(), bmesh.new()
    square = lambda half, cut: chamfered(-half, half, half, cut)
    slab(stone, square(0.66, 0.20), [(0.0, 0.0), (0.0, 0.26), (-0.04, 0.32), (-0.04, 0.40), (-0.08, 0.46)], 0)
    # Абака и плечо, на которое опираются арки: верх плеча уходит в скат потолка
    slab(stone, square(0.66, 0.20), [(-0.06, SPRING - 0.24), (0.04, SPRING - 0.16), (0.08, SPRING - 0.10), (0.08, SPRING - 0.03), (0.04, SPRING)], 0)
    slab(stone, chamfered(-IMPOST_HALF, IMPOST_HALF, 0.40, 0.10), [(0.0, SPRING - 0.01), (0.0, 5.99)], 0)

    # База, ствол и капитель одним телом: профиль обходит весь пучок
    rows = [(0.10, 0.45), (0.115, 0.50), (0.09, 0.55), (0.035, 0.58), (0.06, 0.63), (0.02, 0.68), (0.0, 0.72),
            (0.0, SPRING - 0.90), (0.035, SPRING - 0.87), (0.035, SPRING - 0.82), (0.0, SPRING - 0.79), (0.03, SPRING - 0.56), (0.13, SPRING - 0.21)]
    rings = [[shafts.verts.new((*p, z)) for p in cluster(grow)] for grow, z in rows]
    count = len(rings[0])
    for lower, upper in zip(rings, rings[1:]):
        for i in range(count):
            shafts.faces.new((lower[i], lower[(i + 1) % count], upper[(i + 1) % count], upper[i])).material_index = 1 if i in GROOVES else 0
    shafts.faces.new(rings[0][::-1])
    shafts.faces.new(rings[-1])

    # Резные листья капители под углами и осями абаки
    for k in range(8):
        a = k * math.pi / 4
        out, reach = V(math.cos(a), math.sin(a), 0), 0.0 if k % 2 == 0 else -0.03
        for low, high, start in ((SPRING - 0.72, SPRING - 0.30, 0.565 + reach),):
            quad = [out * start + UP * low, out * (start + 0.10) + UP * (high - 0.16), out * (start + 0.21) + UP * (high - 0.02), out * (start + 0.05) + UP * high]
            crocket(leaves, quad, 0.055, 0.7)
    solid(collection, "ColumnStone", stone, [CARVED])
    solid(collection, "ColumnShafts", shafts, [MOULD, SHADE], sharp_angle=50.0)
    solid(collection, "ColumnLeaves", leaves, [MOULD])


def diaphragm(bm, center, arch, size):
    """Подпружная арка со стенкой до самого потолка. Сечение: вал снизу, выкружка, полка и щека стенки."""
    section = [(0.0, 0.10), (0.07, 0.17), (0.24, 0.17), (0.24, 0.26)]
    section = [(o * size, t * size) for o, t in section]
    columns = [([(center + u, w) for u, w in arch.curve(o)], t) for o, t in section]
    rings = []
    for i in range(len(columns[0][0])):
        face = [(*curve[i], t) for curve, t in columns]
        x, _, t = face[-1]
        face.append((x, ceiling(x) + SINK, t))
        ring = face + [(x, z, -t) for x, z, t in reversed(face)]
        rings.append([bm.verts.new((x, t, z)) for x, z, t in ring])
    n = len(rings[0])
    for p, q in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((p[k], p[(k + 1) % n], q[(k + 1) % n], q[k])).material_index = 1 if k in (3, 5) else 0
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1][::-1])


def build_rib(collection):
    bm = bmesh.new()
    inner = COLUMN_X - IMPOST_HALF
    diaphragm(bm, 0.0, Arch(inner, RISE, SPRING - 0.02, 8), 1.0)
    # Малые арки от опоры к стене
    half = (WALL_X - COLUMN_X - IMPOST_HALF) / 2
    for side in (-1, 1):
        diaphragm(bm, side * (WALL_X - half), Arch(half, 0.80, SPRING - 0.02, 3), 0.8)
    # Замковый камень с розеткой
    apex = SPRING - 0.02 + RISE
    lathe(bm, AT((0, 0, apex)), [(0.05, -0.27), (0.15, -0.20), (0.15, -0.17), (0.27, -0.14), (0.29, -0.04), (0.24, 0.10)], 12)
    solid(collection, "VaultRib", bm, [MOULD, CARVED])


# ---------------------------------------------------------------- саркофаг
def arcade(count, step, sill, spring, rise, top):
    """Контур (u, w) глухой аркады: столбики стоят на цоколе, над ними перемычка."""
    half = step / 2 - 0.028
    arch = Arch(half, rise, spring, 4)
    width = count * step / 2 + 0.028
    outline = [(-width, sill)]
    for i in range(count):
        center = (i - (count - 1) / 2) * step
        head = [(center + u, w) for u, w in arch.curve()]
        outline += [(center - half, sill), *head, (center + half, sill)]
    return outline + [(width, sill), (width, top), (-width, top)]


def build_tomb(collection):
    chest, detail, lid = bmesh.new(), bmesh.new(), bmesh.new()
    slab(chest, chamfered(-1.19, 1.19, 0.63, 0.07), [(0.0, 0.0), (0.0, 0.15), (-0.05, 0.27)], 0)
    slab(chest, chamfered(-0.98, 0.98, 0.50, 0.02), [(0.0, 0.25), (0.0, 0.80)], 1)
    # Карниз выступает над аркадой и столбами и поднимается к крышке пологим скатом
    slab(chest, chamfered(-1.06, 1.06, 0.55, 0.05), [(0.03, 0.765), (0.08, 0.81), (0.08, 0.86), (0.0, 0.905)], 0)
    for turn, reach, count, step in ((0, 0.50, 5, 0.372), (math.pi, 0.50, 5, 0.372), (math.pi / 2, 0.98, 2, 0.45), (-math.pi / 2, 0.98, 2, 0.45)):
        part = bmesh.new()
        prism(part, arcade(count, step, 0.255, 0.52, 0.21, 0.785), -reach - 0.045, -reach + 0.01)
        join(detail, part, Matrix.Rotation(turn, 4, "Z"))
        if count == 5:
            # Памятная доска в среднем пролёте: в неё вбита пластина цепи, на тёмной нише цепь терялась. Доска входит в столбики: в узкой щели сбоку контур рвался в точки
            part = bmesh.new()
            prism(part, [(-0.165, 0.25), (0.165, 0.25), (0.165, 0.50), (0.0, 0.63), (-0.165, 0.50)], -reach - 0.022, -reach + 0.01)
            join(detail, part, Matrix.Rotation(turn, 4, "Z"))
    for sx in (-1, 1):
        for sy in (-1, 1):
            # Без фаски: на грани в пару сантиметров она рисуется пунктиром
            block(detail, (sx * 1.0, sy * 0.505, 0.52), (0.13, 0.13, 0.525), 0.0)
    # Крышка врезана в скат карниза: ни щели, ни свеса, ни мелких уступов, контур которых рябит при ходьбе.
    # Грани сходятся под углом больше 53°: контур на стыке полный. Стык положе рисуется бледной линией
    slab(lid, chamfered(-1.11, 1.11, 0.60, 0.08), [(0.0, 0.865), (0.0, 1.02), (-0.17, 1.10)], 0)
    # Рельефный крест с расширенными концами
    part = bmesh.new()
    arm, flare = 0.045, 0.095
    cross = [(-0.86, -flare), (-0.76, -arm), (0.28, -arm), (0.28, -0.28), (0.23, -0.37), (0.42, -0.37), (0.37, -0.28), (0.37, -arm), (0.76, -arm), (0.86, -flare)]
    prism(part, cross + [(x, -y) for x, y in reversed(cross)], -1.145, -1.09)
    join(lid, part, Matrix.Rotation(-math.pi / 2, 4, "X"))
    # Грани плоские: на сглаженном скосе белая кромка рвётся в ползущие крапины
    solid(collection, "TombChest", chest, [CARVED, SHADE], sharp_angle=15.0)
    solid(collection, "TombDetail", detail, [MOULD])
    solid(collection, "TombLid", lid, [MOULD], sharp_angle=15.0)


# ---------------------------------------------------------------- обломки
def shard(bm, spot, size, turn, rng, cuts):
    """Тёсаный камень, у которого сколоты углы и рёбра. Лежит на полу, низ чуть утоплен."""
    part = bmesh.new()
    bmesh.ops.create_cube(part, size=1.0, matrix=Matrix.Diagonal((*size, 1.0)))
    for _ in range(cuts):
        corner = Vector([rng.choice((-1, 1)) for _ in range(3)])
        normal = Vector([c * rng.uniform(0.25, 1.0) for c in corner]).normalized()
        reach = sum(abs(n) * s / 2 for n, s in zip(normal, size))
        cut = bmesh.ops.bisect_plane(part, geom=part.verts[:] + part.edges[:] + part.faces[:], plane_co=normal * reach * rng.uniform(0.66, 0.84), plane_no=normal, clear_outer=True)
        rim = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if len(rim) > 2:
            bmesh.ops.contextual_create(part, geom=rim)
    bmesh.ops.remove_doubles(part, verts=part.verts, dist=0.004)
    bmesh.ops.transform(part, matrix=Matrix.Rotation(turn[2], 4, "Z") @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X"), verts=part.verts)
    low = min(v.co.z for v in part.verts)
    join(bm, part, AT((*spot, -low - 0.015)))


def build_debris(collection):
    bm = bmesh.new()
    rng = random.Random(23)
    for spot, size, turn, cuts in (((0.0, 0.0), (0.74, 0.48, 0.36), (0.10, -0.07, 0.35), 7),
                                   ((0.56, 0.24), (0.42, 0.36, 0.26), (-0.16, 0.20, 1.1), 6),
                                   ((-0.50, 0.32), (0.50, 0.30, 0.22), (0.06, 0.12, -0.6), 5),
                                   ((0.20, -0.43), (0.34, 0.30, 0.19), (0.22, -0.12, 0.8), 5),
                                   ((-0.30, -0.38), (0.26, 0.22, 0.15), (-0.10, 0.26, 2.1), 4),
                                   ((0.58, -0.22), (0.15, 0.12, 0.09), (0.3, 0.1, 0.4), 2),
                                   ((-0.62, -0.06), (0.13, 0.11, 0.08), (0.1, -0.3, 1.7), 2)):
        shard(bm, spot, size, turn, rng, cuts)
    solid(collection, "StoneDebris", bm, [MOULD], sharp_angle=15.0)


# ---------------------------------------------------------------- висячая цепь
def build_chain(collection):
    """Двенадцать крупных звеньев и крюк. Начало координат — у верхнего звена, оно уходит в потолок."""
    bm = bmesh.new()
    length, wire, count = 0.33, 0.017, 12
    pitch = length - 4 * wire
    for k in range(count):
        link(bm, AT((0, 0, -pitch * k)) @ Matrix.Rotation(math.pi / 2 * (k % 2) + 0.12 * math.sin(k * 1.7), 4, "Z"), length, 0.15, wire, circle(wire, 4))
    # Крюк продет в последнее звено
    eye = -pitch * (count - 1) - length / 2 + wire * 2
    hook = [V(x, 0, eye + z) for x, z in ((0.030, 0.022), (0.004, 0.034), (-0.024, 0.016), (-0.018, -0.030), (0.0, -0.075), (0.0, -0.215),
                                          (0.050, -0.262), (0.066, -0.320), (0.034, -0.378), (-0.030, -0.386), (-0.076, -0.340), (-0.084, -0.268))]
    sweep(bm, hook, circle(0.019, 4), V(0, 1, 0), taper=0.4)
    solid(collection, "HangingChain", bm, [IRON_CHAIN], sharp_angle=95.0)


MODELS = {"gothic_lantern": (build_lantern, 2200), "portcullis_gate": (build_portcullis, 1800), "gothic_column": (build_column, 1500), "vault_rib_arch": (build_rib, 800),
          "stone_tomb": (build_tomb, 1200), "stone_debris": (build_debris, 300), "hanging_chain": (build_chain, 900)}

forge.clear()
IRON, FLAME, GATE, IRON_CHAIN = (forge.material(n, t) for n, t in (("LanternIron", 0.1), ("LanternCore", 1.0), ("GateIron", 0.3), ("ChainIron", 0.3)))
CARVED, MOULD, SHADE = (forge.material(n, t) for n, t in (("CarvedStone", 0.75), ("Moulding", 0.7), ("StoneShade", 0.15)))
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MODELS)
for offset, name in enumerate(names):
    build, limit = MODELS[name]
    group = forge.new_collection(name)
    build(group)
    counts = forge.export(group, ROOT / f"game/assets/models/{name}.glb")
    total = sum(counts.values())
    corners = [obj.matrix_world @ Vector(c) for obj in group.objects if obj.type == "MESH" for c in obj.bound_box]
    print("BUILT %s %d %s x %.3f…%.3f y %.3f…%.3f z %.3f…%.3f" % (name, total, counts, *(f(c[i] for c in corners) for i in range(3) for f in (min, max))))
    assert total <= limit, "%s: %d треугольников, предел %d" % (name, total, limit)
    # Имена освобождаются для следующей модели, а сами модели в .blend стоят рядом
    for obj in group.objects:
        obj.name = f"{name}.{obj.name}"
        if obj.parent is None:
            obj.location.x += offset * 6.0
if len(names) == len(MODELS):
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/core_props.blend"))
