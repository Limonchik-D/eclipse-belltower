"""Низкое надгробие Крипты с гладким полем под надпись. Место, где игрок находит фонарь.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_crypt_memorial.py
Сохраняет assets_raw/models/crypt_memorial.blend и game/assets/models/crypt_memorial.glb.
Лицом к игроку -Y (в Godot +Z), ноль — у пола, на передней грани надгробия. Скелет у камня — crypt_skeleton.glb из build_pilgrims.py.
"""
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge
from gothic import bar, blind_lancet, chamfered, finish, rubble, slab

ROOT = TOOLS.parents[1]
V = lambda *p: Vector(p)


def build_memorial(collection):
    """Низкое надгробие: слева глухая аркатура за спиной скелета, справа гладкое поле под надпись. Угол сколот."""
    stone, trim = bmesh.new(), bmesh.new()
    slab(stone, [(-0.95, 0.0), (0.95, 0.0), (0.95, 0.46), (-0.95, 0.46)], [(0.07, 0.0), (0.07, 0.10), (0.02, 0.15), (0.0, 0.17), (0.0, 0.70)], 0, top=False, bottom=False)
    slab(stone, chamfered(-0.95, 0.95, 0.23, 0.05), [(-0.02, 0.70), (0.05, 0.75), (0.07, 0.79), (0.07, 0.85), (0.03, 0.89)], 0, bottom=False)
    # Верхняя плита собрана вокруг нуля по Y: сдвигаем её на короб
    for vert in stone.verts:
        if vert.co.z > 0.695 and vert.co.y < 0.32 and any(abs(vert.co.y - y) < 0.12 for y in (-0.23, 0.23, -0.18, 0.18)) and not (vert.co.z < 0.701 and abs(vert.co.y - 0.0) < 1e-6):
            vert.co.y += 0.23
    place = lambda u, w, t: Vector((u, -t, w))
    for k in range(4):
        blind_lancet(trim, -0.77 + 0.28 * k, 0.115, 0.22, 0.44, 0.17, place, 0.045, 0.035)
    # Рама гладкого поля
    bar(trim, [(0.27, 0.215), (0.90, 0.215), (0.90, 0.655), (0.27, 0.655)], 0.035, -0.004, 0.024, place, 0, closed=True)
    rubble(stone, [(V(0.98, -0.16, 0), 0.13), (V(1.10, -0.02, 0), 0.20), (V(-1.08, -0.08, 0), 0.17)], 5)
    bmesh.ops.recalc_face_normals(stone, faces=stone.faces)
    finish(collection, "MemorialStone", stone, [MOULD])
    finish(collection, "MemorialTrim", trim, [MOULD, SHADE])


forge.clear()
SHADE, MOULD = (forge.material(n, t) for n, t in (("StoneShade", 0.15), ("Moulding", 0.6)))
memorial = forge.new_collection("crypt_memorial")
build_memorial(memorial)
counts = forge.export(memorial, ROOT / "game/assets/models/crypt_memorial.glb")
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/crypt_memorial.blend"))
print("BUILT crypt_memorial", sum(counts.values()), counts)
