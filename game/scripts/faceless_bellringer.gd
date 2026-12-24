class_name FacelessBellringer
extends CharacterBody3D

signal player_caught
signal state_changed(new_state: int)

enum AIState { INACTIVE, PATROL, CHASE, INVESTIGATE, SEARCH }

## Какую позу показывает модель. На шум Звонарь идёт походкой патруля, только быстрее: темп задаёт скорость.
const VISUAL_STATES: Dictionary[AIState, BellringerVisual.State] = {
	AIState.INACTIVE: BellringerVisual.State.IDLE,
	AIState.PATROL: BellringerVisual.State.PATROL,
	AIState.CHASE: BellringerVisual.State.CHASE,
	AIState.INVESTIGATE: BellringerVisual.State.PATROL,
	AIState.SEARCH: BellringerVisual.State.SEARCH,
}

@export_group("Скорости")
@export var patrol_speed: float = 1.9
@export var investigate_speed: float = 2.5
@export var chase_speed: float = 3.6
@export var turn_speed: float = 5.4
@export var gravity: float = 16.0
@export_group("Поимка")
@export var catch_distance: float = 1.35
## Насколько игрок может быть выше или ниже, чтобы его можно было схватить.
@export var catch_height: float = 2.2
@export_group("Поиск")
## Время на дорогу к шуму считается от длины пути, до другого этажа идти от 40 до 114 м. Это запас сверх него, в секундах.
## Не дошёл — осматривается там, где стоит.
@export var investigate_slack: float = 8.0
## Какую долю скорости Звонарь держит в среднем: на лестницах и поворотах он идёт медленнее.
@export_range(0.1, 1.0) var investigate_pace: float = 0.7
@export var search_duration: float = 3.5
## На сколько градусов в каждую сторону поворачиваются голова и корпус при осмотре.
@export var head_scan_angle_deg: float = 35.0
@export var body_scan_angle_deg: float = 26.0
@export_group("Звук")
## Тревожный удар колокола звучит не чаще одного раза за это время.
@export var alert_cooldown: float = 2.4
## Пауза между звонками колокольчика, от и до.
@export var chime_interval_calm: Vector2 = Vector2(5.5, 8.5)
@export var chime_interval_alert: Vector2 = Vector2(3.4, 4.8)
## Высота колокольчика при замахе в сцене смерти.
@export var bell_raise_pitch: float = 0.78
@export var step_volume_calm_db: float = -5.5
@export var step_volume_alert_db: float = -2.5
@export_group("Напряжение игрока")
## Ближе этого расстояния напряжение полное.
@export var tension_near_distance: float = 2.5
## На сколько метров дальше напряжение падает до нуля.
@export var tension_falloff: float = 18.0
@export var tension_chase_bonus: float = 0.35
@export var tension_investigate_bonus: float = 0.20
@export var tension_search_bonus: float = 0.10
@export_group("")
## Маршрут патруля по порядку. Одну точку можно указать несколько раз.
@export var patrol_points: Array[Marker3D] = []

## Слот модели. Меняется целиком, ИИ этого не заметит.
@onready var visual: BellringerVisual = $VisualRoot
@onready var footstep_3d: AudioStreamPlayer3D = $FootstepPlayer3D
@onready var chime_3d: AudioStreamPlayer3D = $ChimePlayer3D
@onready var alert_3d: AudioStreamPlayer3D = $AlertPlayer3D
@onready var perception: BellringerPerception = $HeadPivot/Perception
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
## Куда смотрит ИИ. Модель поворачивает голову вслед.
@onready var _head_pivot: Node3D = $HeadPivot
@onready var _kill_light: OmniLight3D = $KillSequenceLight

var ai_state: AIState = AIState.INACTIVE
var last_known_pos: Vector3

var _player: PlayerController
var _rng := RandomNumberGenerator.new()

var _kill_tween: Tween = null
# Яркость света на пике сцены убийства задана на узле KillSequenceLight
var _kill_light_energy: float = 0.0
var _start_transform: Transform3D
var _patrol_idx: int = 0
var _is_nav_ready: bool = false

var _search_timer: float = 0.0
var _search_base_yaw: float = 0.0
var _investigate_time_left: float = 0.0
var _chime_timer: float = 2.4
var _alert_cooldown_left: float = 0.0
var _caught_emitted: bool = false


func _ready() -> void:
	_rng.randomize()
	_start_transform = global_transform
	_kill_light_energy = _kill_light.light_energy
	perception.noise_heard.connect(_on_disturbance)
	perception.glow_noticed.connect(_on_disturbance)
	visual.footstep.connect(_on_visual_footstep)
	set_active(false)


func _exit_tree() -> void:
	AudioManager.clear_threat()


func set_player(player: PlayerController) -> void:
	_player = player
	perception.set_player(player)


func set_active(enabled: bool) -> void:
	visible = enabled
	set_physics_process(enabled)
	if not enabled:
		ai_state = AIState.INACTIVE
		velocity = Vector3.ZERO
		_reset_kill_pose()
		AudioManager.clear_threat()
		return
	reset_patrol()


