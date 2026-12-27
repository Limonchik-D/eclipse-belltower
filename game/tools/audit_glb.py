"""Проверка моделей по одной: вывернутые грани и открытые края. Щели на стыках модулей ищет audit_act4_seams.gd.

Офлайн-инструмент, в рантайм не входит. Запуск из корня репозитория в фоне:
    blender --background --factory-startup --python game/tools/audit_glb.py
    blender --background --factory-startup --python game/tools/audit_glb.py -- act3_*.glb
Без маски проверяются act4_*.glb. Ошибка — грань, повёрнутая против соседних, или замкнутое тело, вывернутое наизнанку: код выхода 1.
Открытые края только считаются: модули стен нарочно односторонние, а видит ли игрок изнанку, решает проверка сцены.
"""
import sys
from pathlib import Path

import bmesh
import bpy

ROOT = Path(__file__).resolve().parents[2]
WELD = 1e-4          # импорт glTF расщепляет вершины на острых рёбрах, м
MASK = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["act4_*.glb"]


def islands(bm):
    left = set(bm.faces)
    while left:
        stack = [left.pop()]
        island = list(stack)
        while stack:
            for edge in stack.pop().edges:
                for face in edge.link_faces:
                    if face in left:
                        left.remove(face)
                        stack.append(face)
                        island.append(face)
        yield island


def volume(faces):
    return sum(f.verts[0].co.dot(f.verts[i].co.cross(f.verts[i + 1].co)) for f in faces for i in range(1, len(f.verts) - 1)) / 6


def check(obj):
    """Вывернутые грани: их число и пример места. Открытые края: число и длина."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    flipped, where = 0, None
    for edge in bm.edges:
        # У двух соседних граней общий край проходится навстречу
        if len(edge.link_loops) == 2 and edge.link_loops[0].vert == edge.link_loops[1].vert:
            flipped, where = flipped + 1, where or (edge.verts[0].co + edge.verts[1].co) / 2
    for island in islands(bm):
        closed = all(len(e.link_faces) == 2 for f in island for e in f.edges)
        if closed and volume(island) < -1e-9:
            flipped, where = flipped + len(island), where or island[0].calc_center_median()
    border = [e for e in bm.edges if len(e.link_faces) == 1]
    result = flipped, where and tuple(round(c, 2) for c in where), len(border), sum(e.calc_length() for e in border)
    bm.free()
    return result


def main():
    paths = sorted({p for mask in MASK for p in (ROOT / "game/assets/models").glob(mask)})
    failed = 0
    for path in paths:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(path))
        for obj in bpy.context.scene.objects:
            if obj.type != "MESH" or "colonly" in obj.name:
                continue
            flipped, where, count, length = check(obj)
            failed += flipped > 0
            print("%s  %s/%s  вывернуто %d%s, открытых краёв %d (%.1f м)" % ("ОШИБКА" if flipped else "ОК    ", path.stem, obj.name, flipped, " у %s" % (where,) if flipped else "", count, length))
    print("ИТОГ  моделей %d, мешей с вывернутыми гранями %d" % (len(paths), failed))
    sys.exit(1 if failed else 0)


main()
