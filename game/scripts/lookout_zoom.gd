class_name LookoutZoom
extends Marker3D
## Место, с которого герой вглядывается вдаль: угол обзора плавно сужается, пока он стоит здесь и смотрит на цель, и возвращается,
## стоит отойти или отвернуться. Камерой по-прежнему управляет игрок. Прежний угол берётся из камеры.

@export var target: Marker3D
@export var zoomed_fov: float = 42.0
@export var in_sec: float = 0.9
@export var out_sec: float = 0.45
@export_group("Начало")
@export var enter_radius: float = 1.6
@export var enter_angle_deg: float = 20.0
## Столько надо простоять на месте, глядя на цель: мимоходом взгляд не наезжает.
@export var dwell_sec: float = 0.35
@export var still_speed: float = 0.5
@export_group("Конец")
@export var exit_radius: float = 2.2
@export var exit_angle_deg: float = 32.0
@export var exit_sec: float = 0.15

## Ложь — игрок только вглядывается, угол обзора не меняется.
var can_zoom: bool = true
## 0 — обычный угол обзора, 1 — наезд закончен.
var amount: float = 0.0

var _player: PlayerController
var _is_on: bool = false
var _time: float = 0.0
var _tween: Tween


func _ready() -> void:
	set_physics_process(false)


func _exit_tree() -> void:
	if _player != null:
		_player.set_zoom(0.0, zoomed_fov)


func setup(player: PlayerController) -> void:
	_player = player
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var should_turn := _is_away() if _is_on else _is_gazing()
	_time = _time + delta if should_turn else 0.0
	if _time >= (exit_sec if _is_on else dwell_sec):
		_run(not _is_on)


## Сцена кончилась: угол обзора возвращается сразу, пока экран чёрный.
func stop() -> void:
	set_physics_process(false)
	if _tween != null:
		_tween.kill()
	_is_on = false
	_apply(0.0)


## Стоит у места и смотрит на цель дольше dwell_sec.
func is_gazing() -> bool:
	return _is_on


func _run(is_on: bool) -> void:
	_is_on = is_on
	_time = 0.0
	if is_on and not can_zoom:
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply, amount, 1.0 if is_on else 0.0, in_sec if is_on else out_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _apply(value: float) -> void:
	amount = value
	_player.set_zoom(value, zoomed_fov)


func _is_gazing() -> bool:
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	return _get_distance() <= enter_radius and _get_angle() <= enter_angle_deg and speed <= still_speed and not _player.is_reading


func _is_away() -> bool:
	return _get_distance() > exit_radius or _get_angle() > exit_angle_deg or _player.is_reading


func _get_distance() -> float:
	var offset := _player.global_position - global_position
	return Vector2(offset.x, offset.z).length()


func _get_angle() -> float:
	var camera := _player.camera
	return rad_to_deg((-camera.global_basis.z).angle_to(target.global_position - camera.global_position))
