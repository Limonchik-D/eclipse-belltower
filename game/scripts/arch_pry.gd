class_name ArchPry
extends Node3D
## Запертая решётка дренажной арки. Без лома герой только дёргает замок. С ломом из сторожки он пробует её вырвать, но рассечённое плечо не держит: лом срывается и остаётся лежать.
## Выход от этого не меняется: по-прежнему плита и брешь.

signal line_ready(text: String)
## Срыв: на пару секунд камеру ведёт сцена.
signal scene_started
signal scene_ended
## Лома в руках больше нет.
signal crowbar_lost
## Сюда падает капля из раны.
signal bled(point: Vector3)

@export_group("Замок")
@export var prompt_lock: String = "{interact} — проверить решётку"
@export var lock_line: String = "Замок не поддаётся. Нужно искать другой выход."
@export var lock_shake: float = 0.22
@export_group("Лом")
@export_multiline var fail_line: String = "Плечо не держит… В одиночку не вырвать."
## Насколько поддаётся лом под весом героя, град.
@export var strain_deg: float = 9.0
@export var strain_tremble_deg: float = 0.8
@export var strain_shake: float = 0.028
## Герой наваливается на лом: на сколько метров взгляд уходит вперёд и как кренится, град.
@export var lean_forward: float = 0.30
@export var lean_roll_deg: float = 2.5
## Ближе этого к решётке взгляд не подходит, м.
@export var lean_gap: float = 0.32
@export_group("Срыв")
@export var slip_shake: float = 1.0
## Рывок: на сколько метров взгляд отбрасывает назад, крен к раненому плечу и наклон вниз, за ломом, град.
@export var recoil_back: float = 0.34
@export var recoil_roll_deg: float = -13.0
@export var recoil_pitch_deg: float = -32.0
## Рывок назад, миг боли и возвращение, с.
@export var recoil_sec: float = 0.13
@export var recoil_hold_sec: float = 0.35
@export var recover_sec: float = 0.85
## Лом падает и отскакивает от камней, с.
@export var fall_sec: float = 0.42
@export var bounce_sec: float = 0.16
@export var bounce_height: float = 0.07
## Пауза между рывком и словами, с.
@export var line_delay: float = 0.65

var has_failed: bool = false

var _player: PlayerController
var _wounded: WoundedState
var _lean: float = 0.0
var _head_tween: Tween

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
@onready var _blood_spots: Array[Node] = $BloodSpots.get_children()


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
	_kill_head_tween()
	# Вплотную к решётке наклоняться уже некуда: луч взгляда должен остаться снаружи
	_lean = clampf(-to_local(_player.camera.global_position).x - lean_gap, 0.0, lean_forward)


## Лом поворачивается вокруг жала, зажатого у косяка, и дрожит в руках. Герой наваливается на него всем весом.
func _bend(ratio: float) -> void:
	_wounded.effort = ratio
	_player.add_camera_shake(strain_shake * ratio)
	var weight := smoothstep(0.0, 1.0, ratio)
	_player.head.position.z = -_lean * weight
	_player.head.rotation.z = deg_to_rad(lean_roll_deg) * weight
	var tremble := strain_tremble_deg * ratio * sin(ratio * 90.0)
	_crowbar.transform = _pry_spot.transform.rotated_local(Vector3.BACK, deg_to_rad(strain_deg * weight + tremble))


func _let_go() -> void:
	if has_failed:
		return
	_strain.stop()
	_crowbar.hide()
	_wounded.effort = 0.0
	_kill_head_tween()
	_head_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_head_tween.tween_property(_player.head, "position:z", 0.0, 0.3)
	_head_tween.tween_property(_player.head, "rotation:z", 0.0, 0.3)


func _fail() -> void:
	has_failed = true
	_pry_handle.is_done = true
	_strain.stop()
	_slip.play()
	_pain.play()
	_wounded.effort = 0.0
	_wounded.pain = 1.0
	crowbar_lost.emit()
	for spot: Marker3D in _blood_spots:
		bled.emit(spot.global_position)
	_throw_back()
	_pry_shape.set_deferred(&"disabled", true)
	_lock_shape.set_deferred(&"disabled", false)
	var from := _crowbar.transform
	var tween := create_tween()
	tween.tween_method(func(ratio: float) -> void: _crowbar.transform = from.interpolate_with(_fall_spot.transform, ratio), 0.0, 1.0, fall_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_crowbar, "position:y", _fall_spot.position.y + bounce_height, bounce_sec * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_crowbar, "position:y", _fall_spot.position.y, bounce_sec * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(line_ready.emit.bind(fail_line)).set_delay(line_delay)


## Плечо отказало: взгляд отбрасывает назад и кренит к ране, потом герой медленно выпрямляется.
func _throw_back() -> void:
	_kill_head_tween()
	scene_started.emit()
	_player.add_camera_shake(slip_shake)
	var head := _player.head
	var pitch := head.rotation.x
	_head_tween = create_tween()
	_head_tween.tween_method(_pose_head.bind(Vector3(head.position.z, pitch, head.rotation.z), Vector3(recoil_back, deg_to_rad(recoil_pitch_deg), deg_to_rad(recoil_roll_deg))), 0.0, 1.0, recoil_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_head_tween.tween_interval(recoil_hold_sec)
	_head_tween.tween_method(_pose_head.bind(Vector3(recoil_back, deg_to_rad(recoil_pitch_deg), deg_to_rad(recoil_roll_deg)), Vector3(0.0, pitch, 0.0)), 0.0, 1.0, recover_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_head_tween.tween_callback(scene_ended.emit)


## Поза головы: x — вперёд-назад, y — наклон взгляда, z — крен.
func _pose_head(ratio: float, from: Vector3, to: Vector3) -> void:
	var pose := from.lerp(to, ratio)
	_player.head.position.z = pose.x
	_player.set_head_pose(_player.head.position.y, pose.y, 0.0)
	_player.head.rotation.z = pose.z


func _kill_head_tween() -> void:
	if _head_tween != null:
		_head_tween.kill()
