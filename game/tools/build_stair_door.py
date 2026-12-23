"""Дверь между лестницей крипты и нефом: каменный стрельчатый портал и две дубовые створки с коваными полосами.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender (Blender MCP или вкладка «Скриптинг»).
Собирает коллекцию StairDoor, сохраняет assets_raw/models/stair_door.blend и экспортирует game/assets/models/stair_door.glb.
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
WALL_DEPTH = 0.70
# Проём створок: стрельчатая арка, дуги с центрами за осью
HALF_WIDTH = 1.55
SPRING = 2.50
ARC_SHIFT = 0.65
ARC_RADIUS = HALF_WIDTH + ARC_SHIFT
# Уступы портала: сдвиг от проёма наружу и глубина
ORDERS = [(0.00, 0.16, 0.30), (0.16, 0.32, 0.50)]
LEAF_THICKNESS = 0.10
PLANKS = 6
PLANK_GAP = 0.014
STRAP_HEIGHTS = [0.55, 2.42, 3.35]
STRAP_WIDTH = 0.14
# Надпись на уровне глаз, между нижней и средней полосами
SCRATCH_SIZE = (1.34, 0.67)
SCRATCH_CENTER_Z = 1.80
ARC_STEPS = 14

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


def prism(bm, outline, y0, y1, material, bevel=0.0):
    """Призма вдоль Y по контуру (x, z)."""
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
        edges = {e for f in faces[:2] for e in f.edges}
        bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=1, affect="EDGES", material=material)


def band(bm, inner, outer, depth, material):
    """Полоса камня между двумя ломаными, симметричная по толщине стены."""
    y = depth / 2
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


def block(bm, center, size, material, bevel=0.012):
    created = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*size, 1.0)))
    for face in {f for v in created["verts"] for f in v.link_faces}:
        face.material_index = material
    if bevel > 0.0:
        edges = {e for v in created["verts"] for e in v.link_edges}
        bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=1, affect="EDGES", material=material)


def stud(bm, x, y, z, radius, material):
    """Кованая шляпка гвоздя: низкая гранёная пирамидка, острие наружу от створки."""
    side = math.copysign(1.0, y)
    tip = bm.verts.new((x, y + side * radius * 0.75, z))
    ring = [bm.verts.new((x + radius * math.cos(a), y, z + radius * math.sin(a))) for a in (math.tau * k / 6 for k in range(6))]
    for k in range(6):
        bm.faces.new((ring[k], ring[(k + 1) % 6], tip)).material_index = material


def ring_handle(bm, x, y, z, material):
    side = math.copysign(1.0, y)
    major, minor = 0.115, 0.016
    center = Vector((x, y + side * 0.035, z - major))
    rings = []
    for i in range(20):
        a = math.tau * i / 20
        out = Vector((math.cos(a), 0, math.sin(a)))
        rings.append([bm.verts.new(center + out * (major + minor * math.cos(b)) + Vector((0, minor * math.sin(b), 0)))
                      for b in (math.tau * k / 6 for k in range(6))])
    for i in range(20):
        for k in range(6):
            face = bm.faces.new((rings[i][k], rings[i][(k + 1) % 6], rings[(i + 1) % 20][(k + 1) % 6], rings[(i + 1) % 20][k]))
            face.material_index = material
            face.smooth = True
    block(bm, (x, y + side * 0.012, z), (0.11, 0.03, 0.15), material, 0.008)
    stud(bm, x, y + side * 0.03, z, 0.034, material)


def finish(name, bm, materials, origin=(0.0, 0.0, 0.0)):
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index != 2 or len(materials) < 3])
    bmesh.ops.translate(bm, verts=bm.verts, vec=-Vector(origin))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for material in materials:
        mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = origin
    collection.objects.link(obj)
    return obj


def build_portal():
    bm = bmesh.new()
    # Кладка вокруг арки: контур замыкается через внешний прямоугольник
    inner = arch_curve(ORDERS[-1][1])
    outer = []
    for x, z in inner:
        if z <= SPRING:
            outer.append((math.copysign(OUTER_HALF_WIDTH, x), z))
        else:
            outer.append((x / inner[1][0] * -OUTER_HALF_WIDTH if x else 0.0, OUTER_HEIGHT))
    # Углы прямоугольника: первая и последняя точки дуг тянутся вверх по бокам
    outer[1], outer[-2] = (-OUTER_HALF_WIDTH, SPRING), (OUTER_HALF_WIDTH, SPRING)
    outer[2], outer[-3] = (-OUTER_HALF_WIDTH, OUTER_HEIGHT), (OUTER_HALF_WIDTH, OUTER_HEIGHT)
    band(bm, inner, outer, WALL_DEPTH, 0)
    for start, end, depth in ORDERS:
        band(bm, arch_curve(start), arch_curve(end), depth, 0)
    for side in (-1, 1):
        # Колонки в уступах с базами и капителями, валики продолжают их по дугам
        for offset, y, radius in ((0.16, 0.20, 0.055), (0.32, 0.30, 0.065)):
            tube(bm, arch_curve(offset - 0.01, 0.12), side * y, radius, 0)
            for x_side in (-1, 1):
                x = x_side * (HALF_WIDTH + offset - 0.01)
                width = radius * 2.0
                block(bm, (x, side * y, 0.11), (width + 0.10, width + 0.08, 0.22), 0)
                block(bm, (x, side * y, 0.26), (width + 0.05, width + 0.04, 0.08), 0)
                block(bm, (x, side * y, SPRING - 0.16), (width + 0.03, width + 0.02, 0.05), 0, 0.006)
                block(bm, (x, side * y, SPRING - 0.06), (width + 0.08, width + 0.06, 0.13), 0)
        # Бровка над аркой
        hood = [p for p in arch_curve(0.46) if p[1] >= SPRING]
        tube(bm, hood, side * WALL_DEPTH / 2, 0.06, 0)
        for x_side in (-1, 1):
            block(bm, (x_side * (HALF_WIDTH + 0.46), side * WALL_DEPTH / 2, SPRING - 0.04), (0.18, 0.16, 0.16), 0)
        block(bm, (0, side * WALL_DEPTH / 2, arch_height(0, 0.46) - 0.02), (0.2, 0.18, 0.26), 0)
    return finish("Portal", bm, [stone])


def build_leaf(name, side):
    """side = -1 — левая створка, если смотреть с лестницы. Начало координат на оси петель."""
    bm = bmesh.new()
    inner_x, outer_x = 0.006, HALF_WIDTH - 0.012
    plank_width = (outer_x - inner_x) / PLANKS
    for i in range(PLANKS):
        a = inner_x + plank_width * i + PLANK_GAP / 2
        b = inner_x + plank_width * (i + 1) - PLANK_GAP / 2
        bottom = 0.025 + random.uniform(0.0, 0.015)
        top = [(b + (a - b) * k / 4, arch_height(b + (a - b) * k / 4) - 0.012) for k in range(5)]
        outline = [(side * x, z) for x, z in [(a, bottom), (b, bottom)] + top]
        shift = random.uniform(-0.004, 0.004)
        prism(bm, outline, -LEAF_THICKNESS / 2 + shift, LEAF_THICKNESS / 2 + shift, 0, 0.012)
    # Сплошная сердцевина: сквозь щели между досками не видно просвета
    core_top = [(outer_x + (inner_x - outer_x) * k / 8, arch_height(outer_x + (inner_x - outer_x) * k / 8) - 0.03) for k in range(9)]
    prism(bm, [(side * x, z) for x, z in [(inner_x, 0.05), (outer_x, 0.05)] + core_top], -0.025, 0.025, 0)

    for face_side in (-1, 1):
        y = face_side * (LEAF_THICKNESS / 2 + 0.012)
        for z in STRAP_HEIGHTS:
            limit = math.sqrt(max(0.0, ARC_RADIUS ** 2 - max(0.0, z + STRAP_WIDTH - SPRING) ** 2)) - ARC_SHIFT if z > SPRING else outer_x
            root = min(outer_x, limit) - 0.02
            # Полоса сужается к середине двери и кончается кованым копьём
            half = STRAP_WIDTH / 2
            outline = [(root, z - half), (root, z + half), (0.34, z + half * 0.62), (0.30, z + half * 1.35), (0.12, z), (0.30, z - half * 1.35), (0.34, z - half * 0.62)]
            prism(bm, [(side * x, zz) for x, zz in outline], y - 0.013, y + 0.013, 1, 0.005)
            count = 5
            for k in range(count):
                stud(bm, side * (0.44 + (root - 0.10 - 0.44) * k / (count - 1)), y + face_side * 0.012, z, 0.026, 1)
        ring_handle(bm, side * 0.19, face_side * LEAF_THICKNESS / 2, 1.28, 1)

    # Царапины: отдельная плоскость над досками со стороны лестницы, у каждой створки своя половина текстуры
    uv = bm.loops.layers.uv.new("UVMap")
    width, height = SCRATCH_SIZE
    center_x = side * (HALF_WIDTH / 2 + 0.02)
    x0, x1 = center_x - width / 2, center_x + width / 2
    z0, z1 = SCRATCH_CENTER_Z - height / 2, SCRATCH_CENTER_Z + height / 2
    y = -LEAF_THICKNESS / 2 - 0.006
    face = bm.faces.new([bm.verts.new(p) for p in ((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1))])
    face.material_index = 2
    face.normal_update()
    u0 = 0.0 if side < 0 else 0.5
    for loop, (u, v) in zip(face.loops, ((u0, 0), (u0 + 0.5, 0), (u0 + 0.5, 1), (u0, 1))):
        loop[uv].uv = (u, v)
    return finish(name, bm, [oak, iron, scratches], (side * HALF_WIDTH, 0.0, 0.0))


def material(name, tone):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (tone, tone, tone, 1.0)
    return mat


# В Godot каждый слот подменяется манга-материалом при импорте, здесь важны только имена
stone, oak, iron, scratches = material("Stone", 0.75), material("Oak", 0.25), material("Iron", 0.45), material("Scratches", 0.95)

old = bpy.data.collections.get("StairDoor")
if old is not None:
    for obj in list(old.objects):
        bpy.data.objects.remove(obj)
    bpy.data.collections.remove(old)
collection = bpy.data.collections.new("StairDoor")
bpy.context.scene.collection.children.link(collection)

objects = [build_portal(), build_leaf("LeafLeft", -1), build_leaf("LeafRight", 1)]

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
          "size": {o.name: [round(v, 3) for v in o.dimensions] for o in objects}}
