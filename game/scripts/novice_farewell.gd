class_name NoviceFarewell
extends Node3D
## Выход 3А: Послушник вырвал решётку, ушёл первым и приколол к стене у арки лоскут холста с углём. Свой фонарь он унёс.
## Реплика героя звучит один раз: после записки или, если её не прочли, когда он уходит под арку.

signal thought_ready(text: String)

@export_multiline var thought: String = "Он всё-таки вырвал решётку… Оставил проход открытым. Спасибо тебе."
## Тишина между закрытой запиской и репликой, с.
@export var pause_sec: float = 0.9
## Записку пропустили: реплика звучит, когда герой поравнялся с PassSpot, м.
@export var pass_distance: float = 0.8

var is_said: bool = false

var _player: PlayerController

@onready var note: Engraving = $Note
@onready var _pass_spot: Marker3D = $PassSpot


func _ready() -> void:
	set_physics_process(false)
	note.reading_changed.connect(_on_reading_changed)


func setup(player: PlayerController) -> void:
	_player = player
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if not _player.is_reading and _player.global_position.distance_to(_pass_spot.global_position) <= pass_distance:
		_say(0.0)


func _on_reading_changed(is_reading: bool) -> void:
	if not is_reading:
		_say(pause_sec)


func _say(delay: float) -> void:
	if is_said:
		return
	is_said = true
	set_physics_process(false)
	create_tween().tween_callback(thought_ready.emit.bind(thought)).set_delay(delay)
