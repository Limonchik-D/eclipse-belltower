class_name RoofDoor
extends StaticBody3D
## Дверь со звонницы на свинцовую крышу. До обрушения колокола заперта; в отладочном запуске открывается для осмотра.

signal touched(line: String)

@export var prompt_locked: String = "E — толкнуть дверь"
@export var line_locked: String = "Заперто. За дверью воет крыша."
@export var prompt_open: String = "E — выйти на крышу"
## Полотно уходит наружу и ложится вдоль парапета.
@export var open_angle_deg: float = 95.0
@export var open_duration: float = 1.4

var is_unlocked: bool = false
var is_open: bool = false

@onready var _leaf: Node3D = $Leaf
@onready var _closed_yaw: float = _leaf.rotation.y
@onready var _shape: CollisionShape3D = $Col
@onready var _open_sfx: AudioStreamPlayer3D = $OpenSfx
@onready var _jam_sfx: AudioStreamPlayer3D = $JamSfx


func get_interact_prompt() -> String:
	if is_open:
		return ""
	return prompt_open if is_unlocked else prompt_locked


func interact() -> void:
	if is_open:
		return
	if not is_unlocked:
		_jam_sfx.play()
		touched.emit(line_locked)
		return
	is_open = true
	_open_sfx.play()
	var tween := create_tween()
	tween.tween_property(_leaf, "rotation:y", _closed_yaw + deg_to_rad(open_angle_deg), open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_callback(_shape.set_disabled.bind(true)).set_delay(open_duration * 0.5)
