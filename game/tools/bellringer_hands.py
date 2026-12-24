"""Кисти Безликого Звонаря: пять цепочек костей по настоящим суставам, веса и позы пальцев.

Авториг Mixamo ошибся с пальцами: «указательная» цепочка идёт через средний палец, у указательного и мизинца своих костей нет.
Поэтому клипы сгибают палец поперёк сустава, и фаланги проходят друг сквозь друга. Здесь пальцы пересобираются с нуля.

Система координат кисти: a — от запястья к кончикам пальцев, x — в сторону большого пальца, p — из ладони наружу.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

PREFIX = "mixamorig:"
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")
# Где по оси a стоит основание пальца, м от запястья
KNUCKLE = {"Index": 0.158, "Middle": 0.155, "Ring": 0.153, "Pinky": 0.153}
# Суставы пальца в долях длины от основания до кончика
JOINTS = (0.0, 0.49, 0.76, 1.0)
FINGER_RADIUS = {"Thumb": 0.018, "Index": 0.0175, "Middle": 0.0175, "Ring": 0.0165, "Pinky": 0.0155}


def smooth(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class Hand:
    def __init__(self, side, co, edges, wrist):
        self.side = side
        self.sign = 1.0 if side == "Left" else -1.0
        self.co = co
        self.wrist = np.array(wrist)
        region = (co[:, 0] * self.sign > 0.56) & (co[:, 2] < 1.42)
        tip = co[region & (co[:, 2] < 1.12)].mean(0)
        a = (tip - self.wrist) / np.linalg.norm(tip - self.wrist)
        x = np.array([0.0, -1.0, 0.0])
        x = x - a * (x @ a)
        x /= np.linalg.norm(x)
        self.frame = np.stack([a, x, np.cross(a, x) * self.sign])
        self.local = (co - self.wrist) @ self.frame.T
        self.region = region
        self.edges = edges[region[edges].all(1)]
        self._find_fingers()

    def world(self, point):
        return Vector(self.wrist + np.asarray(point) @ self.frame)

    def direction(self, vector):
        return Vector(np.asarray(vector) @ self.frame)

    def _components(self, cut):
        """Связные куски кисти дальше cut от запястья: метка для каждой вершины, -1 — ближе."""
        label = np.where(self.region & (self.local[:, 0] > cut), np.arange(len(self.co)), -1)
        edges = self.edges[(label[self.edges] >= 0).all(1)]
        while True:
            low = np.minimum(label[edges[:, 0]], label[edges[:, 1]])
            before = label.copy()
            np.minimum.at(label, edges[:, 0], low)
            np.minimum.at(label, edges[:, 1], low)
            if (label == before).all():
                return label

    def _find_fingers(self):
        a, x, p = self.local.T
        tips = self._components(0.249)
        parts = sorted((x[tips == k].mean(), k) for k in np.unique(tips[tips >= 0]))
        assert len(parts) == 4, parts
        order = ("Pinky", "Ring", "Middle", "Index")
        hard = {name: tips == k for name, (_, k) in zip(order, parts)}
        thumbs = self._components(0.165)
        thumb = max(np.unique(thumbs[thumbs >= 0]), key=lambda k: x[thumbs == k].mean())
        self.is_thumb = thumbs == thumb

        # Осевая линия пальца сбоку: сначала по свободному кончику, потом по всей длине
        body = self.region & ~self.is_thumb & (a > 0.15)
        line = {name: np.polyfit(a[m], x[m], 1) if name != "Pinky" else np.polyfit(a[m], x[m], 0) for name, m in hard.items()}
        for _ in range(4):
            offset = np.stack([np.abs(x - np.polyval(line[name], a)) for name in order])
            nearest = offset.argmin(0)
            for i, name in enumerate(order):
                m = body & (nearest == i) & (a > 0.185)
                line[name] = np.polyfit(a[m], x[m], 1)

        # Перепонка: ниже неё соседние пальцы — одно тело, и веса между ними переходят плавно
        levels = np.arange(0.15, 0.25, 0.005)
        labels = [self._components(c) for c in levels]
        member = np.zeros((4, len(self.co)))
        for v in np.flatnonzero(body):
            if tips[v] >= 0:
                member[[hard[name][v] for name in order], v] = 1.0
                continue
            level = labels[int(np.clip((a[v] - 0.006 - 0.15) / 0.005, 0, len(levels) - 1))]
            i = nearest[v]
            member[i, v] = 1.0
            for j in (i - 1, i + 1):
                if 0 <= j < 4 and level[np.flatnonzero(hard[order[i]])[0]] == level[np.flatnonzero(hard[order[j]])[0]]:
                    share = 0.5 * (1.0 - smooth(0.0, 0.007, np.array(offset[j, v] - offset[i, v])))
                    member[i, v] -= share
                    member[j, v] += share
        self.member = dict(zip(order, member))
        # Сбоку от указательного начинается возвышение большого пальца: оно указательному не принадлежит
        self.member["Index"] = self.member["Index"] * np.where(tips >= 0, 1.0, 1.0 - smooth(0.018, 0.027, x - np.polyval(line["Index"], a)))

        self.joints = {}
        for name in order:
            m = body & (self.member[name] > 0.6)
            tip_a = a[m].max() - 0.004
            points = []
            for t in JOINTS:
                at = KNUCKLE[name] + (tip_a - KNUCKLE[name]) * t
                near = m & (np.abs(a - max(at, 0.185)) < 0.009)
                points.append([at, np.polyval(line[name], at), (p[near].max() + p[near].min()) / 2])
            self.joints[name] = np.array(points)
        # Большой палец: основание внутри возвышения ладони, дальше по срединам срезов
        points = [[0.080, 0.050, 0.012]]
        for at in (0.137, 0.186, a[self.is_thumb].max() - 0.004):
            near = self.region & (x > 0.055 if at < 0.165 else self.is_thumb) & (np.abs(a - at) < 0.010)
            points.append([at, (x[near].max() + x[near].min()) / 2, (p[near].max() + p[near].min()) / 2])
        self.joints["Thumb"] = np.array(points)

    def bone_weights(self):
        """Доли кисти и пятнадцати фаланг для каждой вершины. Сумма 1."""
        a, x, p = self.local.T
        weights = {"": np.ones(len(self.co))}
        for name in FINGERS[1:]:
            j = self.joints[name][:, 0]
            s1, s2, s3 = smooth(j[0] - 0.014, j[0] + 0.014, a), smooth(j[1] - 0.008, j[1] + 0.008, a), smooth(j[2] - 0.006, j[2] + 0.006, a)
            m = self.member[name]
            for k, w in enumerate((s1 - s2, s2 - s3, s3), 1):
                weights[f"{name}{k}"] = np.clip(w * m, 0.0, 1.0)
            weights[""] = weights[""] - s1 * m
        # Возвышение большого пальца: чем ближе к его костям, тем сильнее он тянет ладонь
        j = self.joints["Thumb"]
        distance = np.full(len(self.co), np.inf)
        for start, end in ((j[0], j[1]), (j[1], j[2])):
            axis = end - start
            t = np.clip((self.local - start) @ axis / (axis @ axis), 0.0, 1.0)
            distance = np.minimum(distance, np.linalg.norm(self.local - start - t[:, None] * axis, axis=1))
        pull = (1.0 - smooth(0.026, 0.050, distance)) * smooth(0.065, 0.115, a) * self.region
        pull = np.where(self.is_thumb, 1.0, pull * weights[""])
        s2, s3 = smooth(j[1][0] - 0.012, j[1][0] + 0.012, a), smooth(j[2][0] - 0.007, j[2][0] + 0.007, a)
        thumb_side = np.where(self.is_thumb, 1.0, smooth(0.040, 0.060, x))
        weights["Thumb1"] = pull * (1.0 - s2 * thumb_side)
        weights["Thumb2"] = pull * (s2 * thumb_side - s3 * self.is_thumb)
        weights["Thumb3"] = pull * s3 * self.is_thumb
        weights[""] = np.where(self.is_thumb, 0.0, weights[""] - pull)
        return weights

    # --- Позы. Угол сгибания — поворот вокруг локальной оси X кости, в сторону ладони ---

    def rest_axes(self, name):
        """Локальные оси трёх костей пальца в системе кисти: столбцы X, Y, Z. Z смотрит из ладони."""
        points = self.joints[name]
        axes = []
        for k in range(3):
            y = points[k + 1] - points[k]
            y = y / np.linalg.norm(y)
            z = np.array(THUMB_BEND if name == "Thumb" else (0.0, 0.0, 1.0))
            z = z - y * (z @ y)
            z /= np.linalg.norm(z)
            # Правая кисть зеркальна, и векторное произведение в её осях меняет знак
            axes.append(np.stack([np.cross(y, z) * self.sign, y, z], 1))
        return axes

    def chain(self, name, rotations):
        """Суставы пальца в системе кисти после поворотов: rotations — три кватерниона в локальных осях костей."""
        points, axes = self.joints[name], self.rest_axes(name)
        turn = np.eye(3)
        out = [points[0]]
        for k in range(3):
            local = axes[k] @ np.array(rotations[k].to_matrix()) @ axes[k].T
            turn = turn @ local
            out.append(out[-1] + turn @ (points[k + 1] - points[k]))
        return np.array(out)


# Куда гнётся большой палец в системе кисти: поперёк ладони, к остальным пальцам
THUMB_BEND = (0.0, -0.80, 0.60)


def bend(*angles, spread=0.0):
    """Поза одного пальца: сгибы трёх фаланг и развод в сторону, градусы."""
    first = Quaternion((0, 0, 1), math.radians(spread)) @ Quaternion((1, 0, 0), math.radians(angles[0]))
    return [first] + [Quaternion((1, 0, 0), math.radians(v)) for v in angles[1:]]


def segment_gap(a0, a1, b0, b1, steps=9):
    """Наименьшее расстояние между двумя отрезками, по точкам."""
    t = np.linspace(0.0, 1.0, steps)[:, None]
    p, q = a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
    return float(np.sqrt(((p[:, None] - q[None]) ** 2).sum(-1)).min())


class Grip:
    """Хват правой кисти вокруг рукояти: каждая фаланга сгибается, пока не ляжет на дерево."""

    def __init__(self, hand, radius_at, tilt_deg, center_a, center_x=0.0):
        a, x, p = hand.local.T
        self.hand, self.radius_at = hand, radius_at
        tilt = math.radians(tilt_deg)
        # Рукоять лежит наискось: у указательного пальца ближе к кончикам, у мизинца — к запястью. Колокол со стороны большого
        self.axis = np.array([math.sin(tilt), math.cos(tilt), 0.0])
        palm = hand.region & ~hand.is_thumb & (np.abs(a - center_a) < 0.02) & (np.abs(x - center_x) < 0.035)
        self.center = np.array([center_a, center_x, p[palm].max() + radius_at(0.0) - 0.003])
        self.pose = {name: self._close(name) for name in FINGERS[1:]}
        self.pose["Thumb"] = self._close_thumb()

    def clearance(self, points, radius):
        """На сколько метров точки пальца не достают до поверхности рукояти. Меньше нуля — вошли в дерево."""
        d = points - self.center
        along = d @ self.axis
        away = np.linalg.norm(d - along[:, None] * self.axis, axis=1)
        return away - np.array([self.radius_at(s) for s in along]) - radius

    def _close(self, name):
        angles = [0.0, 0.0, 0.0]
        radius = FINGER_RADIUS[name] * 0.94
        for k, limit in enumerate((88, 105, 75)):
            for step in range(-10 if k == 0 else 0, limit + 1):
                trial = angles[:k] + [float(step)] + [0.0] * (2 - k)
                joints = self.hand.chain(name, bend(*trial))
                points = joints[k] + (joints[k + 1] - joints[k]) * np.linspace(0.25, 1.0, 8)[:, None]
                if self.clearance(points, radius * (1.0 if k < 2 else 0.92)).min() < 0.0:
                    break
                angles[k] = float(step)
        return bend(*angles)

    def _close_thumb(self):
        """Большой палец обхватывает рукоять навстречу и ложится поверх указательного и среднего."""
        others = [self.hand.chain(name, self.pose[name]) for name in ("Index", "Middle")]
        radius = FINGER_RADIUS["Thumb"]
        goal = self.center + np.array([0.012, 0.030, self.radius_at(0.03) + radius])

        def rotations(v):
            swing = Quaternion((0, 0, 1), v[1]) @ Quaternion((1, 0, 0), v[0]) @ Quaternion((0, 1, 0), v[2])
            return [swing, Quaternion((1, 0, 0), v[3]), Quaternion((1, 0, 0), v[4])]

        def cost(v):
            joints = self.hand.chain("Thumb", rotations(v))
            total = 40.0 * float(((joints[3] - goal) ** 2).sum())
            for k in range(3):
                points = joints[k] + (joints[k + 1] - joints[k]) * np.linspace(0.35 if k == 0 else 0.0, 1.0, 8)[:, None]
                gap = self.clearance(points, radius * 0.95)
                total += 900.0 * float((np.minimum(gap, 0.0) ** 2).sum()) + (4.0 * float(gap.min() ** 2) if k else 0.0)
                if k:
                    for other in others:
                        for i in range(3):
                            near = segment_gap(joints[k], joints[k + 1], other[i], other[i + 1]) - radius - 0.0165
                            total += 2500.0 * min(near, 0.0) ** 2
            return total + 0.0006 * (v[1] ** 2 + v[2] ** 2) + 0.0002 * v[0] ** 2

        low, high = np.radians([-20, -35, -25, 0, 0]), np.radians([50, 35, 25, 60, 75])
        rng = np.random.default_rng(1)
        best = min((rng.uniform(low, high) for _ in range(500)), key=cost)
        step = 0.35
        while step > 0.004:
            trials = [np.clip(best + rng.normal(0.0, step, 5), low, high) for _ in range(60)]
            trial = min(trials, key=cost)
            if cost(trial) < cost(best):
                best = trial
            else:
                step *= 0.6
        return rotations(best)

    def report(self):
        gaps = {}
        for name in FINGERS:
            joints = self.hand.chain(name, self.pose[name])
            points = np.concatenate([joints[k] + (joints[k + 1] - joints[k]) * np.linspace(0.3, 1.0, 8)[:, None] for k in range(3)])
            gap = self.clearance(points, FINGER_RADIUS[name])
            gaps[name] = [round(float(gap.min()) * 1000, 1), round(float(np.median(gap)) * 1000, 1)]
        return gaps


def rebuild(armature, mesh_object):
    """Заменяет пальцы Mixamo новыми цепочками и раскладывает по ним веса. Возвращает обе кисти."""
    mesh = mesh_object.data
    co = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    edges = np.empty(len(mesh.edges) * 2, np.int64)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    hands = {side: Hand(side, co, edges, armature.data.bones[f"{PREFIX}{side}Hand"].head_local) for side in ("Left", "Right")}

    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.data.edit_bones
    for bone in list(bones):
        is_finger = any(f"Hand{finger}" in bone.name for finger in FINGERS)
        if is_finger or bone.name.endswith("_End"):
            bones.remove(bone)
    for side, hand in hands.items():
        parent = bones[f"{PREFIX}{side}Hand"]
        for name in FINGERS:
            axes = hand.rest_axes(name)
            previous = parent
            for k in range(3):
                bone = bones.new(f"{PREFIX}{side}Hand{name}{k + 1}")
                bone.head, bone.tail = hand.world(hand.joints[name][k]), hand.world(hand.joints[name][k + 1])
                bone.align_roll(hand.direction(axes[k][:, 2]))
                bone.parent = previous
                bone.use_connect = False
                previous = bone
    bpy.ops.object.mode_set(mode="OBJECT")

    groups = mesh_object.vertex_groups
    for side, hand in hands.items():
        old = [g.index for g in groups if g.name.startswith(f"{PREFIX}{side}Hand")]
        share = np.zeros(len(co))
        for v in mesh.vertices:
            share[v.index] = sum(g.weight for g in v.groups if g.group in old)
        # Дальше запястья вершину держит только кисть
        share = np.where(hand.region & (hand.local[:, 0] > 0.09), 1.0, share)
        for group in [g for g in groups if g.name.startswith(f"{PREFIX}{side}Hand")]:
            groups.remove(group)
        for index in np.flatnonzero(share >= 1.0):
            for group in groups:
                group.remove([int(index)])
        for bone, weight in hand.bone_weights().items():
            group = groups.new(name=f"{PREFIX}{side}Hand{bone}")
            for index in np.flatnonzero((weight * share) > 0.004):
                group.add([int(index)], float(weight[index] * share[index]), "REPLACE")
    return hands


def pose_quaternions(side, pose):
    """Поза кисти: имя кости → кватернион."""
    return {f"{PREFIX}{side}Hand{name}{k + 1}": q for name, rotations in pose.items() for k, q in enumerate(rotations)}
