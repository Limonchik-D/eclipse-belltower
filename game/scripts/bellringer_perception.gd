class_name BellringerPerception
extends Node3D
## Глаза и уши Звонаря. Узел стоит внутри капюшона: его место — точка глаз на оси тела, его -Z — направление взгляда.
## Решений не принимает: сообщает только факт обнаружения и точку.

## Услышан шум. Точка — где он прозвучал, радиус — насколько он громкий.
signal noise_heard(noise_position: Vector3, radius: float)
## Вне конуса обзора замечен свет открытого фонаря: вплотную с любой стороны или сбоку, краем глаза. Точка — где стоит игрок.
signal glow_noticed(glow_position: Vector3)

## Полный угол обзора. За его пределами игрок не виден ни с каким фонарём.
@export_range(10.0, 360.0) var view_angle_deg: float = 120.0
## Дальность, на которой виден игрок с открытым фонарём.
@export var lantern_sight_range: float = 19.5
## Дальность, на которой виден игрок с закрытым фонарём.
@export var dark_sight_range: float = 2.05
## Вплотную Звонарь чувствует игрока с любой стороны, даже спиной.
@export var contact_range: float = 1.6
## Ближе этого расстояния Звонарь замечает свет открытого фонаря вокруг себя с любой стороны,
## если между ними нет колонны или стены. Не обнаружение: он идёт проверить.
@export var lantern_glow_range: float = 4.5
## Полный угол бокового зрения: краем глаза виден только открытый фонарь. Тоже не обнаружение — Звонарь оборачивается проверить.
@export_range(10.0, 360.0) var peripheral_lantern_angle_deg: float = 170.0
## Дальность, на которой открытый фонарь замечен боковым зрением.
@export var peripheral_lantern_range: float = 9.5
## Сколько секунд подряд свет должен быть заметен рядом или сбоку, чтобы Звонарь отреагировал. Потом проверка повторяется с тем же шагом.
@export var glow_notice_delay: float = 0.25
## Сколько секунд подряд надо видеть игрока, чтобы его заметить.
@export var notice_delay: float = 0.14
## Сколько секунд после потери взгляда игрок ещё считается обнаруженным.
@export var sight_memory: float = 0.5
## Что закрывает обзор. Мебель ниже глаз Звонаря и не мешает.
@export_flags_3d_physics var sight_blockers: int = 1

var is_player_detected: bool = false
## Где игрока видели в последний раз.
var last_seen_position: Vector3

var _player: PlayerController
var _seen_time: float = 0.0
var _lost_time: float = 0.0
var _glow_time: float = 0.0


func set_player(player: PlayerController) -> void:
	_player = player


func reset() -> void:
	is_player_detected = false
	_seen_time = 0.0
	_lost_time = 0.0
	_glow_time = 0.0


## Вызывает Звонарь каждый физический кадр.
func update(delta: float) -> void:
	if _sees_player():
		last_seen_position = _player.global_position
		_lost_time = 0.0
		_seen_time += delta
		if _seen_time >= notice_delay:
			is_player_detected = true
	else:
		_seen_time = 0.0
		_lost_time += delta
		if _lost_time > sight_memory:
			is_player_detected = false
	_update_glow(delta)


## Вспышка освещает весь неф: фонарь и дальность не важны, спасает только укрытие или спина Звонаря.
func on_lightning_flash() -> void:
	if _is_player_perceptible() and _is_within_angle(view_angle_deg) and has_line_of_sight():
		last_seen_position = _player.global_position
		_lost_time = 0.0
		is_player_detected = true


func hear_noise(noise_position: Vector3, radius: float) -> void:
	if _distance_to(noise_position) <= radius:
		noise_heard.emit(noise_position, radius)


## Свет за спиной и сбоку проверяется, только пока игрок не обнаружен: увиденного Звонарь и так преследует.
func _update_glow(delta: float) -> void:
	if is_player_detected or not _is_glow_noticeable():
		_glow_time = 0.0
		return
	_glow_time += delta
	if _glow_time >= glow_notice_delay:
		_glow_time = 0.0
		glow_noticed.emit(_player.global_position)


func _is_glow_noticeable() -> bool:
	if not _is_player_perceptible() or not _player.lantern_open:
		return false
	var distance := _distance_to(_player.global_position)
	var is_beside := distance <= peripheral_lantern_range and _is_within_angle(peripheral_lantern_angle_deg)
	return (distance <= lantern_glow_range or is_beside) and has_line_of_sight()


## В сценах игрока не ищут, а отладочная невидимость прячет его от глаз Звонаря. Шум он слышит и тогда.
func _is_player_perceptible() -> bool:
	return _player.controls_enabled and not ChapterManager.is_player_ghost


func _sees_player() -> bool:
	if not _is_player_perceptible():
		return false
	var distance := _distance_to(_player.global_position)
	if distance <= contact_range:
		return has_line_of_sight()
	var sight_range := lantern_sight_range if _player.lantern_open else dark_sight_range
	return distance <= sight_range and _is_within_angle(view_angle_deg) and has_line_of_sight()


## Игрок внутри сектора с таким полным углом вокруг направления взгляда.
func _is_within_angle(full_angle_deg: float) -> bool:
	var gaze := -global_basis.z
	gaze.y = 0.0
	return rad_to_deg(gaze.angle_to(_flat_offset(_player.global_position))) <= full_angle_deg * 0.5


## Достаточно одного открытого луча: к голове или к корпусу.
func has_line_of_sight() -> bool:
	var space := get_world_3d().direct_space_state
	for point: Marker3D in _player.sight_points:
		var query := PhysicsRayQueryParameters3D.create(global_position, point.global_position, sight_blockers)
		if space.intersect_ray(query).is_empty():
			return true
	return false


## Расстояние от ступней до ступней вместе с высотой: между этажами 11.6 м камня.
func _distance_to(target: Vector3) -> float:
	return (owner as Node3D).global_position.distance_to(target)


func _flat_offset(target: Vector3) -> Vector3:
	return Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
