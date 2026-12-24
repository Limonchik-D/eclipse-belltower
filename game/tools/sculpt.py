"""Общие шаги для моделей Hi3D Pro: загрузка скульпта на 2 млн треугольников, облегчение, развёртка.

Офлайн-инструмент, в рантайм не входит. Модуль общий для build_pilgrims.py и prepare_novice_mixamo.py.
Оси — как в forge.py: лицо модели в -Y, верх +Z, метры.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def load(path, name, collection):
    """Скульпт из .fbx с применёнными поворотом и масштабом, со сглаженными нормалями."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path))
    obj = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    bpy.context.view_layer.update()
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix()
    obj.name = obj.data.name = name
    obj.data.materials.clear()
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    for owner in list(obj.users_collection):
        owner.objects.unlink(obj)
    collection.objects.link(obj)
    return obj


def points(obj):
    co = np.empty(len(obj.data.vertices) * 3, np.float32)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def fit(obj, size, axis):
    """Масштаб по габариту вдоль оси, центр по X и Y в нуле, нижняя точка на полу."""
    co = points(obj)
    low, high = co.min(axis=0), co.max(axis=0)
    scale = size / float(high[axis] - low[axis])
    shift = Vector((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, -low[2]))
    obj.data.transform(Matrix.Scale(scale, 4) @ Matrix.Translation(shift))
    return scale


def copy(obj, name, collection):
    other = obj.copy()
    other.data = obj.data.copy()
    other.name = other.data.name = name
    collection.objects.link(other)
    return other


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate(obj, target, keep=None):
    """Схлопывание рёбер до target треугольников. keep(точки) → важность 0…1: где она выше, сетка остаётся гуще."""
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = target / triangles(obj)
    modifier.use_collapse_triangulate = True
    if keep is not None:
        group = obj.vertex_groups.new(name="keep")
        weights = np.round(np.clip(keep(points(obj)), 0.0, 1.0), 2)
        for value in np.unique(weights):
            group.add(np.flatnonzero(weights == value).tolist(), float(value), "REPLACE")
        modifier.vertex_group = group.name
        modifier.invert_vertex_group = KEEP_INVERTED
        modifier.vertex_group_factor = KEEP_FACTOR
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.vertex_groups.clear()


# Как Decimate читает веса: вес 1 при таком флаге бережёт сетку
KEEP_INVERTED = True
KEEP_FACTOR = 6.0


def drop_hidden(obj, floor=True, rays=96):
    """Удаляет грани, которых не видно ниоткуда: изнанку ткани, нутро костей, низ у самого пола."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    # Равномерные направления по сфере (спираль Фибоначчи). Снизу из-под пола никто не смотрит
    directions = []
    for i in range(rays):
        z = 1.0 - 2.0 * (i + 0.5) / rays
        if floor and z < 0.0:
            continue
        r, turn = math.sqrt(1.0 - z * z), i * math.pi * (3.0 - math.sqrt(5.0))
        directions.append(Vector((r * math.cos(turn), r * math.sin(turn), z)))
    seen = set()
    for face in bm.faces:
        start = face.calc_center_median() + face.normal * 0.0006
        for ray in directions:
            if face.normal.dot(ray) > 0.03 and tree.ray_cast(start, ray, 4.0)[0] is None:
                seen.add(face.index)
                break
    # Кайма вокруг видимого: без неё на краях появятся щели
    for _ in range(2):
        seen |= {other.index for i in list(seen) for v in bm.faces[i].verts for other in v.link_faces}
    hidden = [f for f in bm.faces if f.index not in seen]
    bmesh.ops.delete(bm, geom=hidden, context="FACES")
    bm.to_mesh(obj.data)
    count = len(hidden)
    bm.free()
    return count


def clean(obj, distance=1e-5):
    """Сливает двойные вершины, убирает грани нулевой площади и заделывает дыры, если облегчение их оставило."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=distance)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=distance)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def unwrap(obj, angle=70.0, margin=0.003):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if not obj.data.uv_layers:
        obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True, margin_method="FRACTION", margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def topology(obj):
    """Счётчики для отчёта: дыры, рёбра с тремя гранями, двойные вершины, грани нулевой площади, отдельные куски."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    doubles = len(bmesh.ops.find_doubles(bm, verts=bm.verts, dist=1e-5)["targetmap"])
    report = {
        "holes": sum(e.is_boundary for e in bm.edges),
        "non_manifold": sum(len(e.link_faces) > 2 for e in bm.edges),
        "loose_verts": sum(not v.link_faces for v in bm.verts),
        "doubles": doubles,
        "zero_faces": sum(f.calc_area() < 1e-10 for f in bm.faces),
    }
    left, parts = set(bm.verts), 0
    while left:
        stack, parts = [left.pop()], parts + 1
        while stack:
            for e in stack.pop().link_edges:
                for v in e.verts:
                    if v in left:
                        left.discard(v)
                        stack.append(v)
    bm.free()
    report["parts"] = parts
    return report
