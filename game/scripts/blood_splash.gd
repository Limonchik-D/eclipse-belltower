class_name BloodSplash
extends MeshInstance3D
## Пятно крови на полу. До ранения и без алого канала это просто тушь.

## Просвет до пола и насколько каждое следующее пятно выше прежнего: иначе они мерцают друг на друге, м.
@export var lift: float = 0.012
@export var layer_step: float = 0.0006


func lay(point: Vector3, normal: Vector3, size: float, seed_value: float, order: int) -> void:
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	global_basis = Basis(side, normal, side.cross(normal)).rotated(normal, seed_value).scaled_local(Vector3(size, 1.0, size))
	global_position = point + normal * (lift + layer_step * order)
	set_instance_shader_parameter(&"seed", seed_value)
