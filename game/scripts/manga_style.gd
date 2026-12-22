class_name MangaStyle
extends RefCounted
## Смена материала во время игры (например, погасшая руна).
## Исходные материалы назначаются в .tscn и в настройках импорта .glb, а не отсюда.


static func apply_material_recursive(root: Node, mat: Material) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = mat
	for child: Node in root.get_children():
		apply_material_recursive(child, mat)
