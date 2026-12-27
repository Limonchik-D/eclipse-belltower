class_name DragSlab
extends AnimatableBody3D
## Обломок надгробной плиты: раненый тащит его к бреши рывками. E — взяться, ещё раз E — отпустить, в любой момент и куда бы он ни смотрел.
## Плита едет за игроком как прицеп, поэтому застрять ей не в чем: зона волочения свободна от могил, дальше неё она не идёт.

signal gripped
signal let_go
## Плита у бреши, и игрок решил её поставить.
signal place_requested

@export_group("Подсказки")
@export var prompt_grip: String = "{interact} — взяться за плиту"
@export var prompt_release: String = "{interact} — отпустить плиту"
@export var prompt_place: String = "{interact} — подставить плиту"
@export_group("Рывки")
## Рывок и передышка: секунды и скорость, м/с. В среднем около 0.95.
@export var pull_sec: float = 1.1
@export var pull_speed: float = 1.22
@export var rest_sec: float = 0.45
@export var rest_speed: float = 0.3
## К концу пути передышки длиннее.
@export var rest_sec_tired: float = 0.6
## Обратно, от себя, плита почти не идёт.
@export var push_speed: float = 0.4
@export var speed_response: float = 7.0
@export_group("Срыв")
## Один раз на этой доле пути плита вязнет на столько секунд.
@export_range(0.0, 1.0) var slip_ratio: float = 0.6
@export var slip_sec: float = 0.8
@export var slip_shake: float = 0.32
@export var slip_pain: float = 0.45
@export_group("Хват")
## От ног игрока до середины плиты, м. Меньше 1.35 плита войдёт в игрока.
@export var reach: float = 1.4
@export var grip_sec: float = 0.4
@export var lantern_drop: float = 0.16
## Плита доворачивается за игроком: радиан на метр пути.
@export var turn_per_metre: float = 1.7
## Пока край сползает с камня на землю, плита проходит столько метров.
@export var settle_distance: float = 0.45
## Ближе этого до места установки плиту можно ставить, м.
@export var place_radius: float = 2.2
@export_group("Звук")
@export var scrape_db: float = -5.0
@export var scrape_response: float = 9.0

var is_held: bool = false
var is_placed: bool = false
## Плита ни к чему: арка открыта.
var is_useless: bool = false
## Усилие от 0 до 1: рывок тяжелее передышки.
var strain: float = 0.0
## Сколько плита уже проехала, м.
var dragged: float = 0.0

var _player: PlayerController
var _wounded: WoundedState
var _ground: VisibleGround
var _zone: AABB
var _place: Vector3
var _full_way: float = 1.0
var _beat: float = 0.0
var _slip_left: float = 0.0
var _has_slipped: bool = false
var _is_reaching: bool = false
var _settled: float = 0.0
var _start: Transform3D
## Плита едет к игроку тем концом, за который он взялся.
var _facing: float = 1.0
var _yaw: float = 0.0

@onready var _length: float = ((($Col as CollisionShape3D).shape) as BoxShape3D).size.x
@onready var _shape: CollisionShape3D = $Col
@onready var _grip_shape: CollisionShape3D = $GripZone/Col
@onready var _scrape: AudioStreamPlayer3D = $Scrape


func _ready() -> void:
	set_physics_process(false)


## zone — ящик, внутри которого может ездить середина плиты. place — место у бреши.
func setup(player: PlayerController, wounded: WoundedState, ground: VisibleGround, zone: CollisionShape3D, place: Vector3) -> void:
	_player = player
	_wounded = wounded
	_ground = ground
	var size := (zone.shape as BoxShape3D).size
	_zone = AABB(zone.global_position - size * 0.5, size)
	_place = place
	_start = global_transform
	_full_way = maxf(_get_way_left(), 0.01)
	_yaw = _get_yaw(global_basis.x)


func get_interact_prompt() -> String:
	if is_placed or is_useless:
		return ""
	if not is_held:
		return prompt_grip
	return prompt_place if can_place() else prompt_release


func interact() -> void:
	if is_placed or is_useless:
		return
	if not is_held:
		_grip()
	elif can_place():
		release()
		is_placed = true
		place_requested.emit()
	else:
		release()


func can_place() -> bool:
	return _get_way_left() <= place_radius


## Плита стоит у цоколя: столкновения с ней заменяет отдельный барьер у бреши.
func fix() -> void:
	_shape.disabled = true
	_grip_shape.disabled = true


func release() -> void:
	if not is_held:
		return
	is_held = false
	set_physics_process(false)
	_player.burden = null
	_player.speed_limit = INF
	_player.remove_collision_exception_with(self)
	create_tween().tween_property(_player, "burden_lantern_drop", 0.0, grip_sec)
	_wounded.effort = 0.0
	strain = 0.0
	_scrape.stop()
	let_go.emit()


