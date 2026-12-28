"""Главное меню: проход колокольни, в котором стоит Звонарь. Две стрельчатые арки одна за другой, парапеты по бокам и нервюрный свод.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_menu_belfry.py
Сохраняет assets_raw/models/menu_belfry.blend и game/assets/models/menu_belfry.glb. Приёмы и парапет — из gothic.py, те же, что в соборе.
Начало координат — пол под Звонарём. Камера смотрит в +Y Blender (это -Z Godot): ближняя арка на -FRONT, дальняя на +REAR.
"""
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
from forge import circle, clear, hoop, material, sweep
from gothic import Arch, balustrade, build_module, moulding, panel, pierced_panel, reveal, slab, turned_wall, vault_cell

ROOT = TOOLS.parents[1]
HALF, SPRING, RISE = 0.85, 2.45, 0.98      # проём обеих арок
THICK = 0.4                              # толщина стен
FRONT, REAR = 0.80, 1.25                 # лицо ближней арки к камере и лицо дальней
BAY = 1.38                               # от оси до боковых проёмов
SIDE_HALF, SIDE_RISE = 0.60, 0.80
WIDTH, TOP = 6.0, 5.2                    # стены уходят за край самого широкого кадра
PARAPET = 1.35                           # высота парапета относительно общей, 1.05 м: он по пояс Звонарю
IMPOST = [(0.0, SPRING - 0.17), (0.03, SPRING - 0.13), (0.03, SPRING - 0.09), (0.09, SPRING - 0.02), (0.09, SPRING + 0.05), (0.05, SPRING + 0.08), (0.0, SPRING + 0.08)]
PIVOT = Vector((-0.29, -1.05, 2.74))      # ось фонаря: LanternPivot в MenuBackdrop3D.tscn


def wall(stone, trim, y, place_front, place_back):
    """Стена с аркой, видимая с двух сторон: лицо к камере на y, изнанка на y + THICK."""
    arch = Arch(HALF, RISE, SPRING, 12, base=0.0)
    pierced_panel(stone, -WIDTH, WIDTH, 0.0, TOP, [(0.0, arch, 0.0)], place_front)
    pierced_panel(stone, -WIDTH, WIDTH, 0.0, TOP, [(0.0, arch, 0.0)], place_back)
    reveal(stone, arch, place_front, 0.0, -THICK)
    # Архивольт: валик и выкружка по лицу арки
    ring = Arch(HALF, RISE, SPRING, 14)
    for place in (place_front, place_back):
        moulding(trim, ring, [(0.30, 0.0), (0.30, 0.07), (0.24, 0.09), (0.19, 0.05), (0.14, 0.05), (0.10, 0.02), (0.10, 0.0)], place, 0, (0, 0.2, 1))
    # Импосты: пята обеих сторон проёма, опоясывают угол столба
    for side in (-1, 1):
        x0, x1 = sorted((side * HALF, side * WIDTH))
        slab(trim, [(x0, y), (x1, y), (x1, y + THICK), (x0, y + THICK)], IMPOST, 0)


def belfry(stone, trim, web, rail, bracket):
    wall(stone, trim, -FRONT, turned_wall(0, -FRONT, -90.0), turned_wall(0, -FRONT + THICK, 90.0))
    wall(stone, trim, REAR, turned_wall(0, REAR, -90.0), turned_wall(0, REAR + THICK, 90.0))
    y0, y1 = -FRONT + THICK, REAR
    middle, half = (y0 + y1) / 2, (y1 - y0) / 2
    side_arch = Arch(SIDE_HALF, SIDE_RISE, SPRING, 8, base=0.0)
    for side in (-1, 1):
        place = turned_wall(side * BAY, middle, 180.0 if side > 0 else 0.0)
        pierced_panel(stone, -half, half, 0.0, TOP, [(0.0, side_arch, 0.0)], place)
        reveal(stone, side_arch, place, 0.0, -THICK)
        moulding(trim, Arch(SIDE_HALF, SIDE_RISE, SPRING, 10), [(0.22, 0.0), (0.22, 0.06), (0.16, 0.07), (0.09, 0.02), (0.09, 0.0)], place, 0, (0, 0.2, 1))
        for end in (-1, 1):
            u0, u1 = sorted((middle + end * SIDE_HALF, middle + end * half))
            x0, x1 = sorted((side * BAY, side * (BAY + THICK)))
            slab(trim, [(x0, u0), (x1, u0), (x1, u1), (x0, u1)], IMPOST, 0)
        low = turned_wall(side * (BAY + 0.18), middle, 180.0 if side > 0 else 0.0)
        balustrade(rail, -SIDE_HALF, SIDE_HALF, lambda u, w, t, p=low: p(u, w * PARAPET, t), step=0.36)
    back = turned_wall(0, REAR + 0.25, -90.0)
    balustrade(rail, -HALF, HALF, lambda u, w, t: back(u, w * PARAPET, t), step=0.4)
    corners = [(-BAY, y0), (BAY, y0), (BAY, y1), (-BAY, y1)]
    vault_cell(web, trim, corners, (0.0, middle), SPRING + 0.1, 1.45, [(1.25, False), (1.0, False), (1.25, False), (1.0, False)], 10, size=0.62)
    panel(stone, -BAY, BAY, y0 - THICK, y1 + THICK, lambda u, w, t: Vector((u, w, t)))
    # Кованый кронштейн фонаря: от левого столба к оси маятника, выше кадра
    root = Vector((-0.98, -FRONT, 2.92))
    path = [root, root.lerp(PIVOT, 0.45) + Vector((0, 0, 0.12)), root.lerp(PIVOT, 0.82) + Vector((0, 0, 0.09)), PIVOT + Vector((0, 0, 0.035))]
    flat = (PIVOT - root).cross(Vector((0, 0, 1))).normalized()
    sweep(bracket, path, circle(0.016, 8), flat, smooth=True)
    hoop(bracket, Matrix.Translation(PIVOT) @ Matrix.Rotation(1.5708, 4, "X"), [(0.028, -0.006), (0.040, -0.006), (0.040, 0.006), (0.028, 0.006)], 12)


clear()
STONE, TRIM, IRON = material("Stone", 0.8), material("Moulding", 0.9), material("Iron", 0.3)
print("MENU", build_module(ROOT, "menu_belfry", belfry, {"Stone": [STONE], "Trim": [TRIM], "VaultWeb": [STONE], "Rail": [TRIM], "Bracket": [IRON]}))
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "assets_raw/models/menu_belfry.blend"))