func _reset_kill_pose() -> void:
	if _kill_tween != null:
		_kill_tween.kill()
	_head_pivot.rotation = Vector3.ZERO
	visual.reset_pose()
	_kill_light.visible = false


## Звонарь встаёт вплотную к игроку, модель играет удар.
func start_kill_strike_animation(target_pos: Vector3, target_yaw: float) -> void:
	_reset_kill_pose()
	visual.play_kill_strike()

	# Свет сцены смерти: Звонаря видно, даже если фонарь закрыт
	_kill_light.visible = true
	_kill_light.light_energy = 0.0
	_kill_tween = create_tween().set_parallel()
	_kill_tween.tween_property(self, "global_position", target_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(self, "rotation:y", target_yaw, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(_kill_light, "light_energy", _kill_light_energy, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_bell_raise_sfx() -> void:
	chime_3d.pitch_scale = bell_raise_pitch
	chime_3d.play()


func reset_patrol() -> void:
	_reset_kill_pose()
	global_transform = _start_transform
	velocity = Vector3.ZERO
	perception.reset()
	last_known_pos = global_position
	_caught_emitted = false
	_alert_cooldown_left = 0.0
	_chime_timer = 2.0
	_set_state(AIState.PATROL)
	_go_to_patrol_point(0)


func _physics_process(delta: float) -> void:
	if _caught_emitted or not _is_navigation_ready():
		return
	_alert_cooldown_left = maxf(0.0, _alert_cooldown_left - delta)

	var to_player := _player.global_position - global_position
	if _can_catch(to_player):
		_trigger_catch()
		return

	perception.update(delta)
	if perception.is_player_detected:
		last_known_pos = perception.last_seen_position
		_start_chase()
	elif ai_state == AIState.CHASE:
		_start_investigation(last_known_pos)

	var speed := 0.0
	match ai_state:
		AIState.PATROL:
			if _agent.is_navigation_finished():
				_go_to_patrol_point((_patrol_idx + 1) % patrol_points.size())
			speed = patrol_speed
		AIState.CHASE:
			_agent.target_position = last_known_pos
			speed = chase_speed
		AIState.INVESTIGATE:
			_investigate_time_left -= delta
			if _agent.is_navigation_finished() or _investigate_time_left <= 0.0:
				_enter_search()
			else:
				speed = investigate_speed
		AIState.SEARCH:
			_look_around(delta)

	if ai_state != AIState.SEARCH:
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, 1.0 - exp(-6.0 * delta))
	_move_along_path(delta, speed)

	var real_velocity := get_real_velocity()
	var real_speed := Vector2(real_velocity.x, real_velocity.z).length()
	visual.head_yaw = _head_pivot.rotation.y
	visual.animate(delta, real_speed, clampf(real_speed / chase_speed, 0.0, 1.2))
	_update_spatial_audio(delta, to_player.length())


## Игрок на расстоянии вытянутой руки, на том же этаже и не за стеной.
func _can_catch(to_player: Vector3) -> bool:
	return (
		_player.controls_enabled
		and Vector2(to_player.x, to_player.z).length() <= catch_distance
		and absf(to_player.y) < catch_height
		and perception.has_line_of_sight()
	)


## Карта навигации собирается не сразу: до этого путь запрашивать нельзя.
func _is_navigation_ready() -> bool:
	if not _is_nav_ready:
		var map := _agent.get_navigation_map()
		_is_nav_ready = (
			NavigationServer3D.map_get_iteration_id(map) > 0
			and NavigationServer3D.map_get_closest_point_owner(map, global_position).is_valid()
		)
	return _is_nav_ready


func _move_along_path(delta: float, speed: float) -> void:
	var direction := Vector3.ZERO
	if speed > 0.0 and not _agent.is_navigation_finished():
		direction = _agent.get_next_path_position() - global_position
		direction.y = 0.0
		direction = direction.normalized()
	elif ai_state == AIState.CHASE:
		_turn_towards(last_known_pos, delta)
	if not direction.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, _yaw_to(direction), 1.0 - exp(-turn_speed * delta))

	var damp := 1.0 - exp(-6.8 * delta)
	velocity.x = lerpf(velocity.x, direction.x * speed, damp)
	velocity.z = lerpf(velocity.z, direction.z * speed, damp)
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()


## Ближе не подойти, например игрок на трифории: Звонарь стоит и смотрит на него.
func _turn_towards(point: Vector3, delta: float) -> void:
	var offset := point - global_position
	if Vector2(offset.x, offset.z).length() > catch_distance:
		rotation.y = lerp_angle(rotation.y, _yaw_to(offset), 1.0 - exp(-turn_speed * delta))


func _yaw_to(offset: Vector3) -> float:
	return atan2(-offset.x, -offset.z)


func _set_state(new_state: AIState) -> void:
	if ai_state == new_state:
		return
	ai_state = new_state
	visual.set_state(VISUAL_STATES[ai_state])
	state_changed.emit(ai_state)


func _start_chase() -> void:
	if ai_state == AIState.CHASE:
		return
	if ai_state != AIState.INVESTIGATE:
		_play_alert_toll()
	_set_state(AIState.CHASE)


func _start_investigation(point: Vector3) -> void:
	last_known_pos = point
	_agent.target_position = point
	# Путь пересчитывается, только когда у агента спросят следующую точку
	_agent.get_next_path_position()
	_investigate_time_left = investigate_slack + _agent.get_path_length() / (investigate_speed * investigate_pace)
	_set_state(AIState.INVESTIGATE)


## Шум или свет фонаря рядом: Звонарь идёт к этой точке и по пути разворачивается к ней.
func _on_disturbance(point: Vector3) -> void:
	# В погоне Звонарь верит глазам, а не слуху
	if ai_state == AIState.INACTIVE or ai_state == AIState.CHASE or _caught_emitted:
		return
	if ai_state != AIState.INVESTIGATE:
		_play_alert_toll()
	_start_investigation(point)


func _enter_search() -> void:
	_set_state(AIState.SEARCH)
	_search_timer = search_duration
	# Если до шума или света не дойти, Звонарь осматривается в его сторону
	var offset := last_known_pos - global_position
	var is_out_of_reach := Vector2(offset.x, offset.z).length() > catch_distance
	_search_base_yaw = _yaw_to(offset) if is_out_of_reach else rotation.y
	_play_chime()


## Осмотр на месте. Вместе с капюшоном поворачивается и конус обзора.
func _look_around(delta: float) -> void:
	_search_timer -= delta
	if _search_timer <= 0.0:
		_set_state(AIState.PATROL)
		_go_to_patrol_point(_find_nearest_patrol_index())
		return
	var elapsed := search_duration - _search_timer
	var head_yaw := sin(elapsed * 1.85) * deg_to_rad(head_scan_angle_deg)
	var body_yaw := sin(elapsed * 1.15) * deg_to_rad(body_scan_angle_deg)
	rotation.y = lerp_angle(rotation.y, _search_base_yaw + body_yaw, 1.0 - exp(-3.2 * delta))
	_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, head_yaw, 1.0 - exp(-5.0 * delta))


