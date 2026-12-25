"""Размеры Акта III, общие для генераторов build_act3_*.py: план, отметки и приёмы, которые нужны нескольким модулям.

Офлайн-инструмент, в рантайм не входит. План описан в docs/architecture/03_STAGE3_ACT3_PLAN.md.
Модули стен стоят как в build_nave_bay.py: лицо на x = 0, +X смотрит в зал, вдоль стены идёт u (ось Y), пол на нуле.
"""
import math
from pathlib import Path

import bpy

import forge
from gothic import Arch, add_face, bar, beam, build_module, capital, circle_path, foil_path, moulding, shaft

BAY = 4.2                    # шаг травей Хоров и Западного входа
WALL_HALF = 0.42             # половина толщины стены над аркадой
HIGH_HALF = 4.2              # половина ячейки главного свода
HIGH_VAULT = (4.2, 6.2, 14.2)  # подпружная арка главного свода: полуширина, подъём, пята
HIGH_CROWN = 6.5
TOP = 20.3
AISLE_SPRING, AISLE_RISE, AISLE_CROWN = 4.4, 2.9, 3.5
AISLE_TOP = 8.4
ARCADE_RISE = 2.5
RING_INNER, RING_OUTER = 4.8, 9.4   # радиусы колонн полукружия и внешних простенков
SECTOR = 36.0
HALF_SECTOR = math.radians(SECTOR / 2)
INNER_CHORD = RING_INNER * math.cos(HALF_SECTOR)   # расстояние от центра до стены полукружия
OUTER_CHORD = RING_OUTER * math.cos(HALF_SECTOR)

ARCHIVOLT = [(0.42, 0.42), (0.30, 0.42), (0.275, 0.455), (0.235, 0.455), (0.21, 0.42), (0.21, 0.31), (0.11, 0.31), (0.085, 0.25), (0.0, 0.14)]
PORTAL = [(0.42, 0.0), (0.38, 0.05), (0.30, 0.05), (0.27, 0.0), (0.27, -0.12), (0.15, -0.12), (0.11, -0.08), (0.05, -0.09), (0.0, -0.20)]
WINDOW_REVEAL = [(0.32, 0.0), (0.29, 0.035), (0.24, 0.035), (0.21, 0.0), (0.21, -0.10), (0.10, -0.10), (0.06, -0.07), (0.0, -0.34)]
WINDOW_OFFSET = 0.32
GLASS_T = -0.32


def materials():
    names = {"STONE": ("Stone", 0.7), "TRIM": ("Moulding", 0.9), "SHADE": ("StoneShade", 0.3), "TRACERY": ("Tracery", 0.6), "GLASS": ("Glass", 0.02),
             "LEAD": ("Lead", 0.05), "OAK": ("Oak", 0.4), "IRON": ("Iron", 0.1), "STEEL": ("Steel", 0.5)}
    return {key: forge.material(*value) for key, value in names.items()}


def spaced(modules, root, blend, step=12.0):
    """Собирает модули в .glb и .blend. modules: имя → (построить, части). Печатает треугольники для реестра ассетов."""
    for i, (name, (build, parts)) in enumerate(modules.items()):
        counts = build_module(root, name, build, parts)
        print("BUILT", name, sum(counts.values()), counts)
        for obj in bpy.context.scene.collection.children[-1].objects:
            obj.location.y = i * step
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(root) / f"assets_raw/models/{blend}.blend"))


def lancet_window(trim, tracery, glass, detail, place, center, half, sill, spring, rise, steps=8):
    """Окно: откос, отлив, масверк и стекло. Широкое — двухчастное с розеткой, узкое — ланцет с трилистником.
    Возвращает проём для pierced_panel. detail: слот 0 — камень, слот 2 — свинец."""
    view = lambda u, w, t: place(center + u, w, t)
    arch = Arch(half, rise, spring, steps, base=sill)
    front = place(0, 0, 1) - place(0, 0, 0)
    moulding(trim, arch, WINDOW_REVEAL, view, 0, (0, -1, 0.5))
    reach = half + WINDOW_OFFSET
    beam(trim, -reach - 0.06, reach + 0.06, [(GLASS_T, sill + 0.12), (0.02, sill + 0.03), (0.11, sill - 0.03), (0.11, sill - 0.10), (0.04, sill - 0.17), (-0.01, sill - 0.18)], view, 0)
    add_face(glass, [view(u, w, GLASS_T) for u, w in arch.curve(0.02)], front, 0)
    t0, t1 = -0.29, -0.13
    bar(tracery, arch.curve(-0.04), 0.15, t0, t1, view, 0)
    if half > 0.7:
        low = spring - 0.25
        bar(tracery, [(0, sill), (0, low)], 0.15, t0, t1, view, 0)
        light = Arch(half / 2, half * 0.72, low, 6)
        for side in (-1, 1):
            at = side * half / 2
            bar(tracery, [(at + u, w) for u, w in light.curve(-0.02)], 0.13, t0, t1 - 0.01, view, 0)
            bar(tracery, [(at + u, w) for u, w in foil_path((0.0, low + half * 0.12), half * 0.17, half * 0.17, [-15, 90, 195], 4, (-95, 275))], 0.08, t0, t1 - 0.03, view, 0)
        rose, radius = (0.0, spring + rise * 0.42), half * 0.36
        bar(tracery, circle_path(rose, radius, 16), 0.13, t0, t1, view, 0, closed=True)
        bar(tracery, foil_path(rose, radius * 0.46, radius * 0.40, [0, 90, 180, 270], 4), 0.08, t0, t1 - 0.03, view, 0, closed=True)
    else:
        bar(tracery, foil_path((0.0, spring + rise * 0.10), half * 0.36, half * 0.38, [-15, 90, 195], 4, (-95, 275)), 0.08, t0, t1 - 0.03, view, 0)
    # Свинцовый переплёт
    count = max(2, round((spring - sill) / 0.62))
    for k in range(1, count + 1):
        w = sill + (spring - sill) * k / (count + 0.4)
        beam(detail, -half + 0.05, half - 0.05, [(GLASS_T, w + 0.018), (GLASS_T + 0.03, w), (GLASS_T, w - 0.018)], view, 2)
    return (center, arch, WINDOW_OFFSET)


def blind_roundel(detail, center, radius, place, foils=4):
    """Глухая розетка: тёмное поле, обвод и многолистник."""
    front = place(0, 0, 1) - place(0, 0, 0)
    add_face(detail, [place(u, w, 0.008) for u, w in circle_path(center, radius, 16)], front, 1)
    bar(detail, circle_path(center, radius, 16), radius * 0.24, -0.01, 0.12, place, 0, closed=True)
    turn = [360.0 / foils * k for k in range(foils)]
    reach = 0.44 if foils == 4 else 0.52
    bar(detail, foil_path(center, radius * reach, radius * (0.38 if foils == 4 else 0.30), turn, 4), radius * 0.14, -0.01, 0.08, place, 0, closed=True)


def engaged_shaft(bm, spot, facing, radius, top, foot=0.0, height=0.36, flare=0.07, segments=5):
    """Тонкая тяга с базой и капителью в точке spot (Vector на полу)."""
    base = [(radius + 0.05, foot), (radius + 0.05, foot + 0.18), (radius + 0.015, foot + 0.24), (radius + 0.035, foot + 0.29), (radius, foot + 0.34)]
    shaft(bm, spot.x, spot.y, facing, base + capital(radius, top - height, height, flare), 0, segments, 220.0)
