class_name LanternPendulum
extends Node3D
## Фонарь на цепи в главном меню: маятник, который толкают и тянут мышью. Начало координат — ось подвеса, качается вокруг Z.
## Мышь сюда передаёт InteractiveMenu: где фонарь на экране, решает GrabZone, поэтому пунктам меню он не мешает.

## Фонарь сильно качнулся или его толкнули. strength — от 0 до 1.
signal creaked(strength: float)

@export_group("Маятник")
@export var gravity: float = 9.8
## Доля скорости, которую маятник теряет за секунду.
@export var damping: float = 0.42
## Дальше этого угла цепь не пускает: фонарь остаётся в кадре и не достаёт до арки.
@export_range(5.0, 60.0) var max_angle_deg: float = 35.0
## За сколько градусов до предела цепь начинает упираться и во сколько раз она там жёстче.
@export var stop_zone_deg: float = 9.0
@export var stop_stiffness: float = 7.0
@export var stop_damping: float = 5.0
@export_group("Сквозняк")
## Слабое покачивание, когда фонарь никто не трогает: размах и два несозвучных периода.
@export var draft_angle_deg: float = 1.1
@export var draft_periods: Vector2 = Vector2(5.3, 8.7)
@export_group("Мышь")
## Насколько послушно фонарь идёт за курсором, пока его держат. Больше — туже цепь.
@export var pull_stiffness: float = 70.0
@export var pull_damping: float = 11.0
## Щелчок: толчок в сторону от точки щелчка, рад/с.
@export var click_impulse: float = 1.7
## Короче этого и почти без движения — щелчок, а не удержание.
@export var click_max_sec: float = 0.22
@export var click_max_shift: float = 0.03
## Взмах с зажатой кнопкой через фонарь: медленнее этого, м/с, он не толкает.
@export var swipe_min_speed: float = 0.6
## Быстрее фонарь не полетит, как ни дёргай мышь, рад/с.
@export var max_speed: float = 3.4
@export_group("Скрип цепи")
## Размах, с которого цепь скрипит в крайней точке, и пауза между звуками.
@export var creak_angle_deg: float = 14.0
@export var creak_speed: float = 1.2
@export var creak_cooldown_sec: float = 1.3

## Отклонение от вертикали, рад. Плюс — вправо от зрителя.
var angle: float = 0.0
var angular_velocity: float = 0.0
var is_held: bool = false

var _time: float = 0.0
var _creak_wait: float = 0.0
var _held_sec: float = 0.0
## Точка в плоскости качания относительно оси: где взяли фонарь, где курсор сейчас и с какой скоростью он идёт по X, м/с.
var _grab_point: Vector2
var _hand_point: Vector2
var _hand_speed: float = 0.0
## Разница углов между курсором и фонарём в миг захвата: фонарь не прыгает к руке.
var _grab_offset: float = 0.0

## От оси до середины фонаря, м.
@onready var arm_length: float = -($Light as Node3D).position.y
@onready var _zone: CollisionShape3D = $GrabZone/Shape


func _process(delta: float) -> void:
	_time += delta
	_creak_wait = maxf(_creak_wait - delta, 0.0)
	# Мелкий шаг: при просевшем FPS маятник не набирает лишнюю энергию
	var steps := ceili(delta / 0.01)
	for i: int in steps:
		_swing(delta / steps)
	if is_held:
		_held_sec += delta
		# Мышь остановилась и событий больше не шлёт: при отпускании инерции от неё не будет
		_hand_speed = lerpf(_hand_speed, 0.0, 1.0 - exp(-12.0 * delta))
	rotation.z = angle


## Попал ли курсор в фонарь.
func is_under(camera: Camera3D, screen_point: Vector2) -> bool:
	var to_zone := _zone.global_transform.affine_inverse()
	var from := to_zone * camera.project_ray_origin(screen_point)
	var way := to_zone.basis * camera.project_ray_normal(screen_point)
	var size := (_zone.shape as BoxShape3D).size
	return AABB(-size * 0.5, size).intersects_ray(from, way) != null