func _go_to_patrol_point(index: int) -> void:
	_patrol_idx = index
	_agent.target_position = patrol_points[index].global_position


func _find_nearest_patrol_index() -> int:
	var nearest := 0
	for i in range(patrol_points.size()):
		if (
			global_position.distance_squared_to(patrol_points[i].global_position)
			< global_position.distance_squared_to(patrol_points[nearest].global_position)
		):
			nearest = i
	return nearest


func _trigger_catch() -> void:
	if _caught_emitted:
		return
	_caught_emitted = true
	velocity = Vector3.ZERO
	player_caught.emit()


func _play_alert_toll() -> void:
	visual.shake_bell()
	if _alert_cooldown_left > 0.0:
		return
	_alert_cooldown_left = alert_cooldown
	alert_3d.play()


func _play_chime() -> void:
	chime_3d.pitch_scale = 1.0
	chime_3d.play()


## Пока ИИ остановлен, клип может доигрывать шаг: он не звучит.
func _on_visual_footstep() -> void:
	if is_physics_processing():
		_play_footstep()


func _play_footstep() -> void:
	# Глухой шаг значит, что игрока закрывает камень: вспышка отсюда его не выдаст
	AudioManager.set_bellringer_behind_stone(not perception.has_line_of_sight())
	footstep_3d.volume_db = step_volume_alert_db if (ai_state == AIState.CHASE or ai_state == AIState.INVESTIGATE) else step_volume_calm_db
	footstep_3d.play()


func _update_spatial_audio(delta: float, dist_to_player: float) -> void:
	# Periodic muffled metallic bell chime / chain rattle so player can track it in darkness
	_chime_timer -= delta
	if _chime_timer <= 0.0:
		_play_chime()
		var is_alerted := ai_state == AIState.CHASE or ai_state == AIState.INVESTIGATE
		var interval := chime_interval_alert if is_alerted else chime_interval_calm
		_chime_timer = _rng.randf_range(interval.x, interval.y)

	if _player.controls_enabled:
		AudioManager.set_threat(dist_to_player, _get_tension(dist_to_player))
	else:
		AudioManager.clear_threat()


## Насколько страшно игроку, от 0 до 1. От этого зависит пульс.
func _get_tension(distance: float) -> float:
	var bonus := 0.0
	match ai_state:
		AIState.CHASE:
			bonus = tension_chase_bonus
		AIState.INVESTIGATE:
			bonus = tension_investigate_bonus
		AIState.SEARCH:
			bonus = tension_search_bonus
	var proximity := clampf(1.0 - (distance - tension_near_distance) / tension_falloff, 0.0, 1.0)
	return clampf(proximity + bonus, 0.0, 1.0)
