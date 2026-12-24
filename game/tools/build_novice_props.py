"""Предметы сцены Послушника, которые движутся: рухнувшая балка и ножная окова.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/novice_props.blend и game/assets/models/: novice_beam.glb, novice_shackle.glb.
Балка лежит вдоль X, начало координат в её середине: места «придавила» и «соскользнула» заданы Marker3D в NoviceNiche.tscn.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import circle, clear, export, hoop, lathe, material, new_collection, sweep
from gothic import finish

LENGTH, SIZE = 2.13, 0.25
UP = Vector((0, 0, 1))


def solid(collection, name, bm, materials):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, name, bm, materials)


def build_beam(collection):
    """Тёсаный дуб с расщеплёнными концами и двумя железными хомутами: за нижний держалась цепь."""
    rng = random.Random(11)
    wood, iron = bmesh.new(), bmesh.new()
    half = SIZE / 2
    section = [(-half, -half * 0.8), (-half * 0.8, -half), (half * 0.8, -half), (half, -half * 0.8), (half, half * 0.8), (half * 0.8, half), (-half * 0.8, half), (-half, half * 0.8)]
    stops = [(-0.5, 0.92), (-0.2, 1.0), (0.15, 0.97), (0.5, 0.94)]
    rings = [[wood.verts.new((d * LENGTH, y * k, z * k)) for y, z in section] for d, k in stops]
    for p, q in zip(rings, rings[1:]):
        for k in range(8):
            wood.faces.new((p[k], p[(k + 1) % 8], q[(k + 1) % 8], q[k]))
    for ring, out in ((rings[0], Vector((-1, 0, 0))), (rings[-1], Vector((1, 0, 0)))):
        middle = sum((v.co for v in ring), Vector()) / 8
        hub = wood.verts.new(middle - out * 0.05)
        for k in range(0, 8, 2):
            tip = wood.verts.new((ring[k].co + ring[(k + 1) % 8].co) / 2 * 0.8 + middle * 0.2 + out * rng.uniform(0.06, 0.18))
            for v0, v1 in ((ring[k], ring[(k + 1) % 8]), (ring[(k + 1) % 8], hub), (hub, ring[k])):
                wood.faces.new((v0, v1, tip))
            wood.faces.new((ring[(k + 1) % 8], ring[(k + 2) % 8], hub))
    for x in (-0.80, 0.55):
        band = [Vector((x, y * 1.05, z * 1.05)) for y, z in section]
        sweep(iron, band, [(-0.009, -0.035), (0.009, -0.035), (0.009, 0.035), (-0.009, 0.035)], Vector((1, 0, 0)), closed=True)
        lathe(iron, Matrix.Translation((x, 0, half * 1.02)), [(0.030, 0.0), (0.030, 0.012), (0.012, 0.026)], 8)
    solid(collection, "Beam", wood, [OAK])
    solid(collection, "BeamIron", iron, [IRON])


def build_shackle(collection):
    """Окова: два полукольца на заклёпках и ушко под цепь. Ось кольца — вдоль голени, X."""
    iron = bmesh.new()
    turn = Matrix.Rotation(math.radians(90), 4, "Y")
    hoop(iron, turn, [(0.066, -0.030), (0.078, -0.030), (0.080, 0.0), (0.078, 0.030), (0.066, 0.030)], 12)
    for side in (-1, 1):
        lathe(iron, Matrix.Translation((0, side * 0.082, 0)) @ Matrix.Rotation(math.radians(-90 * side), 4, "X"), [(0.020, -0.012), (0.020, 0.012), (0.008, 0.022)], 8)
    sweep(iron, [Vector((0.030 * math.cos(a), 0, 0.103 + 0.030 * math.sin(a))) for a in (math.tau * k / 8 for k in range(8))], circle(0.009, 6), Vector((0, 1, 0)), closed=True, smooth=True)
    solid(collection, "Shackle", iron, [IRON])


clear()
OAK, IRON = material("Oak", 0.4), material("Iron", 0.1)
result = {}
for index, (name, build) in enumerate({"novice_beam": build_beam, "novice_shackle": build_shackle}.items()):
    models = new_collection(name)
    build(models)
    result[name] = export(models, Path(ROOT) / f"game/assets/models/{name}.glb")
    for obj in models.objects:
        obj.location.y += index * 1.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/novice_props.blend"))
