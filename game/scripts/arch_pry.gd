class_name ArchPry
extends Node3D
## Запертая решётка дренажной арки. Без лома герой только дёргает замок. С ломом из сторожки он пробует её вырвать, но рассечённое плечо не держит: лом срывается и остаётся лежать.
## Выход от этого не меняется: по-прежнему плита и брешь.

signal line_ready(text: String)

@export_group("Замок")
@export var prompt_lock: String = "E — проверить решётку"
@export var lock_line: String = "Замок не поддаётся. Нужно искать другой выход."
@export var lock_shake: float = 0.22
@export_group("Лом")
@export_multiline var fail_line: String = "Плечо не держит… В одиночку не вырвать."
## Насколько поддаётся лом под весом героя, град.
@export var strain_deg: float = 9.0
@export var strain_tremble_deg: float = 0.8
@export var strain_shake: float = 0.05
@export var slip_shake: float = 1.0
## Лом падает и отскакивает от камней, с.
@export var fall_sec: float = 0.42
@export var bounce_sec: float = 0.16
@export var bounce_height: float = 0.07
## Пауза между рывком и словами, с.
@export var line_delay: float = 1.1

var has_failed: bool = false

var _player: PlayerController
var _wounded: WoundedState

@onready var _lock_handle: TapHandle = $LockHandle
@onready var _lock_shape: CollisionShape3D = $LockHandle/Col
@onready var _pry_handle: HoldHandle = $PryHandle
@onready var _pry_shape: CollisionShape3D = $PryHandle/Col
@onready var _crowbar: Node3D = $Crowbar
@onready var _pry_spot: Marker3D = $PrySpot
@onready var _fall_spot: Marker3D = $FallSpot
@onready var _rattle: AudioStreamPlayer3D = $Rattle
@onready var _strain: AudioStreamPlayer3D = $Strain
@onready var _slip: AudioStreamPlayer3D = $Slip
@onready var _pain: AudioStreamPlayer = $Pain


func _ready() -> void:
	_lock_handle.struck.connect(_try_lock)
	_pry_handle.gripped.connect(_grip)
	_pry_handle.strained.connect(_bend)
	_pry_handle.released.connect(_let_go)
	_pry_handle.finished.connect(_fail)
	_crowbar.hide()
	_pry_shape.disabled = true


func setup(player: PlayerController, wounded: WoundedState, is_locked: bool) -> void:
	_player = player
	_wounded = wounded
	_lock_handle.prompt = prompt_lock if is_locked else ""


## Лом в руках: решётку можно не только дёрнуть.
func arm() -> void:
	_lock_shape.set_deferred(&"disabled", true)
	_pry_shape.set_deferred(&"disabled", false)


func _try_lock() -> void:
	_rattle.play()
	_player.add_camera_shake(lock_shake)
	line_ready.emit(lock_line)


func _grip() -> void:
	_crowbar.global_transform = _pry_spot.global_transform
	_crowbar.show()
	_strain.play()


## Лом поворачивается вокруг жала, зажатого у косяка, и дрожит в руках.
func _bend(ratio: float) -> void:
	_wounded.effort = ratio
	_player.add_camera_shake(strain_shake * ratio)
	var tremble := strain_tremble_deg * ratio * sin(ratio * 90.0)
	_crowbar.transform = _pry_spot.transform.rotated_local(Vector3.BACK, deg_to_rad(strain_deg * smoothstep(0.0, 1.0, ratio) + tremble))


func _let_go() -> void:
	if has_failed:
		return
	_strain.stop()
	_crowbar.hide()
	_wounded.effort = 0.0


func _fail() -> void:
	has_failed = true
	_pry_handle.is_done = true
	_strain.stop()
	_slip.play()
	_pain.play()
	_wounded.effort = 0.0
	_wounded.pain = 1.0
	_player.add_camera_shake(slip_shake)
	_pry_shape.set_deferred(&"disabled", true)
	_lock_shape.set_deferred(&"disabled", false)
	var from := _crowbar.transform
	var tween := create_tween()
	tween.tween_method(func(ratio: float) -> void: _crowbar.transform = from.interpolate_with(_fall_spot.transform, ratio), 0.0, 1.0, fall_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_crowbar, "position:y", _fall_spot.position.y + bounce_height, bounce_sec * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_crowbar, "position:y", _fall_spot.position.y, bounce_sec * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(line_ready.emit.bind(fail_line)).set_delay(line_delay)
