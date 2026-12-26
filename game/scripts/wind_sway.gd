class_name WindSway
extends Node3D
## Груз или верёвка на ветру: узел стоит в точке подвеса и покачивается вокруг неё. Поворот из сцены — середина размаха.

## Размах вокруг X и вокруг Z, град.
@export var sway_deg: Vector2 = Vector2(1.6, 1.1)
## Период, с. Вокруг Z он длиннее в phase_ratio раз, чтобы качание не было механическим.
@export var period: float = 5.2
@export var phase_ratio: float = 1.37
@export var phase: float = 0.0

var _time: float = 0.0

@onready var _rest: Vector3 = rotation


func _process(delta: float) -> void:
	_time += delta
	var turn := TAU * (_time / period + phase)
	rotation.x = _rest.x + deg_to_rad(sway_deg.x) * sin(turn)
	rotation.z = _rest.z + deg_to_rad(sway_deg.y) * sin(turn / phase_ratio)
