"""Общие приёмы для готических модулей собора: стрельчатые арки, профили, масверк, глухие ниши, сборка .glb.

Офлайн-инструмент, в рантайм не входит. Модуль подключают генераторы build_nave_*.py, build_engraving_frame.py, build_novice_*.py и build_act3_*.py.
Стена описывается точками (u, w, t): u — вдоль стены, w — вверх, t — к зрителю. Функция place переводит их в координаты модуля.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

from forge import export, new_collection

SHAFT_SEGMENTS = 6    # на 210°: полный круг дал бы 10 граней

# Отметки собора от пола нефа. Второй ярус утверждён Режиссёром 24.12.2026: пол эмпор 11.6 м, пята главного свода 14.2 м
GALLERY_FLOOR = 11.6
GALLERY_SPRING = 2.2   # пята арок и сводов эмпор от их пола
VAULT_SPRING = 14.2
WALL_TOP = 20.05


class Arch:
    """Стрельчатая арка: дуги с центрами за осью. Точки (u, w): вдоль стены и вверх."""

    def __init__(self, half, rise, spring, steps, base=None):
        self.shift = (rise * rise - half * half) / (2 * half)
        self.radius = half + self.shift
        self.spring, self.steps, self.base = spring, steps, base

    def half_curve(self, offset=0.0):
        """Левая половина от пяты к вершине. offset — сдвиг наружу от проёма."""
        radius = self.radius + offset
        top = math.acos(self.shift / radius)
        return [(self.shift - radius * math.cos(top * i / self.steps), self.spring + radius * math.sin(top * i / self.steps))
                for i in range(self.steps + 1)]

    def curve(self, offset=0.0):
        left = self.half_curve(offset)
        points = left + [(-u, w) for u, w in reversed(left[:-1])]
        if self.base is not None:
            points = [(points[0][0], self.base)] + points + [(points[-1][0], self.base)]
        return points


def along_wall(x=0.0):
    """Место точки (u, w, t) в стене, идущей вдоль нефа: t — к Центральному нефу."""
    return lambda u, w, t: Vector((x + t, u, w))


def add_face(bm, points, facing, mat, smooth=False):
    """Грань, повёрнутая лицом к facing."""
    face = bm.faces.new([p if isinstance(p, bmesh.types.BMVert) else bm.verts.new(p) for p in points])
    face.normal_update()
    if face.normal.dot(facing) < 0.0:
        face.normal_flip()
    face.material_index = mat
    face.smooth = smooth
    return face


def grid(bm, rows, mat, toward, closed=False, smooth=True):
    """Поверхность по рядам точек. toward(центр грани) — куда смотрит лицо. Все грани обходятся одинаково."""
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    for a, b in zip(verts, verts[1:]):
        for k in range(len(a) if closed else len(a) - 1):
            j = (k + 1) % len(a)
            corners = []
            for v in (a[k], a[j], b[j], b[k]):
                if all((v.co - c.co).length > 1e-6 for c in corners):
                    corners.append(v)
            if len(corners) > 2:
                face = bm.faces.new(corners)
                face.normal_update()
                face.material_index, face.smooth = mat, smooth
                faces.append(face)
    votes = sum(math.copysign(f.calc_area(), f.normal.dot(toward(f.calc_center_median()))) for f in faces)
    if votes < 0.0:
        for face in faces:
            face.normal_flip()
    return faces


def moulding(bm, arch, profile, place, mat, probe, half=False):
    """Профиль [(сдвиг наружу, t)] вдоль арки. probe — направление (u, w, t) лица в вершине арки у отрезка с наименьшим сдвигом.
    half — только левая половина, от пяты до вершины: ребро свода, которое кончается в замке."""
    columns = [[place(u, w, t) for u, w in (arch.half_curve(offset) if half else arch.curve(offset))] for offset, t in profile]
    rows = [list(row) for row in zip(*columns)]
    faces = grid(bm, rows, mat, lambda c: Vector())
    lowest = min(range(len(profile) - 1), key=lambda k: profile[k][0] + profile[k + 1][0])
    sample = faces[(len(rows) // 2) * (len(profile) - 1) + lowest]
    if sample.normal.dot(place(*probe) - place(0, 0, 0)) < 0.0:
        for face in faces:
            face.normal_flip()


def bar(bm, path, width, t0, t1, place, mat, closed=False, back=False):
    """Каменный прут масверка вдоль ломаной (u, w): три видимые стороны и торцы, лицо на t1 на треть уже основания.
    back — прут виден и сзади: у него есть спинка."""
    points = [Vector(p) for p in path]
    if closed and (points[0] - points[-1]).length < 1e-5:
        points.pop()
    n = len(points)
    rows = []
    for i, point in enumerate(points):
        a, b = (points[i - 1], points[(i + 1) % n]) if closed else (points[max(i - 1, 0)], points[min(i + 1, n - 1)])
        tangent = (b - a).normalized()
        normal = Vector((-tangent.y, tangent.x)) * width / 2
        rows.append([place(*(point - normal), t0), place(*(point - normal * 0.66), t1), place(*(point + normal * 0.66), t1), place(*(point + normal), t0)])
    if closed:
        rows.append(rows[0])
    front = place(0, 0, 1) - place(0, 0, 0)
    grid(bm, rows, mat, lambda c: front)
    if back:
        grid(bm, [[row[0], row[3]] for row in rows], mat, lambda c: -front * math.copysign(1, t1 - t0))
    if not closed:
        for row, inner in ((rows[0], rows[1]), (rows[-1], rows[-2])):
            add_face(bm, row, row[0] - inner[0], mat)


def crocket(bm, quad, half, tip=1.0):
    """Крабб: четырёхугольный листок толщиной 2 * half, замкнутый со всех сторон. tip — доля толщины у второй вершины."""
    normal = (quad[1] - quad[0]).cross(quad[2] - quad[0]).normalized()
    rows = [[q + normal * side * half * (tip if k == 1 else 1.0) for k, q in enumerate(quad)] for side in (-1, 1)]
    middle = sum(quad, Vector()) / 4
    grid(bm, rows, 0, lambda c: c - middle, closed=True, smooth=False)
    for row, side in zip(rows, (-1, 1)):
        add_face(bm, row, normal * side, 0)


def shaft(bm, x, y, facing, rings, mat, segments=SHAFT_SEGMENTS, sweep=210.0):
    """Полуколонка: видимая часть точёного тела. rings: (радиус, высота)."""
    angles = [math.radians(facing - sweep / 2 + sweep * k / segments) for k in range(segments + 1)]
    grid(bm, [[Vector((x + r * math.cos(a), y + r * math.sin(a), z)) for a in angles] for r, z in rings], mat,
         lambda c: Vector((c.x - x, c.y - y, 0)))


def slab(bm, outline, levels, mat, top=True, bottom=True):
    """Плита по контуру (x, y) вокруг его центра. levels: (припуск наружу, высота) снизу вверх."""
    center = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    rows = []
    for grow, z in levels:
        rows.append([Vector((p[0] + grow * math.copysign(1, p[0] - center.x), p[1] + grow * math.copysign(1, p[1] - center.y), z)) for p in outline])
    grid(bm, rows, mat, lambda c: Vector((c.x - center.x, c.y - center.y, 0)), closed=True, smooth=False)
    if bottom:
        add_face(bm, rows[0], Vector((0, 0, -1)), mat)
    if top:
        add_face(bm, rows[-1], Vector((0, 0, 1)), mat)


def chamfered(x0, x1, half_y, cut):
    return [(x0 + cut, -half_y), (x1 - cut, -half_y), (x1, -half_y + cut), (x1, half_y - cut),
            (x1 - cut, half_y), (x0 + cut, half_y), (x0, half_y - cut), (x0, -half_y + cut)]


def beam(bm, u0, u1, profile, place, mat):
    """Горизонтальная тяга: профиль [(t, w)] от u0 до u1, торцы закрыты."""
    rows = [[place(u, w, t) for t, w in profile] for u in (u0, u1)]
    front = place(0, 0, 1) - place(0, 0, 0)
    grid(bm, rows, mat, lambda c: front, smooth=False)
    side = place(1, 0, 0) - place(0, 0, 0)
    add_face(bm, rows[0], -side, mat)
    add_face(bm, rows[1], side, mat)


def circle_path(center, radius, steps):
    return [(center[0] + radius * math.cos(math.tau * i / steps), center[1] + radius * math.sin(math.tau * i / steps)) for i in range(steps)]


def foil_path(center, distance, radius, angles, steps=7, ends=None):
    """Лопасти дугами, острия внутрь. Для четырёхлистника ends=None, для трилистника — углы начала и конца."""
    half = math.radians(angles[1] - angles[0]) / 2
    cusp = distance * math.cos(half) + math.sqrt(radius ** 2 - (distance * math.sin(half)) ** 2)
    sweep = math.degrees(math.atan2(cusp * math.sin(half), cusp * math.cos(half) - distance))
    points = []
    for i, angle in enumerate(angles):
        cx = center[0] + distance * math.cos(math.radians(angle))
        cy = center[1] + distance * math.sin(math.radians(angle))
        start = ends[0] if ends and i == 0 else angle - sweep
        end = ends[1] if ends and i == len(angles) - 1 else angle + sweep
        for k in range(0 if not points else 1, steps + 1):
            a = math.radians(start + (end - start) * k / steps)
            points.append((cx + radius * math.cos(a), cy + radius * math.sin(a)))
    return points


def capital(radius, z, height, flare):
    """Кольца капители: валик под ней, чаша и раструб к абаке."""
    return [(radius, z), (radius + 0.05, z + 0.04), (radius + 0.05, z + 0.08), (radius + 0.005, z + 0.12),
            (radius + flare * 0.25, z + height * 0.6), (radius + flare, z + height)]


def mirrored(profile):
    """Профиль ребра, заданный одной стороной, вместе с отражением."""
    return profile + [(o, -t) for o, t in reversed(profile) if t > 0.0]


def blind_lancet(bm, center, half, sill, spring, rise, place, width=0.13, depth=0.09, trefoil=False, shade=1, steps=6):
    """Глухая стрельчатая ниша: тёмное поле на стене, обвод прутом и, если нужно, трилистник в голове."""
    arch = Arch(half, rise, spring, steps, base=sill)
    front = place(0, 0, 1) - place(0, 0, 0)
    add_face(bm, [place(center + u, w, 0.008) for u, w in arch.curve()], front, shade)
    bar(bm, [(center + u, w) for u, w in arch.curve(width * 0.3)], width, -0.01, depth, place, 0)
    if trefoil:
        lobe = half * 0.40
        bar(bm, [(center + u, w) for u, w in foil_path((0.0, spring + rise * 0.10), half * 0.36, lobe, [-15, 90, 195], 5, (-90, 270))],
            width * 0.7, -0.01, depth * 0.7, place, 0)


WALL_RIB = [(0.06, 0.24), (-0.10, 0.24), (-0.10, 0.16), (-0.17, 0.16), (-0.24, 0.12), (-0.31, 0.12), (-0.36, 0.05), (-0.36, -0.05)]
PLINTH = [(-0.01, 0.50), (0.05, 0.46), (0.10, 0.36), (0.10, 0.0)]
STRING = [(-0.01, 0.0), (0.10, 0.08), (0.14, 0.16), (0.14, 0.22), (-0.01, 0.34)]


def string_course(bm, u0, u1, z, place, mat=0):
    beam(bm, u0, u1, [(t, z + w) for t, w in STRING], place, mat)


def wall_around_arch(bm, half, top, arch, offset, place, mat=0):
    """Плоскость стены от -half до half с проёмом по арке. У арки есть base: проём начинается от пола."""
    front = place(0, 0, 1) - place(0, 0, 0)
    edge = arch.curve(offset)
    for u0, u1 in ((-half, edge[0][0]), (edge[-1][0], half)):
        add_face(bm, [place(u, w, 0) for u, w in ((u0, 0), (u1, 0), (u1, top), (u0, top))], front, mat)
    for a, b in zip(edge[1:-1], edge[2:-1]):
        add_face(bm, [place(*a, 0), place(*b, 0), place(b[0], top, 0), place(a[0], top, 0)], front, mat)


def jamb_shafts(bm, columns, spring, place):
    """Колонки в уступах портала: (сдвиг от оси, t, радиус), зеркально с двух сторон."""
    for u, t, radius in columns:
        rings = [(radius + 0.06, 0.0), (radius + 0.06, 0.22), (radius + 0.02, 0.28), (radius + 0.045, 0.34), (radius, 0.40)] + capital(radius, spring - 0.42, 0.40, 0.07)
        for side in (-1, 1):
            spot = place(side * u, 0, t)
            shaft(bm, spot.x, spot.y, 0.0, rings, 0, 6, 220.0)


def dado(bm, u0, u1, place, step=1.36):
    """Глухая аркатура понизу: тот же рисунок, что под окнами боковых нефов."""
    count = max(1, round((u1 - u0) / step))
    step = (u1 - u0) / count
    for i in range(count):
        blind_lancet(bm, u0 + step * (i + 0.5), step / 2 - 0.06, 0.52, 1.22, min(0.92, step * 0.68), place, 0.14, 0.09)
    for i in range(count + 1):
        shaft(bm, 0.045, u0 + step * i, 0.0, [(0.085, 0.48), (0.05, 0.58), (0.05, 1.06), (0.09, 1.20), (0.09, 1.26), (0.0, 1.27)], 0, 6, 300.0)


def wall_rib(bm, vault, steps, place):
    half, rise, spring = vault
    moulding(bm, Arch(half, rise, spring, steps), WALL_RIB, place, 0, (0, -1, 0.3))


def balustrade(bm, u0, u1, place, mat=0, step=0.54):
    """Ажурный каменный парапет высотой 1.05 м, видимый с двух сторон: цоколь, колонки, стрельчатые арочки, поручень. Тело замкнуто со всех сторон."""
    count = max(1, round((u1 - u0) / step))
    step = (u1 - u0) / count
    side = place(0, 0, 1) - place(0, 0, 0)
    along = place(1, 0, 0) - place(0, 0, 0)
    up = Vector((0, 0, 1))
    for profile in ([(0.17, 0.0), (0.17, 0.11), (0.12, 0.17), (-0.12, 0.17), (-0.17, 0.11), (-0.17, 0.0)],
                    [(-0.10, 0.86), (-0.17, 0.92), (-0.17, 1.01), (-0.11, 1.05), (0.11, 1.05), (0.17, 1.01), (0.17, 0.92), (0.10, 0.86)]):
        rows = [[place(u, w, t) for t, w in profile] for u in (u0, u1)]
        middle = sum((w for _, w in profile), 0.0) / len(profile)
        grid(bm, rows, mat, lambda c, m=middle: side * (c - place(0, 0, 0)).dot(side) + up * (c.z - place(0, m, 0).z), closed=True, smooth=False)
        add_face(bm, rows[0], -along, mat)
        add_face(bm, rows[1], along, mat)
    # У широкого шага арочка выше: её вершина и верх стенки прячутся в поручне
    rise = min(step * 0.52, 0.45)
    arch, top = Arch(step / 2 - 0.055, rise, 0.56, 4), max(0.88, 0.58 + rise)
    for i in range(count):
        center = u0 + step * (i + 0.5)
        curve = [(center + u, w) for u, w in arch.curve()]
        edge = [(center - step / 2, 0.56)] + curve + [(center + step / 2, 0.56)]
        for t in (-0.07, 0.07):
            for a, b in zip(edge, edge[1:]):
                if b[0] - a[0] > 1e-6:
                    add_face(bm, [place(*a, t), place(*b, t), place(b[0], top, t), place(a[0], top, t)], side * t, mat)
        for a, b in zip(edge, edge[1:]):
            if b[0] - a[0] > 1e-6:
                add_face(bm, [place(u, top, t) for u, t in ((a[0], -0.07), (b[0], -0.07), (b[0], 0.07), (a[0], 0.07))], up, mat)
        grid(bm, [[place(u, w, t) for u, w in edge] for t in (-0.07, 0.07)], mat, lambda c: -up, smooth=False)
    for u, out in ((u0, -along), (u1, along)):
        add_face(bm, [place(u, w, t) for w, t in ((0.56, -0.07), (0.56, 0.07), (top, 0.07), (top, -0.07))], out, mat)
    for i in range(count + 1):
        spot = place(u0 + step * i, 0, 0)
        base = spot.z
        shaft(bm, spot.x, spot.y, 0.0, [(r, base + z) for r, z in ((0.085, 0.08), (0.085, 0.21), (0.052, 0.26), (0.052, 0.48), (0.085, 0.55), (0.085, 0.58))], mat, 6, 360.0)
        # Капитель шире арочек: без крышки сверху видна полая колонка
        for z, normal in ((0.08, -up), (0.58, up)):
            add_face(bm, [Vector((spot.x + 0.085 * math.cos(math.tau * k / 6 - math.pi), spot.y + 0.085 * math.sin(math.tau * k / 6 - math.pi), base + z)) for k in range(6)], normal, mat)


# ---------------------------------------------------------------- своды над любым планом
RIB = [(0.05, 0.20), (-0.12, 0.20), (-0.27, 0.10)]
WIDE_RIB = [(0.06, 0.24), (-0.10, 0.24), (-0.10, 0.16), (-0.17, 0.16), (-0.24, 0.12), (-0.31, 0.12), (-0.36, 0.05)]
FORMERET = [(0.05, 0.20), (0.05, -0.15), (-0.10, -0.15), (-0.22, -0.04), (-0.22, 0.20)]


def turned_wall(x, y, angle):
    """Место точки (u, w, t) на стене, чьё лицо смотрит под углом angle в градусах. При angle = 0 совпадает с along_wall(x)."""
    a = math.radians(angle)
    out, along = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    return lambda u, w, t: Vector((x, y, w)) + along * u + out * t


def rib_place(origin, direction):
    direction = Vector((*direction, 0)).normalized()
    side = Vector((-direction.y, direction.x, 0))
    return lambda u, w, t: Vector((*origin, 0)) + direction * u + side * t + Vector((0, 0, w))


def scaled(profile, k):
    return [(o * k, t * k) for o, t in profile]


def vault_cell(web, ribs, corners, center, spring, crown, edges, steps, rows=4, rib=RIB, size=1.0, bulge=0.12):
    """Нервюрный свод над многоугольником: от каждого угла к замку идёт ребро, между рёбрами — распалубки.
    corners — углы по кругу, crown — подъём замка над пятой. edges — по одному на сторону corners[i]–corners[i + 1]:
    (подъём щековой арки, нужно ли у стены ребро) или None, если сторона открыта и её держит подпружная арка."""
    center = Vector(center)
    points = [Vector(c) for c in corners]
    eye = Vector((*center, spring))
    ridges = []
    for point in points:
        arm = point - center
        arch = Arch(arm.length, crown, spring, steps)
        ridges.append([Vector((*(center + arm.normalized() * -u), w)) for u, w in arch.half_curve()])
        moulding(ribs, arch, mirrored(scaled(rib, size)), rib_place(center, -arm), 0, (0, -1, 0), half=True)
    for i, edge in enumerate(edges):
        if edge is None:
            continue
        rise, has_rib = edge
        a, b = points[i], points[(i + 1) % len(points)]
        middle, along = (a + b) / 2, (b - a).normalized()
        arch = Arch((b - a).length / 2, rise, spring, steps)
        for sign, ridge in ((1, ridges[i]), (-1, ridges[(i + 1) % len(points)])):
            wall = [Vector((*(middle + along * (sign * u)), w)) for u, w in arch.half_curve()]
            surface = []
            for k, (p, q) in enumerate(zip(wall, ridge)):
                # Распалубка чуть выгнута вверх, как настоящая кладка
                lift = bulge * k / steps
                surface.append([p.lerp(q, j / rows) + Vector((0, 0, lift * math.sin(math.pi * j / rows))) for j in range(rows + 1)])
            grid(web, surface, 0, lambda c: eye - c)
        if has_rib:
            out = Vector((along.y, -along.x))
            if out.dot(middle - center) < 0.0:
                out = -out
            place = lambda u, w, t: Vector((*(middle + along * u + out * t), w))
            moulding(ribs, arch, scaled(FORMERET, size), place, 0, (0, -1, 0))
    vault_boss(ribs, center, spring + crown, size * 0.95, 12 if size < 0.9 else 16, 6 if size < 0.9 else 8)


def vault_boss(bm, center, apex, size, sides, petals):
    """Замковый камень: диск с валиком и розетка из лепестков."""
    ring = lambda r, z: [Vector((center[0] + r * size * math.cos(math.tau * k / sides), center[1] + r * size * math.sin(math.tau * k / sides), apex + z * size))
                         for k in range(sides)]
    profile = [(0.18, -0.50), (0.24, -0.46), (0.44, -0.46), (0.56, -0.38), (0.56, -0.26), (0.46, -0.20), (0.46, 0.0)]
    grid(bm, [ring(r, z) for r, z in profile], 0, lambda c: Vector((c.x - center[0], c.y - center[1], -0.2)), closed=True)
    add_face(bm, ring(0.18, -0.50), Vector((0, 0, -1)), 0)
    for k in range(petals):
        a = math.tau * k / petals
        x, y = center[0] + 0.33 * size * math.cos(a), center[1] + 0.33 * size * math.sin(a)
        petal = [Vector((x + 0.10 * size * math.cos(b), y + 0.10 * size * math.sin(b), apex - 0.455 * size)) for b in (math.tau * j / 6 for j in range(6))]
        for j in range(6):
            add_face(bm, [petal[j], petal[(j + 1) % 6], Vector((x, y, apex - 0.55 * size))], Vector((0, 0, -1)), 0)


# ---------------------------------------------------------------- стены с проёмами
def panel(bm, u0, u1, w0, w1, place, mat=0, t=0.0, back=False):
    front = place(0, 0, 1) - place(0, 0, 0)
    add_face(bm, [place(u, w, t) for u, w in ((u0, w0), (u1, w0), (u1, w1), (u0, w1))], -front if back else front, mat)


def pierced_panel(bm, u0, u1, w0, w1, openings, place, mat=0, t=0.0, back=False):
    """Стена от u0 до u1 с проёмами слева направо. openings — (ось, арка с base, припуск). Проём стоит на base арки."""
    front = place(0, 0, 1) - place(0, 0, 0)
    left = u0
    for center, arch, offset in openings:
        edge = [(center + u, w) for u, w in arch.curve(offset)]
        if edge[0][0] - left > 1e-4:
            panel(bm, left, edge[0][0], w0, w1, place, mat, t, back)
        if arch.base - w0 > 1e-4:
            panel(bm, edge[0][0], edge[-1][0], w0, arch.base, place, mat, t, back)
        for a, b in zip(edge[1:-1], edge[2:-1]):
            add_face(bm, [place(*a, t), place(*b, t), place(b[0], w1, t), place(a[0], w1, t)], -front if back else front, mat)
        left = edge[-1][0]
    if u1 - left > 1e-4:
        panel(bm, left, u1, w0, w1, place, mat, t, back)


def reveal(bm, arch, place, t0, t1, center=0.0, mat=0):
    """Гладкий откос проёма от t0 до t1."""
    axis = place(0, 0, 1) - place(0, 0, 0)
    middle = place(center, arch.spring * 0.8, 0)
    grid(bm, [[place(center + u, w, t) for u, w in arch.curve()] for t in (t0, t1)], mat,
         lambda c: (middle - c) - axis * (middle - c).dot(axis), smooth=False)


# ---------------------------------------------------------------- дерево и обломки
def beam_log(bm, a, b, size, seed):
    """Тёсаная балка с расщеплёнными концами."""
    rng = random.Random(seed)
    axis = (b - a).normalized()
    side = axis.cross(Vector((0, 0, 1))).normalized()
    top = side.cross(axis).normalized()
    half = size / 2
    section = [(-half, -half * 0.8), (-half * 0.8, -half), (half * 0.8, -half), (half, -half * 0.8), (half, half * 0.8), (half * 0.8, half), (-half * 0.8, half), (-half, half * 0.8)]
    length = (b - a).length
    rings = [[bm.verts.new(a + axis * d + side * (x * k) + top * (y * k)) for x, y in section]
             for d, k in ((0.0, 0.92), (length * 0.33, 1.0), (length * 0.68, 0.97), (length, 0.93))]
    for p, q in zip(rings, rings[1:]):
        for k in range(8):
            bm.faces.new((p[k], p[(k + 1) % 8], q[(k + 1) % 8], q[k]))
    for ring, out in ((rings[0], -axis), (rings[-1], axis)):
        # Щепа: конец балки расходится гранёными клиньями
        middle = sum((v.co for v in ring), Vector()) / 8
        hub = bm.verts.new(middle - out * 0.05)
        for k in range(0, 8, 2):
            tip = bm.verts.new((ring[k].co + ring[(k + 1) % 8].co) / 2 * 0.8 + middle * 0.2 + out * rng.uniform(0.10, 0.34))
            for v0, v1 in ((ring[k], ring[(k + 1) % 8]), (ring[(k + 1) % 8], hub), (hub, ring[k])):
                bm.faces.new((v0, v1, tip))
            bm.faces.new((ring[(k + 1) % 8], ring[(k + 2) % 8], hub))


def stone_block(bm, matrix, size, rng):
    """Тёсаный камень со сбитыми углами."""
    created = bmesh.ops.create_cube(bm, size=1.0, matrix=matrix @ Matrix.Diagonal((*size, 1.0)))
    for v in created["verts"]:
        v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * min(size) * 0.13
    bmesh.ops.bevel(bm, geom=list({e for v in created["verts"] for e in v.link_edges}), offset=min(size) * 0.09, segments=1, affect="EDGES")


def rubble(bm, spots, seed):
    rng = random.Random(seed)
    for center, size in spots:
        turn = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 4, "X") @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Y")
        dims = (size * rng.uniform(0.85, 1.25), size * rng.uniform(0.7, 1.0), size * rng.uniform(0.6, 0.9))
        stone_block(bm, Matrix.Translation(center + Vector((0, 0, dims[2] * 0.42))) @ turn, dims, rng)


def finish(collection, name, bm, materials, sharp_angle=38.0):
    """Меш из bmesh: гладкие дуги, острые рёбра профилей."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    mesh.set_sharp_from_angle(angle=math.radians(sharp_angle))
    obj = bpy.data.objects.new(name, mesh)
    if name.endswith("-rigid"):
        # Импорт Godot сделает из такого меша RigidBody3D: крутиться он должен вокруг своей середины
        corners = [Vector(c) for c in obj.bound_box]
        middle = (corners[0] + corners[6]) / 2
        mesh.transform(Matrix.Translation(-middle))
        obj.location = middle
    collection.objects.link(obj)


def build_module(root, name, build, parts):
    """parts: имя меша → материалы. Меши передаются в build по порядку, меши с именем End* — одним списком."""
    collection = new_collection(name)
    meshes = {part: bmesh.new() for part in parts}
    ends = [bm for part, bm in meshes.items() if part.startswith("End")]
    build(*[bm for part, bm in meshes.items() if not part.startswith("End")], *([ends] if ends else []))
    for part, bm in meshes.items():
        if bm.faces:
            # Распалубки гладкие целиком: тушь ложится ступенями, и грани были бы видны пятнами
            finish(collection, part, bm, parts[part], 80.0 if part.endswith("Web") else 38.0)
        else:
            bm.free()
    triangles = export(collection, Path(root) / f"game/assets/models/{name}.glb")
    # Имена освобождаются для следующего модуля, иначе Blender допишет к ним «.001»
    for obj in collection.objects:
        obj.name = f"{name}.{obj.name}"
        obj.data.name = obj.name
    return triangles
