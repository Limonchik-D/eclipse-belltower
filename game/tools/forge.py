"""Общие приёмы для Blender-генераторов пропсов: прутья, точёные тела, камень и экспорт.

Офлайн-инструмент, в рантайм не входит. Модуль общий: его подключают gothic.py и генераторы моделей, поэтому правка здесь меняет их все.
Оси Blender: верх +Z, лицо модели смотрит в -Y (в Godot это +Z). Размеры в метрах.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector


def rect(width, height):
    """Прямоугольное сечение: width — поперёк прута в плоскости изгиба, height — вдоль нормали."""
    w, h = width / 2, height / 2
    return [(-w, -h), (w, -h), (w, h), (-w, h)]


def circle(radius, sides):
    return [(radius * math.cos(math.tau * k / sides), radius * math.sin(math.tau * k / sides)) for k in range(sides)]


def bezier(p0, p1, p2, p3, steps):
    p0, p1, p2, p3 = (Vector(p) for p in (p0, p1, p2, p3))
    return [p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3 for t in (i / steps for i in range(steps + 1))]


def spiral(start, heading, turn, length, steps, tighten=1.6):
    """Завиток от точки start: сначала полого, к концу всё круче. Углы в градусах, turn со знаком."""
    points = [Vector(start)]
    for i in range(steps):
        angle = math.radians(heading + turn * ((i + 0.5) / steps) ** tighten)
        points.append(points[-1] + Vector((math.cos(angle), math.sin(angle))) * length / steps)
    return points


def in_plane(points, angle):
    """Точки (r, z) в вертикальной плоскости под углом angle к оси X. Возвращает точки и нормаль плоскости."""
    out = Vector((math.cos(angle), math.sin(angle), 0.0))
    return [out * p[0] + Vector((0, 0, p[1])) for p in points], Vector((-out.y, out.x, 0.0))


def sweep(bm, points, section, normal, taper=1.0, closed=False, smooth=False):
    """Прут вдоль плоской ломаной. normal — нормаль её плоскости, taper — во сколько раз сужается к концу."""
    n = len(points)
    rings = []
    for i, point in enumerate(points):
        a, b = (points[i - 1], points[(i + 1) % n]) if closed else (points[max(i - 1, 0)], points[min(i + 1, n - 1)])
        tangent = (b - a).normalized()
        across = normal.cross(tangent).normalized()
        scale = 1.0 + (taper - 1.0) * i / max(n - 1, 1)
        rings.append([bm.verts.new(point + (across * u + normal * v) * scale) for u, v in section])
    sides = len(section)
    for i in range(n if closed else n - 1):
        p, q = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((p[k], p[(k + 1) % sides], q[(k + 1) % sides], q[k])).smooth = smooth
    if not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])


def lathe(bm, matrix, profile, sides, smooth=True, twist=0.0):
    """Точёное тело вокруг оси Z матрицы. profile: (радиус, z) снизу вверх. twist — поворот колец от низа к верху, рад."""
    rings = []
    for i, (r, z) in enumerate(profile):
        turn = twist * i / max(len(profile) - 1, 1)
        rings.append([bm.verts.new(matrix @ Vector((r * math.cos(turn + math.tau * k / sides), r * math.sin(turn + math.tau * k / sides), z)))
                      for k in range(sides)])
    for lower, upper in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((lower[k], lower[(k + 1) % sides], upper[(k + 1) % sides], upper[k])).smooth = smooth
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def hoop(bm, matrix, profile, sides, smooth=True):
    """Кольцо: замкнутый профиль (радиус, z), обёрнутый вокруг оси Z матрицы."""
    rings = [[bm.verts.new(matrix @ Vector((r * math.cos(a), r * math.sin(a), z))) for r, z in profile]
             for a in (math.tau * k / sides for k in range(sides))]
    m = len(profile)
    for i in range(sides):
        p, q = rings[i], rings[(i + 1) % sides]
        for k in range(m):
            bm.faces.new((p[k], q[k], q[(k + 1) % m], p[(k + 1) % m])).smooth = smooth


def prism(bm, outline, y0, y1, bevel=0.0):
    """Призма вдоль Y по контуру (x, z)."""
    front = [bm.verts.new((x, y0, z)) for x, z in outline]
    back = [bm.verts.new((x, y1, z)) for x, z in outline]
    caps = [bm.faces.new(front), bm.faces.new(back[::-1])]
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((front[j], front[i], back[i], back[j]))
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list({e for f in caps for e in f.edges}), offset=bevel, segments=1, affect="EDGES")


def block(bm, center, size, bevel=0.012):
    created = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*size, 1.0)))
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list({e for v in created["verts"] for e in v.link_edges}), offset=bevel, segments=1, affect="EDGES")


def material(name, tone):
    """В Godot слот подменяется манга-материалом при импорте, здесь важно только имя."""
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (tone, tone, tone, 1.0)
    return mat


def clear():
    """Убирает из открытого файла всё: каждый пропс живёт в своём .blend."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    bpy.ops.outliner.orphans_purge(do_recursive=True)


def new_collection(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def add_mesh(collection, name, bm, mat, location=(0.0, 0.0, 0.0), parent=None):
    """Меш в локальных координатах: location — его место, у вращающихся деталей это ось."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.parent = parent
    collection.objects.link(obj)
    return obj


def add_empty(collection, name, location=(0.0, 0.0, 0.0), parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.location = location
    obj.parent = parent
    collection.objects.link(obj)
    return obj


def export(collection, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_animations=False, export_cameras=False, export_lights=False)
    return {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in collection.objects if o.type == "MESH"}
