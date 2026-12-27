class_name BloodSplash
extends MeshInstance3D
## Пятно крови на полу. До ранения и без алого канала это просто тушь.

## Просвет до пола и насколько каждое следующее пятно выше прежнего: иначе они мерцают друг на друге, м.
@export var lift: float = 0.012
@export var layer_step: float = 0.0006

## Пятно ложится только на ровный пол: под его краем в четырёх сторонах высота та же с точностью до height_tolerance.
@export var height_tolerance: float = 0.02
## Ближе этого к ступени, краю марша или обрыву пятна нет, даже маленького, м.
@export var edge_margin: float = 0.45


## Ложь — под пятном ступень, уклон или край: класть его здесь нельзя.
func is_floor_flat(space: PhysicsDirectSpaceState3D, point: Vector3, size: float, mask: int) -> bool:
	var reach := maxf(size * 0.5, edge_margin)
	for turn: int in 4:
		var probe := point + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 4.0) * reach
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.4, probe + Vector3.DOWN * 0.4, mask))
		if hit.is_empty() or absf((hit.position as Vector3).y - point.y) > height_tolerance:
			return false
	return true


func lay(point: Vector3, normal: Vector3, size: float, seed_value: float, order: int) -> void:
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	global_basis = Basis(side, normal, side.cross(normal)).rotated(normal, seed_value).scaled_local(Vector3(size, 1.0, size))
	global_position = point + normal * (lift + layer_step * order)
	set_instance_shader_parameter(&"seed", seed_value)
