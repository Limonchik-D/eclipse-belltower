"""Низкополигональный череп для ниш колумбария и скелета у фонаря.

Офлайн-инструмент, в рантайм не входит. Общий для build_columbarium.py и build_crypt_skeleton.py.
Лицо смотрит в -Y, ноль — под основанием черепа, высота около 0.21 м.
"""
import bmesh
import bpy
from mathutils import Matrix, Vector

# Метаболы: центр, радиусы по осям, выемка ли это
SHAPES = [
    ((0.0, 0.020, 0.135), (0.075, 0.092, 0.072), False),   # свод
    ((0.0, -0.045, 0.115), (0.062, 0.045, 0.050), False),  # лоб
    ((0.0, -0.060, 0.060), (0.042, 0.034, 0.040), False),  # верхняя челюсть
    ((0.050, -0.045, 0.075), (0.022, 0.030, 0.018), False),
    ((-0.050, -0.045, 0.075), (0.022, 0.030, 0.018), False),
    ((0.0, -0.060, 0.022), (0.036, 0.030, 0.018), False),  # нижняя челюсть
    ((0.042, -0.015, 0.040), (0.012, 0.028, 0.030), False),
    ((-0.042, -0.015, 0.040), (0.012, 0.028, 0.030), False),
    ((0.030, -0.100, 0.092), (0.020, 0.030, 0.019), True),  # глазницы
    ((-0.030, -0.100, 0.092), (0.020, 0.030, 0.019), True),
    ((0.0, -0.108, 0.062), (0.010, 0.022, 0.016), True),   # нос
    ((0.0, -0.105, 0.038), (0.034, 0.022, 0.004), True),   # щель рта
]
_cache = {}


def _model(triangles):
    if triangles in _cache:
        return _cache[triangles]
    # Поле плотности вместо метаболов Blender: глазницы выходят чёткими
    size, low = 0.0075, Vector((-0.10, -0.12, -0.005))
    counts = (28, 34, 31)

    def density(p):
        solid, carve = 0.0, 0.0
        for center, radius, is_hole in SHAPES:
            d = sum(((p[k] - center[k]) / radius[k]) ** 2 for k in range(3))
            if is_hole:
                carve = max(carve, 1.35 - d)
            else:
                solid += max(0.0, 1.0 - d / 2.2) ** 2 * 1.0
        return min(solid - 0.30, -carve * 0.5 if carve > 0.0 else 1.0)

    grid = {}
    for i in range(counts[0]):
        for j in range(counts[1]):
            for k in range(counts[2]):
                grid[i, j, k] = density(low + Vector((i, j, k)) * size)
    # Поверхность по кубикам: вершина в каждой пограничной клетке (surface nets)
    bm = bmesh.new()
    cells = {}
    edges = [((0, 0, 0), (1, 0, 0)), ((0, 0, 0), (0, 1, 0)), ((0, 0, 0), (0, 0, 1)), ((1, 0, 0), (1, 1, 0)), ((1, 0, 0), (1, 0, 1)), ((0, 1, 0), (1, 1, 0)),
             ((0, 1, 0), (0, 1, 1)), ((0, 0, 1), (1, 0, 1)), ((0, 0, 1), (0, 1, 1)), ((1, 1, 0), (1, 1, 1)), ((1, 0, 1), (1, 1, 1)), ((0, 1, 1), (1, 1, 1))]
    for i in range(counts[0] - 1):
        for j in range(counts[1] - 1):
            for k in range(counts[2] - 1):
                hits = []
                for a, b in edges:
                    va, vb = grid[i + a[0], j + a[1], k + a[2]], grid[i + b[0], j + b[1], k + b[2]]
                    if (va > 0) != (vb > 0):
                        t = va / (va - vb)
                        hits.append(Vector(a).lerp(Vector(b), t))
                if hits:
                    cells[i, j, k] = bm.verts.new(low + (Vector((i, j, k)) + sum(hits, Vector()) / len(hits)) * size)
    for (i, j, k), value in grid.items():
        for axis in range(3):
            step = [0, 0, 0]
            step[axis] = 1
            other = grid.get((i + step[0], j + step[1], k + step[2]))
            if other is None or (value > 0) == (other > 0):
                continue
            u, v = [n for n in range(3) if n != axis]
            corners = []
            for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                cell = [i, j, k]
                cell[u] -= du
                cell[v] -= dv
                corners.append(cells.get(tuple(cell)))
            if None not in corners:
                bm.faces.new(corners)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("skull")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("skull", mesh)
    bpy.context.scene.collection.objects.link(obj)
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = triangles / (len(mesh.polygons) * 2)
    bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    result = bpy.data.meshes.new_from_object(evaluated)
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(mesh)
    _cache[triangles] = result
    return result


def skull(bm, matrix, triangles=260):
    """Добавляет череп в bm. Материал — слот 0."""
    first = len(bm.verts)
    bm.from_mesh(_model(triangles))
    bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts[first:])
    for vert in bm.verts[first:]:
        for face in vert.link_faces:
            face.smooth = True
