"""Кодовый засов Врат Средокрестия: кованый короб с тремя дисками, выдвижной брус и гнездо на соседней створке.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/gate_code_lock.blend и game/assets/models/: gate_code_lock.glb (на правую створку), gate_bolt_keeper.glb (на левую).
Лицо в -Y (в Godot +Z), к игроку. Ноль — на стыке створок, на плоскости их обвязки. Диск крутится вокруг своей оси, брус уходит вправо (+X).
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

import sigils
from forge import circle, clear, export, hoop, lathe, material, new_collection, prism, rect, sweep
from gothic import bar, finish, foil_path

DISC_U, DISC_R = (0.36, 0.76, 1.16), 0.185
ACROSS = Vector((0, 1, 0))


def place(u, w, t):
    return Vector((u, -t, w))


def facing(u, w, t):
    return Matrix.Translation(place(u, w, t)) @ Matrix.Rotation(math.radians(90), 4, "X")


def add(collection, name, bm, mat, location=(0, 0, 0), is_solid=True):
    if is_solid:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(collection, name, bm, [mat])
    collection.objects[name].location = location


def rivet(bm, u, w, t, radius=0.017):
    lathe(bm, facing(u, w, t), [(radius, 0.0), (radius, 0.006), (radius * 0.35, 0.018)], 8)


def build_body(iron, steel):
    """Короб: доска с вырезным верхом, накладные полосы с лилиями, обводы дисков и указатели над ними."""
    top = [(1.42, 0.20), (1.36, 0.27)]
    for u in reversed(DISC_U):
        top += [(u + 0.15, 0.27), (u + 0.08, 0.325), (u, 0.40), (u - 0.08, 0.325), (u - 0.15, 0.27)]
    outline = [(0.10, -0.27), (1.36, -0.27), (1.42, -0.20)] + top + [(0.10, 0.27)]
    prism(iron, outline, -0.055, 0.0, 0.010)
    # Полосы понизу и сверху, концы раскованы лилией
    for w in (-0.235, 0.235):
        prism(steel, [(0.085, w - 0.022), (1.40, w - 0.022), (1.40, w + 0.022), (0.085, w + 0.022)], -0.072, -0.050, 0.005)
        for u in (0.15, 0.56, 0.96, 1.33):
            rivet(iron, u, w, 0.071)
        for side in (-1, 1):
            curl = [place(1.38 + x, w + side * z, 0.062) for x, z in ((0.0, 0.0), (0.055, 0.010), (0.100, 0.040), (0.098, 0.075), (0.072, 0.078))]
            sweep(steel, curl, circle(0.011, 6), ACROSS, taper=0.55, smooth=True)
        prism(steel, [(1.39, w - 0.016), (1.47, w - 0.030), (1.54, w), (1.47, w + 0.030), (1.39, w + 0.016)], -0.070, -0.045, 0.004)
    for u in DISC_U:
        hoop(steel, facing(u, 0, 0), [(DISC_R + 0.030, 0.050), (DISC_R + 0.026, 0.092), (DISC_R + 0.010, 0.098), (DISC_R + 0.004, 0.050)], 28)
        # Указатель показывает на верхний знак
        prism(steel, [(u - 0.045, 0.262), (u + 0.045, 0.262), (u + 0.014, DISC_R + 0.005), (u, DISC_R - 0.022), (u - 0.014, DISC_R + 0.005)], -0.118, -0.070, 0.004)
        bar(steel, foil_path((u, 0.318), 0.020, 0.024, [90, 210, 330], 4), 0.012, 0.054, 0.068, place, 0, closed=True)
    for u in (0.56, 0.96):
        for w in (-0.12, 0.12):
            rivet(steel, u, w, 0.054, 0.014)


def build_disc(face, dark):
    """Диск: зубчатый обод, шесть знаков плит по кругу и витая шишка-рукоять. Первый знак — на 12 часах."""
    lathe(face, facing(0, 0, 0), [(DISC_R - 0.004, 0.045), (DISC_R, 0.056), (DISC_R, 0.074), (DISC_R - 0.008, 0.080)], 36, smooth=False)
    front = lambda u, w, t: place(u, w, 0.080 + t)
    for k, sign in enumerate(sigils.SLAB_SIGNS):
        a = math.radians(60 * k)
        spot = (0.122 * math.sin(a), 0.122 * math.cos(a))
        # Верх знака — к ободу: под указателем он стоит прямо
        turned = lambda u, w, t, a=a: front(u * math.cos(a) + w * math.sin(a), -u * math.sin(a) + w * math.cos(a), t)
        sigils.disc(dark, (0.0, 0.122), 0.053, turned, 0.001, 0, 16)
        sigils.carve(face, sign, (0.0, 0.122), 0.041, turned, 0.001, 0.006, 0)
        edge = math.radians(60 * k + 30)
        out, side = Vector((math.sin(edge), math.cos(edge))), Vector((math.cos(edge), -math.sin(edge)))
        sigils.boss(dark, [tuple(out * 0.082 - side * 0.004), tuple(out * 0.082 + side * 0.004), tuple(out * 0.172 + side * 0.004), tuple(out * 0.172 - side * 0.004)], 0.0, 0.0012, front, 0)
    lathe(face, facing(0, 0, 0), [(0.058, 0.080), (0.054, 0.094), (0.034, 0.098), (0.030, 0.112), (0.044, 0.124), (0.040, 0.142), (0.0, 0.152)], 6, smooth=False, twist=math.radians(40))


def build_bolt(iron):
    """Брус ходит внутри короба, под дисками, и входит в гнездо. Конец окован и заострён."""
    prism(iron, [(-0.36, -0.040), (-0.40, 0.0), (-0.36, 0.040), (0.20, 0.040), (0.20, -0.040)], -0.050, -0.014, 0.006)
    for u in (-0.24, -0.07, 0.05):
        prism(iron, [(u - 0.014, -0.048), (u + 0.014, -0.048), (u + 0.014, 0.048), (u - 0.014, 0.048)], -0.054, -0.012, 0.004)


def build_keeper(iron, steel):
    """Гнездо на левой створке: доска с трилистником и две скобы, в которые входит брус."""
    prism(iron, [(-0.10, -0.17), (-0.10, 0.17), (-0.34, 0.17), (-0.42, 0.10), (-0.50, 0.0), (-0.42, -0.10), (-0.34, -0.17)], -0.012, 0.0, 0.004)
    for u in (-0.17, -0.31):
        sweep(steel, [place(u, z, t) for z, t in ((-0.105, 0.006), (-0.070, 0.070), (0.070, 0.070), (0.105, 0.006))], rect(0.018, 0.048), Vector((1, 0, 0)))
    for u, w in ((-0.14, 0.135), (-0.34, 0.135), (-0.14, -0.135), (-0.34, -0.135)):
        rivet(steel, u, w, 0.011)
    bar(steel, foil_path((-0.435, 0.0), 0.018, 0.021, [60, 180, 300], 4), 0.011, 0.010, 0.026, place, 0, closed=True)


clear()
IRON, STEEL, TRIM, SHADE = material("Iron", 0.1), material("Steel", 0.55), material("Moulding", 0.9), material("StoneShade", 0.15)
result = {}
models = new_collection("gate_code_lock")
iron, steel = bmesh.new(), bmesh.new()
build_body(iron, steel)
add(models, "LockPlate", iron, IRON)
add(models, "LockStraps", steel, STEEL)
for number, u in enumerate(DISC_U, 1):
    face, dark = bmesh.new(), bmesh.new()
    build_disc(face, dark)
    add(models, f"Disc{number}", face, TRIM, (u, 0, 0), False)
    add(models, f"DiscShade{number}", dark, SHADE, (0, 0, 0), False)
    models.objects[f"DiscShade{number}"].parent = models.objects[f"Disc{number}"]
bolt = bmesh.new()
build_bolt(bolt)
add(models, "Bolt", bolt, STEEL)
result["gate_code_lock"] = export(models, Path(ROOT) / "game/assets/models/gate_code_lock.glb")
models = new_collection("gate_bolt_keeper")
iron, steel = bmesh.new(), bmesh.new()
build_keeper(iron, steel)
add(models, "KeeperPlate", iron, IRON)
add(models, "KeeperStraps", steel, STEEL)
result["gate_bolt_keeper"] = export(models, Path(ROOT) / "game/assets/models/gate_bolt_keeper.glb")
print("LOCK", {k: (sum(v.values()), v) for k, v in result.items()})
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/gate_code_lock.blend"))
