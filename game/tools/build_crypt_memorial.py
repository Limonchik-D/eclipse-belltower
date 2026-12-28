"""Низкий саркофаг Крипты с гладким полем под надпись. Место, где игрок находит фонарь.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_crypt_memorial.py
Сохраняет assets_raw/models/crypt_memorial.blend и game/assets/models/crypt_memorial.glb.
Лицом к игроку -Y (в Godot +Z), ноль — у пола, на передней грани надгробия. Скелет у камня — crypt_skeleton.glb из build_pilgrims.py.
"""
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge
from gothic import bar, blind_lancet, chamfered, finish, rubble, slab, stone_block

ROOT = TOOLS.parents[1]
V = lambda *p: Vector(p)
# Глубина короба и верх крышки. По ним же стоят коллайдеры в CryptMemorial.tscn
DEPTH, LID_TOP = 0.46, 0.89


def build_memorial(collection):
    """Низкий саркофаг: слева глухая аркатура за спиной скелета, справа гладкое поле под надпись.

    Короб и крышка — два замкнутых тела: внутрь не заглянуть ни с какой стороны.
    """
    stone, trim = bmesh.new(), bmesh.new()
    slab(stone, [(-0.95, 0.0), (0.95, 0.0), (0.95, DEPTH), (-0.95, DEPTH)], [(0.07, 0.0), (0.07, 0.10), (0.02, 0.15), (0.0, 0.17), (0.0, 0.72)], 0)
    lid = [(x, y + DEPTH / 2) for x, y in chamfered(-0.95, 0.95, DEPTH / 2, 0.05)]
    slab(stone, lid, [(0.04, 0.70), (0.07, 0.71), (0.07, 0.72), (0.02, 0.755), (0.02, 0.875), (-0.01, LID_TOP)], 0)
    # На крышке рельефный крест во всю длину: стрельчатые концы, как на плитах колумбария
    flat = lambda u, w, t: Vector((u, DEPTH / 2 + w, LID_TOP + t))
    bar(trim, [(-0.80, 0.0), (0.80, 0.0)], 0.075, -0.004, 0.022, flat, 0)
    bar(trim, [(0.34, -0.17), (0.34, 0.17)], 0.075, -0.004, 0.022, flat, 0)
    for tip, along in (((-0.80, 0.0), (-1, 0)), ((0.80, 0.0), (1, 0)), ((0.34, -0.17), (0, -1)), ((0.34, 0.17), (0, 1))):
        side = (-along[1], along[0])
        spot = lambda a, b: (tip[0] + along[0] * a + side[0] * b, tip[1] + along[1] * a + side[1] * b)
        bar(trim, [spot(0.0, -0.045), spot(0.045, 0.0), spot(0.0, 0.045), spot(-0.045, 0.0)], 0.035, -0.004, 0.028, flat, 0, closed=True)
    place = lambda u, w, t: Vector((u, -t, w))
    for k in range(4):
        blind_lancet(trim, -0.77 + 0.28 * k, 0.115, 0.22, 0.44, 0.17, place, 0.045, 0.035)
    # Рама гладкого поля
    bar(trim, [(0.27, 0.215), (0.90, 0.215), (0.90, 0.655), (0.27, 0.655)], 0.035, -0.004, 0.024, place, 0, closed=True)
    rubble(stone, [(V(0.98, -0.16, 0), 0.13), (V(1.10, -0.02, 0), 0.20), (V(-1.08, -0.08, 0), 0.17)], 5)
    # Осколки свода на крышке: лежат плашмя и чуть утоплены, под ними нет щели
    rng = random.Random(12)
    for x, y, turn, size in ((-0.62, 0.33, 0.5, (0.17, 0.12, 0.075)), (-0.44, 0.38, 2.1, (0.09, 0.07, 0.05)), (0.74, 0.12, 1.2, (0.11, 0.09, 0.06))):
        stone_block(stone, Matrix.Translation((x, y, LID_TOP + size[2] * 0.36)) @ Matrix.Rotation(turn, 4, "Z"), size, rng)
    # Сначала сварка, потом нормали: несваренная крышка — отдельный лист, и пересчёт выворачивал её лицом внутрь
    bmesh.ops.remove_doubles(stone, verts=stone.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(stone, faces=stone.faces)
    assert all(edge.is_manifold for edge in stone.edges), "саркофаг не замкнут"
    assert stone.calc_volume(signed=True) > 0.0, "нормали смотрят внутрь"
    # Грани плоские: на сглаженном скосе крышки белая кромка рвётся в ползущие крапины
    finish(collection, "MemorialStone", stone, [MOULD], 15.0)
    finish(collection, "MemorialTrim", trim, [MOULD, SHADE])


forge.clear()
SHADE, MOULD = (forge.material(n, t) for n, t in (("StoneShade", 0.15), ("Moulding", 0.6)))
memorial = forge.new_collection("crypt_memorial")
build_memorial(memorial)
counts = forge.export(memorial, ROOT / "game/assets/models/crypt_memorial.glb")
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/crypt_memorial.blend"))
print("BUILT crypt_memorial", sum(counts.values()), counts)
