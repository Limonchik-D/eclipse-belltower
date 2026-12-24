"""Готическая травея Центрального нефа: пучковая колонна, арка аркады, ячейка нервюрного свода, стена с окном.

Офлайн-инструмент, в рантайм не входит. Выполняется внутри Blender: вызывающий код передаёт ROOT — корень репозитория.
Сохраняет assets_raw/models/nave_bay.blend и четыре файла game/assets/models/nave_*.glb. Образец: docs/refs/cathedral_cutaway.jpeg.
Шаг травеи 8 м. У всех модулей пол на нуле, сторона Центрального нефа — +X, вдоль нефа идёт ось Y (в Godot это -Z).
Правая половина нефа — те же модули, повёрнутые на 180°. Тени мелочи выключены в *.glb.import.
Прутья и рёбра толще настоящих: контуры манга-постобработки съедают у каждого по 1–2 пикселя с обеих сторон.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

from forge import clear, export, material, new_collection

HALF_BAY = 4.0
PIER_X = 4.8  # ось колонны от оси нефа

# Колонна. Коллайдер 1.9 × 1.9 м: ствол и база в него вписаны
PLINTH_HALF = 1.0
BASE_Z = 0.42
MAJOR = (0.60, 0.20)  # вынос и радиус полуколонок по осям
MINOR = (0.66, 0.13)  # то же по диагоналям
SHAFT_SEGMENTS = 6    # на 210°: полный круг дал бы 10 граней
ARCADE_SPRING = 5.6
VAULT_SPRING = 9.2
UPPER_SHAFTS = [(0.64, 0.0, 0.17), (0.50, 0.26, 0.11), (0.50, -0.26, 0.11)]

# Аркада: стена между центральным и боковым нефом. Верх утоплен в скат крыши
WALL_HALF = 0.42
WALL_TOP = 15.05
ARCADE_HALF = 3.28
ARCADE_RISE = 4.6
ARCADE_STEPS = 12
OCULUS_Z = 12.72
OCULUS_RADIUS = 1.08

# Свод. Все рёбра выходят из одной точки над полуколонками
VAULT_HALF_X = 4.2
TRANSVERSE_RISE, FORMERET_RISE, DIAGONAL_RISE = 6.2, 5.3, 6.5
VAULT_STEPS = 11
WEB_ROWS = 4
# Низ ската крыши над полом нефа: высота на оси колонны и уклон
ROOF_UNDER = (14.77, 0.424)

# Стена бокового нефа: внутренняя грань на x = 0
AISLE_WALL_DEPTH = 0.6
AISLE_WALL_TOP = 12.0
WINDOW_HALF = 1.95
WINDOW_SILL = 2.85
WINDOW_SPRING = 6.30
WINDOW_RISE = 3.25
WINDOW_STEPS = 10
TRACERY_X = -0.30
GLASS_X = -0.44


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
    """Плита по контуру (x, y) вокруг его центра. levels: (припуск, высота) снизу вверх."""
    center = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    rows = []
    for grow, z in levels:
        rows.append([Vector((p[0] + math.copysign(grow, p[0] - center.x), p[1] + math.copysign(grow, p[1] - center.y), z)) for p in outline])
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


# ---------------------------------------------------------------- колонна
def build_pier(stone, trim):
    square = chamfered(-PLINTH_HALF, PLINTH_HALF, PLINTH_HALF, 0.36)
    slab(stone, square, [(0.0, 0.0), (0.0, 0.26), (-0.05, 0.32), (-0.05, BASE_Z)], 0, bottom=False)
    core = [(0.60 * math.cos(math.radians(22.5 + 45 * k)), 0.60 * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    grid(stone, [[Vector((x, y, z)) for x, y in core] for z in (BASE_Z, ARCADE_SPRING - 0.2)], 1, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    # Ствол между полуколонками тёмный: швы кладки в узких щелях рябили бы. Над арками опора продолжается лопаткой до крыши
    pilaster = [(-0.46, -0.5), (0.46, -0.5), (0.46, 0.5), (-0.46, 0.5)]
    grid(stone, [[Vector((x, y, z)) for x, y in pilaster] for z in (ARCADE_SPRING - 0.02, WALL_TOP - 0.02)], 0, lambda c: Vector((c.x, c.y, 0)), closed=True, smooth=False)
    for k in range(8):
        distance, radius = MAJOR if k % 2 == 0 else MINOR
        angle = 45.0 * k
        base = [(radius + 0.10, BASE_Z), (radius + 0.10, BASE_Z + 0.07), (radius + 0.03, BASE_Z + 0.12), (radius + 0.06, BASE_Z + 0.18), (radius, BASE_Z + 0.24)]
        shaft(trim, distance * math.cos(math.radians(angle)), distance * math.sin(math.radians(angle)), angle,
              base + capital(radius, 4.82, 0.56, 0.115), 0)
    abacus = chamfered(-0.92, 0.92, 0.92, 0.34)
    slab(trim, abacus, [(-0.08, 5.34), (0.0, 5.42), (0.0, 5.54), (-0.04, ARCADE_SPRING)], 0)
    for x, y, radius in UPPER_SHAFTS:
        shaft(trim, x, y, math.degrees(math.atan2(y, 0.25)), [(radius + 0.05, ARCADE_SPRING), (radius + 0.05, 5.68), (radius, 5.76)]
              + capital(radius, 8.55, 0.50, 0.10), 0)
    slab(trim, chamfered(0.30, 0.97, 0.46, 0.18), [(-0.06, 9.0), (0.0, 9.06), (0.0, 9.15), (-0.03, VAULT_SPRING)], 0)


# ---------------------------------------------------------------- аркада
ARCHIVOLT = [(0.50, 0.42), (0.36, 0.42), (0.335, 0.455), (0.295, 0.455), (0.27, 0.42), (0.27, 0.31), (0.16, 0.31), (0.135, 0.335),
             (0.095, 0.335), (0.07, 0.30), (0.07, 0.21), (0.0, 0.14)]
HOOD = [(0.70, 0.40), (0.66, 0.53), (0.58, 0.54), (0.50, 0.40)]


def build_arcade(stone, trim, detail):
    place = along_wall()
    arch = Arch(ARCADE_HALF, ARCADE_RISE, ARCADE_SPRING, ARCADE_STEPS)
    moulding(trim, arch, ARCHIVOLT + [(o, -t) for o, t in reversed(ARCHIVOLT)], place, 0, (0, -1, 0))
    for side in (1, -1):
        edge = arch.curve(0.50)
        for a, b in zip(edge, edge[1:]):
            add_face(stone, [place(*a, side * WALL_HALF), place(*b, side * WALL_HALF), place(b[0], WALL_TOP, side * WALL_HALF),
                             place(a[0], WALL_TOP, side * WALL_HALF)], Vector((side, 0, 0)), 0)
        moulding(detail, arch, [(o, side * t) for o, t in HOOD], place, 0, (0, -1, side * 0.2))
    # Тяга над аркой и глухая роза-четырёхлистник под щековым ребром свода
    beam(detail, -3.52, 3.52, [(0.40, 11.04), (0.50, 11.12), (0.54, 11.20), (0.40, 11.30)], place, 0)
    disk = circle_path((0.0, OCULUS_Z), OCULUS_RADIUS, 20)
    add_face(detail, [place(u, w, WALL_HALF + 0.012) for u, w in disk], Vector((1, 0, 0)), 1)
    bar(detail, disk, 0.22, 0.40, 0.55, place, 0, closed=True)
    bar(detail, foil_path((0.0, OCULUS_Z), 0.44, 0.40, [0, 90, 180, 270]), 0.17, 0.40, 0.51, place, 0, closed=True)


# ---------------------------------------------------------------- свод
RIB = [(0.05, 0.20), (-0.12, 0.20), (-0.27, 0.10)]
WIDE_RIB = [(0.06, 0.24), (-0.10, 0.24), (-0.10, 0.16), (-0.17, 0.16), (-0.24, 0.12), (-0.31, 0.12), (-0.36, 0.05)]


def mirrored(profile):
    return profile + [(o, -t) for o, t in reversed(profile) if t > 0.0]


def rib_place(origin, direction):
    direction = Vector((*direction, 0)).normalized()
    side = Vector((-direction.y, direction.x, 0))
    return lambda u, w, t: Vector((*origin, 0)) + direction * u + side * t + Vector((0, 0, w))


def build_vault(web, ribs, ends):
    transverse = Arch(VAULT_HALF_X, TRANSVERSE_RISE, VAULT_SPRING, VAULT_STEPS)
    formeret = Arch(HALF_BAY, FORMERET_RISE, VAULT_SPRING, VAULT_STEPS)
    diagonal = Arch(math.hypot(VAULT_HALF_X, HALF_BAY), DIAGONAL_RISE, VAULT_SPRING, VAULT_STEPS)
    eye = Vector((0, 0, VAULT_SPRING))
    for sx in (-1, 1):
        for sy in (-1, 1):
            out = Vector((sx * VAULT_HALF_X, sy * HALF_BAY, 0)).normalized()
            ridge = [Vector((out.x * -u, out.y * -u, w)) for u, w in diagonal.half_curve()]
            walls = ([Vector((-sx * u, sy * HALF_BAY, w)) for u, w in transverse.half_curve()],
                     [Vector((sx * VAULT_HALF_X, -sy * u, w)) for u, w in formeret.half_curve()])
            for wall in walls:
                rows = []
                for i, (a, b) in enumerate(zip(wall, ridge)):
                    # Распалубка чуть выгнута вверх, как настоящая кладка
                    crown = 0.16 * i / VAULT_STEPS
                    rows.append([a.lerp(b, k / WEB_ROWS) + Vector((0, 0, crown * math.sin(math.pi * k / WEB_ROWS))) for k in range(WEB_ROWS + 1)])
                grid(web, rows, 0, lambda c: eye - c)
        moulding(ribs, diagonal, mirrored(RIB), rib_place((0, 0), (VAULT_HALF_X, sx * HALF_BAY)), 0, (0, -1, 0))
        # Щековое ребро: полупрофиль у стены аркады
        moulding(ribs, formeret, [(0.05, 0.20), (0.05, -0.15), (-0.10, -0.15), (-0.22, -0.04), (-0.22, 0.20)],
                 lambda u, w, t, s=sx: Vector((s * (VAULT_HALF_X + t), u, w)), 0, (0, -1, 0))
    # Замковый камень: диск с валиком и розетка из восьми лепестков
    apex = VAULT_SPRING + DIAGONAL_RISE
    boss = [(0.18, -0.50), (0.24, -0.46), (0.44, -0.46), (0.56, -0.38), (0.56, -0.26), (0.46, -0.20), (0.46, 0.0)]
    grid(ribs, [[Vector((r * math.cos(math.tau * k / 16), r * math.sin(math.tau * k / 16), apex + z)) for k in range(16)] for r, z in boss], 0,
         lambda c: Vector((c.x, c.y, -0.2)), closed=True)
    add_face(ribs, [Vector((0.18 * math.cos(math.tau * k / 16), 0.18 * math.sin(math.tau * k / 16), apex - 0.50)) for k in range(16)], Vector((0, 0, -1)), 0)
    for k in range(8):
        a = math.tau * k / 8
        ring = [Vector((0.33 * math.cos(a) + 0.10 * math.cos(b), 0.33 * math.sin(a) + 0.10 * math.sin(b), apex - 0.455)) for b in (math.tau * j / 6 for j in range(6))]
        tip = Vector((0.33 * math.cos(a), 0.33 * math.sin(a), apex - 0.55))
        for j in range(6):
            add_face(ribs, [ring[j], ring[(j + 1) % 6], tip], Vector((0, 0, -1)), 0)
    # Подпружные арки по краям ячейки и стенка над ними до ската крыши. Соседняя травея прячет лишнюю
    for bm, sy in zip(ends, (-1, 1)):
        moulding(bm, transverse, mirrored(WIDE_RIB), rib_place((0, sy * HALF_BAY), (1, 0)), 0, (0, -1, 0))
        line = [p for p in transverse.curve(0.05)]
        for side in (-1, 1):
            y = sy * HALF_BAY + side * 0.2
            for (u0, w0), (u1, w1) in zip(line, line[1:]):
                top = [Vector((u, y, ROOF_UNDER[0] + ROOF_UNDER[1] * (PIER_X - abs(u)) + 0.2)) for u in (u1, u0)]
                add_face(bm, [Vector((u0, y, w0)), Vector((u1, y, w1)), *top], Vector((0, side, 0)), 1)


# ---------------------------------------------------------------- стена бокового нефа
REVEAL = [(0.36, 0.0), (0.33, 0.035), (0.28, 0.035), (0.25, 0.0), (0.25, -0.10), (0.15, -0.10), (0.12, -0.075), (0.08, -0.075), (0.05, -0.11), (0.0, -0.36)]
WINDOW_HOOD = [(0.58, -0.02), (0.55, 0.10), (0.47, 0.11), (0.40, -0.02)]


def build_wall(stone, trim, tracery, glass, detail):
    place = along_wall()
    arch = Arch(WINDOW_HALF, WINDOW_RISE, WINDOW_SPRING, WINDOW_STEPS, base=WINDOW_SILL)
    face = Vector((1, 0, 0))
    edge = arch.curve(0.36)
    left, right = edge[0][0], edge[-1][0]
    sill = WINDOW_SILL - 0.30
    for u0, u1 in ((-HALF_BAY, left), (right, HALF_BAY)):
        add_face(stone, [place(u, w, 0) for u, w in ((u0, 0), (u1, 0), (u1, AISLE_WALL_TOP), (u0, AISLE_WALL_TOP))], face, 0)
    add_face(stone, [place(u, w, 0) for u, w in ((left, 0), (right, 0), (right, sill), (left, sill))], face, 0)
    for a, b in zip(edge[1:-1], edge[2:-1]):
        add_face(stone, [place(*a, 0), place(*b, 0), place(b[0], AISLE_WALL_TOP, 0), place(a[0], AISLE_WALL_TOP, 0)], face, 0)
    # Наружная грань и торцы: в игре не видны, закрывают стену от света и для облёта в редакторе
    slab_corners = [(-HALF_BAY, 0), (HALF_BAY, 0), (HALF_BAY, AISLE_WALL_TOP), (-HALF_BAY, AISLE_WALL_TOP)]
    add_face(stone, [place(u, w, -AISLE_WALL_DEPTH) for u, w in slab_corners], -face, 0)
    for u in (-HALF_BAY, HALF_BAY):
        add_face(stone, [place(u, 0, 0), place(u, AISLE_WALL_TOP, 0), place(u, AISLE_WALL_TOP, -AISLE_WALL_DEPTH), place(u, 0, -AISLE_WALL_DEPTH)], Vector((0, u, 0)), 0)
    # Откосы, бровка, скошенный подоконник, цоколь
    moulding(trim, arch, REVEAL, place, 0, (0, -1, 0.5))
    # Бровка обрывается у пят арки на подвесках
    hood = Arch(WINDOW_HALF, WINDOW_RISE, WINDOW_SPRING, WINDOW_STEPS, base=WINDOW_SPRING - 0.35)
    moulding(detail, hood, WINDOW_HOOD, place, 0, (0, -1, 0.2))
    beam(trim, left - 0.12, right + 0.12, [(GLASS_X, WINDOW_SILL + 0.10), (0.02, sill + 0.06), (0.13, sill), (0.13, sill - 0.08), (0.05, sill - 0.16), (-0.02, sill - 0.18)], place, 0)
    beam(stone, -HALF_BAY, HALF_BAY, [(-0.01, 0.50), (0.05, 0.46), (0.10, 0.36), (0.10, 0.0)], place, 0)
    # Масверк: два ланцета с трилистниками и роза-четырёхлистник над ними
    t0, t1 = TRACERY_X - 0.10, TRACERY_X + 0.06
    # Пропорции ланцета подобраны, чтобы круг касался обеих дуг и рамы
    lancet_half = WINDOW_HALF / 2
    lancet = Arch(lancet_half, 1.42, WINDOW_SPRING - 0.35, 8)
    rose = (0.0, WINDOW_SPRING + 1.58)
    bar(tracery, arch.curve(-0.06), 0.24, t0, t1, place, 0)
    bar(tracery, [(0, WINDOW_SILL), (0, WINDOW_SPRING - 0.35)], 0.22, t0, t1, place, 0)
    for side in (-1, 1):
        center = side * lancet_half
        bar(tracery, [(center + u, w) for u, w in lancet.curve(-0.02)], 0.20, t0, t1 - 0.01, place, 0)
        bar(tracery, [(center + u, w) for u, w in foil_path((0.0, WINDOW_SPRING + 0.06), 0.35, 0.36, [-15, 90, 195], 7, (-100, 280))],
            0.14, t0, t1 - 0.03, place, 0)
        # Свинцовый переплёт стекла
        for z in (3.55, 4.25, 4.95, 5.65):
            beam(detail, center - lancet_half + 0.06, center + lancet_half - 0.06, [(GLASS_X, z + 0.018), (GLASS_X + 0.03, z), (GLASS_X, z - 0.018)], place, 1)
        for u in (center - 0.28, center + 0.28):
            bar(detail, [(u, WINDOW_SILL), (u, WINDOW_SPRING + 0.35)], 0.036, GLASS_X, GLASS_X + 0.03, place, 1)
    bar(tracery, circle_path(rose, 0.79, 24), 0.21, t0, t1, place, 0, closed=True)
    bar(tracery, foil_path(rose, 0.35, 0.31, [0, 90, 180, 270], 7), 0.15, t0, t1 - 0.03, place, 0, closed=True)
    add_face(glass, [place(u, w, GLASS_X) for u, w in arch.curve(0.02)], face, 0)
    # Глухая аркатура под окном: пять стрельчатых арочек на тонких колонках
    step = 1.36
    niche = Arch(step / 2 - 0.05, 0.92, 1.22, 6)
    for i in range(5):
        center = (i - 2) * step
        add_face(detail, [place(center + u, w, 0.008) for u, w in [(-niche.radius + niche.shift, 0.5)] + niche.curve() + [(niche.radius - niche.shift, 0.5)]], face, 2)
        bar(detail, [(center + u, w) for u, w in niche.curve(0.03)], 0.15, -0.01, 0.09, place, 0)
    for i in range(6):
        u = (i - 2.5) * step
        shaft(detail, 0.045, u, 0.0, [(0.085, 0.48), (0.05, 0.58), (0.05, 1.06), (0.09, 1.20), (0.09, 1.26)], 0, 4, 180.0)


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


def build_module(name, build, parts):
    """parts: имя меша → материалы. Меши передаются в build по порядку, меши с именем End* — одним списком."""
    collection = new_collection(name)
    meshes = {part: bmesh.new() for part in parts}
    ends = [bm for part, bm in meshes.items() if part.startswith("End")]
    build(*[bm for part, bm in meshes.items() if not part.startswith("End")], *([ends] if ends else []))
    for part, bm in meshes.items():
        if bm.faces:
            # Распалубки гладкие целиком: тушь ложится ступенями, и грани были бы видны пятнами
            finish(collection, part, bm, parts[part], 80.0 if part == "Web" else 38.0)
        else:
            bm.free()
    return export(collection, Path(ROOT) / f"game/assets/models/{name}.glb")


clear()
STONE, TRIM, SHADE = material("Stone", 0.7), material("Moulding", 0.9), material("StoneShade", 0.3)
TRACERY, GLASS, LEAD = material("Tracery", 0.6), material("Glass", 0.02), material("Lead", 0.05)
result = {
    "nave_pier": build_module("nave_pier", build_pier, {"Core": [STONE, SHADE], "Shafts": [TRIM]}),
    "nave_arcade": build_module("nave_arcade", build_arcade, {"Spandrel": [STONE], "Archivolt": [TRIM], "ArcadeDetail": [TRIM, SHADE]}),
    "nave_vault": build_module("nave_vault", build_vault, {"Web": [STONE], "Ribs": [TRIM], "EndSouth": [TRIM, STONE], "EndNorth": [TRIM, STONE]}),
    "nave_aisle_wall": build_module("nave_aisle_wall", build_wall, {"Wall": [STONE], "Reveal": [TRIM], "Tracery": [TRACERY], "Glass": [GLASS],
                                                                    "WallDetail": [TRIM, LEAD, SHADE]}),
}
# В .blend модули стоят рядом, а не друг в друге
for i, collection in enumerate(bpy.context.scene.collection.children):
    for obj in collection.objects:
        obj.location.y = i * 10.0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(ROOT) / "assets_raw/models/nave_bay.blend"))
