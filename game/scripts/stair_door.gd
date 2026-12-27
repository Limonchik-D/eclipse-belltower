class_name StairDoor
extends StaticBody3D
## Дверь между актами. В прежнем акте её открывает игрок, в новом она закрывается у него за спиной. Крипта → неф, неф → Средокрестие.

## Игрок потянул створки.
signal opening

enum ViewSide { STAIRS, NAVE }

## Дверь можно открыть: есть подсказка, а за створками слышен ветер.
@export var is_openable: bool = true
@export var prompt: String = "{interact} — открыть дверь"
## С какой стороны на дверь смотрит игрок. Накладки другой стороны не рисуются: из акта их не видно.
@export var seen_from: ViewSide = ViewSide.STAIRS
@export_group("Створки")
## Насколько створки приоткрываются, град. Дальше взгляд упёрся бы в пустоту за дверью.
@export_range(0.0, 15.0) var ajar_angle_deg: float = 13.5
@export var open_duration: float = 1.5
@export var close_duration: float = 0.35
@export_group("Ветер за дверью")
## На сколько громче ветер, когда створки приоткрыты.
@export var wind_boost_db: float = 9.0

var _is_opening: bool = false
var _tween: Tween

@onready var _model: Node3D = $Model
@onready var _leaf_left: Node3D = $Model/LeafLeft
@onready var _leaf_right: Node3D = $Model/LeafRight
@onready var _close_sfx: AudioStreamPlayer3D = $CloseSfx
@onready var _wind_sfx: AudioStreamPlayer3D = $WindSfx
@onready var _wind_volume_db: float = _wind_sfx.volume_db


func _ready() -> void:
	var hidden_side := "Nave" if seen_from == ViewSide.STAIRS else "Stairs"
	for part: String in ["Portal", "LeafLeft", "LeafRight"]:
		(_model.get_node("%s/%s%s" % [part, part, hidden_side]) as Node3D).hide()
	if is_openable:
		_wind_sfx.play()


func get_interact_prompt() -> String:
	return prompt if is_openable and not _is_opening else ""


func interact() -> void:
	if not is_openable or _is_opening:
		return
	_is_opening = true
	# Скрип — общее событие, а не узел двери: он длиннее затемнения и должен пережить смену сцены
	AudioManager.play(&"StairDoorOpen")
	_restart_tween()
	_tween.tween_method(_set_angle, 0.0, ajar_angle_deg, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_wind_sfx, "volume_db", _wind_volume_db + wind_boost_db, open_duration)
	opening.emit()


## Захлопнуть приоткрытые створки. После этого дверь Акта I снова можно открыть.
func close() -> void:
	_is_opening = false
	_close_sfx.play()
	_restart_tween()
	_tween.tween_method(_set_angle, ajar_angle_deg, 0.0, close_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_wind_sfx, "volume_db", _wind_volume_db, close_duration)


## Створки уходят от лестницы в сторону нефа (-Z).
func _set_angle(degrees: float) -> void:
	_leaf_left.rotation.y = deg_to_rad(degrees)
	_leaf_right.rotation.y = -deg_to_rad(degrees)


func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
