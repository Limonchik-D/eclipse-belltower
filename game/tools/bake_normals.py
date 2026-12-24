"""Запекание Tangent-Space Normal Map с high-poly на игровой меш. Общий модуль build_handbell.py и build_bellringer_model.py.

Офлайн-инструмент, в рантайм не входит. Печёт Cycles на процессоре: 2 млн треугольников не помещаются в память GT 1030.
"""
import bpy
import numpy as np


def bake(high, low, path, size, extrusion, max_distance, supersample=2, margin=8):
    """Печёт карту в size × supersample и усредняет: у тонких витков и плетения не остаётся ступенек."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    image = bpy.data.images.new("bake_normal", size * supersample, size * supersample, alpha=False, float_buffer=True)
    image.colorspace_settings.name = "Non-Color"

    slots = [slot.material for slot in low.material_slots]
    baker = bpy.data.materials.new("Baker")
    baker.use_nodes = True
    node = baker.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    baker.node_tree.nodes.active = node
    for slot in low.material_slots:
        slot.material = baker

    bpy.ops.object.select_all(action="DESELECT")
    high.hide_render = low.hide_render = False
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", use_selected_to_active=True, cage_extrusion=extrusion,
                        max_ray_distance=max_distance, margin=margin * supersample, margin_type="EXTEND")
    for slot, mat in zip(low.material_slots, slots):
        slot.material = mat

    pixels = np.empty(image.size[0] * image.size[1] * 4, np.float32)
    image.pixels.foreach_get(pixels)
    k = supersample
    normal = pixels.reshape(size, k, size, k, 4)[..., :3].mean(axis=(1, 3)) * 2.0 - 1.0
    length = np.linalg.norm(normal, axis=2, keepdims=True)
    # Куда луч не попал, остаётся ровная нормаль
    normal = np.where(length > 0.05, normal / np.maximum(length, 1e-6), (0.0, 0.0, 1.0))
    # Нормаль, смотрящая внутрь поверхности, — промах луча в соседнюю складку
    missed = float((normal[..., 2] < 0.0).mean())
    normal[..., 2] = np.maximum(normal[..., 2], 0.05)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)

    result = bpy.data.images.new("bake_result", size, size, alpha=False)
    result.colorspace_settings.name = "Non-Color"
    result.pixels.foreach_set(np.dstack([normal * 0.5 + 0.5, np.ones((size, size))]).astype(np.float32).ravel())
    result.filepath_raw = str(path)
    result.file_format = "PNG"
    result.save()
    bpy.data.images.remove(image)
    bpy.data.materials.remove(baker)
    return {"missed": round(missed, 4), "relief": round(float((normal[..., 2] < 0.97).mean()), 4)}
