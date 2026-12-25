"""Знаки головоломки «Свет Окна-Розы»: рисунки, резьба по камню и иконки. Рисунок один на всё: и на моделях, и в окне засова.

Офлайн-инструмент, в рантайм не входит. Модуль подключают build_rose_mechanism.py, build_rose_clues.py и build_gate_code_lock.py.
Рисунок — список фигур в круге радиуса 1, верх +w: ("fill", контур) — сплошная, ("line", ломаная, ширина, замкнута) — полоса.
Иконки SVG пишет write_icons(), Blender для этого не нужен: python game/tools/sigils.py
"""
import math
from pathlib import Path


def circle(center, radius, steps=16):
    return [(center[0] + radius * math.cos(math.tau * k / steps), center[1] + radius * math.sin(math.tau * k / steps)) for k in range(steps)]


def arc(center, radius, start, end, steps):
    return [(center[0] + radius * math.cos(math.radians(start + (end - start) * k / steps)), center[1] + radius * math.sin(math.radians(start + (end - start) * k / steps)))
            for k in range(steps + 1)]


def capsule(a, b, radius, tip=None, steps=4):
    """Палец: полоса с круглыми концами, к концу b сужается до tip."""
    tip = tip or radius
    heading = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    return arc(a, radius, heading + 90, heading + 270, steps) + arc(b, tip, heading - 90, heading + 90, steps)


def smooth(points, steps=2):
    """Замкнутая гладкая кривая через точки (Кэтмулл — Ром)."""
    n, out = len(points), []
    for i in range(n):
        p0, p1, p2, p3 = (points[(i + k) % n] for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t ** 3) for k in (0, 1)))
    return out


def mirrored(right):
    """Контур, симметричный относительно вертикали: right — правая половина сверху вниз."""
    return right + [(-x, y) for x, y in reversed(right)]


def eclipse():
    """Чёрный диск закрыл солнце: тёмное поле и яркая корона вокруг него. Корона широкая: тонкую съедает тушь."""
    flames = []
    for k in range(12):
        a, tip = math.tau * k / 12 + math.pi / 2, 1.04 if k % 3 == 0 else 0.94
        flames.append(("fill", [(0.66 * math.cos(a - 0.19), 0.66 * math.sin(a - 0.19)), (tip * math.cos(a + 0.06), tip * math.sin(a + 0.06)), (0.66 * math.cos(a + 0.19), 0.66 * math.sin(a + 0.19))]))
    return [("line", circle((0, 0), 0.57, 28), 0.24, True)] + flames


def bell():
    body = mirrored([(0.12, 0.66), (0.28, 0.56), (0.35, 0.36), (0.39, 0.04), (0.49, -0.24), (0.70, -0.45), (0.70, -0.58)])
    return [("fill", body), ("fill", circle((0, -0.76), 0.14, 10)), ("line", circle((0, 0.80), 0.12, 10), 0.09, True)]


def shackles():
    links = []
    for side in (-1, 1):
        middle, along = (side * 0.29, side * -0.29), (0.24, -0.24)
        links.append(("line", capsule((middle[0] - along[0], middle[1] - along[1]), (middle[0] + along[0], middle[1] + along[1]), 0.27, steps=6), 0.20, True))
    return links


def eye():
    upper = arc((0, -0.62), 1.12, 146, 34, 10)
    lids = upper + [(x, -y) for x, y in reversed(upper[1:-1])]
    lashes = [("line", [(0.70 * math.cos(math.radians(a)), 0.70 * math.sin(math.radians(a))), (0.98 * math.cos(math.radians(a)), 0.98 * math.sin(math.radians(a)))], 0.15, False) for a in (50, 90, 130)]
    return [("line", lids, 0.18, True), ("fill", circle((0, 0), 0.23, 14))] + lashes


def palm():
    hand = [(-0.24, -0.94), (0.22, -0.94), (0.27, -0.60), (0.42, -0.30), (0.40, 0.10), (-0.38, 0.10), (-0.40, -0.30), (-0.29, -0.60)]
    fingers = [((-0.29, 0.02), (-0.42, 0.52), 0.092), ((-0.095, 0.05), (-0.145, 0.76), 0.092), ((0.105, 0.05), (0.125, 0.82), 0.092), ((0.30, 0.02), (0.385, 0.66), 0.088),
               ((0.30, -0.36), (0.76, 0.06), 0.10)]
    return [("fill", hand)] + [("fill", capsule(a, b, r, r * 0.8)) for a, b, r in fingers]


