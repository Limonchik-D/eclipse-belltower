"""Ручной колокол Безликого Звонаря: игровой меш по обмерам high-poly и запечённая с него Normal Map.

Офлайн-инструмент, в рантайм не входит. Запуск в открытом Blender (через MCP) или в фоне:
    blender --background --python game/tools/build_handbell.py
Исходник: assets_raw/models/handbell_raw.fbx, 2 млн треугольников, высота 1.0. Оси — как в forge.py.
Начало координат — середина рукояти: за эту точку колокол лежит в кулаке. Раструб смотрит вниз, -Z.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import bake_normals
import forge

ROOT = TOOLS.parents[1]
RAW = ROOT / "assets_raw/models/handbell_raw.fbx"
BLEND = ROOT / "assets_raw/models/bellringer_handbell.blend"
GLB = ROOT / "game/assets/models/bellringer_handbell.glb"
NORMAL_MAP = ROOT / "game/assets/textures/bellringer_handbell_normal.png"

# Высота колокола в метрах. Рукоять при этом Ø 5.8 см — под кисть Звонаря ростом 2.8 м
HEIGHT = 0.62
# Середина рукояти в единицах исходника
GRIP_Z = 0.33

# Профили (радиус, z) в единицах исходника, сняты с него срезами
BODY = [(0.030, 0.034), (0.080, 0.034), (0.083, 0.026), (0.096, 0.020), (0.110, 0.007), (0.128, -0.004), (0.1385, -0.016), (0.1455, -0.028),
        (0.1535, -0.040), (0.1535, -0.056), (0.149, -0.070), (0.151, -0.088), (0.156, -0.099), (0.159, -0.115), (0.161, -0.145), (0.1645, -0.185), (0.1675, -0.235),
        (0.177, -0.275), (0.1885, -0.302), (0.198, -0.317), (0.213, -0.324), (0.217, -0.340), (0.224, -0.350), (0.241, -0.364), (0.252, -0.382),
        (0.262, -0.396), (0.2635, -0.4365)]
INNER = [(0.2635, -0.4365), (0.239, -0.436), (0.215, -0.400), (0.180, -0.367), (0.145, -0.306), (0.124, -0.228), (0.115, -0.140), (0.112, -0.095), (0.030, -0.092)]
CLAPPER = [(0.0335, -0.092), (0.0335, -0.440), (0.036, -0.452), (0.0395, -0.468), (0.038, -0.484), (0.031, -0.494), (0.012, -0.4995)]
# Шейка под кольцом, кольцо, рукоять с обручами. Спиральные обручи и заклёпки остаются в Normal Map
HANDLE = [(0.036, 0.028), (0.030, 0.050), (0.031, 0.078), (0.053, 0.088), (0.053, 0.168), (0.040, 0.174), (0.041, 0.186), (0.0485, 0.190), (0.0485, 0.231),
          (0.0430, 0.238), (0.0440, 0.262), (0.0495, 0.300), (0.0480, 0.335), (0.0515, 0.375), (0.0480, 0.415), (0.0550, 0.424), (0.0555, 0.470),
          (0.0495, 0.476), (0.0480, 0.494), (0.0400, 0.500)]
# Боковой контур кованой скобы (радиус, z), их четыре
CLAW = [(0.050, 0.160), (0.059, 0.160), (0.060, 0.138), (0.084, 0.120), (0.092, 0.112), (0.092, 0.078), (0.078, 0.062), (0.076, 0.050), (0.082, 0.030),
        (0.056, 0.030), (0.052, 0.055), (0.062, 0.080), (0.062, 0.098), (0.050, 0.110)]
CLAW_WIDTH = 0.038


def lathe(bm, uv, profile, sides, rect, flip=False):
    """Точёное тело с развёрткой в прямоугольник rect = (u0, v0, u1, v1): угол по u, длина профиля по v.

    Профиль снизу вверх даёт нормали наружу, flip их разворачивает.
    """
    length = [0.0]
    for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
        length.append(length[-1] + math.hypot(r1 - r0, z1 - z0))
    u0, v0, u1, v1 = rect
    rings = [[bm.verts.new((r * math.cos(math.tau * k / sides), r * math.sin(math.tau * k / sides), z)) for k in range(sides)] for r, z in profile]
    for i in range(len(profile) - 1):
        for k in range(sides):
            n = (k + 1) % sides
            face = bm.faces.new((rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]))
            face.smooth = True
            for loop, (a, b) in zip(face.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                loop[uv].uv = (u0 + (u1 - u0) * a / sides, v0 + (v1 - v0) * length[b] / length[-1])
            if flip:
                face.normal_flip()
    return rings


def cap(bm, uv, ring, rect, flip=False):
    """Крышка торца: круг, вписанный в rect. Смотрит вверх, с flip — вниз."""
    face = bm.faces.new(ring)
    face.smooth = True
    u0, v0, u1, v1 = rect
    for k, loop in enumerate(face.loops):
        a = math.tau * k / len(ring)
        loop[uv].uv = ((u0 + u1) / 2 + (u1 - u0) / 2 * math.cos(a), (v0 + v1) / 2 + (v1 - v0) / 2 * math.sin(a))
    if flip:
        face.normal_flip()


def claw(bm, uv, angle, rect):
    """Скоба: призма по контуру CLAW. Боковины и лента обода лежат в rect рядом."""
    u0, v0, u1, v1 = rect
    turn = Matrix.Rotation(angle, 4, "Z")
    sides = [[bm.verts.new(turn @ forge.Vector((r, y, z))) for r, z in CLAW] for y in (-CLAW_WIDTH / 2, CLAW_WIDTH / 2)]
    lo_r, lo_z = min(p[0] for p in CLAW), min(p[1] for p in CLAW)
    span = max(p[1] for p in CLAW) - lo_z
    cell = (u1 - u0) / 4
    for s, ring in enumerate(sides):
        face = bm.faces.new(ring)
        for loop, (r, z) in zip(face.loops, CLAW):
            loop[uv].uv = (u0 + cell * s + (r - lo_r) / span * (v1 - v0), v0 + (z - lo_z) / span * (v1 - v0))
        if s == 0:
            face.normal_flip()
    n = len(CLAW)
    length = [0.0]
    for i in range(n):
        a, b = CLAW[i], CLAW[(i + 1) % n]
        length.append(length[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    # Лента обода в два столбца: внешняя половина контура и внутренняя
    half = 8
    for i in range(n):
        j = (i + 1) % n
        face = bm.faces.new((sides[0][i], sides[0][j], sides[1][j], sides[1][i]))
        column, base, total = (2, 0.0, length[half]) if i < half else (3, length[half], length[n] - length[half])
        a, b = (length[i] - base) / total, (length[i + 1] - base) / total
        x0, x1 = u0 + cell * column + cell * 0.12, u0 + cell * column + cell * 0.88
        for loop, (x, t) in zip(face.loops, ((x0, a), (x0, b), (x1, b), (x1, a))):
            loop[uv].uv = (x, v0 + (v1 - v0) * t)


def build_low(collection):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    gap = 0.008
    lathe(bm, uv, BODY, 40, (gap, 0.57, 1 - gap, 1 - gap), flip=True)
    lathe(bm, uv, INNER, 40, (gap, 0.42, 1 - gap, 0.56), flip=True)
    rings = lathe(bm, uv, HANDLE, 16, (gap, gap, 0.40, 0.41))
    cap(bm, uv, rings[-1], (0.41, 0.30, 0.51, 0.40))
    rings = lathe(bm, uv, CLAPPER, 12, (0.53, 0.30, 1 - gap, 0.41), flip=True)
    cap(bm, uv, rings[-1], (0.415, 0.225, 0.485, 0.295), flip=True)
    for k in range(4):
        x = 0.50 + 0.25 * (k % 2)
        y = 0.155 if k < 2 else gap
        claw(bm, uv, math.tau * k / 4, (x, y, x + 0.24, y + 0.135))
    bmesh.ops.transform(bm, matrix=Matrix.Scale(HEIGHT, 4) @ Matrix.Translation((0, 0, -GRIP_Z)), verts=bm.verts)
    # Не forge.add_mesh: он пересчитывает нормали сам и на открытых телах ошибается стороной
    mesh = bpy.data.meshes.new("Handbell")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(forge.material("BellringerIron", 0.3))
    low = bpy.data.objects.new("Handbell", mesh)
    collection.objects.link(low)
    return low


def import_high(collection):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(RAW))
    high = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    high.matrix_world = Matrix.Scale(HEIGHT, 4) @ Matrix.Translation((0, 0, -GRIP_Z)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    high.data.polygons.foreach_set("use_smooth", [True] * len(high.data.polygons))
    high.name = "Handbell_high"
    for owner in list(high.users_collection):
        owner.objects.unlink(high)
    collection.objects.link(high)
    return high


def main():
    forge.clear()
    game, raw = forge.new_collection("game"), forge.new_collection("high")
    low, high = build_low(game), import_high(raw)
    bpy.context.view_layer.update()
    report = bake_normals.bake(high, low, NORMAL_MAP, 1024, extrusion=0.010, max_distance=0.024)
    bpy.data.objects.remove(high)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    report["triangles"] = forge.export(game, GLB)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("HANDBELL", report)
    return report


if __name__ == "__main__":
    main()
