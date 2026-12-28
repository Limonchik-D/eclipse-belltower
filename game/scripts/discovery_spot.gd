class_name DiscoverySpot
extends Marker3D
## Находка без подсказки: игрок подошёл к ней и посмотрел на неё. Ось Z метки смотрит туда, откуда находку видно.

signal found

@export var max_distance: float = 3.0
## Насколько находка может быть в стороне от центра взгляда.
@export var max_angle_deg: float = 25.0
## Столько надо смотреть: мимолётный взгляд не считается.
@export var dwell_sec: float = 0.4

var _time: float = 0.0


func _physics_process(delta: float) -> void:
	_time = _time + delta if _is_looked_at() else 0.0
	if _time >= dwell_sec:
		set_physics_process(false)
		found.emit()


func _is_looked_at() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return false
	var to_spot := global_position - camera.global_position
	return (
		to_spot.length() <= max_distance
		and to_spot.dot(global_basis.z) < 0.0
		and rad_to_deg(to_spot.angle_to(-camera.global_basis.z)) <= max_angle_deg
	)
