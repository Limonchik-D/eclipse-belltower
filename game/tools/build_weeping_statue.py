"""Статуя «Плачущей Заступницы» для восьмигранного постамента в Хорах.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_weeping_statue.py
Исходник: assets_raw/models/weeping_statue.fbx, Hi3D Pro, 1.9 млн треугольников. Выход: .glb и карта нормалей 2048².
Собственный цоколь скульпта срезан до верхней плиты: в соборе у статуи уже есть постамент act3_statue_plinth.
Трещины на лице в скульпте нет, она врезается здесь до запекания: от повязки по щеке, как след слезы.
"""
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import bake_normals
import forge
import sculpt

ROOT = TOOLS.parents[1]
NAME = "weeping_statue"
HEIGHT = 3.0            # фигура без цоколя, м
SOCLE = 0.1515          # доля высоты скульпта, занятая его цоколем
BUDGET, ROUGH = 4900, 60000
MAP_SIZE = 2048
FACE_TEXELS = 1.9       # во сколько раз лицо на развёртке крупнее остального
SINK = 0.012            # рваный край среза утоплен в постамент
# Трещина (x, z) на лице: ствол и две ветви. Метры, фигура высотой HEIGHT
CRACK = [
    [(0.010, 2.694), (0.021, 2.664), (0.010, 2.640), (0.023, 2.612), (0.013, 2.584), (0.025, 2.558), (0.017, 2.532)],
    [(0.023, 2.612), (0.042, 2.598), (0.050, 2.574)],
    [(0.013, 2.584), (-0.002, 2.566), (-0.004, 2.548)],
]
CRACK_HALF, CRACK_DEPTH = 0.0075, 0.010


def inside(co, low, high):
    return np.all((co >= low) & (co <= high), axis=1)


def is_face(co):
    return inside(co, (-0.17, -0.60, 2.44), (0.17, -0.12, 2.90))


def keep(co):
    """Лицо с повязкой, кисти и фонарь: на них смотрят с пюпитра. Складки держит карта нормалей."""
    weight = np.full(len(co), 0.05)
    weight[co[:, 2] > 2.35] = 0.22
    weight[inside(co, (-0.30, -0.60, 1.95), (0.20, -0.15, 2.35))] = 0.45
    weight[inside(co, (0.02, -0.70, 1.55), (0.45, -0.25, 2.12))] = 0.50
    weight[is_face(co)] = 0.80
    return weight


def cut_socle(obj):
    """Срезает цоколь. От него остаётся верхняя плита в 4 см: из неё растёт подол."""
    co = sculpt.points(obj)
    low, high = float(co[:, 2].min()), float(co[:, 2].max())
    level = low + (high - low) * SOCLE
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < level], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def distance_to_path(points, path):
    """Расстояние от точек до ломаной и доля пути вдоль неё."""
    path = np.array(path)
    best, along = np.full(len(points), 1e9), np.zeros(len(points))
    for i, (a, b) in enumerate(zip(path, path[1:])):
        t = np.clip(((points - a) @ (b - a)) / ((b - a) @ (b - a)), 0.0, 1.0)
        gap = np.linalg.norm(points - (a + t[:, None] * (b - a)), axis=1)
        closer = gap < best
        best[closer], along[closer] = gap[closer], (i + t[closer]) / (len(path) - 1)
    return best, along


def refine_cheek(obj):
    """Сетка скульпта на щеке реже трещины: дробит грани вокруг неё."""
    co = sculpt.points(obj)
    near = np.zeros(len(co), bool)
    for path in CRACK:
        near |= distance_to_path(co[:, [0, 2]], path)[0] < CRACK_HALF * 2.5
    near &= is_face(co)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    edges = {e for i in np.flatnonzero(near) for e in bm.verts[i].link_edges}
    bmesh.ops.subdivide_edges(bm, edges=list(edges), cuts=4, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(obj.data)
    bm.free()


def carve_crack(obj):
    refine_cheek(obj)
    co = sculpt.points(obj)
    normals = np.empty(len(co) * 3, np.float32)
    obj.data.vertices.foreach_get("normal", normals)
    normals = normals.reshape(-1, 3)
    front = is_face(co) & (normals[:, 1] < -0.1)
    depth = np.zeros(len(co))
    for path in CRACK:
        gap, along = distance_to_path(co[front][:, [0, 2]], path)
        half = CRACK_HALF * (1.0 - 0.55 * along)
        depth[front] = np.maximum(depth[front], CRACK_DEPTH * (1.0 - 0.5 * along) * np.clip(1.0 - gap / half, 0.0, 1.0))
    co -= normals * depth[:, None].astype(np.float32)
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()
    return int((depth > 0).sum())


def enlarge_face(obj):
    """Островам лица больше места на карте, потом упаковка заново."""
    mesh = obj.data
    uv = mesh.uv_layers.active.data
    co = sculpt.points(obj)
    face = is_face(co)
    for polygon in mesh.polygons:
        if all(face[i] for i in polygon.vertices):
            for loop in polygon.loop_indices:
                uv[loop].uv = uv[loop].uv * FACE_TEXELS
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, scale=True, margin_method="FRACTION", margin=0.0025, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def main():
    forge.clear()
    high = sculpt.load(ROOT / f"assets_raw/models/{NAME}.fbx", f"{NAME}_high", forge.new_collection("high"))
    cut_socle(high)
    sculpt.fit(high, HEIGHT, 2)
    low = sculpt.copy(high, "WeepingStatue", forge.new_collection("game"))
    report = {"crack": carve_crack(high)}
    sculpt.decimate(low, ROUGH)
    report["hidden"] = sculpt.drop_hidden(low)
    sculpt.decimate(low, BUDGET, keep)
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    low.data.materials.append(forge.material("WeepingStatue", 0.7))
    sculpt.unwrap(low, margin=0.0025)
    enlarge_face(low)
    report["bake"] = bake_normals.bake(high, low, ROOT / f"game/assets/textures/{NAME}_normal.png", MAP_SIZE, extrusion=0.025, max_distance=0.060, margin=4)
    bpy.data.objects.remove(high)
    for vertex in low.data.vertices:
        vertex.co.z -= SINK
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT / f"game/assets/models/{NAME}.glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_tangents=True, export_animations=False, export_cameras=False, export_lights=False)
    report["triangles"] = sculpt.triangles(low)
    report["size"] = [round(v, 3) for v in low.dimensions]
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / f"assets_raw/models/{NAME}.blend"))
    print("STATUE", report)


if __name__ == "__main__":
    main()