def step():
    sole = smooth([(-0.02, -0.94), (0.19, -0.82), (0.22, -0.52), (0.16, -0.20), (0.29, 0.12), (0.36, 0.34), (0.18, 0.48), (-0.10, 0.50), (-0.33, 0.38), (-0.35, 0.12), (-0.21, -0.18), (-0.24, -0.54), (-0.21, -0.82)])
    toes = [(-0.27, 0.70, 0.155), (-0.02, 0.77, 0.105), (0.17, 0.73, 0.09), (0.32, 0.63, 0.08), (0.44, 0.50, 0.07)]
    return [("fill", sole)] + [("fill", circle((x, y), r, 9)) for x, y, r in toes]


def trefoil():
    """Трилистник масверка: три лопасти с остриями внутрь."""
    points = []
    for middle in (90, 210, 330):
        center = (0.44 * math.cos(math.radians(middle)), -0.06 + 0.44 * math.sin(math.radians(middle)))
        points += arc(center, 0.42, middle - 112, middle + 112, 9)
    return [("line", points, 0.18, True), ("fill", circle((0, -0.06), 0.13, 10))]


def cross_lattice():
    lines = [("line", [(0, -0.98), (0, 0.98)], 0.19, False), ("line", [(-0.98, 0), (0.98, 0)], 0.19, False)]
    for side in (-1, 1):
        lines += [("line", [(-0.36, side * 0.62), (0.36, side * 0.62)], 0.17, False), ("line", [(side * 0.62, -0.36), (side * 0.62, 0.36)], 0.17, False)]
    return lines


def split_circle():
    return [("line", circle((0, 0), 0.62, 28), 0.19, True), ("line", [(0, -1.0), (0, 1.0)], 0.19, False)]


def double_sickle():
    tip = math.degrees(math.acos(0.15 / 0.74))
    left = arc((-0.24, 0), 0.74, tip, 360 - tip, 16) + arc((0.06, 0), 0.74, 180 + tip, 180 - tip, 14)[1:-1]
    return [("fill", left), ("fill", [(-x, y) for x, y in left])]


def rhomb_point():
    return [("line", [(0, 1.0), (0.54, 0), (0, -1.0), (-0.54, 0)], 0.17, True), ("fill", circle((0, 0), 0.17, 12))]


def star():
    return [("fill", [((1.0 if k % 2 == 0 else 0.40) * math.sin(math.pi * k / 8), (1.0 if k % 2 == 0 else 0.40) * math.cos(math.pi * k / 8)) for k in range(16)])]


# Циферблат штурвала по часовой стрелке от 12 часов, шаг 60°. Порядок тот же, что в rose_wheel.gd
ROSE_SIGNS = [eclipse, bell, shackles, eye, palm, step]
# Плиты нефа и диски засова: номер знака — место в списке, считая с единицы
SLAB_SIGNS = [trefoil, cross_lattice, split_circle, double_sickle, rhomb_point, star]


def write_icons(folder):
    """Белые иконки шести знаков плит для окна засова."""
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    for sign in SLAB_SIGNS:
        shapes = []
        for shape in sign():
            points = " ".join(f"{100 + 84 * x:.1f},{100 - 84 * y:.1f}" for x, y in shape[1])
            if shape[0] == "fill":
                shapes.append(f'<polygon points="{points}" fill="#fff"/>')
            else:
                shapes.append(f'<{"polygon" if shape[3] else "polyline"} points="{points}" fill="none" stroke="#fff" stroke-width="{84 * shape[2]:.1f}" stroke-linejoin="miter"/>')
        svg = '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">\n' + "\n".join(shapes) + "\n</svg>\n"
        (folder / f"sigil_{sign.__name__}.svg").write_text(svg, encoding="utf-8", newline="\n")


# ---------------------------------------------------------------- резьба: дальше нужен Blender
def carve(bm, sign, center, scale, place, t0, t1, mat):
    """Выпуклый знак на плоскости t0, лицо на t1."""
    from gothic import bar
    for shape in sign():
        points = [(center[0] + x * scale, center[1] + y * scale) for x, y in shape[1]]
        if shape[0] == "line":
            bar(bm, points, shape[2] * scale, t0, t1, place, mat, closed=shape[3])
        else:
            boss(bm, points, t0, t1, place, mat)


