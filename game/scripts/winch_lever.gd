class_name WinchLever
extends StaticBody3D
## Лебёдка решётки. Храповик сорван: без клина барабан срывается назад. С клином рычаг поднимает решётку.

signal lever_pulled
## Рывок без клина: барабан провернулся и сорвался. Решётка дёргается вместе с ним.
signal slipped
## Игрок взялся за рычаг в полной темноте, без фонаря.
signal touched_in_dark

@export var prompt_idle: String = "{interact} — потянуть рычаг"
## После первого срыва, пока клина нет.
@export var prompt_no_pin: String = "Нужен железный клин для лебёдки"
@export var prompt_with_pin: String = "{interact} — вставить клин и поднять решётку"
@export_group("Рычаг, градусы")
@export var lever_rest_deg: float = -32.0
@export var lever_slip_deg: float = 6.0
@export var lever_pulled_deg: float = 42.0
@export_group("Время, секунды")
@export var pull_duration: float = 0.72
## Рычаг идёт вниз, пока храповик не сорвётся. Срыв совпадает с ударом в записи WinchSlip.
@export var slip_duration: float = 0.3
@export var slip_return_duration: float = 0.35
@export var pin_insert_duration: float = 0.4
## Пауза между вставленным клином и рывком рычага.
@export var pin_settle_time: float = 0.35

var is_pulled: bool = false
var has_pin: bool = false
var has_slipped: bool = false
## Фонаря у героя ещё нет.
var is_dark: bool = false

var _tween: Tween

@onready var _lever_sfx: AudioStreamPlayer3D = $LeverSfx
@onready var _slip_sfx: AudioStreamPlayer3D = $SlipSfx
@onready var _pin_sfx: AudioStreamPlayer3D = $PinSfx
@onready var _lever_pivot: Node3D = $WinchModel.find_child("LeverPivot", true, false)
@onready var _drum: Node3D = $WinchModel/WinchRoot/Drum
## Клин на своём месте в храповике. Виден, когда вставлен.
@onready var _pin: Node3D = $Pin
## Откуда рука заводит клин.
@onready var _pin_start: Marker3D = $PinStart


func _ready() -> void:
	_lever_pivot.rotation.x = deg_to_rad(lever_rest_deg)
	_pin.hide()


func get_interact_prompt() -> String:
	if is_pulled:
		return ""
	if has_pin:
		return prompt_with_pin
	return prompt_no_pin if has_slipped else prompt_idle


func interact() -> void:
	if is_pulled:
		return
	if is_dark:
		touched_in_dark.emit()
	elif has_pin:
		_repair_and_pull()
	elif not has_slipped:
		_slip()


## Повернуть барабан на угол от исходного положения, рад.
func turn_drum(angle: float) -> void:
	_drum.rotation.x = angle


func _slip() -> void:
	has_slipped = true
	_slip_sfx.play()
	slipped.emit()
	_tween = create_tween()
	_tween.tween_property(_lever_pivot, "rotation:x", deg_to_rad(lever_slip_deg), slip_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_lever_pivot, "rotation:x", deg_to_rad(lever_rest_deg), slip_return_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _repair_and_pull() -> void:
	is_pulled = true
	if _tween != null:
		_tween.kill()
	var seat := _pin.transform
	_pin.transform = _pin_start.transform
	_pin.show()
	_tween = create_tween()
	_tween.tween_property(_pin, "transform", seat, pin_insert_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_pin_sfx.play)
	_tween.tween_interval(pin_settle_time)
	_tween.tween_callback(_lever_sfx.play)
	_tween.tween_callback(lever_pulled.emit)
	_tween.tween_property(_lever_pivot, "rotation:x", deg_to_rad(lever_pulled_deg), pull_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
