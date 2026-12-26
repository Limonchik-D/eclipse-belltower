"""Акт IV: Большой колокол, горгулья на коньковом пьедестале и окаменевший предшественник.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне, после «--» — какие модели делать, без имён делаются все:
    blender --background --factory-startup --python game/tools/build_act4_hi3d.py -- tower_great_bell broken_gargoyle tower_predecessor
Исходники: assets_raw/models/<имя>.fbx, Hi3D Pro, по 2 млн треугольников. Выход: .glb и карты нормалей.
У горгульи срезан встроенный постамент под когтями: сзади он смят. Вместо него построен свой, одинаково чистый со всех четырёх сторон.
"""
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import bake_normals
import forge
import sculpt
from gothic import add_face, bar, blind_lancet, finish, foil_path, circle_path, grid, slab, turned_wall

ROOT = TOOLS.parents[1]
BELL_HEIGHT = 2.8
GARGOYLE_HEIGHT = 3.0      # вместе с пьедесталом
PREDECESSOR_HEIGHT = 1.08  # сидящая фигура

# Пьедестал горгульи, метры от конька крыши. Седло под ней — щипец, сзади он выше: там каменная спинка держит поясницу
CLAWS = 0.722
FRONT_GABLE = [(0.350, 0.70), (0.295, 0.77), (0.0, 1.115)]
BACK_GABLE = [(0.350, 0.70), (0.300, 0.80), (0.235, 0.94), (0.180, 1.08), (0.130, 1.22), (0.080, 1.36), (0.0, 1.475)]
SPLIT, FRONT_END, BACK_END = 0.10, -0.53, 0.53
LOST_SHAFTS = {0.0: 0.15, 90.0: -0.15, 180.0: 0.15, 270.0: -0.15}   # сторона пьедестала → где отбита тяга аркатуры
CUT_GAP = 0.016            # на столько срез уходит под камень седла


