"""Останки паломников: «Покорный» на коленях, «Боровшийся», ползущий к двери, и сидящий скелет у надгробия Крипты.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне, модели можно назвать после «--», чтобы собрать не все:
    blender --background --factory-startup --python game/tools/build_pilgrims.py [-- pilgrim_kneeling]
Исходники: assets_raw/models/pilgrim_*.fbx и crypt_skeleton.fbx, Hi3D Pro, по 1–2 млн треугольников. Выход: .glb и карта нормалей 1024².
"""
import sys
from pathlib import Path

import bpy
import numpy as np

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import bake_normals
import forge
import sculpt

ROOT = TOOLS.parents[1]
RAW = ROOT / "assets_raw/models"
MODELS = ROOT / "game/assets/models"
TEXTURES = ROOT / "game/assets/textures"
MAP_SIZE = 1024
# Сначала грубое облегчение, потом отсев невидимых граней, потом игровой бюджет
ROUGH = 40000


def inside(co, low, high):
    return np.all((co >= low) & (co <= high), axis=1)


def keep_crawling(co):
    """Вытянутая кисть — улика, её видно вблизи. Дальше по важности череп и вторая кисть."""
    weight = np.full(len(co), 0.10)
    weight[inside(co, (-0.40, -0.80, 0.0), (-0.10, -0.38, 0.20))] = 0.35
    weight[inside(co, (0.10, -0.75, 0.0), (0.40, -0.40, 0.20))] = 0.60
    weight[inside(co, (-0.13, -0.80, 0.16), (0.13, -0.42, 0.45))] = 0.62
    weight[inside(co, (-0.40, -1.10, 0.0), (-0.10, -0.80, 0.20))] = 0.88
    return weight


def keep_kneeling(co):
    """Сложенные ладони и череп под капюшоном. Спину в складках держит карта нормалей."""
    weight = np.full(len(co), 0.05)
    weight[inside(co, (-0.13, -0.60, 0.40), (0.13, -0.10, 0.80))] = 0.40
    weight[inside(co, (-0.10, -0.60, 0.90), (0.10, -0.24, 1.14))] = 0.60
    weight[inside(co, (-0.10, -0.60, 0.62), (0.10, -0.30, 0.90))] = 0.80
    return weight


def keep_sitting(co):
    """Череп под капюшоном и обе кисти: к ним игрок наклоняется за фонарём. Рёбра и стопы — следом, плащ и подол держит карта нормалей."""
    weight = np.full(len(co), 0.05)
    weight[inside(co, (-0.16, 0.08, 0.38), (0.22, 0.42, 0.74))] = 0.35
    weight[inside(co, (-0.32, -0.50, 0.0), (0.12, -0.12, 0.12))] = 0.45
    weight[inside(co, (-0.34, -0.26, 0.26), (-0.12, -0.02, 0.50))] = 0.60
    weight[inside(co, (0.26, 0.10, 0.0), (0.40, 0.32, 0.20))] = 0.55
    weight[inside(co, (-0.10, 0.06, 0.70), (0.14, 0.24, 0.96))] = 0.75
    return weight


# Размер вдоль оси, м (у ползущего длина от пальцев до стоп, у остальных высота), треугольники, важность, посадка в пол
PILGRIMS = {
    "pilgrim_crawling": (2.10, 1, 3900, keep_crawling, 0.012),
    "pilgrim_kneeling": (1.25, 2, 3900, keep_kneeling, 0.005),
    "crypt_skeleton": (1.05, 2, 3950, keep_sitting, 0.004),
}


def build(name):
    size, axis, budget, keep, sink = PILGRIMS[name]
    forge.clear()
    high = sculpt.load(RAW / f"{name}.fbx", f"{name}_high", forge.new_collection("high"))
    sculpt.fit(high, size, axis)
    game = forge.new_collection("game")
    low = sculpt.copy(high, "".join(part.capitalize() for part in name.split("_")), game)
    sculpt.decimate(low, ROUGH)
    report = {"hidden": sculpt.drop_hidden(low)}
    sculpt.decimate(low, budget, keep)
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    low.data.materials.append(forge.material("PilgrimRemains", 0.6))
    sculpt.unwrap(low)
    report["bake"] = bake_normals.bake(high, low, TEXTURES / f"{name}_normal.png", MAP_SIZE, extrusion=0.012, max_distance=0.030, margin=4)
    bpy.data.objects.remove(high)
    # Кончики пальцев и ткань чуть утоплены: над плитами ничего не висит
    for vertex in low.data.vertices:
        vertex.co.z -= sink
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(MODELS / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_tangents=True, export_animations=False, export_cameras=False, export_lights=False)
    report["triangles"] = sculpt.triangles(low)
    report["size"] = [round(v, 3) for v in low.dimensions]
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(RAW / f"{name}.blend"))
    print("PILGRIM", name, report)


if __name__ == "__main__":
    chosen = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for pilgrim in chosen or PILGRIMS:
        build(pilgrim)