func _grip() -> void:
	is_held = true
	_is_reaching = true
	_beat = 0.0
	_player.burden = self
	_player.speed_limit = 0.0
	_player.add_collision_exception_with(self)
	create_tween().tween_property(_player, "burden_lantern_drop", lantern_drop, grip_sec)
	_facing = 1.0 if global_basis.x.dot(_player.global_position - global_position) >= 0.0 else -1.0
	_wounded.effort = 0.5
	_scrape.volume_db = -60.0
	_scrape.play()
	gripped.emit()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _player.controls_enabled:
		return
	var rod := global_position - _player.global_position
	rod.y = 0.0
	var toward := rod.normalized()
	# Взялся издалека — сначала подходит к плите, потом тянет
	_is_reaching = _is_reaching and rod.length() > reach + 0.05
	if _is_reaching:
		_player.move_and_collide(toward * minf(rod.length() - reach, delta / grip_sec))
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := _player.global_basis * Vector3(input.x, 0.0, input.y)
	var is_pulling := input.length() > 0.1
	var is_pushing := wish.dot(toward) > 0.3
	_player.speed_limit = lerpf(_player.speed_limit, _get_speed(delta, is_pulling, is_pushing), 1.0 - exp(-speed_response * delta))
	var moved := _follow(toward, rod.length(), is_pushing, delta)
	var speed := moved / delta
	strain = lerpf(strain, clampf(speed / pull_speed, 0.0, 1.0), 1.0 - exp(-scrape_response * delta))
	_wounded.effort = lerpf(0.5, 1.0, maxf(strain, _get_progress()))
	_scrape.volume_db = scrape_db + linear_to_db(maxf(strain, 0.001))


## Рывок, передышка, рывок. На полпути плита один раз вязнет.
func _get_speed(delta: float, is_pulling: bool, is_pushing: bool) -> float:
	if _slip_left > 0.0:
		_slip_left -= delta
		return 0.0
	if not is_pulling:
		_beat = 0.0
		return pull_speed
	if is_pushing:
		return push_speed
	if not _has_slipped and _get_progress() >= slip_ratio:
		_has_slipped = true
		_slip_left = slip_sec
		_beat = 0.0
		_player.add_camera_shake(slip_shake)
		_wounded.pain = maxf(_wounded.pain, slip_pain)
		return 0.0
	_beat += delta
	var pause := lerpf(rest_sec, rest_sec_tired, _get_progress())
	return pull_speed if fmod(_beat, pull_sec + pause) < pull_sec else rest_speed


## Середина плиты держится в reach от игрока. Возвращает, сколько она прошла.
func _follow(toward: Vector3, distance: float, is_pushing: bool, delta: float) -> float:
	var from := global_position
	var to := from
	if distance > reach or (is_pushing and distance < reach):
		to = _player.global_position + toward * reach
	to = Vector3(clampf(to.x, _zone.position.x, _zone.end.x), from.y, clampf(to.z, _zone.position.z, _zone.end.z))
	var step := Vector2(to.x - from.x, to.z - from.z).length()
	dragged += step
	# Дальше зоны плита не идёт, и игрок с ней: она вязнет в дёрне
	var excess := Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() - reach
	if excess > 0.02:
		_player.move_and_collide(toward * minf(excess, (_player.speed_limit + 1.0) * delta))
	if step > 0.0:
		_yaw = rotate_toward(_yaw, _get_yaw(-toward * _facing), step * turn_per_metre)
		_settled = minf(_settled + step / settle_distance, 1.0)
	global_transform = _get_pose(to)
	return step


## Плита лежит на видимой земле двумя концами. В начале пути один конец ещё сползает с камня.
func _get_pose(at: Vector3) -> Transform3D:
	var along := Vector3.RIGHT.rotated(Vector3.UP, _yaw)
	var head := _on_ground(at + along * _length * 0.42)
	var foot := _on_ground(at - along * _length * 0.42)
	var axis := (head - foot).normalized()
	var across := axis.cross(Vector3.UP).normalized()
	var flat := Transform3D(Basis(axis, across.cross(axis), across), (head + foot) * 0.5)
	if _settled >= 1.0:
		return flat
	var tilt := asin(clampf(_start.basis.x.y, -1.0, 1.0))
	var lifted := Transform3D(flat.basis * Basis(Vector3.BACK, tilt), flat.origin)
	lifted.origin.y = maxf(lifted.origin.y, _start.origin.y)
	return lifted.interpolate_with(flat, smoothstep(0.0, 1.0, _settled))


func _on_ground(at: Vector3) -> Vector3:
	var height := _ground.get_height(at)
	return Vector3(at.x, global_position.y if is_nan(height) else height, at.z)


func _get_yaw(axis: Vector3) -> float:
	return atan2(-axis.z, axis.x)


func _get_way_left() -> float:
	return Vector2(global_position.x - _place.x, global_position.z - _place.z).length()


func _get_progress() -> float:
	return clampf(1.0 - (_get_way_left() - place_radius) / maxf(_full_way - place_radius, 0.01), 0.0, 1.0)
