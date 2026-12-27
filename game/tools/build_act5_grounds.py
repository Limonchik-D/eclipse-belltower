"""Акт V: земля двора и дорога, тропы, трава, сухие деревья, терновник и чёрный горизонт.

Офлайн-инструмент, в рантайм не входит. Запуск в фоне:
    blender --background --factory-startup --python game/tools/build_act5_grounds.py
Сохраняет assets_raw/models/act5_grounds.blend, game/assets/models/act5_*.glb и assets_raw/models/act5_places.json — места травы, камней, деревьев и надгробий
для узлов MultiMeshInstance3D сцены. Начало координат — мировое, как в act5_plan.py. Меш GroundCol-colonly при импорте становится коллайдером.
"""
import bisect
import json
import math
import random
import sys
from pathlib import Path

from mathutils import Matrix, Vector, noise

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import act3_plan as plan
import forge
from act5_plan import ARCH_SILL, FENCE_X, GATE_PIER, GATE_X, IRON_END, IRON_START, IRON_X, PITCH, UP, YARD_EAST
from build_act4_roof import M
from forge import sweep
from gothic import add_face, grid, stone_block

ROOT = TOOLS.parents[1]


def smooth(points, per=6):
    """Ломаная Катмулла — Рома через опорные точки (x, y)."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(per):
            t = k / per
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


ROAD = smooth([(-32, -88), (-8, -79), (18, -74), (36, -70.5), (48.6, -66.2), (59.2, -59.4), (66.2, -48.6), (68.6, -36), (67.2, -20), (64.1, -2), (62.7, 15), (62.7, 31), (64.1, 46), (68.7, 61), (76.7, 77), (87.7, 94)], 7)
CORNER = IRON_START - PITCH * 18   # юго-западный угол ограды: дальше она идёт на север, вдоль западного фасада
HILL = (27.0, 37.0)                # подъём на пригорок рассвета: начало и верх, вдоль -Y
END = (48.6, -66.2)                # поваленное дерево: конец проходимой дороги
PANORAMA = (65.8, -39.0)          # отсюда шпиль стоит отдельно, правее обеих башен
# Главная тропа: от ступеней башенки вокруг склепа к арке. С (48, 23.5) она та же, что в act4_yard.glb; раньше обходит надгробие
PATH = smooth([(27.2, 39.9), (28.7, 35.4), (28.9, 30.0), (29.8, 25.0), (32.6, 20.9), (37.2, 18.9), (41.6, 18.3), (45.4, 19.7), (48.2, 23.5), (50.8, 29.0), (51.8, 34.5), (53.4, 39.0), (55.9, 41.0)], 5)
TO_GATE = smooth([(32.6, 20.9), (31.8, 13.5), (33.6, 6.8), (36.4, 1.6)], 5)
# Тропа вдоль внутренней стороны ограды: от завала к бреши, мимо расколотой плиты и к дренажной арке
TO_BREACH = smooth([(34.8, 5.0), (39.4, 2.6), (44.6, 1.0), (49.2, 1.2), (52.6, 3.0), (54.4, 5.8)], 5)
BREACH_TO_ARCH = smooth([(54.4, 5.8), (54.9, 9.4), (55.0, 13.0), (54.9, 17.0), (54.6, 20.6), (52.8, 23.4), (51.4, 26.0), (50.8, 29.0)], 5)
FROM_ARCH = smooth([(57.0, 41.0), (59.7, 40.4), (62.3, 37.6)], 5)
FROM_BREACH = smooth([(57.3, 5.6), (60.1, 4.8), (62.9, 1.6)], 5)
TRAILS = [PATH, TO_GATE, TO_BREACH, BREACH_TO_ARCH, FROM_ARCH, FROM_BREACH]
# Насколько гуще камни мостовой: вдоль ограды тропа должна вести
PAVING = [0.20, 0.0, 0.34, 0.34, 0.0, 0.0]
# Настил по середине дороги: от арки мимо бреши и вверх на пригорок. Светлые камни видно в луче фонаря издалека
LEAD = smooth([(62.3, 37.6), (62.6, 27.0), (62.7, 15.0), (63.8, 1.0), (65.5, -10.0), (67.0, -20.0), (67.5, -28.0), (67.0, -34.0), (65.8, -39.4)], 7)
SLAB = (53.5, 10.4)                # расколотая плита у тропы: вокруг неё ничего похожего
SLAB_CLEAR = 3.5
WELL = (46.4, 48.8)


def to_line(x, y, line):
    """Расстояние до ломаной и сторона: плюс — справа по ходу."""
    p = Vector((x, y))
    best, side = 1e9, 1.0
    for a, b in zip(line, line[1:]):
        d = b - a
        t = max(0.0, min(1.0, (p - a).dot(d) / d.length_squared))
        away = p - (a + d * t)
        if away.length < best:
            best, side = away.length, math.copysign(1.0, d.x * away.y - d.y * away.x) * -1.0
    return best, side


def ease(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def wave(x, y, size, seed=0.0):
    return noise.noise(Vector((x / size, y / size, seed)))


def is_yard(x, y):
    return x < FENCE_X + 0.6 and IRON_END < y < YARD_EAST + 0.5


def base_height(x, y):
    """Земля без колеи. Двор почти плоский, как в Акте IV; за дорогой — вал и пустошь."""
    if is_yard(x, y):
        rim = min(ease(0.2, 2.0, FENCE_X - x), ease(0.2, 2.0, y - IRON_END), ease(0.2, 2.0, YARD_EAST - y), ease(0.5, 2.5, x - 25.6))
        return 0.09 * wave(x, y, 5.0) * rim
    if x < 57.2 and -8.0 < y:
        return 0.0
    distance, side = to_line(x, y, ROAD)
    soft = 0.12 * wave(x, y, 6.0, 4.0) * ease(57.2, 59.7, x + max(0.0, -y - 6.0))
    # У угла ограды дорога берёт пригорок: с него собор виден поверх пик. К самой ограде подъём сходит на нет
    soft += 1.30 * max(ease(-CORNER + 1.6, -CORNER + 12.0, -y), ease(HILL[0], HILL[1], -y) * ease(58.4, 62.8, x))
    if side > 0:
        rough = 0.55 * wave(x, y, 11.0, 2.0) + 0.9 * wave(x, y, 31.0, 7.0)
        return soft + ease(3.6, 7.0, distance) * 0.85 + ease(7.0, 22.0, distance) * (1.1 + rough)
    return soft + ease(20.0, 60.0, -y) * 0.8 * (1 + wave(x, y, 26.0, 9.0)) * ease(6.0, 20.0, distance) * ease(1.5, 9.0, abs(y - CORNER))


RUTS = [(-4.0, -0.05), (-3.1, 0.03), (-2.3, 0.05), (-1.35, 0.07), (-1.02, -0.02), (-0.80, -0.10), (-0.58, -0.02), (-0.25, 0.05), (0.25, 0.05), (0.58, -0.02), (0.80, -0.11), (1.02, -0.02), (1.35, 0.08), (2.3, 0.05), (3.1, 0.03), (4.0, -0.05)]


def walk_height(x, y):
    """Высота для коллизии: колея сглажена, чтобы камера не дёргалась."""
    height = base_height(x, y)
    distance, _ = to_line(x, y, ROAD)
    return height + 0.03 * (1.0 - ease(2.4, 3.8, distance))


def mud_lift(x, y):
    """Насколько грязь дороги выше base_height в этой точке: профиль RUTS с учётом стороны."""
    distance, side = to_line(x, y, ROAD)
    d = distance * side
    for (a, h0), (b, h1) in zip(RUTS, RUTS[1:]):
        if a <= d <= b:
            return max(h0 + (h1 - h0) * (d - a) / (b - a), -0.02) + 0.012
    return 0.0


def strip(bm, line, sections, mat, jitter=0.0, seed=1):
    """Лента вдоль ломаной поверх земли. sections — (сдвиг вбок, высота над землёй)."""
    rng = random.Random(seed)
    rows = []
    for i, p in enumerate(line):
        along = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        across = Vector((along.y, -along.x))
        row = []
        for d, h in sections:
            q = p + across * (d * (1.0 + rng.uniform(-jitter, jitter)))
            row.append(Vector((q.x, q.y, base_height(q.x, q.y) + h + (rng.uniform(-0.012, 0.012) if h > -0.04 else 0.0))))
        rows.append(row)
    grid(bm, rows, mat, lambda c: UP)


def steps(a, b, step):
    count = max(1, round((b - a) / step))
    return [a + (b - a) * k / count for k in range(count)]


def ground(earth, mud, water, col):
    """Земля от собора до пустоши, раскисшая дорога с колеёй, тропы и лужи."""
    xs = steps(-66, 15, 7) + steps(15, 81, 1.5) + steps(81, 144, 7) + [144]
    ys = steps(-138, -81, 7) + steps(-81, 69, 1.5) + steps(69, 138, 7) + [138]

    def surface(x, y):
        distance, _ = to_line(x, y, ROAD)
        return base_height(x, y) - 0.30 * (1.0 - ease(1.9, 3.9, distance))
    grid(earth, [[Vector((x, y, surface(x, y))) for x in xs] for y in ys], 0, lambda c: UP)
    strip(mud, ROAD, RUTS, 0, 0.04, 3)
    for k, line in enumerate(TRAILS):
        strip(mud, line, [(-1.05, -0.05), (-0.70, 0.030), (-0.30, 0.016), (0.0, 0.028), (0.30, 0.014), (0.70, 0.030), (1.05, -0.05)], 0, 0.16, 11 + k)
    puddles(water)
    walk = [[Vector((x, y, walk_height(x, y))) for x in steps(22.0, 79.0, 1.0) + [79.0]] for y in steps(-76.0, 66.0, 1.0) + [66.0]]
    grid(col, walk, 0, lambda c: UP)


def puddles(water):
    """Лужи: плоские пятна неправильной формы в колее и на тропах."""
    rng = random.Random(19)
    spots = []
    for i in range(20, len(ROAD) - 14, 2):
        p, q = ROAD[i], ROAD[i + 1]
        along = (q - p).normalized()
        across = Vector((along.y, -along.x))
        for side in (-0.80, 0.80):
            if rng.random() < 0.62:
                spots.append((p + across * side + along * rng.uniform(-0.8, 0.8), along, rng.uniform(0.7, 2.1), rng.uniform(0.26, 0.42), 0.0))
    for line in TRAILS[:4]:
        for i in range(4, len(line) - 3, 5):
            along = (line[i + 1] - line[i]).normalized()
            across = Vector((along.y, -along.x))
            spots.append((line[i] + across * rng.uniform(-0.4, 0.4), along, rng.uniform(0.35, 0.8), rng.uniform(0.22, 0.42), 0.040))
    for center, along, long, wide, lift in spots:
        across = Vector((along.y, -along.x))
        level = base_height(center.x, center.y) + (lift or -0.055)
        ring = []
        for k in range(14):
            a = math.tau * k / 14
            r = 1.0 + rng.uniform(-0.30, 0.18)
            p = center + along * (long * r * math.cos(a)) + across * (wide * r * math.sin(a))
            ring.append(Vector((p.x, p.y, level)))
        add_face(water, ring, UP, 0)


# ---------------------------------------------------------------- растения
def withered_tree(seed, height, spread):
    """Корявое сухое дерево: перекрученный ствол, узловатые сучья и мелкие ветки."""
    def build(bark):
        rng = random.Random(seed)

        def limb(start, direction, length, thick, level):
            sides, count = {0: (10, 5), 1: (8, 3), 2: (5, 2), 3: (3, 2)}[level]
            points, radii, heading = [start], [thick], direction.copy()
            for i in range(count):
                bend = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.35, 0.65))) * (0.30 + 0.12 * level)
                heading = (heading + bend).normalized()
                points.append(points[-1] + heading * (length / count))
                radii.append(thick * (1.0 - 0.62 * (i + 1) / count))
            tube(bark, points, radii, sides, level == 0)
            if level == 3:
                return
            for i in range(1, len(points)):
                if level == 0 and i < 2:
                    continue
                for _ in range(2 if i < len(points) - 1 else 3):
                    if rng.random() > (0.90, 0.88, 0.64)[level]:
                        continue
                    axis = (points[i] - points[i - 1]).normalized()
                    out = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.1, 0.7)))
                    turn = (axis * 0.45 + out.normalized() * spread).normalized()
                    limb(points[i] - axis * radii[i] * 0.4, turn, length * rng.uniform(0.42, 0.66), radii[i] * 0.74, level + 1)
        limb(Vector((0, 0, -0.25)), Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 1)).normalized(), height * 0.52, height * 0.047, 0)
        # Корни держат ствол
        for k in range(5):
            a = math.tau * k / 5 + rng.uniform(-0.3, 0.3)
            out = Vector((math.cos(a), math.sin(a), 0))
            r = height * 0.045
            tube(bark, [Vector((0, 0, r * 2.0)) + out * r * 0.5, out * r * 2.0 + UP * r * 0.55, out * r * rng.uniform(4.0, 5.5) - UP * 0.12], [r * 0.62, r * 0.42, r * 0.12], 6, False)
    return build


def tube(bm, points, radii, sides, flare):
    """Ветка с круглым сечением переменной толщины. flare — ствол расширяется к корням."""
    rows = []
    normal = Vector((0.31, 0.95, 0.07)).normalized()
    for i, p in enumerate(points):
        along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        normal = (normal - along * normal.dot(along)).normalized()
        other = along.cross(normal)
        r = radii[i] * (1.55 if flare and i == 0 else 1.0)
        rows.append([p + (normal * math.cos(a) + other * math.sin(a)) * r * (1.0 + (0.14 * math.sin(3 * a + i) if flare else 0.0)) for a in (math.tau * k / sides for k in range(sides))])
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    for a, b in zip(verts, verts[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k])).smooth = True
    bm.faces.new(verts[-1])
    bm.faces.new(verts[0][::-1])


def fallen_tree(bark):
    """Поваленное дерево поперёк дороги: ствол вдоль Y и вывороченный корень. Дальше не пройти."""
    rng = random.Random(51)
    points = [Vector((0.2, -4.6, 0.75)), Vector((0.0, -2.4, 0.62)), Vector((0.15, 0.0, 0.55)), Vector((-0.1, 2.4, 0.62)), Vector((0.2, 4.6, 0.9))]
    tube(bark, points, [0.52, 0.44, 0.38, 0.31, 0.22], 10, False)
    add_face(bark, [points[0] + Vector((0.52 * math.cos(a), 0, 0.52 * math.sin(a))) for a in (math.tau * k / 10 for k in range(10))], Vector((0, -1, 0)), 0)
    for k in range(9):
        a = math.tau * k / 9 + rng.uniform(-0.2, 0.2)
        out = Vector((math.cos(a), rng.uniform(-0.5, 0.2), math.sin(a)))
        tube(bark, [points[0] + out * 0.2, points[0] + out * 0.8 + Vector((0, -0.25, 0)), points[0] + out * rng.uniform(1.1, 1.7) + Vector((0, rng.uniform(-0.8, 0.1), -0.2))], [0.20, 0.12, 0.03], 6, False)
    for k in range(13):
        f = 0.35 + 0.65 * k / 13
        i = min(int(f * 4), 3)
        at = points[i].lerp(points[i + 1], f * 4 - i)
        a = rng.uniform(-0.5, math.pi + 0.5)
        out = Vector((math.cos(a), rng.uniform(0.2, 0.9), abs(math.sin(a)) + 0.1)).normalized()
        reach = rng.uniform(1.3, 2.5)
        knee = at + out * reach * 0.5 + Vector((0, 0.1, 0.1))
        end = at + out * reach + Vector((rng.uniform(-0.3, 0.3), 0.4, rng.uniform(-0.2, 0.4)))
        tube(bark, [at, knee, end], [0.10, 0.06, 0.014], 6, False)
        for _ in range(3):
            tip = knee.lerp(end, rng.uniform(0.1, 0.8))
            tube(bark, [tip, tip + Vector((rng.uniform(-0.6, 0.6), rng.uniform(0.0, 0.6), rng.uniform(-0.1, 0.7)))], [0.028, 0.006], 4, False)


def bramble(bark):
    """Куст терновника: дуги колючих плетей. Радиус около 0.9 м, высота около 1.1 м."""
    rng = random.Random(27)
    for k in range(15):
        a = math.tau * k / 15 + rng.uniform(-0.3, 0.3)
        foot = Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), -0.06))
        reach, tall = rng.uniform(0.7, 1.15), rng.uniform(0.6, 1.2)
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0)) * rng.uniform(-0.3, 0.3)
        points = [foot + out * (reach * f) + side * f * f + UP * (tall * math.sin(min(f * 1.15, 1.0) * math.pi * 0.86) + 0.05) for f in (0.0, 0.22, 0.48, 0.75, 1.0)]
        tube(bark, points, [0.020, 0.017, 0.014, 0.010, 0.004], 4, False)
        for i in range(1, 5):
            for t in (0.2, 0.7):
                at = points[i - 1].lerp(points[i], t)
                spike = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 1))).normalized()
                along = (points[i] - points[i - 1]).normalized() * 0.016
                gap = along.cross(spike).normalized() * 0.0005
                for corners in ((at - along - gap, at + along - gap, at + spike * 0.075 - gap), (at + along + gap, at - along + gap, at + spike * 0.075 + gap)):
                    bark.faces.new([bark.verts.new(p) for p in corners])


def grass_tuft(grass):
    """Пучок мокрой жухлой травы, стебли с двух сторон. Высота около 0.45 м."""
    rng = random.Random(13)
    for k in range(11):
        a = rng.uniform(0, math.tau)
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0))
        foot = out * rng.uniform(0.0, 0.10) + side * rng.uniform(-0.08, 0.08) - UP * 0.04
        tall, lean = rng.uniform(0.22, 0.48), rng.uniform(0.10, 0.34)
        knee, tip = foot + out * lean * 0.35 + UP * tall * 0.75, foot + out * lean + UP * tall * rng.uniform(0.65, 1.0)
        w = side * rng.uniform(0.011, 0.018)
        for flip in (False, True):
            for corners in ((foot - w, foot + w, knee + w * 0.8, knee - w * 0.8), (knee - w * 0.8, knee + w * 0.8, tip)):
                # Изнанка отстоит на 1 мм: совпавшие вершины finish() склеил бы
                back = out * (-0.001 if flip else 0.0)
                grass.faces.new([grass.verts.new(p + back) for p in (corners[::-1] if flip else corners)])


def cobble(stone):
    """Плоский камень мостовой со сбитыми углами, около 0.45 м. Утоплен в грязь."""
    outline = [(0.215, -0.09), (0.205, 0.12), (0.13, 0.17), (-0.10, 0.155), (-0.205, 0.135), (-0.215, -0.10), (-0.15, -0.165), (0.12, -0.15)]
    rows = [[Vector((x * k, y * k, z)) for x, y in outline] for k, z in ((1.0, -0.06), (1.0, 0.022), (0.86, 0.042))]
    grid(stone, rows, 0, lambda c: Vector((c.x, c.y, 0.05)), closed=True, smooth=False)
    add_face(stone, rows[-1], UP, 0)


def loose_stone(stone):
    """Обломок кладки, около 0.3 м."""
    stone_block(stone, Matrix.Translation((0, 0, 0.07)) @ Matrix.Rotation(0.18, 4, "X"), (0.34, 0.26, 0.20), random.Random(2))


# ---------------------------------------------------------------- горизонт
CENTER = Vector((52.0, 0.0))


def ridge_line(bm, radius, low, high, seed, count=150):
    """Гряда холмов вокруг всего поля зрения: сплошная чёрная стена с волнистым верхом. Лицом внутрь."""
    rows = []
    for k in range(count + 1):
        a = math.tau * k / count
        crest = low + (high - low) * (0.5 + 0.5 * noise.noise(Vector((math.cos(a) * 3.1, math.sin(a) * 3.1, seed)))) + 1.1 * noise.noise(Vector((math.cos(a) * 21, math.sin(a) * 21, seed)))
        x, y = CENTER.x + radius * math.cos(a), CENTER.y + radius * math.sin(a)
        rows.append([Vector((x, y, -9.0)), Vector((x, y, crest))])
    grid(bm, rows, 0, lambda c: Vector((CENTER.x - c.x, CENTER.y - c.y, 0)), smooth=False)


def far_tree(seed, height):
    """Плоский силуэт голого дерева для дальней кромки леса, лицом в -X."""
    def build(bark):
        rng = random.Random(seed)

        def limb(start, angle, length, thick, level):
            bend = angle + rng.uniform(-0.22, 0.22)
            middle = start + Vector((math.sin(angle), math.cos(angle))) * length * 0.5
            end = middle + Vector((math.sin(bend), math.cos(bend))) * length * 0.5
            points = ((start, thick), (middle, thick * 0.78), (end, thick * 0.5))
            for (p, r0), (q, r1) in zip(points, points[1:]):
                along = (q - p).normalized()
                side = Vector((along.y, -along.x))
                corners = [p - side * r0, p + side * r0, q + side * r1, q - side * r1]
                add_face(bark, [Vector((0, c.x, c.y)) for c in corners], Vector((-1, 0, 0)), 0)
            if level:
                for turn in (rng.uniform(-0.95, -0.45), rng.uniform(-0.2, 0.2), rng.uniform(0.45, 0.95)):
                    limb(end, bend + turn, length * rng.uniform(0.55, 0.78), thick * 0.52, level - 1)
        limb(Vector((0, -0.6)), rng.uniform(-0.06, 0.06), height * 0.36, height * 0.024, 4)
    return build


# ---------------------------------------------------------------- места для MultiMesh
def godot(matrix):
    """12 чисел Transform3D в порядке буфера MultiMesh: строки базиса и начало, оси Godot."""
    turn = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
    m = turn @ matrix @ turn.inverted()
    return [round(m[r][c], 4) for r in range(3) for c in range(4)]


def placed(x, y, turn=0.0, size=1.0, sink=0.0, tilt=(0.0, 0.0), height=None):
    z = base_height(x, y) - sink if height is None else height
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y") @ Matrix.Diagonal((size, size, size, 1.0))


GRAVES = [(-6.9, -14.6), (-9.8, -13.4), (-11.8, -15.2), (-2.2, -13.2), (-1.9, -9.0), (-2.4, -17.0), (-6.4, -4.6), (-9.3, -3.4), (-12.4, -5.2), (-7.4, 0.6), (-10.8, 2.2), (-14.6, -9.6), (-15.2, -1.4), (-6.2, -20.4), (-12.6, -20.6), (-14.2, 5.4)]
# Западная часть кладбища: по карте двора, вне кадра Акта IV
MORE_GRAVES = [(33.4, 28.4), (35.8, 30.6), (34.2, 33.6), (37.0, 35.8), (33.2, 38.4), (35.6, 41.6), (33.6, 45.4), (36.6, 47.6), (27.4, 16.6), (27.8, 13.6), (28.0, 10.4), (28.9, 7.4), (36.6, 15.6), (40.4, 15.0), (44.8, 15.9), (49.2, 15.2), (52.8, 16.4), (37.7, 11.9), (41.8, 11.4), (46.1, 12.2), (44.4, 5.4), (42.4, 8.0), (47.1, 8.6), (40.2, 5.6),
               (31.0, 3.2), (28.9, 0.8), (32.2, -0.6), (48.6, 5.2), (28.0, 50.6), (30.7, 52.4), (35.7, 51.0), (40.4, 53.2), (32.7, 57.2), (38.4, 58.4), (46.1, 57.0), (51.8, 57.6),
               # За кованой оградой, у западного фасада
               (52.2, -11.0), (47.8, -13.4), (42.8, -10.6), (50.2, -18.0), (44.1, -19.6), (37.1, -16.4), (51.5, -25.2), (45.8, -28.4), (39.4, -25.0), (32.7, -21.4), (49.5, -33.6), (43.1, -36.0), (51.8, -40.4)]


def graves():
    """16 надгробий Акта IV в точности на своих местах: генератор случайных чисел повторяет вызовы build_act4_beats.yard."""
    rng = random.Random(23)
    for _ in range(7):
        rng.uniform(0.55, 0.85)
    out = {name: [] for name in ("grave_iron", "grave_cross", "grave_lancet", "grave_round", "grave_tomb")}
    boxes = []
    for i, (x, y) in enumerate(GRAVES):
        yaw, tilt_x, tilt_y = rng.uniform(-0.6, 0.6), rng.uniform(-0.22, 0.22), rng.uniform(-0.12, 0.12)
        is_cross = i % 3 == 0
        size = rng.uniform(1.35, 1.8) / 1.6 if is_cross else rng.uniform(0.8, 1.15)
        spot = placed(ARCH_SILL[0] + x, ARCH_SILL[1] + y, yaw, size, 0.0, (tilt_x, tilt_y), -0.03)
        kind = ("grave_iron" if i % 2 else "grave_cross") if is_cross else ("grave_lancet" if i % 2 else "grave_round")
        out[kind].append(spot)
        boxes.append((kind, spot))
    rng = random.Random(61)
    kinds = ["grave_lancet", "grave_iron", "grave_round", "grave_tomb", "grave_cross", "grave_lancet", "grave_iron", "grave_round"]
    for i, (x, y) in enumerate(MORE_GRAVES):
        kind = kinds[i % len(kinds)]
        lean = 0.35 if kind == "grave_tomb" else 1.0
        spot = placed(x + rng.uniform(-0.3, 0.3), y + rng.uniform(-0.3, 0.3), rng.uniform(-0.5, 0.5), rng.uniform(0.86, 1.18), 0.03, (rng.uniform(-0.2, 0.2) * lean, rng.uniform(-0.13, 0.13) * lean))
        out[kind].append(spot)
        boxes.append((kind, spot))
    return out, boxes


HOUSES = [(47.6, 31.6, 2.9), (52.4, 49.6, 4.3), (*WELL, 1.35), (*SLAB, SLAB_CLEAR)]   # здесь ни травы, ни камней
TREES = [("tree_a", 43.0, 28.6, 0.6, 1.0), ("tree_b", 51.4, 44.6, 2.0, 0.9), ("tree_c", 39.0, 42.0, 4.0, 0.72),   # три дерева Акта IV
         ("tree_a", 29.6, 5.2, 2.6, 0.95), ("tree_c", 53.3, 19.6, 1.2, 0.9), ("tree_b", 34.6, 56.0, 5.0, 1.0),
         ("tree_a", 45.4, -56.6, 1.1, 1.12), ("tree_b", 72.3, -25.0, 3.6, 1.22), ("tree_c", 74.4, -44.4, 0.4, 1.1), ("tree_a", 70.3, -8.0, 5.1, 1.0), ("tree_c", 69.3, 8.6, 2.2, 1.05),
         ("tree_b", 69.1, 24.6, 0.9, 1.0), ("tree_a", 70.1, 38.6, 3.3, 1.08), ("tree_c", 74.1, 52.6, 4.4, 1.1), ("tree_b", 62.7, 58.2, 1.6, 0.95), ("tree_a", 79.5, -14.0, 2.9, 1.15), ("tree_b", 81.1, 14.6, 4.7, 1.1),
         ("tree_c", 60.8, -50.6, 2.1, 1.0), ("tree_b", 31.0, -56.0, 5.6, 1.1), ("tree_c", 53.6, -43.2, 1.9, 0.9), ("tree_a", 24.0, -42.0, 0.2, 1.1), ("tree_b", 12.0, -36.0, 3.0, 1.0), ("tree_a", 75.6, -57.4, 1.0, 1.2), ("tree_c", 67.4, -67.4, 3.9, 1.1),
         # Лес за поворотом: дорога уходит в него
         ("tree_b", 55.2, -74.6, 2.7, 1.15), ("tree_a", 42.4, -78.0, 4.1, 1.2), ("tree_c", 30.0, -64.4, 0.7, 1.15), ("tree_a", 27.2, -80.6, 2.2, 1.1)]
# Живая изгородь из терновника: от склепа до сторожки и дальше к ограде. Из-за неё к арке ведёт только тропа
HEDGE = [(47.3, 34.5), (47.8, 35.9), (48.4, 37.3), (49.0, 38.7), (49.4, 40.1), (49.6, 41.5), (49.7, 42.9), (49.9, 44.3), (50.3, 45.6)]


def clear_of(x, y, trails=1.3, houses=0.0):
    if any(to_line(x, y, line)[0] < trails for line in TRAILS):
        return False
    return all((Vector((x, y)) - Vector((hx, hy))).length > r + houses for hx, hy, r in HOUSES)


def lead_stones(cobbles):
    """Настил LEAD: три неровных ряда между колеями. Свой генератор случайных чисел — остальные камни остаются на местах."""
    rng = random.Random(83)
    length = [0.0]
    for a, b in zip(LEAD, LEAD[1:]):
        length.append(length[-1] + (b - a).length)
    at = 0.2
    while at < length[-1]:
        i = min(bisect.bisect_right(length, at) - 1, len(LEAD) - 2)
        p = LEAD[i].lerp(LEAD[i + 1], (at - length[i]) / (length[i + 1] - length[i]))
        along = (LEAD[i + 1] - LEAD[i]).normalized()
        across = Vector((along.y, -along.x))
        for k in (-1, 0, 1):
            if rng.random() < (0.86 if k == 0 else 0.58):
                q = p + across * (0.45 * k + rng.uniform(-0.06, 0.06)) + along * (0.18 if k else 0.0)
                cobbles.append(placed(q.x, q.y, math.atan2(across.y, across.x) + rng.uniform(-0.25, 0.25), rng.uniform(0.88, 1.12), -mud_lift(q.x, q.y), (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))) @ Matrix.Diagonal((rng.uniform(0.8, 1.1), 1.0, 1.0, 1.0)))
        at += 0.40


def places():
    rng = random.Random(5)
    out, boxes = graves()
    out.update({name: [] for name in ("tree_a", "tree_b", "tree_c", "bramble", "grass_tuft", "cobble", "loose_stone", "far_tree_a", "far_tree_b", "fence_pillar", "fence_span")})
    for kind, x, y, turn, size in TREES:
        out[kind].append(placed(x, y, turn, size, 0.02))
    # Терновник: изгородь, щель за сторожкой, вал за дорогой и оба её конца
    for x, y in HEDGE + [(55.3, 47.2), (55.4, 48.6)]:
        out["bramble"].append(placed(x + rng.uniform(-0.12, 0.12), y, rng.uniform(0, 6.28), rng.uniform(0.95, 1.2), 0.0, height=0.0))
    for i in range(26, len(ROAD) - 22):
        along = (ROAD[i + 1] - ROAD[i]).normalized()
        across = Vector((along.y, -along.x))
        for f in (0.15, 0.65):
            if rng.random() < 0.80:
                p = ROAD[i].lerp(ROAD[i + 1], f) + across * rng.uniform(4.5, 5.6)
                out["bramble"].append(placed(p.x, p.y, rng.uniform(0, 6.28), rng.uniform(0.9, 1.45), 0.05))
    for a, b, count in (((45.6, -50.2), (47.2, -71.6), 13), ((57.9, 47.2), (74.6, 50.6), 9)):
        for k in range(count):
            p = Vector(a).lerp(Vector(b), k / (count - 1))
            out["bramble"].append(placed(p.x + rng.uniform(-0.3, 0.3), p.y + rng.uniform(-0.3, 0.3), rng.uniform(0, 6.28), rng.uniform(1.0, 1.4), 0.05))
    # Сразу за аркой дорога на восток закрыта: поваленное дерево и терновник от ограды до вала
    thorns = random.Random(77)
    for x, y in [(58.0, 48.6), (59.7, 48.9), (61.3, 49.4), (70.6, 48.4), (72.4, 48.8), (74.0, 49.2), (75.8, 50.4)]:
        out["bramble"].append(placed(x, y, thorns.uniform(0, 6.28), thorns.uniform(1.15, 1.5), 0.05))
    # Трава: по двору и обочинам, гуще у стен и надгробий
    anchors = [m.translation for _, m in boxes]
    while len(out["grass_tuft"]) < 760:
        roll = rng.random()
        if roll < 0.34:
            a = rng.choice(anchors)
            x, y = a.x + rng.gauss(0, 0.55), a.y + rng.gauss(0, 0.55)
        elif roll < 0.62:
            x, y = rng.uniform(26.2, 55.7), rng.uniform(-3.6, 61.4)
        elif roll < 0.72:
            x, y = rng.choice([rng.uniform(55.1, 55.8), rng.uniform(57.5, 58.5)]), rng.uniform(-3.8, 58.0)
        else:
            i = rng.randrange(24, len(ROAD) - 20)
            side = rng.choice([-1, 1]) * rng.uniform(2.9, 4.8)
            along = (ROAD[i + 1] - ROAD[i]).normalized()
            x, y = ROAD[i].x + along.y * side, ROAD[i].y - along.x * side
        if abs(x - IRON_X) < 0.75 or not clear_of(x, y, 1.0) or (abs(x - GATE_X) < 4.8 and -8 < y < 0) or (x < 28.6 and 37.6 < y < 42.2) or (min(abs(y - IRON_END), abs(y - CORNER)) < 0.7 and x < 57.2):
            continue
        out["grass_tuft"].append(placed(x, y, rng.uniform(0, 6.28), rng.uniform(0.75, 1.5), 0.0))
    # Остатки мостовой на тропах: целые куски и проплешины
    for n, line in enumerate(TRAILS):
        length = [0.0]
        for a, b in zip(line, line[1:]):
            length.append(length[-1] + (b - a).length)
        at = 0.25
        while at < length[-1] - 0.2:
            i = min(bisect.bisect_right(length, at) - 1, len(line) - 2)
            p = line[i].lerp(line[i + 1], (at - length[i]) / (length[i + 1] - length[i]))
            along = (line[i + 1] - line[i]).normalized()
            across = Vector((along.y, -along.x))
            for k in range(-2, 3):
                if rng.random() < 0.40 + 0.42 * wave(p.x, p.y, 3.4, 3.0 + n) + PAVING[n]:
                    q = p + across * (0.44 * k + rng.uniform(-0.05, 0.05)) + along * (0.18 if k % 2 else 0.0)
                    out["cobble"].append(placed(q.x, q.y, math.atan2(across.y, across.x) + rng.uniform(-0.25, 0.25), rng.uniform(0.86, 1.10), -0.012, (rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06))) @ Matrix.Diagonal((rng.uniform(0.75, 1.1), 1.0, 1.0, 1.0)))
            at += 0.37
    lead_stones(out["cobble"])
    for _ in range(70):
        x, y = (rng.uniform(26.4, 55.5), rng.uniform(-3.4, 61.0)) if rng.random() < 0.6 else (rng.uniform(57.7, 68.7), rng.uniform(-58.0, 54.0))
        if clear_of(x, y, 0.9, 0.3):
            out["loose_stone"].append(placed(x, y, rng.uniform(0, 6.28), rng.uniform(0.4, 1.3), 0.02, (rng.uniform(-0.3, 0.3), 0.0)))
    # Кромка леса: силуэты лицом к двору
    for k in range(150):
        a = math.tau * (k + rng.uniform(-0.4, 0.4)) / 150
        radius = rng.uniform(82, 132)
        x, y = CENTER.x + radius * math.cos(a), CENTER.y + radius * math.sin(a)
        # Плоский силуэт вблизи выдаёт себя: у поворота дороги кромка леса отступает
        while (Vector((x, y)) - Vector(PANORAMA)).length < 50.0:
            radius += 4.0
            x, y = CENTER.x + radius * math.cos(a), CENTER.y + radius * math.sin(a)
        # Локальная ось -X смотрит на середину двора
        out["far_tree_a" if k % 2 else "far_tree_b"].append(placed(x, y, a, rng.uniform(0.8, 1.5), 0.3))
    # Кованая ограда: юг, запад по обе стороны ворот и вдоль дороги у западного фасада
    for k in range(19):
        y = IRON_START - PITCH * k
        out["fence_pillar"].append(placed(IRON_X, y, 0.0, height=0.0))
        middle = y - PITCH / 2
        if k < 18 and abs(middle - 5.6) > 0.1:
            out["fence_span"].append(placed(IRON_X, middle, 0.0, height=0.0))
    # За углом она идёт вдоль западного фасада
    for k in range(1, 12):
        x = IRON_X - PITCH * k
        out["fence_pillar"].append(placed(x, CORNER, math.pi / 2, height=0.0))
        out["fence_span"].append(placed(x + PITCH / 2, CORNER, math.pi / 2, height=0.0))
    # Западная сторона: от ворот до угла четыре пролёта чуть короче южных
    gate_end = GATE_X + GATE_PIER + 0.4
    pitch = (IRON_X - gate_end) / 4
    for x in [gate_end + pitch * k for k in range(4)] + [32.45, 28.70]:
        out["fence_pillar"].append(placed(x, IRON_END, math.pi / 2, height=0.0))
    for k in range(4):
        out["fence_span"].append(placed(gate_end + pitch * (k + 0.5), IRON_END, math.pi / 2, height=0.0) @ Matrix.Diagonal((1.0, (pitch - 0.8) / (PITCH - 0.8), 1.0, 1.0)))
    out["fence_span"].append(placed(30.45, IRON_END, math.pi / 2, height=0.0))
    data = {name: [godot(m) for m in spots] for name, spots in out.items()}
    data["grave_boxes"] = [[kind, godot(m)] for kind, m in boxes]
    data["path"] = [[round(p.x, 3), round(base_height(p.x, p.y), 3), round(-p.y, 3)] for p in PATH]
    data["to_gate"] = [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in TO_GATE]
    data["breach_to_arch"] = [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in BREACH_TO_ARCH]
    data["well"] = [WELL[0], round(base_height(*WELL), 3), -WELL[1]]
    data["slab"] = [SLAB[0], round(base_height(*SLAB), 3), -SLAB[1]]
    data["lead"] = [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in LEAD]
    data["to_breach"] = [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in TO_BREACH]
    data["from_arch"] = [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in FROM_ARCH]
    data["road"] = [[round(p.x, 3), round(walk_height(p.x, p.y), 3), round(-p.y, 3)] for p in ROAD]
    (ROOT / "assets_raw/models/act5_places.json").write_text(json.dumps(data), encoding="utf8")
    print("PLACES", {name: len(spots) for name, spots in data.items()}, data["well"], data["slab"])


EARTH, MUD, WATER = forge.material("OakDark", 0.3), forge.material("Mud", 0.25), forge.material("Puddle", 0.9)
BARK, GRASS, FAR = forge.material("Bark", 0.15), forge.material("DeadGrass", 0.4), forge.material("FarHills", 0.05)
MODULES = {
    "act5_ground": (ground, {"Earth": [EARTH], "Mud": [MUD], "Water": [WATER], "GroundCol-colonly": [EARTH]}),
    "act5_tree_a": (withered_tree(3, 9.5, 0.95), {"Mesh": [BARK]}),
    "act5_tree_b": (withered_tree(17, 8.6, 1.15), {"Mesh": [BARK]}),
    "act5_tree_c": (withered_tree(29, 7.8, 1.0), {"Mesh": [BARK]}),
    "act5_fallen_tree": (fallen_tree, {"Bark": [BARK]}),
    "act5_bramble": (bramble, {"Mesh": [BARK]}),
    "act5_grass_tuft": (grass_tuft, {"Mesh": [GRASS]}),
    "act5_cobble": (cobble, {"Mesh": [M["STONE"]]}),
    "act5_loose_stone": (loose_stone, {"Mesh": [M["STONE"]]}),
    "act5_far_tree_a": (far_tree(5, 13.0), {"Mesh": [M["GLASS"]]}),
    "act5_far_tree_b": (far_tree(9, 11.0), {"Mesh": [M["GLASS"]]}),
    "act5_horizon": (lambda near, far: (ridge_line(near, 146.0, 5.0, 12.0, 1.0), ridge_line(far, 214.0, 13.0, 30.0, 6.0)), {"Near": [M["GLASS"]], "Far": [FAR]}),
}

if __name__ == "__main__":
    plan.spaced(MODULES, ROOT, "act5_grounds", 60.0)
    places()
