"""Клипы Безликого Звонаря: чтение Mixamo, правка рук под тяжёлый колокол и перемонтаж удара под сцену смерти.

Клип хранится как {кость: массив кватернионов по кадрам} плюс место таза. Пальцы из Mixamo не берутся: их ставит bellringer_hands.py.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 30
PREFIX = "mixamorig:"


class Clip:
    def __init__(self, rotations, hips):
        self.rotations, self.hips = rotations, hips

    @property
    def length(self):
        return len(self.hips)


def read(path, bone_names):
    """Снимает позу каждого кадра из .fbx Mixamo и убирает за собой всё, что привёз импорт."""
    before = {kind: set(getattr(bpy.data, kind)) for kind in ("objects", "actions", "armatures", "meshes", "materials")}
    bpy.ops.import_scene.fbx(filepath=str(path))
    armature = next(o for o in bpy.data.objects if o not in before["objects"] and o.type == "ARMATURE")
    start, end = (int(round(v)) for v in armature.animation_data.action.frame_range)
    rotations = {name: np.empty((end - start + 1, 4)) for name in bone_names}
    hips = np.empty((end - start + 1, 3))
    for frame in range(start, end + 1):
        bpy.context.scene.frame_set(frame)
        for name in bone_names:
            location, rotation, _ = armature.pose.bones[name].matrix_basis.decompose()
            rotations[name][frame - start] = rotation
            if name == PREFIX + "Hips":
                hips[frame - start] = location
    for kind, old in before.items():
        for item in [i for i in getattr(bpy.data, kind) if i not in old]:
            getattr(bpy.data, kind).remove(item)
    return Clip({name: continuous(q) for name, q in rotations.items()}, hips)


def continuous(q):
    """Соседние кватернионы в одной полусфере, чтобы между кадрами не было лишнего оборота."""
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0.0:
            q[i] = -q[i]
    return q


def calm(clip, bone, keep):
    """Сжимает размах кости вокруг её среднего положения: keep = 1 — как было, 0 — неподвижна."""
    q = clip.rotations[bone]
    mean = Quaternion(np.linalg.eigh(q.T @ q)[1][:, -1])
    clip.rotations[bone] = continuous(np.array([mean.slerp(Quaternion(v), keep) if mean.dot(Quaternion(v)) >= 0 else (-mean).slerp(Quaternion(v), keep) for v in q]))


def turn(clip, bone, rotation, weight=None):
    """Доворачивает кость на постоянный кватернион в её локальных осях."""
    q = clip.rotations[bone]
    for i in range(len(q)):
        q[i] = Quaternion(q[i]) @ (rotation if weight is None else Quaternion().slerp(rotation, float(weight[i])))


def retime(clip, keys, duration):
    """Перемонтаж по времени. keys — пары (секунда в игре, кадр исходника с нуля), между ними гладкая монотонная кривая."""
    t, f = np.array(keys, float).T
    slope = np.diff(f) / np.diff(t)
    tangent = np.concatenate([[slope[0]], [2 * a * b / (a + b) if a * b > 0 else 0.0 for a, b in zip(slope, slope[1:])], [slope[-1]]])
    out = []
    for frame in range(int(round(duration * FPS)) + 1):
        now = min(frame / FPS, t[-1])
        i = min(int(np.searchsorted(t, now, "right")) - 1, len(slope) - 1)
        h = t[i + 1] - t[i]
        s = (now - t[i]) / h
        out.append((2 * s**3 - 3 * s**2 + 1) * f[i] + (s**3 - 2 * s**2 + s) * h * tangent[i] + (3 * s**2 - 2 * s**3) * f[i + 1] + (s**3 - s**2) * h * tangent[i + 1])
    out = np.clip(out, 0, clip.length - 1)
    low = np.floor(out).astype(int)
    high = np.minimum(low + 1, clip.length - 1)
    part = out - low
    rotations = {}
    for name, q in clip.rotations.items():
        rotations[name] = continuous(np.array([Quaternion(q[a]).slerp(Quaternion(q[b]), float(s)) for a, b, s in zip(low, high, part)]))
    return Clip(rotations, clip.hips[low] * (1 - part)[:, None] + clip.hips[high] * part[:, None])


class Solver:
    """Прямая кинематика по костям арматуры: нужна, чтобы ставить кисть в точку пространства."""

    def __init__(self, armature):
        self.bones = {b.name: b for b in armature.data.bones}

    def local_rest(self, name):
        bone = self.bones[name]
        return bone.parent.matrix_local.inverted() @ bone.matrix_local if bone.parent else bone.matrix_local.copy()

    def matrix(self, clip, frame, name):
        """Матрица кости в осях арматуры на заданном кадре."""
        bone = self.bones[name]
        basis = Quaternion(clip.rotations[name][frame]).to_matrix().to_4x4() if name in clip.rotations else Matrix()
        if name == PREFIX + "Hips":
            basis = Matrix.Translation(clip.hips[frame]) @ basis
        local = self.local_rest(name) @ basis
        return self.matrix(clip, frame, bone.parent.name) @ local if bone.parent else local

    def _aim(self, clip, frame, name, rotation):
        """Поворачивает кость на rotation, заданный в осях арматуры."""
        world = self.matrix(clip, frame, name).to_quaternion()
        clip.rotations[name][frame] = Quaternion(clip.rotations[name][frame]) @ (world.inverted() @ rotation @ world)

    def reach(self, clip, frame, side, target, weight, parts=("Arm", "ForeArm", "Hand")):
        """Ведёт запястье к target двумя костями руки. Локоть остаётся в своей плоскости, кисть сохраняет поворот в пространстве.
        С parts=("UpLeg", "Leg", "Foot") так же ставит стопу."""
        arm, forearm, hand = (f"{PREFIX}{side}{part}" for part in parts)
        shoulder, elbow, wrist = (self.matrix(clip, frame, n).translation for n in (arm, forearm, hand))
        facing = self.matrix(clip, frame, hand).to_quaternion()
        goal = wrist.lerp(Vector(target), weight)
        upper, lower = (elbow - shoulder).length, (wrist - elbow).length
        reach = goal - shoulder
        distance = min(max(reach.length, abs(upper - lower) + 0.01), upper + lower - 0.01)
        along = reach.normalized()
        pole = elbow - shoulder
        pole = (pole - along * pole.dot(along)).normalized()
        cosine = (upper * upper + distance * distance - lower * lower) / (2 * upper * distance)
        new_elbow = shoulder + along * upper * cosine + pole * upper * math.sqrt(max(0.0, 1 - cosine * cosine))
        self._aim(clip, frame, arm, (elbow - shoulder).rotation_difference(new_elbow - shoulder))
        elbow, wrist = (self.matrix(clip, frame, n).translation for n in (forearm, hand))
        self._aim(clip, frame, forearm, (wrist - elbow).rotation_difference(shoulder + along * distance - elbow))
        self._aim(clip, frame, hand, facing @ self.matrix(clip, frame, hand).to_quaternion().inverted())

    def face(self, clip, frame, name, rotation, weight):
        """Доворачивает кость к повороту rotation в осях арматуры."""
        now = self.matrix(clip, frame, name).to_quaternion()
        self._aim(clip, frame, name, now.slerp(rotation, weight) @ now.inverted())


def write(armature, name, clip):
    """Клип → действие на своей дорожке NLA: так его видно в редакторе и так его забирает экспорт glTF."""
    action = bpy.data.actions.new(name)
    slot = action.slots.new("OBJECT", armature.name)
    bag = action.layers.new("Base").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
    frames = np.arange(clip.length, dtype=np.float32)

    def curves(path, values):
        for index in range(values.shape[1]):
            curve = bag.fcurves.new(path, index=index)
            curve.keyframe_points.add(clip.length)
            curve.keyframe_points.foreach_set("co", np.stack([frames, values[:, index].astype(np.float32)], 1).ravel())
            curve.keyframe_points.foreach_set("interpolation", [1] * clip.length)
            curve.update()

    for bone, q in clip.rotations.items():
        curves(f'pose.bones["{bone}"].rotation_quaternion', q)
    curves(f'pose.bones["{PREFIX}Hips"].location', clip.hips)
    data = armature.animation_data or armature.animation_data_create()
    track = data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 0, action)
    strip.action_slot = slot
    track.mute = True
    return action
