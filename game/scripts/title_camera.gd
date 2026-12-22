class_name TitleCamera
extends Camera3D
## Камера титульного экрана: медленно покачивается, пока открыт титул.

var _time: float = 0.0

@onready var _base_position: Vector3 = position
@onready var _key_light: Light3D = $TitleKeyLight


func _ready() -> void:
	set_process(false)


func activate() -> void:
	_key_light.visible = true
	make_current()
	set_process(true)


func deactivate() -> void:
	_key_light.visible = false
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	position.x = _base_position.x + sin(_time * 0.28) * 0.35
	position.y = _base_position.y + sin(_time * 0.41) * 0.10
