"""Общие приёмы для готических модулей собора: стрельчатые арки, профили, масверк, глухие ниши, сборка .glb.

Офлайн-инструмент, в рантайм не входит. Модуль подключают build_nave_bay.py, build_nave_ends.py и build_nave_props.py.
Стена описывается точками (u, w, t): u — вдоль стены, w — вверх, t — к зрителю. Функция place переводит их в координаты модуля.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

from forge import export, new_collection

SHAFT_SEGMENTS = 6    # на 210°: полный круг дал бы 10 граней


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


def moulding(bm, arch, profile, place, mat, probe):
    """Профиль [(сдвиг наружу, t)] вдоль арки. probe — направление (u, w, t) лица в вершине арки у отрезка с наименьшим сдвигом."""
    columns = [[place(u, w, t) for u, w in arch.curve(offset)] for offset, t in profile]
    rows = [list(row) for row in zip(*columns)]
    faces = grid(bm, rows, mat, lambda c: Vector())
    lowest = min(range(len(profile) - 1), key=lambda k: profile[k][0] + profile[k + 1][0])
    sample = faces[(len(rows) // 2) * (len(profile) - 1) + lowest]
    if sample.normal.dot(place(*probe) - place(0, 0, 0)) < 0.0:
        for face in faces:
            face.normal_flip()


def bar(bm, path, width, t0, t1, place, mat, closed=False):
    """Каменный прут масверка вдоль ломаной (u, w): три видимые стороны, лицо на t1 на треть уже основания."""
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
    return export(collection, Path(root) / f"game/assets/models/{name}.glb")
