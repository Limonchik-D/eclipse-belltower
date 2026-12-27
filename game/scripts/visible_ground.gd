class_name VisibleGround
extends RefCounted
## Высота земли, которую видит игрок. Коллизия под ней сглажена и в колее расходится с картинкой на 10 см: кровь и плита по ней висели бы в воздухе.

var _solid: Array[TriangleMesh] = []
var _water: Array[TriangleMesh] = []
var _to_local: Transform3D


## ground — корень модели земли, water_name — меш луж: на них ничего не кладём.
func _init(ground: Node3D, water_name: StringName) -> void:
	_to_local = ground.global_transform.affine_inverse()
	for part: MeshInstance3D in ground.find_children("*", "MeshInstance3D", true, false):
		(_water if part.name == water_name else _solid).append(part.mesh.generate_triangle_mesh())


## Высота под точкой. NAN — земли здесь нет.
func get_height(at: Vector3) -> float:
	return _get_top(_solid, at)


func is_water(at: Vector3) -> bool:
	var water := _get_top(_water, at)
	return not is_nan(water) and water > get_height(at)


func _get_top(meshes: Array[TriangleMesh], at: Vector3) -> float:
	var top := NAN
	for mesh: TriangleMesh in meshes:
		var hit := mesh.intersect_segment(_to_local * (at + Vector3.UP * 3.0), _to_local * (at + Vector3.DOWN * 3.0))
		if not hit.is_empty():
			var height := (_to_local.affine_inverse() * (hit.position as Vector3)).y
			top = height if is_nan(top) else maxf(top, height)
	return top
