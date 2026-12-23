"""Колокол под сводом нефа: полая юбка с балкой и отдельный язык, два файла .glb.

Офлайн-инструмент, в рантайм не входит, Blender не нужен: тела вращения пишутся в glTF напрямую. Нужен numpy.
Запуск из любой папки: python game/tools/build_bell.py

Оси glTF и Godot совпадают: Y вверх, балка вдоль X, колокол качается вокруг X.
- cathedral_bell.glb: начало координат на оси качания, в центре балки;
- cathedral_bell_clapper.glb: начало координат на оси языка, язык висит вниз.
Оба меша с материалом CathedralBell: в импорте он заменяется на mat_iron.tres.
Скрипт печатает угол, при котором шар языка касается юбки изнутри: его ставят в contact_angle_deg колокола.
"""
import json
import math
import struct
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets" / "models"
SEGMENTS = 32
MATERIAL = "CathedralBell"

# Профиль юбки (радиус, высота): снаружи от макушки к губе, затем изнутри обратно к оси
BELL_OUTER = [
    (0.00, -0.24), (0.36, -0.24), (0.36, -0.34), (0.56, -0.36), (0.66, -0.46), (0.69, -0.62), (0.70, -0.85),
    (0.73, -1.10), (0.79, -1.35), (0.89, -1.60), (1.03, -1.83), (1.20, -2.03), (1.36, -2.20), (1.47, -2.31),
    (1.50, -2.38), (1.40, -2.42),
]
BELL_INNER = [
    (1.32, -2.36), (1.26, -2.24), (1.14, -2.10), (0.99, -1.92), (0.86, -1.70), (0.76, -1.45), (0.69, -1.18),
    (0.65, -0.92), (0.62, -0.70), (0.58, -0.55), (0.48, -0.47), (0.00, -0.45),
]
HEADSTOCK_SIZE = (3.4, 0.48, 0.55)

# Ось языка под макушкой, внутри юбки. Профиль языка: ушко, стержень, шар, хвостовик
CLAPPER_PIVOT_Y = -0.50
CLAPPER = [
    (0.00, 0.05), (0.09, 0.05), (0.09, -0.10), (0.06, -0.14), (0.06, -1.50), (0.12, -1.60), (0.19, -1.68),
    (0.22, -1.80), (0.19, -1.92), (0.12, -2.00), (0.08, -2.08), (0.08, -2.20), (0.00, -2.22),
]
BALL_CENTER_Y = -1.80
BALL_RADIUS = 0.22


def lathe(profile: list[tuple[float, float]]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Тело вращения вокруг Y. Каждый отрезок профиля — свой поясок: гладко по кругу, с гранью на изломе профиля."""
    positions, normals, indices = [], [], []
    angles = np.linspace(0.0, 2.0 * math.pi, SEGMENTS + 1)
    for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
        dr, dy = r1 - r0, y1 - y0
        length = math.hypot(dr, dy)
        nr, ny = -dy / length, dr / length
        base = len(positions)
        for a in angles:
            c, s = math.cos(a), math.sin(a)
            positions += [(r0 * c, y0, r0 * s), (r1 * c, y1, r1 * s)]
            normals += [(nr * c, ny, nr * s)] * 2
        for k in range(SEGMENTS):
            a0, b0, a1, b1 = base + 2 * k, base + 2 * k + 1, base + 2 * k + 2, base + 2 * k + 3
            indices += [(a0, b0, b1), (a0, b1, a1)]
    return orient(np.array(positions), np.array(normals), indices)


def box(size: tuple[float, float, float]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    half = np.array(size) / 2.0
    positions, normals, indices = [], [], []
    for axis in range(3):
        for sign in (-1.0, 1.0):
            n = np.zeros(3)
            n[axis] = sign
            u, v = [i for i in range(3) if i != axis]
            base = len(positions)
            for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = n * half
                p[u], p[v] = du * half[u], dv * half[v]
                positions.append(tuple(p))
                normals.append(tuple(n))
            indices += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
    return orient(np.array(positions), np.array(normals), indices)


def orient(positions: np.ndarray, normals: np.ndarray, triangles: list) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Обход треугольника против часовой стрелки со стороны нормали, как требует glTF. Вырожденные у оси отбрасываются."""
    result = []
    for a, b, c in triangles:
        face = np.cross(positions[b] - positions[a], positions[c] - positions[a])
        if np.linalg.norm(face) < 1e-9:
            continue
        result.append((a, b, c) if np.dot(face, normals[a]) > 0.0 else (a, c, b))
    return positions, normals, np.array(result)


def merge(*parts):
    positions, normals, indices, offset = [], [], [], 0
    for p, n, i in parts:
        positions.append(p)
        normals.append(n)
        indices.append(i + offset)
        offset += len(p)
    return np.vstack(positions), np.vstack(normals), np.vstack(indices)


def write_glb(name: str, node_name: str, mesh) -> None:
    positions, normals, indices = (np.asarray(x) for x in mesh)
    pos = positions.astype(np.float32).tobytes()
    nrm = normals.astype(np.float32).tobytes()
    idx = indices.astype(np.uint32).ravel().tobytes()
    binary = pos + nrm + idx
    doc = {
        "asset": {"version": "2.0", "generator": "eclipse-belltower build_bell.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": node_name, "mesh": 0}],
        "meshes": [{"name": node_name, "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1}, "indices": 2, "material": 0}]}],
        "materials": [{"name": MATERIAL, "pbrMetallicRoughness": {
            "baseColorFactor": [0.36, 0.36, 0.38, 1.0], "metallicFactor": 0.7, "roughnessFactor": 0.5}}],
        "buffers": [{"byteLength": len(binary)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": len(pos), "target": 34962},
            {"buffer": 0, "byteOffset": len(pos), "byteLength": len(nrm), "target": 34962},
            {"buffer": 0, "byteOffset": len(pos) + len(nrm), "byteLength": len(idx), "target": 34963},
        ],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(positions), "type": "VEC3",
             "min": positions.min(0).tolist(), "max": positions.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": len(normals), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5125, "count": indices.size, "type": "SCALAR"},
        ],
    }
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    binary += b"\0" * (-len(binary) % 4)
    chunks = struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(binary), 0x004E4942) + binary
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / name).write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + len(chunks)) + chunks)
    print(f"{name}  {len(indices)} треугольников")


def inner_radius(y: float) -> float:
    """Радиус внутренней стенки юбки на высоте y, по профилю."""
    points = sorted(BELL_INNER, key=lambda p: p[1])
    for (r0, y0), (r1, y1) in zip(points, points[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return points[0][0]


def contact_angle_deg() -> float:
    """Наименьший угол языка относительно колокола, при котором шар задевает внутреннюю стенку."""
    length = -BALL_CENTER_Y
    for tenth in range(0, 900):
        angle = math.radians(tenth / 10.0)
        x = length * math.sin(angle)
        y = CLAPPER_PIVOT_Y - length * math.cos(angle)
        if x + BALL_RADIUS >= inner_radius(y):
            return tenth / 10.0
    raise ValueError("шар языка не достаёт до юбки")


if __name__ == "__main__":
    write_glb("cathedral_bell.glb", "CathedralBell", merge(lathe(BELL_OUTER + BELL_INNER), box(HEADSTOCK_SIZE)))
    write_glb("cathedral_bell_clapper.glb", "CathedralBellClapper", lathe(CLAPPER))
    print(f"Ось языка: y = {CLAPPER_PIVOT_Y}. Шар касается юбки при {contact_angle_deg():.1f}°")