def boss(bm, outline, t0, t1, place, mat):
    """Выступ по любому контуру (u, w): отвесные бока и плоское лицо."""
    from gothic import add_face
    front = place(0, 0, 1) - place(0, 0, 0)
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1]))
    if area < 0:
        outline = outline[::-1]
    for a, b in zip(outline, outline[1:] + outline[:1]):
        out = place(b[1] - a[1], a[0] - b[0], 0) - place(0, 0, 0)
        add_face(bm, [place(*a, t0), place(*b, t0), place(*b, t1), place(*a, t1)], out, mat)
    add_face(bm, [place(*p, t1) for p in outline], front, mat)


def ring(bm, center, profile, place, mat, steps=32, smooth=True):
    """Точёное кольцо на плоскости: profile — (радиус, t) от внешнего края к внутреннему."""
    from gothic import grid
    front = place(0, 0, 1) - place(0, 0, 0)
    rows = [[place(center[0] + r * math.cos(math.tau * k / steps), center[1] + r * math.sin(math.tau * k / steps), t) for r, t in profile] for k in range(steps)]
    grid(bm, rows + [rows[0]], mat, lambda c: front, smooth=smooth)


def disc(bm, center, radius, place, t, mat, steps=32):
    from gothic import add_face
    add_face(bm, [place(*p, t) for p in circle(center, radius, steps)], place(0, 0, 1) - place(0, 0, 0), mat)


def roundel_parts(light_bm, dark_bm, sign, center, radius, place, t, steps=20, share=0.76):
    """Медальон: точёный обод, тёмное поле и светлый знак на нём. Светлое и тёмное — разные меши."""
    disc(dark_bm, center, radius * 0.92, place, t + 0.004, 0, steps)
    ring(light_bm, center, [(radius, t), (radius * 0.98, t + radius * 0.13), (radius * 0.89, t + radius * 0.13), (radius * 0.85, t + 0.004)], place, 0, steps)
    carve(light_bm, sign, center, radius * share, place, t + 0.004, t + 0.004 + radius * 0.11, 0)


def crack(bm, start, heading, length, width, place, t, rng, mat, branches=1):
    """Трещина: рваная тёмная полоса, к концу сходит на нет. heading в градусах."""
    from gothic import add_face
    front = place(0, 0, 1) - place(0, 0, 0)
    steps = max(3, round(length / 0.09))
    points = [start]
    for _ in range(steps):
        a = math.radians(heading + rng.uniform(-42, 42))
        points.append((points[-1][0] + math.cos(a) * length / steps, points[-1][1] + math.sin(a) * length / steps))
    side = (-math.sin(math.radians(heading)), math.cos(math.radians(heading)))
    half = [width / 2 * (1 - k / steps) * rng.uniform(0.7, 1.3) for k in range(steps)] + [0.0]
    for k in range(steps):
        a, b, p, q = points[k], points[k + 1], half[k], half[k + 1]
        face = [(a[0] - side[0] * p, a[1] - side[1] * p), (b[0] - side[0] * q, b[1] - side[1] * q), (b[0] + side[0] * q, b[1] + side[1] * q), (a[0] + side[0] * p, a[1] + side[1] * p)]
        add_face(bm, [place(*c, t) for c in (face if q > 0 else [face[0], face[1], face[3]])], front, mat)
    for _ in range(branches):
        spot = points[rng.randrange(1, steps)]
        crack(bm, spot, heading + rng.choice((-55, 55)), length * 0.4, width * 0.6, place, t, rng, mat, 0)


def chipped(outline, rng, spacing=0.14, depth=0.03, chance=0.35):
    """Контур плиты со сколами: рёбра поделены, часть точек сбита внутрь."""
    middle = (sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline))
    out = []
    for a, b in zip(outline, outline[1:] + outline[:1]):
        n = max(1, round(math.dist(a, b) / spacing))
        for k in range(n):
            x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            reach = math.dist((x, y), middle)
            pull = (rng.uniform(0.4, 1.0) if rng.random() < chance else rng.uniform(0.0, 0.12)) * depth / reach
            out.append((x + (middle[0] - x) * pull, y + (middle[1] - y) * pull))
    return out


if __name__ == "__main__":
    write_icons(Path(__file__).resolve().parents[1] / "assets/ui/sigils")
