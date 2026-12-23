"""Дверь между лестницей крипты и нефом: уступчатый готический портал с пинаклями и две дубовые створки с масверком.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender (Blender MCP или вкладка «Скриптинг»).
Собирает коллекцию StairDoor, сохраняет assets_raw/models/stair_door.blend и экспортирует game/assets/models/stair_door.glb.
Образец: docs/refs/stair_door_ref.jpeg. Детали крупнее, чем на рисунке: мелочь под манга-шейдером превращается в шум.
Накладки (профили, масверк, ковка) лежат отдельными мешами по сторонам: *Stairs и *Nave. Сторону, которой игрок в акте
не видит, прячет stair_door.gd, а тень у накладок выключена в stair_door.glb.import. Несущие части — Portal, LeafLeft, LeafRight.
Оси Blender: лицо двери (сторона лестницы) смотрит в -Y, в Godot это +Z. Низ портала на нуле. Размеры в метрах.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

# Под проём 4.4 × 5.2 м: края портала на 5 см заходят в кладку
OUTER_HALF_WIDTH = 2.25
OUTER_HEIGHT = 5.25
WALL_HALF_DEPTH = 0.35
# Проём створок: стрельчатая арка, дуги с центрами за осью
HALF_WIDTH = 1.55
SPRING = 2.50
ARC_SHIFT = 0.65
ARC_RADIUS = HALF_WIDTH + ARC_SHIFT
ARC_STEPS = 18
# Уступы портала: сдвиг от проёма наружу и половина глубины. Наружный выступает из стены
ORDERS = [(0.00, 0.11, 0.16), (0.11, 0.22, 0.27), (0.22, 0.36, 0.38)]
# Колонки в углах уступов: сдвиг от проёма, вынос из плоскости двери, радиус
SHAFTS = [(0.10, 0.205, 0.050), (0.21, 0.315, 0.055)]
# Бровка с килевидным верхом
HOOD_OFFSET = 0.42
HOOD_WIDTH = 0.10
HOOD_OGEE_ANGLE = 1.137
CROCKET_ANGLES = [0.48, 0.68, 0.88, 1.08]
PINNACLE_X = 2.08
PINNACLE_Y = 0.42

LEAF_THICKNESS = 0.10
LEAF_INNER = 0.006
LEAF_OUTER = HALF_WIDTH - 0.012
PLANKS = 6
PLANK_GAP = 0.020
PLANK_RELIEF = 0.012
# Масверк: каждая створка — своя стрельчатая арка, внутри круг и два ланцета, над стыком створок общий круг
TRACERY_BASE = LEAF_THICKNESS / 2
TRACERY_TOP = TRACERY_BASE + 0.055
BAR = 0.075
THIN_BAR = 0.044
LANCET = HALF_WIDTH / 2
CIRCLE_Z = SPRING + 0.95
CIRCLE_RADIUS = 0.487
CROWN_Z = SPRING + 1.57
CROWN_RADIUS = 0.50

STRAP_HEIGHTS = [0.62, 2.16]
SCROLL_STEPS = 22
KICK_PLATE = (0.04, 0.22)
HANDLE_Z = 1.28
RING_STEPS = 24
# Надпись на уровне глаз. Правая половина прижата к стыку створок: правее её закрывал бы фонарь игрока
SCRATCH_SIZE = (0.715, 0.52)
SCRATCH_CENTER_X = {-1: -0.56, 1: 0.385}
SCRATCH_CENTER_Z = 1.76

# Слоты материалов: портал и створки
MASONRY, MOULDING, SHADE = range(3)
OAK, IRON, SCRATCHES, TRACERY, RECESS, STEEL = range(6)

# Грань, повёрнутая от зрителя сильнее этого, прижата к двери или стене: её не видно, и в меш она не попадает
HIDDEN_FACING = -0.95
SIDE_NAMES = {-1: "Stairs", 1: "Nave"}

random.seed(7)


def arch_height(x: float, offset: float = 0.0) -> float:
    """Высота арки, сдвинутой наружу на offset, над точкой x."""
    radius = ARC_RADIUS + offset
    return SPRING + math.sqrt(max(0.0, radius ** 2 - (abs(x) + ARC_SHIFT) ** 2))


def arch_curve(offset: float, base: float = 0.0) -> list[tuple[float, float]]:
    """Ломаная (x, z): левый косяк снизу вверх, две дуги, правый косяк сверху вниз."""
    radius = ARC_RADIUS + offset
    top_angle = math.acos(ARC_SHIFT / radius)
    left = [(ARC_SHIFT - radius * math.cos(top_angle * i / ARC_STEPS), SPRING + radius * math.sin(top_angle * i / ARC_STEPS))
            for i in range(ARC_STEPS + 1)]
    right = [(-x, z) for x, z in reversed(left[:-1])]
    half = HALF_WIDTH + offset
    return [(-half, base)] + left + right + [(half, base)]


def arc(center, radius, start, end, steps):
    """Дуга (x, z), углы в градусах."""
    return [(center[0] + radius * math.cos(math.radians(start + (end - start) * i / steps)),
             center[1] + radius * math.sin(math.radians(start + (end - start) * i / steps))) for i in range(steps + 1)]


def foil(center, distance, radius, angles, first=None, last=None):
    """Лопасти (трилистник, четырёхлистник): дуги, которые сходятся остриями внутрь.
    first и last — где начать первую и закончить последнюю дугу, если фигура разомкнута."""
    half = math.radians(angles[1] - angles[0]) / 2
    cusp = distance * math.cos(half) + math.sqrt(radius ** 2 - (distance * math.sin(half)) ** 2)
    sweep = math.degrees(math.atan2(cusp * math.sin(half), cusp * math.cos(half) - distance))
    points = []
    for i, angle in enumerate(angles):
        lobe = (center[0] + distance * math.cos(math.radians(angle)), center[1] + distance * math.sin(math.radians(angle)))
        start = first if i == 0 and first is not None else angle - sweep
        end = last if i == len(angles) - 1 and last is not None else angle + sweep
        points += arc(lobe, radius, start, end, 10)[1 if i > 0 else 0:]
    return points


def prism(bm, outline, y0, y1, material, bevel=0.0, bevel_both=False):
    """Призма вдоль Y по контуру (x, z). Фаска снимается с наружной грани y1, а с обеих — только если видны обе."""
    front = [bm.verts.new((x, y0, z)) for x, z in outline]
    back = [bm.verts.new((x, y1, z)) for x, z in outline]
    faces = [bm.faces.new(front), bm.faces.new(back[::-1])]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new((front[j], front[i], back[i], back[j])))
    for face in faces:
        face.material_index = material
    if bevel > 0.0:
        edges = {e for f in faces[0 if bevel_both else 1:2] for e in f.edges}
        bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=1, affect="EDGES", material=material)


def ribbon(bm, path, width, y0, y1, material, closed=False):
    """Брус вдоль ломаной (x, z) со скошенными боками. width — число или пара: в начале и в конце."""
    w0, w1 = width if isinstance(width, tuple) else (width, width)
    points = [Vector(p) for p in path]
    if closed:
        points = points[:-1] if (points[0] - points[-1]).length < 1e-5 else points
    n = len(points)
    rows = []
    for i, point in enumerate(points):
        a, b = (points[i - 1], points[(i + 1) % n]) if closed else (points[max(i - 1, 0)], points[min(i + 1, n - 1)])
        tangent = (b - a).normalized()
        normal = Vector((-tangent.y, tangent.x))
        half = (w0 + (w1 - w0) * i / (n - 1)) / 2
        rows.append([bm.verts.new((point.x + normal.x * d, y, point.y + normal.y * d))
                     for d, y in ((-half, y0), (-half * 0.5, y1), (half * 0.5, y1), (half, y0))])
    faces = []
    for i in range(n if closed else n - 1):
        p, q = rows[i], rows[(i + 1) % n]
        faces += [bm.faces.new((p[k], p[(k + 1) % 4], q[(k + 1) % 4], q[k])) for k in range(4)]
    if not closed:
        faces += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    for face in faces:
        face.material_index = material


def band(bm, inner, outer, half_depth, material):
    """Полоса камня между двумя ломаными, симметричная по толщине стены."""
    y = half_depth
    rows = [[bm.verts.new((x, yy, z)) for x, z in line] for yy, line in ((-y, inner), (-y, outer), (y, outer), (y, inner))]
    for i in range(len(inner) - 1):
        for a in range(4):
            b = (a + 1) % 4
            bm.faces.new((rows[a][i], rows[b][i], rows[b][i + 1], rows[a][i + 1])).material_index = material


def tube(bm, line, y, radius, material, sides=8):
    """Валик вдоль ломаной в плоскости XZ."""
    points = [Vector((x, y, z)) for x, z in line]
    rings = []
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        normal = Vector((0, 1, 0)).cross(tangent)
        rings.append([bm.verts.new(point + (normal * math.cos(a) + Vector((0, 1, 0)) * math.sin(a)) * radius)
                      for a in (math.tau * k / sides for k in range(sides))])
    for i in range(len(rings) - 1):
        for k in range(sides):
            face = bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
            face.material_index = material
            face.smooth = True


def lathe(bm, x, y, profile, sides, material):
    """Гранёное тело вокруг вертикали. profile: (половина ширины, z) снизу вверх. При sides = 4 грани смотрят по осям."""
    to_corner = 1.0 / math.cos(math.pi / sides)
    rings = [[bm.verts.new((x + r * to_corner * math.cos(a), y + r * to_corner * math.sin(a), z))
              for a in (math.tau * (k + 0.5) / sides for k in range(sides))] for r, z in profile]
    for lower, upper in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((lower[k], lower[(k + 1) % sides], upper[(k + 1) % sides], upper[k])).material_index = material
    bm.faces.new(rings[0]).material_index = material
    bm.faces.new(rings[-1]).material_index = material


def block(bm, center, size, material, bevel=0.012):
    created = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*size, 1.0)))
    for face in {f for v in created["verts"] for f in v.link_faces}:
        face.material_index = material
    if bevel > 0.0:
        edges = {e for v in created["verts"] for e in v.link_edges}
        bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=1, affect="EDGES", material=material)


def facet(bm, outline, y, height, peak, material):
    """Гранёная накладка: контур (x, z) на плоскости y, грани сходятся в точке peak."""
    base = [bm.verts.new((x, y, z)) for x, z in outline]
    tip = bm.verts.new((peak[0], y + math.copysign(height, y), peak[1]))
    bm.faces.new(base).material_index = material
    for i in range(len(base)):
        bm.faces.new((base[i], base[(i + 1) % len(base)], tip)).material_index = material


def stud(bm, x, y, z, radius, material, sides=6):
    """Кованая шляпка гвоздя или каменный «бриллиант»: низкая гранёная пирамидка, острие наружу."""
    facet(bm, [(x + radius * math.cos(a), z + radius * math.sin(a)) for a in (math.tau * k / sides for k in range(sides))],
          y, radius * 0.75, (x, z), material)


def mirrored(half):
    """Контур, симметричный относительно x = 0. half — правая половина снизу вверх, последняя точка на оси."""
    return half + [(-x, z) for x, z in reversed(half[:-1])]


def finish(name, bm, materials, origin=(0.0, 0.0, 0.0), parent=None, facing=0):
    """facing — сторона, с которой видно накладку: -1 лестница, 1 неф, 0 — деталь видно отовсюду."""
    # Царапины — одна плоскость: наружу она повёрнута при построении
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if materials[f.material_index] != scratches])
    if facing != 0:
        hidden = [f for f in bm.faces if f.normal.y * facing < HIDDEN_FACING]
        bmesh.ops.delete(bm, geom=hidden, context="FACES")
    bmesh.ops.translate(bm, verts=bm.verts, vec=-Vector(origin))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for material in materials:
        mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if parent is None:
        obj.location = origin
    else:
        obj.parent = parent
    return obj


def build_hood(bm, side):
    """Бровка над аркой: килевидный верх, крабы по дугам и крестоцвет."""
    y0, y1 = side * (WALL_HALF_DEPTH - 0.02), side * (WALL_HALF_DEPTH + 0.13)
    radius = ARC_RADIUS + HOOD_OFFSET
    lower = [(radius * math.cos(a) - ARC_SHIFT, SPRING + radius * math.sin(a))
             for a in (HOOD_OGEE_ANGLE * i / 16 for i in range(17))]
    p0 = Vector(lower[-1])
    p1 = p0 + Vector((-math.sin(HOOD_OGEE_ANGLE), math.cos(HOOD_OGEE_ANGLE))) * 0.25
    p2, p3 = Vector((0.03, 5.08)), Vector((0.0, 5.28))
    ogee = [tuple(p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3)
            for t in (i / 8 for i in range(1, 9))]
    crocket = mirrored([(0.040, -0.01), (0.032, 0.06), (0.095, 0.065), (0.120, 0.115), (0.085, 0.155), (0.042, 0.145), (0.0, 0.235)])
    for x_side in (-1, 1):
        ribbon(bm, [(x_side * x, z) for x, z in lower + ogee], HOOD_WIDTH, y0, y1, MOULDING)
        block(bm, (x_side * (HALF_WIDTH + HOOD_OFFSET), side * (WALL_HALF_DEPTH + 0.05), SPRING - 0.05), (0.15, 0.20, 0.14), MOULDING)
        for angle in CROCKET_ANGLES:
            out = Vector((math.cos(angle), math.sin(angle)))
            along = Vector((-out.y, out.x))
            origin = Vector((-ARC_SHIFT, SPRING)) + out * (radius + HOOD_WIDTH * 0.35)
            outline = [origin + along * u + out * v for u, v in crocket]
            prism(bm, [(x_side * p.x, p.y) for p in outline], y0, side * (WALL_HALF_DEPTH + 0.10), MOULDING, 0.010)
    finial = mirrored([(0.035, 0.0), (0.035, 0.07), (0.105, 0.075), (0.150, 0.125), (0.125, 0.175), (0.055, 0.160), (0.035, 0.20),
                       (0.062, 0.26), (0.050, 0.31), (0.0, 0.43)])
    prism(bm, [(x, 5.20 + z) for x, z in finial], side * 0.29, y1, MOULDING, 0.012)


def build_pinnacle(bm, x, side):
    """Пинакль на консоли: столбик с глухим ланцетом, щипец, шпиль с крабами и острый верх."""
    y = side * PINNACLE_Y
    lathe(bm, x, y, [(0.02, 2.22), (0.06, 2.29), (0.105, 2.44), (0.125, 2.47), (0.125, 2.53), (0.100, 2.56), (0.100, 3.62), (0.125, 3.66),
                     (0.125, 3.71), (0.088, 3.75), (0.022, 4.70), (0.050, 4.74), (0.050, 4.79), (0.016, 4.83), (0.032, 4.90), (0.002, 5.06)], 4, MOULDING)
    front = side * (PINNACLE_Y + 0.10)
    ribbon(bm, [(x + u, z) for u, z in [(-0.055, 2.66), (-0.055, 3.34), (-0.035, 3.43), (0.0, 3.50), (0.035, 3.43), (0.055, 3.34), (0.055, 2.66)]],
           0.030, front - side * 0.01, front + side * 0.022, MOULDING, closed=True)
    prism(bm, [(x - 0.135, 3.66), (x + 0.135, 3.66), (x, 3.98)], y, side * (PINNACLE_Y + 0.14), MOULDING, 0.008)
    for z in (4.02, 4.22, 4.42):
        half = 0.088 + (0.022 - 0.088) * (z - 3.75) / 0.95
        for x_side in (-1, 1):
            root = x + x_side * (half - 0.015)
            prism(bm, [(root, z - 0.035), (root + x_side * 0.058, z + 0.02), (root + x_side * 0.045, z + 0.055), (root, z + 0.03)],
                  y - 0.022, y + 0.022, MOULDING)


def build_portal():
    bm = bmesh.new()
    # Кладка вокруг арки: контур замыкается через внешний прямоугольник
    inner = arch_curve(ORDERS[-1][1] - 0.02)
    outer = []
    for x, z in inner:
        if z <= SPRING:
            outer.append((math.copysign(OUTER_HALF_WIDTH, x), z))
        else:
            outer.append((x / inner[1][0] * -OUTER_HALF_WIDTH if x else 0.0, OUTER_HEIGHT))
    # Углы прямоугольника: первая и последняя точки дуг тянутся вверх по бокам
    outer[1], outer[-2] = (-OUTER_HALF_WIDTH, SPRING), (OUTER_HALF_WIDTH, SPRING)
    outer[2], outer[-3] = (-OUTER_HALF_WIDTH, OUTER_HEIGHT), (OUTER_HALF_WIDTH, OUTER_HEIGHT)
    band(bm, inner, outer, WALL_HALF_DEPTH, MASONRY)
    # Утопленные уступы темнее наружного: глубину портала видно и при свете в лоб
    for (start, end, half_depth), slot in zip(ORDERS, (SHADE, SHADE, MOULDING)):
        band(bm, arch_curve(start), arch_curve(end), half_depth, slot)
    portal = finish("Portal", bm, [stone, moulding, shade])
    result = [portal]
    for side in (-1, 1):
        bm = bmesh.new()
        for offset, y, radius in SHAFTS:
            tube(bm, arch_curve(offset, 0.30), side * y, radius, MOULDING)
            for x_side in (-1, 1):
                x = x_side * (HALF_WIDTH + offset)
                block(bm, (x, side * y, 0.12), (radius * 2 + 0.07, radius * 2 + 0.07, 0.24), MOULDING)
                lathe(bm, x, side * y, [(radius + 0.032, 0.23), (radius + 0.032, 0.27), (radius + 0.006, 0.31), (radius + 0.020, 0.34),
                                        (radius + 0.002, 0.37)], 8, MOULDING)
                lathe(bm, x, side * y, [(radius + 0.002, SPRING - 0.25), (radius + 0.016, SPRING - 0.23), (radius + 0.004, SPRING - 0.20),
                                        (radius + 0.012, SPRING - 0.12), (radius + 0.046, SPRING - 0.05), (radius + 0.046, SPRING)], 8, MOULDING)
        # «Бриллианты» по наружному уступу вместо резной лозы с рисунка
        middle = ARC_RADIUS + ORDERS[2][1] - 0.045
        for i in range(10):
            angle = 0.09 + 1.12 * i / 9
            for x_side in (-1, 1):
                stud(bm, x_side * (middle * math.cos(angle) - ARC_SHIFT), side * ORDERS[2][2], SPRING + middle * math.sin(angle), 0.040, SHADE, 4)
        build_hood(bm, side)
        for x_side in (-1, 1):
            build_pinnacle(bm, x_side * PINNACLE_X, side)
            block(bm, (x_side * 2.08, side * (WALL_HALF_DEPTH - 0.02), 0.20), (0.34, 0.18, 0.40), MOULDING, 0.03)
        result.append(finish("Portal" + SIDE_NAMES[side], bm, [stone, moulding, shade], parent=portal, facing=side))
    return result


def build_planks(bm, side):
    plank_width = (LEAF_OUTER - LEAF_INNER) / PLANKS
    for i in range(PLANKS):
        a = LEAF_INNER + plank_width * i + PLANK_GAP / 2
        b = LEAF_INNER + plank_width * (i + 1) - PLANK_GAP / 2
        bottom = 0.025 + random.uniform(0.0, 0.015)
        top = [(b + (a - b) * k / 4, arch_height(b + (a - b) * k / 4) - 0.012) for k in range(5)]
        shift = random.uniform(-PLANK_RELIEF, PLANK_RELIEF)
        prism(bm, [(side * x, z) for x, z in [(a, bottom), (b, bottom)] + top], -LEAF_THICKNESS / 2 + shift, LEAF_THICKNESS / 2 + shift, OAK, 0.012, True)
    # Сплошная сердцевина: сквозь щели между досками не видно просвета
    core_top = [(LEAF_OUTER + (LEAF_INNER - LEAF_OUTER) * k / 8, arch_height(LEAF_OUTER + (LEAF_INNER - LEAF_OUTER) * k / 8) - 0.03) for k in range(9)]
    prism(bm, [(side * x, z) for x, z in [(LEAF_INNER, 0.05), (LEAF_OUTER, 0.05)] + core_top], -0.025, 0.025, OAK)


def build_tracery(bm, side, face_side):
    """Масверк одной створки. Дуги того же радиуса, что и арка портала: фигуры касаются друг друга точно."""
    y0, y1 = face_side * TRACERY_BASE, face_side * TRACERY_TOP

    def bar(path, width, closed=False):
        ribbon(bm, [(side * x, z) for x, z in path], width, y0, y1 if width == BAR else y1 - face_side * 0.014, TRACERY, closed)

    apex_angle = math.degrees(math.acos((HALF_WIDTH + ARC_SHIFT - LANCET) / ARC_RADIUS))
    border = [(x - 0.030, z) for x, z in arc((-ARC_SHIFT, SPRING), ARC_RADIUS - 0.018, 0.0, math.degrees(math.acos((ARC_SHIFT + 0.04) / ARC_RADIUS)), 20)]
    left_arc = arc((ARC_RADIUS, SPRING), ARC_RADIUS, 180.0, 180.0 - apex_angle, 14)
    left_arc[0] = (BAR / 2, SPRING)
    lancets = []
    for i in range(2):
        x0 = LANCET * i
        lancets.append(arc((x0 + LANCET, SPRING), LANCET, 180.0, 120.0, 8) + arc((x0, SPRING), LANCET, 60.0, 0.0, 8))

    # Чёрное поле за кругами: доски остаются видны только в ланцетах и ниже
    lower = [(max(LEAF_INNER, min(LEAF_OUTER, x)), z) for x, z in lancets[0] + lancets[1][1:]]
    upper = [(LEAF_OUTER + (LEAF_INNER - LEAF_OUTER) * k / 24, arch_height(LEAF_OUTER + (LEAF_INNER - LEAF_OUTER) * k / 24) - 0.012) for k in range(1, 25)]
    prism(bm, [(side * x, z) for x, z in lower + upper], y0 - face_side * 0.02, y0 + face_side * (PLANK_RELIEF + 0.004), RECESS)

    bar(border, BAR)
    bar(left_arc, BAR)
    bar(arc((LANCET, CIRCLE_Z), CIRCLE_RADIUS, 0.0, 360.0, 36), BAR, True)
    bar(foil((LANCET, CIRCLE_Z), 0.205, 0.180, [0.0, 90.0, 180.0, 270.0]), THIN_BAR, True)
    # Общий круг разрезан стыком створок
    edge = math.degrees(math.asin(LEAF_INNER / CROWN_RADIUS))
    bar(arc((0.0, CROWN_Z), CROWN_RADIUS, -90.0 + edge, 90.0 - edge, 20), BAR)
    crown = foil((0.0, CROWN_Z), 0.210, 0.185, [-90.0, 0.0, 90.0], -90.0, 90.0)
    bar([(max(x, LEAF_INNER), z) for x, z in crown], THIN_BAR)
    for i, lancet in enumerate(lancets):
        bar([(max(LEAF_INNER + BAR / 2, min(LEAF_OUTER - BAR / 2, x)), z) for x, z in lancet], BAR)
        bar(foil((LANCET * (i + 0.5), SPRING + 0.21), 0.155, 0.140, [0.0, 90.0, 180.0], -75.0, 255.0), THIN_BAR)
    # Висячие замки под пятами арок. У стыка и у петель — половинки
    pendant = [(0.0, -0.15), (0.030, -0.12), (0.050, -0.05), (0.075, -0.03), (0.075, 0.03), (0.0, 0.03)]
    right = [(LANCET + x, SPRING + z) for x, z in pendant]
    left = [(LANCET - x, SPRING + z) for x, z in reversed(pendant[1:-1])]
    for outline in (right[:-1] + left, [(LEAF_INNER + x, SPRING + z) for x, z in pendant], [(LEAF_OUTER - x, SPRING + z) for x, z in pendant]):
        prism(bm, [(side * x, z) for x, z in outline], y0, y1 + face_side * 0.015, TRACERY, 0.006)


def build_strap(bm, side, face_side, z):
    """Жиковина: полоса с пером-копьём и двумя парами завитков."""
    y0, y1 = face_side * (LEAF_THICKNESS / 2 - 0.004), face_side * (LEAF_THICKNESS / 2 + 0.034)

    def forged(outline, bevel=0.007):
        prism(bm, [(side * x, z + dz) for x, dz in outline], y0, y1, IRON, bevel)

    root = LEAF_OUTER - 0.02
    half = [(root, 0.060), (1.02, 0.050), (0.52, 0.038), (0.36, 0.032), (0.335, 0.060), (0.300, 0.075), (0.275, 0.045), (0.12, 0.0)]
    forged(half + [(x, -dz) for x, dz in reversed(half[:-1])])
    # Обойма у петли
    forged([(root - 0.02, -0.095), (root + 0.012, -0.095), (root + 0.012, 0.095), (root - 0.02, 0.095)])
    for x, length in ((1.05, 0.44), (0.62, 0.34)):
        for up in (-1, 1):
            for lean in (-1, 1):
                # Росток папоротника: выходит из полосы полого и закручивается всё круче
                points = [(x + lean * 0.012, up * 0.03)]
                for i in range(SCROLL_STEPS):
                    heading = math.radians(80.0 - 350.0 * (i / (SCROLL_STEPS - 1)) ** 1.7)
                    px, pz = points[-1]
                    points.append((px + lean * math.cos(heading) * length / SCROLL_STEPS, pz + up * math.sin(heading) * length / SCROLL_STEPS))
                ribbon(bm, [(side * px, z + pz) for px, pz in points], (0.040, 0.022), y0, y1 - face_side * 0.006, IRON)
                tip = points[-1]
                stud(bm, side * tip[0], y1 - face_side * 0.012, z + tip[1], 0.022, IRON)
    for x in (1.42, 1.24, 1.05, 0.83, 0.62, 0.42):
        stud(bm, side * x, y1, z, 0.026, STEEL)


def build_handle(bm, side, face_side):
    """Кольцо на гранёном щитке."""
    x, y = side * 0.19, face_side * (LEAF_THICKNESS / 2 + 0.008)
    shield = [(0.0, -0.15), (0.080, -0.05), (0.080, 0.06), (0.0, 0.17), (-0.080, 0.06), (-0.080, -0.05)]
    prism(bm, [(x + u * 1.38, HANDLE_Z + v * 1.22) for u, v in shield], y - face_side * 0.02, y + face_side * 0.010, IRON)
    facet(bm, [(x + u * 0.86, HANDLE_Z + v * 0.86) for u, v in shield], y + face_side * 0.010, 0.070, (x, HANDLE_Z + 0.02), STEEL)
    major, minor = 0.135, 0.021
    center = Vector((x, y + face_side * 0.090, HANDLE_Z - 0.035 - major))
    rings = []
    for i in range(RING_STEPS):
        a = math.tau * i / RING_STEPS
        out = Vector((math.cos(a), 0, math.sin(a)))
        rings.append([bm.verts.new(center + out * (major + minor * math.cos(b)) + Vector((0, minor * math.sin(b), 0)))
                      for b in (math.tau * k / 6 for k in range(6))])
    for i in range(RING_STEPS):
        for k in range(6):
            face = bm.faces.new((rings[i][k], rings[i][(k + 1) % 6], rings[(i + 1) % RING_STEPS][(k + 1) % 6], rings[(i + 1) % RING_STEPS][k]))
            face.material_index = IRON
            face.smooth = True
    block(bm, (x, y + face_side * 0.065, HANDLE_Z - 0.030), (0.050, 0.110, 0.060), IRON, 0.008)


def build_scratches(bm, side):
    """Плоскость над досками со стороны лестницы. У каждой створки своя половина текстуры."""
    uv = bm.loops.layers.uv.new("UVMap")
    width, height = SCRATCH_SIZE
    center_x = SCRATCH_CENTER_X[side]
    x0, x1 = center_x - width / 2, center_x + width / 2
    z0, z1 = SCRATCH_CENTER_Z - height / 2, SCRATCH_CENTER_Z + height / 2
    y = -LEAF_THICKNESS / 2 - PLANK_RELIEF - 0.004
    face = bm.faces.new([bm.verts.new(p) for p in ((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1))])
    face.material_index = SCRATCHES
    face.normal_update()
    u0 = 0.0 if side < 0 else 0.5
    for loop, (u, v) in zip(face.loops, ((u0, 0), (u0 + 0.5, 0), (u0 + 0.5, 1), (u0, 1))):
        loop[uv].uv = (u, v)


def build_leaf(name, side):
    """side = -1 — левая створка, если смотреть с лестницы. Начало координат на оси петель."""
    bm = bmesh.new()
    build_planks(bm, side)
    materials = [oak, iron, scratches, tracery, recess, steel]
    leaf = finish(name, bm, materials, (side * HALF_WIDTH, 0.0, 0.0))
    result = [leaf]
    for face_side in (-1, 1):
        bm = bmesh.new()
        build_tracery(bm, side, face_side)
        for z in STRAP_HEIGHTS:
            build_strap(bm, side, face_side, z)
        face_y = face_side * (LEAF_THICKNESS / 2)
        low, high = KICK_PLATE
        prism(bm, [(side * x, z) for x, z in ((LEAF_INNER + 0.01, low), (LEAF_OUTER - 0.01, low), (LEAF_OUTER - 0.01, high), (LEAF_INNER + 0.01, high))],
              face_y, face_y + face_side * 0.026, IRON, 0.007)
        for k in range(6):
            stud(bm, side * (0.12 + 1.30 * k / 5), face_y + face_side * 0.026, (low + high) / 2, 0.026, STEEL)
        for z in (0.93, 1.21, 1.49, 1.77):
            stud(bm, side * (LEAF_OUTER - 0.07), face_y + face_side * PLANK_RELIEF, z, 0.024, STEEL)
        build_handle(bm, side, face_side)
        if face_side < 0:
            build_scratches(bm, side)
        result.append(finish(name + SIDE_NAMES[face_side], bm, materials, (side * HALF_WIDTH, 0.0, 0.0), leaf, face_side))
    return result


def material(name, tone):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (tone, tone, tone, 1.0)
    return mat


# В Godot каждый слот подменяется манга-материалом при импорте, здесь важны только имена
stone, oak, iron, scratches = material("Stone", 0.75), material("Oak", 0.18), material("Iron", 0.04), material("Scratches", 0.95)
moulding, shade = material("Moulding", 0.85), material("StoneShade", 0.3)
tracery, recess, steel = material("Tracery", 0.6), material("Recess", 0.0), material("Steel", 0.4)

old = bpy.data.collections.get("StairDoor")
if old is not None:
    for obj in list(old.objects):
        mesh = obj.data
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(mesh)
    bpy.data.collections.remove(old)
collection = bpy.data.collections.new("StairDoor")
bpy.context.scene.collection.children.link(collection)

objects = build_portal() + build_leaf("LeafLeft", -1) + build_leaf("LeafRight", 1)

root = Path(ROOT)  # корень репозитория передаёт вызывающий код
bpy.ops.object.select_all(action="DESELECT")
for obj in objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = objects[0]
bpy.ops.export_scene.gltf(
    filepath=str(root / "game/assets/models/stair_door.glb"), export_format="GLB", use_selection=True,
    export_yup=True, export_apply=True, export_animations=False, export_cameras=False, export_lights=False)
bpy.ops.wm.save_as_mainfile(filepath=str(root / "assets_raw/models/stair_door.blend"))
result = {"triangles": {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objects},
          "size": {o.name: [round(v, 3) for v in o.dimensions] for o in objects},
          "origin": {o.name: [round(v, 3) for v in o.location] for o in objects}}