func grab(camera: Camera3D, screen_point: Vector2) -> void:
	is_held = true
	_held_sec = 0.0
	_hand_speed = 0.0
	_hand_point = _to_swing_plane(camera, screen_point)
	_grab_point = _hand_point
	_grab_offset = angle - _get_hand_angle()


## Курсор ведёт фонарь. seconds — сколько прошло с прошлого движения мыши.
func drag(camera: Camera3D, screen_point: Vector2, seconds: float) -> void:
	var point := _to_swing_plane(camera, screen_point)
	_hand_speed = lerpf(_hand_speed, (point.x - _hand_point.x) / maxf(seconds, 0.004), 0.5)
	_hand_point = point


## Отпустили: короткий щелчок толкает фонарь от точки щелчка, удержание оставляет ему скорость руки.
func release() -> void:
	is_held = false
	if _held_sec <= click_max_sec and absf(_hand_point.x - _grab_point.x) <= click_max_shift:
		var middle := sin(angle) * arm_length
		push(click_impulse if _grab_point.x <= middle else -click_impulse)
	else:
		push(_hand_speed / arm_length - angular_velocity)


## Взмах мышью поперёк фонаря, speed — м/с в его плоскости.
func swipe(speed: float) -> void:
	if absf(speed) >= swipe_min_speed:
		push(speed / arm_length)


func push(impulse: float) -> void:
	angular_velocity = clampf(angular_velocity + impulse, -max_speed, max_speed)
	if absf(impulse) >= creak_speed:
		_creak(absf(impulse) / max_speed)


## Скорость курсора в плоскости фонаря, м/с.
func get_hand_speed(camera: Camera3D, from: Vector2, to: Vector2, seconds: float) -> float:
	return (_to_swing_plane(camera, to).x - _to_swing_plane(camera, from).x) / maxf(seconds, 0.004)


func _swing(delta: float) -> void:
	var limit := deg_to_rad(max_angle_deg)
	var force := -gravity / arm_length * sin(angle - _get_draft()) - damping * angular_velocity
	if is_held:
		force += pull_stiffness * (clampf(_get_hand_angle() + _grab_offset, -limit, limit) - angle) - pull_damping * angular_velocity
	# У предела цепь мягко упирается, а не бьётся о стену
	var over := absf(angle) - (limit - deg_to_rad(stop_zone_deg))
	if over > 0.0:
		force -= signf(angle) * stop_stiffness * gravity / arm_length * over
		if angular_velocity * angle > 0.0:
			force -= stop_damping * angular_velocity * over / deg_to_rad(stop_zone_deg)
	var before := angular_velocity
	angular_velocity = clampf(angular_velocity + force * delta, -max_speed, max_speed)
	angle += angular_velocity * delta
	if absf(angle) > limit:
		angle = signf(angle) * limit
		angular_velocity = 0.0
	# Крайняя точка размаха: цепь перегибается и скрипит
	if before * angular_velocity < 0.0 and absf(angle) >= deg_to_rad(creak_angle_deg):
		_creak(absf(angle) / limit * 0.6)


func _get_draft() -> float:
	return deg_to_rad(draft_angle_deg) * (0.6 * sin(TAU * _time / draft_periods.x) + 0.4 * sin(TAU * _time / draft_periods.y + 1.3))


func _get_hand_angle() -> float:
	return asin(clampf(_hand_point.x / arm_length, -1.0, 1.0))


func _to_swing_plane(camera: Camera3D, screen_point: Vector2) -> Vector2:
	var from := camera.project_ray_origin(screen_point)
	var way := camera.project_ray_normal(screen_point)
	var hit: Variant = Plane(Vector3.BACK, global_position.z).intersects_ray(from, way)
	return Vector2(hit.x - global_position.x, hit.y - global_position.y) if hit is Vector3 else _hand_point


func _creak(strength: float) -> void:
	if _creak_wait > 0.0:
		return
	_creak_wait = creak_cooldown_sec
	creaked.emit(clampf(strength, 0.0, 1.0))
