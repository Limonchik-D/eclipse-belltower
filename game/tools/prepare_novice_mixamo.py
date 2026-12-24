"""Послушник для авторига Mixamo: скульпт в А-позе → один закрытый меш на 18 тысяч треугольников и карта нормалей.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/prepare_novice_mixamo.py
Исходник: assets_raw/models/novice_apose.fbx, Hi3D Pro, 2 млн треугольников.
Выход: assets_raw/models/novice_apose_mixamo.fbx (не в Git) и game/assets/textures/novice_normal.png, 2048².
Развёртка в .fbx и карта — пара: после авторига карта ложится на модель без перезапекания.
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
FBX = RAW / "novice_apose_mixamo.fbx"
NORMAL = ROOT / "game/assets/textures/novice_normal.png"
HEIGHT = 1.72
ROUGH = 160000
BUDGET = 18000
MAP_SIZE = 2048


def keep(co):
    """Кисти, лицо с повязкой и бинт на правой голени. Рясу держит карта нормалей."""
    x, z = co[:, 0], co[:, 2]
    weight = np.full(len(co), 0.12)
    weight[z > 1.40] = 0.45
    weight[(z > 1.47) & (z < 1.64) & (co[:, 1] < 0.02)] = 0.65
    weight[(np.abs(x) > 0.33) & (z < 1.00)] = 0.80
    weight[z < 0.10] = 0.40
    weight[(x < 0.0) & (z >= 0.10) & (z < 0.34)] = 0.45
    return weight


def export(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # Mixamo ждёт Y вверх, лицо в +Z: в Blender это лицо в -Y
    bpy.ops.export_scene.fbx(filepath=str(FBX), use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             apply_scale_options="FBX_SCALE_ALL", mesh_smooth_type="OFF", bake_anim=False, path_mode="STRIP")


def reimport():
    """Проверка того, что уйдёт в Mixamo: читаем готовый файл заново."""
    forge.clear()
    obj = sculpt.load(FBX, "check", forge.new_collection("check"))
    co = sculpt.points(obj)
    return {"triangles": sculpt.triangles(obj), "low": co.min(axis=0).round(4).tolist(), "high": co.max(axis=0).round(4).tolist(),
            "uv": len(obj.data.uv_layers), "topology": sculpt.topology(obj), "mb": round(FBX.stat().st_size / 1e6, 2)}


def main():
    forge.clear()
    high = sculpt.load(RAW / "novice_apose.fbx", "novice_high", forge.new_collection("high"))
    sculpt.fit(high, HEIGHT, 2)
    low = sculpt.copy(high, "Novice", forge.new_collection("game"))
    sculpt.decimate(low, ROUGH)
    sculpt.decimate(low, BUDGET, keep)
    sculpt.clean(low)
    # Облегчение могло сдвинуть нижнюю точку подошвы
    for vertex, z in zip(low.data.vertices, sculpt.points(low)[:, 2] - sculpt.points(low)[:, 2].min()):
        vertex.co.z = z
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    low.data.materials.append(forge.material("Novice", 0.6))
    sculpt.unwrap(low)
    print("NOVICE bake", bake_normals.bake(high, low, NORMAL, MAP_SIZE, extrusion=0.012, max_distance=0.030))
    bpy.data.objects.remove(high)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    export(low)
    bpy.ops.wm.save_as_mainfile(filepath=str(RAW / "novice_apose_mixamo.blend"))
    print("NOVICE file", reimport())


if __name__ == "__main__":
    main()