def keep_largest(obj):
    """Мелкие оторванные крошки скульпта не нужны: остаётся самый большой кусок."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = sorted(bpy.context.selected_objects, key=lambda o: len(o.data.vertices), reverse=True)
    name = obj.data.name
    for part in parts[1:]:
        bpy.data.objects.remove(part)
    parts[0].name = parts[0].data.name = name
    return parts[0], len(parts) - 1


def gable_half(outline, z):
    """Полуширина щипца на высоте z."""
    zs = [p[1] for p in outline]
    return np.interp(z, zs, [p[0] for p in outline], left=outline[0][0], right=0.0)


def cut_pedestal(obj):
    """Срезает всё ниже когтей и камень между ног: его место займёт свой пьедестал."""
    co = sculpt.points(obj)
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    half = np.where(y < SPLIT, gable_half(FRONT_GABLE, z + CUT_GAP), gable_half(BACK_GABLE, z + CUT_GAP))
    gone = (z < CLAWS) | ((half > 0.0) & (x < half - CUT_GAP * 0.5) & (y > FRONT_END) & (y < BACK_END + 0.1))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.flatnonzero(gone)], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def pedestal(collection):
    m = plan.materials()
    stone, trim, detail = (bmesh.new() for _ in range(3))
    square = lambda r: [(-r, -r), (r, -r), (r, r), (-r, r)]
    # Тело уходит под свинец: конёк крыши пересекает его снизу
    slab(stone, square(0.47), [(0.0, -0.45), (0.0, 0.60)], 0, bottom=False)
    slab(trim, chipped(0.47, (0.03, 0.10, 0.02, 0.07)), [(0.075, -0.45), (0.075, 0.06), (0.05, 0.09), (0.0, 0.135)], 0, top=False, bottom=False)
    slab(trim, chipped(0.47, (0.11, 0.02, 0.08, 0.03)), [(0.0, 0.575), (0.025, 0.60), (0.025, 0.625), (0.065, 0.655), (0.085, 0.665), (0.085, 0.71), (0.075, CLAWS + 0.004)], 0, bottom=False)
    # Щипцы: призмы вдоль Y, спинка выше и начинается за спиной горгульи
    for outline, y0, y1 in ((FRONT_GABLE, FRONT_END, SPLIT + 0.02), (BACK_GABLE, SPLIT, BACK_END)):
        section = [(-x, z) for x, z in outline] + [(x, z) for x, z in reversed(outline[:-1])]
        rows = [[Vector((x, y, z)) for x, z in section] for y in (y0, y1)]
        grid(stone, rows, 0, lambda c: Vector((c.x, 0, 1.0)), smooth=False)
        for y, facing in ((y0, -1), (y1, 1)):
            add_face(stone, [Vector((x, y, z)) for x, z in section], Vector((0, facing, 0)), 0)
    for angle, lost in LOST_SHAFTS.items():
        side = turned_wall(*(Vector((np.cos(np.radians(angle)), np.sin(np.radians(angle)))) * 0.47), angle)
        is_gable = angle in (90.0, 270.0)
        # Аркатура из трёх трилистных ниш по всем четырём сторонам
        for u in (-0.30, 0.0, 0.30):
            blind_lancet(detail, u, 0.105, 0.17, 0.36, 0.17, side, 0.035, 0.032, trefoil=True, steps=5)
        for u in (-0.45, -0.15, 0.15, 0.45):
            # На месте одной отбитой тяги остался пенёк, по стене там идёт трещина
            bar(detail, [(u, 0.135), (u, 0.21 if u == lost else 0.575)], 0.045, -0.01, 0.045, side, 0)
        if is_gable:
            tall = angle == 90.0
            face = turned_wall(0.0, BACK_END if tall else FRONT_END, angle)
            outline = BACK_GABLE if tall else FRONT_GABLE
            inner = [(-x * 0.86, z - 0.035) for x, z in outline[1:]] + [(x * 0.86, z - 0.035) for x, z in reversed(outline[1:-1])]
            bar(detail, inner, 0.045, -0.01, 0.035, face, 0)
            center, radius = (0.0, 0.875 if tall else 0.845), 0.085 if tall else 0.075
            add_face(detail, [face(u, w, 0.006) for u, w in circle_path(center, radius, 14)], face(0, 0, 1) - face(0, 0, 0), 1)
            bar(detail, circle_path(center, radius, 14), 0.026, -0.01, 0.030, face, 0, closed=True)
            bar(detail, foil_path(center, radius * 0.44, radius * 0.38, [45, 135, 225, 315], 3), 0.014, -0.01, 0.020, face, 0, closed=True)
            if tall:
                blind_lancet(detail, 0.0, 0.045, 1.03, 1.15, 0.11, face, 0.022, 0.025, steps=5)
    cracks(detail)
    finish(collection, "PedestalStone", stone, [m["STONE"]])
    finish(collection, "PedestalTrim", trim, [m["TRIM"]])
    finish(collection, "PedestalDetail", detail, [m["TRIM"], m["SHADE"]])


def cracks(bm):
    """Трещины по всем четырём сторонам: через карниз, вдоль отбитой тяги и по цоколю к кровле."""
    rng = random.Random(41)
    for angle, u in LOST_SHAFTS.items():
        side = turned_wall(*(Vector((np.cos(np.radians(angle)), np.sin(np.radians(angle)))) * 0.47), angle)
        out = side(0, 0, 1) - side(0, 0, 0)
        for top, low, steps, t, width in ((0.708, 0.668, 2, 0.0865, 0.020), (0.572, 0.205, 7, 0.005, 0.026), (0.058, -0.38, 6, 0.0765, 0.022)):
            rows = []
            for i in range(steps + 1):
                center, half = u + rng.uniform(-0.016, 0.016), width / 2 * rng.uniform(0.45, 1.0)
                w = top + (low - top) * i / steps
                rows.append([side(center - half, w, t), side(center + half, w, t)])
            grid(bm, rows, 1, lambda c: out, smooth=False)


def chipped(r, cuts):
    """Квадрат со сколотыми углами: у каждого угла свой размер скола, излом посередине уходит глубже."""
    points = []
    for (sx, sy), cut in zip(((-1, -1), (1, -1), (1, 1), (-1, 1)), cuts):
        corner = [(sx * (r - cut), sy * r), (sx * (r - cut * 0.62), sy * (r - cut * 0.70)), (sx * r, sy * (r - cut * 0.85))]
        points += corner[::-1] if sx * sy > 0 else corner
    return points


def remesh(obj, voxel):
    """Цельная оболочка вместо тонких слоёв ткани и витков верёвки: без неё облегчение рвёт сетку."""
    modifier = obj.modifiers.new("Remesh", "REMESH")
    modifier.mode, modifier.voxel_size = "VOXEL", voxel
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def lighten(high, name, rough, budget, keep, tone, floor=True, voxel=0.0):
    low = sculpt.copy(high, name, bpy.data.collections["game"])
    hidden = 0
    if voxel > 0.0:
        remesh(low, voxel)
    else:
        sculpt.decimate(low, rough)
        hidden = sculpt.drop_hidden(low, floor)
    sculpt.decimate(low, budget, keep)
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    low.data.materials.append(forge.material(name, tone))
    sculpt.unwrap(low, margin=0.0025)
    return low, hidden


def keep_bell(co):
    """Кромка юбки и корона видны силуэтом, стенку держит карта нормалей."""
    weight = np.full(len(co), 0.10)
    weight[co[:, 2] > 2.05] = 0.35
    weight[co[:, 2] < 0.18] = 0.25
    return weight


def keep_gargoyle(co):
    weight = np.full(len(co), 0.12)
    weight[(co[:, 2] > 1.85) & (np.abs(co[:, 0]) < 0.32) & (co[:, 1] < 0.1)] = 0.45   # голова
    weight[co[:, 2] < 0.95] = 0.30                                                     # когти на камне
    weight[(np.abs(co[:, 0]) > 0.45) & (co[:, 2] < 1.4) & (co[:, 1] < 0.1)] = 0.28     # кисти
    return weight


def keep_predecessor(co):
    weight = np.full(len(co), 0.22)
    weight[(co[:, 2] > 0.66) & (np.abs(co[:, 0]) < 0.24) & (co[:, 1] < 0.05)] = 0.50   # череп под капюшоном
    weight[(co[:, 2] > 0.22) & (co[:, 2] < 0.60) & (co[:, 1] < -0.12)] = 0.32          # кисти и моток
    return weight


#        высота, черновик, бюджет, карта, вес, тон, выступ и длина луча
MODELS = {
    "tower_great_bell": (BELL_HEIGHT, 60000, 4800, 2048, keep_bell, 0.6, 0.030, 0.070),
    "broken_gargoyle": (GARGOYLE_HEIGHT, 70000, 4900, 2048, keep_gargoyle, 0.62, 0.025, 0.060),
    "tower_predecessor": (PREDECESSOR_HEIGHT, 60000, 3900, 1024, keep_predecessor, 0.65, 0.018, 0.045),
}


def build(name):
    height, rough, budget, size, keep, tone, extrusion, reach = MODELS[name]
    forge.clear()
    high = sculpt.load(ROOT / f"assets_raw/models/{name}.fbx", f"{name}_high", forge.new_collection("high"))
    forge.new_collection("game")
    high, crumbs = keep_largest(high)
    sculpt.fit(high, height, 2)
    if name == "broken_gargoyle":
        cut_pedestal(high)
        high, more = keep_largest(high)
        crumbs += more
    title = "".join(word.capitalize() for word in name.split("_"))
    low, hidden = lighten(high, title, rough, budget, keep, tone, floor=name != "tower_great_bell", voxel=0.007 if name == "tower_predecessor" else 0.0)
    report = {"crumbs": crumbs, "hidden": hidden}
    report["bake"] = bake_normals.bake(high, low, ROOT / f"game/assets/textures/{name}_normal.png", size, extrusion=extrusion, max_distance=reach, margin=4)
    bpy.data.objects.remove(high)
    if name == "broken_gargoyle":
        pedestal(bpy.data.collections["game"])
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.collections["game"].objects:
        obj.select_set(True)
        report[obj.name] = sculpt.triangles(obj)
    bpy.ops.export_scene.gltf(filepath=str(ROOT / f"game/assets/models/{name}.glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_tangents=True, export_animations=False, export_cameras=False, export_lights=False)
    report["size"] = [round(v, 3) for v in low.dimensions]
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / f"assets_raw/models/{name}.blend"))
    print("HI3D", name, report)


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for model in wanted or MODELS:
        build(model)
