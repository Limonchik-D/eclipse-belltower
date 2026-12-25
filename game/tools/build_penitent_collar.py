"""Покаянный ошейник «Покорного»: обруч с замком на шее, кандалы на сложенных запястьях и короткая цепь к кованой плите.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_penitent_collar.py
Обруч и кандалы сняты по мерке с готовой модели pilgrim_kneeling.glb: лучи снаружи внутрь находят капюшон и запястья.
Начало координат — как у паломника. Плита цепи лежит в ANCHOR: сцена ставит паломника так, чтобы за ней был камень.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import forge

MODELS = TOOLS.parents[0] / "assets/models"
# Плоскость обруча: середина шеи и наклон вперёд, градусы
NECK, NECK_TILT = Vector((0.0, -0.17, 0.955)), 28.0
# Запястья: середина и наклон предплечий
WRISTS, WRIST_TILT = Vector((0.012, -0.288, 0.712)), 34.0
# Середина тыльной стороны плиты: в Godot это (-0.30, 0.312, 0.64) от паломника
ANCHOR = Vector((-0.30, -0.64, 0.312))
LINKS = 9


def hammered(value, rng, depth):
    """След молота: размер чуть гуляет от грани к грани."""
    return value * (1.0 + rng.uniform(-depth, depth))


def fitted_band(bm, tree, center, tilt, sides, reach, gap, height, thickness, limits, rng):
    """Обруч по мерке. Возвращает матрицу его плоскости и радиусы."""
    plane = Matrix.Translation(center) @ Matrix.Rotation(math.radians(tilt), 4, "X")
    low, high = limits
    radii = []
    for k in range(sides):
        angle = math.tau * k / sides
        found = low
        for lift in (-height / 2, 0.0, height / 2):
            for shift in (-0.12, 0.0, 0.12):
                ray = Vector((math.cos(angle + shift), math.sin(angle + shift), 0.0))
                hit = tree.ray_cast(plane @ (ray * reach + Vector((0, 0, lift))), plane.to_3x3() @ -ray, reach)
                # Спереди капюшон раскрыт: дальше горла там уже ладони
                top = high if math.sin(angle) > -0.45 else min(high, 0.145)
                if hit[0] is not None and reach - hit[3] <= top:
                    found = max(found, reach - hit[3])
        radii.append(found + gap)
    radii = [max(r, (radii[k - 1] + radii[(k + 1) % sides]) / 2 - 0.004) for k, r in enumerate(radii)]
    rings = []
    for k, r in enumerate(radii):
        angle = math.tau * k / sides
        h, t = hammered(height, rng, 0.10) / 2, hammered(thickness, rng, 0.15)
        profile = [(r, -h), (r + t, -h * 0.72), (r + t, h * 0.72), (r, h)]
        rings.append([bm.verts.new(plane @ Vector((q * math.cos(angle), q * math.sin(angle), z))) for q, z in profile])
    for k in range(sides):
        a, b = rings[k], rings[(k + 1) % sides]
        for i in range(4):
            bm.faces.new((a[i], b[i], b[(i + 1) % 4], a[(i + 1) % 4])).smooth = True
    return plane, radii


def spot_on(plane, radii, angle, out):
    """Место на обруче: ось Y матрицы смотрит наружу, Z — вдоль оси обруча."""
    share = (angle % math.tau) / math.tau * len(radii)
    k = int(share) % len(radii)
    r = radii[k] + (radii[(k + 1) % len(radii)] - radii[k]) * (share - int(share)) + out
    return plane @ Matrix.Translation((r * math.cos(angle), r * math.sin(angle), 0.0)) @ Matrix.Rotation(angle - math.pi / 2, 4, "Z")


def plate(bm, spot, outline, y0, y1, bevel=0.0):
    """Кованая пластина на месте spot: контур в плоскости XZ, толщина по Y."""
    part = bmesh.new()
    forge.prism(part, outline, y0, y1, bevel)
    part.transform(spot)
    mesh = bpy.data.meshes.new("part")
    part.to_mesh(mesh)
    part.free()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


def stud(bm, spot, x, z, y, size):
    """Кованый гвоздь: четырёхгранная шляпка-пирамидка."""
    base = [bm.verts.new(spot @ Vector((x + u * size, y, z + w * size))) for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    tip = bm.verts.new(spot @ Vector((x, y + size * 0.9, z)))
    for k in range(4):
        bm.faces.new((base[k], base[(k + 1) % 4], tip))


def link(bm, center, along, across, length, width, wire, sides=3):
    """Звено: вытянутый шестиугольник из кованого прутка."""
    along, across = along.normalized(), across.normalized()
    outline = ((0.5, 0.0), (0.26, 0.5), (-0.26, 0.5), (-0.5, 0.0), (-0.26, -0.5), (0.26, -0.5))
    points = [center + along * u * length + across * w * width for u, w in outline]
    forge.sweep(bm, points, forge.circle(wire, sides), along.cross(across).normalized(), closed=True, smooth=True)


def build_chain(bm, start, end, rng):
    """Цепь внатяжку: провис в сантиметр, соседние звенья повёрнуты поперёк."""
    span = end - start
    side = span.cross(Vector((0, 0, 1))).normalized()
    pitch = span.length / LINKS
    curve = lambda t: start + span * t - Vector((0, 0, 0.012 * 4 * t * (1 - t)))
    for k in range(LINKS):
        a, b = curve(k / LINKS), curve((k + 1) / LINKS)
        along = (b - a).normalized()
        turn = Matrix.Rotation(math.radians(45 + 90 * (k % 2) + rng.uniform(-9, 9)), 3, along)
        link(bm, (a + b) / 2, along, turn @ side, pitch + 0.026, 0.046, 0.0075)


def main():
    rng = random.Random(33)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MODELS / "pilgrim_kneeling.glb"))
    body = next(o for o in bpy.data.objects if o.type == "MESH")
    tree = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [p.vertices[:] for p in body.data.polygons])
    forge.clear()
    iron, steel = forge.material("Iron", 0.1), forge.material("Steel", 0.5)
    models = forge.new_collection("penitent_collar")

    bands, locks, chain = bmesh.new(), bmesh.new(), bmesh.new()
    neck, radii = fitted_band(bands, tree, NECK, NECK_TILT, 12, 0.60, -0.014, 0.052, 0.014, (0.128, 0.225), rng)
    # Замок спереди сбоку, под челюстью; петля напротив
    lock = spot_on(neck, radii, math.radians(300), 0.010)
    plate(locks, lock, [(-0.026, 0.020), (-0.030, -0.014), (-0.020, -0.052), (0.0, -0.066), (0.020, -0.052), (0.030, -0.014), (0.026, 0.020)], 0.0, 0.026)
    stud(locks, lock, 0.0, -0.022, 0.026, 0.009)
    hinge = spot_on(neck, radii, math.radians(115), 0.012)
    forge.lathe(locks, hinge, [(0.012, -0.036), (0.012, 0.036)], 6)
    for angle in (35, 75, 155, 240):
        stud(locks, spot_on(neck, radii, math.radians(angle), 0.012), 0.0, 0.0, 0.0, 0.010)
    # Скоба на боку, от неё идёт цепь
    staple = spot_on(neck, radii, math.radians(205), 0.012)
    plate(locks, staple, [(-0.024, 0.0), (0.0, -0.022), (0.024, 0.0), (0.0, 0.022)], -0.002, 0.008)
    start = staple @ Vector((0.0, 0.020, -0.006))

    cuff, cuff_radii = fitted_band(bands, tree, WRISTS, WRIST_TILT, 10, 0.30, 0.003, 0.030, 0.010, (0.040, 0.085), rng)
    bolt = spot_on(cuff, cuff_radii, math.radians(270), 0.008)
    plate(locks, bolt, [(-0.018, -0.022), (0.018, -0.022), (0.018, 0.022), (-0.018, 0.022)], 0.0, 0.016)
    stud(locks, bolt, 0.0, 0.0, 0.016, 0.008)

    # Плита цепи: щиток с пробитым ушком, два гвоздя
    wall = Matrix.Translation(ANCHOR)
    plate(locks, wall, [(-0.040, 0.050), (-0.052, 0.0), (0.0, -0.056), (0.052, 0.0), (0.040, 0.050), (0.0, 0.060)], -0.022, 0.010)
    stud(locks, wall, -0.026, 0.030, 0.010, 0.009)
    stud(locks, wall, 0.026, 0.030, 0.010, 0.009)
    end = wall @ Vector((0.0, 0.026, -0.012))
    link(chain, wall @ Vector((0.0, 0.016, -0.012)), wall.to_3x3() @ Vector((0, 1, 0)), Vector((1, 0, 0)), 0.044, 0.050, 0.008)
    build_chain(chain, start, end, rng)

    forge.add_mesh(models, "Collar", bands, steel)
    forge.add_mesh(models, "CollarLocks", locks, iron)
    forge.add_mesh(models, "CollarChain", chain, iron)
    counts = forge.export(models, MODELS / "penitent_collar.glb")
    print("COLLAR", sum(counts.values()), counts, "neck", [round(r, 3) for r in radii], "cuff", [round(r, 3) for r in cuff_radii])


main()
