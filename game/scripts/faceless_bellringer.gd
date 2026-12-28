class_name FacelessBellringer
extends CharacterBody3D

signal player_caught
signal state_changed(new_state: int)
## Осада: предупредительные удары прозвучали, через siege_warning_sec он войдёт.
signal siege_warned

enum AIState { INACTIVE, PATROL, CHASE, INVESTIGATE, SEARCH, SIEGE, ERRAND }

## Какую позу показывает модель. На шум Звонарь идёт походкой патруля, только быстрее: темп задаёт скорость.
const VISUAL_STATES: Dictionary[AIState, BellringerVisual.State] = {
	AIState.INACTIVE: BellringerVisual.State.IDLE,
	AIState.PATROL: BellringerVisual.State.PATROL,
	AIState.CHASE: BellringerVisual.State.CHASE,
	AIState.INVESTIGATE: BellringerVisual.State.PATROL,
	AIState.SEARCH: BellringerVisual.State.SEARCH,
	AIState.SIEGE: BellringerVisual.State.PATROL,
	AIState.ERRAND: BellringerVisual.State.CHASE,
}

@export_group("Скорости")
@export var patrol_speed: float = 1.9
@export var investigate_speed: float = 2.5
@export var chase_speed: float = 3.6
## Бегом на громкий шум с другого этажа: пока не сойдёт с лестницы. Если игрок в той же башне — обычный шаг расследования.
@export var cross_floor_rush_speed: float = 3.6
## Обратно в неф, когда игрок спустился.
@export var return_speed: float = 2.5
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
@export_group("Этажи")
## Полы этажей снизу вверх. Всё, что между ними, — лестница.
@export var floor_heights: Array[float] = [2.55, 14.15]
## Ближе этого к полу он ещё на этаже, а не на лестнице.
@export var floor_margin: float = 0.6
## Выше этого игрок считается поднявшимся, ниже следующего — спустившимся. Разрыв нужен, чтобы обход не дёргался на лестнице.
@export var upstairs_height: float = 12.0
@export var downstairs_height: float = 5.0
## Сколько секунд игрок наверху, прежде чем обход пойдёт и туда: в первый раз и потом.
@export var upper_patrol_grace_sec: float = 18.0
@export var upper_patrol_regrace_sec: float = 6.0
## Дольше этого на винтовой лестнице не отсидеться: верхний обход начнётся и без подъёма до конца.
@export var stair_linger_sec: float = 30.0
## Шум не тише этого радиуса заставляет бежать на другой этаж.
@export var rush_noise_radius: float = 40.0
## Обход не заводит его в башню, где игрок, но не дольше этого: пересидеть на лестнице нельзя.
@export var stair_avoid_max_sec: float = 20.0
## Ближе этого по горизонтали игрок и путь — в одной башне.
@export var stair_shaft_width: float = 6.5
@export_group("Осада")
## Сколько секунд между предупредительным звоном у двери и входом.
@export var siege_warning_sec: float = 3.0
@export var siege_toll_gap: float = 0.6
@export_group("Звук")
## Тревожный удар колокола звучит не чаще одного раза за это время.
@export var alert_cooldown: float = 2.4
## Пауза между звонками колокольчика, от и до.
@export var chime_interval_calm: Vector2 = Vector2(5.5, 8.5)
@export var chime_interval_alert: Vector2 = Vector2(3.4, 4.8)
## Не ближе этого до лестницы он звонит: снизу ниже, сверху выше. На самой лестнице звонит чаще.
@export var stair_chime_distance: float = 5.0
@export var stair_chime_pitch: Vector2 = Vector2(0.85, 1.15)
@export var stair_chime_interval: float = 3.0
## Высота колокольчика при замахе в сцене смерти.
@export var bell_raise_pitch: float = 0.78
## Насколько громче и на сколько метров слышен колокольчик, который предупреждает о его приходе издалека.
@export var afar_chime_boost_db: float = 4.0
@export var afar_chime_distance: float = 70.0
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
## Обход, пока игрок наверху. Чередует эмпоры и неф, чтобы первый этаж не пустел. Башню выбирает сам путь: ближнюю.
@export var upper_patrol_points: Array[Marker3D] = []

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
## Игрок заперся там, куда Звонарь идёт осадой. Пока это так, увиденное не сбивает его с осады.
var is_player_besieged: bool = false
## Он всё время знает, где игрок, и гонится за ним. Включает схватка на звоннице.
var is_relentless: bool = false
## Поимка смертельна. Пока выключено, он может пройти сквозь игрока и не тронуть.
var can_catch: bool = true

var _player: PlayerController
var _rng := RandomNumberGenerator.new()

var _kill_tween: Tween = null
# Яркость света на пике сцены убийства задана на узле KillSequenceLight
var _kill_light_energy: float = 0.0
var _chime_volume_db: float = 0.0
var _chime_distance: float = 0.0
var _solid_layer: int = 0
var _start_transform: Transform3D
var _patrol_idx: int = 0
var _is_nav_ready: bool = false

var _search_timer: float = 0.0
var _search_base_yaw: float = 0.0
var _investigate_time_left: float = 0.0
var _chime_timer: float = 2.4
var _alert_cooldown_left: float = 0.0
var _caught_emitted: bool = false
var _route: Array[Marker3D] = []
var _is_rushing: bool = false
var _time_upstairs: float = 0.0
var _time_on_stairs: float = 0.0
var _upper_grace: float = 0.0
var _stair_avoid_left: float = 0.0
var _is_stair_chimed: bool = false
var _siege_exit: Vector3
## Меньше нуля, пока он идёт к двери.
var _siege_warning_left: float = 0.0
var _errand_speed: float = 0.0
## На кого смотреть, пока он стоит с поручением.
var _errand_target: Node3D


func _ready() -> void:
	_rng.randomize()
	_start_transform = global_transform
	_kill_light_energy = _kill_light.light_energy
	_chime_volume_db = chime_3d.volume_db
	_chime_distance = chime_3d.max_distance
	_solid_layer = collision_layer
	perception.noise_heard.connect(_on_disturbance)
	perception.glow_noticed.connect(_on_disturbance.bind(0.0))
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
	# О невидимого Звонаря нельзя удариться
	collision_layer = _solid_layer if enabled else 0
	if not enabled:
		ai_state = AIState.INACTIVE
		velocity = Vector3.ZERO
		_reset_kill_pose()
		AudioManager.clear_threat()
		return
	reset_patrol()


## Выйти в обход из другого места, а не со своего обычного старта.
func emerge_at(point: Transform3D) -> void:
	set_active(true)
	global_transform = point
	reset_physics_interpolation()
	last_known_pos = global_position
	_go_to_patrol_point(_find_nearest_patrol_index())


## Звонаря ещё нет в зале, но его колокольчик уже слышен из точки.
func chime_from_afar(point: Vector3) -> void:
	global_position = point
	reset_physics_interpolation()
	chime_3d.volume_db = _chime_volume_db + afar_chime_boost_db
	chime_3d.max_distance = afar_chime_distance
	_play_chime()


## Видно ли из eyes Звонаря, стоящего в точке: голову или корпус.
func is_place_visible_from(point: Vector3, eyes: Vector3) -> bool:
	for height: float in [_head_pivot.position.y, _head_pivot.position.y * 0.5]:
		var query := PhysicsRayQueryParameters3D.create(eyes, point + Vector3.UP * height, perception.sight_blockers)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false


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
	# Между шагами физики Звонаря сглаживает движок, поэтому и двигать его можно только в них
	_kill_tween = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_kill_tween.tween_property(self, "global_position", target_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(self, "rotation:y", target_yaw, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(_kill_light, "light_energy", _kill_light_energy, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_bell_raise_sfx() -> void:
	chime_3d.pitch_scale = bell_raise_pitch
	chime_3d.play()


func reset_patrol() -> void:
	_reset_kill_pose()
	chime_3d.volume_db = _chime_volume_db
	chime_3d.max_distance = _chime_distance
	global_transform = _start_transform
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	perception.reset()
	last_known_pos = global_position
	_caught_emitted = false
	_alert_cooldown_left = 0.0
	_chime_timer = 2.0
	_route = patrol_points
	_time_upstairs = 0.0
	_time_on_stairs = 0.0
	_upper_grace = upper_patrol_grace_sec
	_stair_avoid_left = stair_avoid_max_sec
	is_player_besieged = false
	is_relentless = false
	can_catch = true
	_set_state(AIState.PATROL)
	_go_to_patrol_point(0)


## Идёт к двери, дважды бьёт в колокол, ждёт и проходит насквозь до exit. Туда он попадёт, только если за время ожидания откроют навигацию.
func start_siege(door: Vector3, exit: Vector3) -> void:
	_siege_exit = exit
	_siege_warning_left = -1.0
	_agent.target_position = door
	_set_state(AIState.SIEGE)


## Идёт к точке и ни на что не отвлекается: ни на игрока, ни на шум. Скорость 0 — стоит на месте и смотрит на target.
func start_errand(point: Vector3, speed: float, target: Node3D = null) -> void:
	_errand_speed = speed
	_errand_target = target
	_agent.target_position = point
	_set_state(AIState.ERRAND)


func is_errand_done() -> bool:
	return ai_state == AIState.ERRAND and _agent.is_navigation_finished()


## Поручение снято: дальше он снова сам решает, что делать.
func end_errand() -> void:
	perception.reset()
	_start_investigation(_player.global_position)


## Мешает читать: в погоне — на любом расстоянии, ближе touch_distance — даже из-за преграды, ближе sight_distance — если видит игрока.
func is_disturbing(sight_distance: float, touch_distance: float) -> bool:
	if ai_state == AIState.INACTIVE:
		return false
	var distance := global_position.distance_to(_player.global_position)
	return ai_state == AIState.CHASE or distance < touch_distance or (distance < sight_distance and perception.has_line_of_sight())


## Ищет или преследует, то есть не просто обходит собор.
func is_alarmed() -> bool:
	return ai_state in [AIState.CHASE, AIState.INVESTIGATE, AIState.SEARCH]


## Тревожный удар колокола без остальной реакции.
func toll() -> void:
	visual.shake_bell()
	alert_3d.play()


func _physics_process(delta: float) -> void:
	if _caught_emitted or not _is_navigation_ready():
		return
	_alert_cooldown_left = maxf(0.0, _alert_cooldown_left - delta)

	var to_player := _player.global_position - global_position
	if _can_catch(to_player):
		_trigger_catch()
		return

	perception.update(delta)
	if ai_state == AIState.ERRAND:
		pass
	elif is_relentless:
		last_known_pos = _player.global_position
		_start_chase()
	elif perception.is_player_detected and not (ai_state == AIState.SIEGE and is_player_besieged):
		last_known_pos = perception.last_seen_position
		_start_chase()
	elif ai_state == AIState.CHASE:
		_start_investigation(last_known_pos)
	_update_route(delta)

	var speed := 0.0
	match ai_state:
		AIState.PATROL:
			if _agent.is_navigation_finished():
				_go_to_patrol_point((_patrol_idx + 1) % _route.size())
			if not _is_stair_occupied(delta) or _skip_to_same_floor():
				speed = return_speed if _route == patrol_points and global_position.y > downstairs_height else patrol_speed
		AIState.CHASE:
			_agent.target_position = last_known_pos
			speed = chase_speed
		AIState.INVESTIGATE:
			_investigate_time_left -= delta
			if _agent.is_navigation_finished() or _investigate_time_left <= 0.0:
				_enter_search()
			else:
				speed = _get_investigate_speed()
		AIState.SEARCH:
			_look_around(delta)
		AIState.SIEGE:
			speed = _advance_siege(delta)
		AIState.ERRAND:
			speed = _errand_speed
			if _errand_target != null:
				_turn_towards(_errand_target.global_position, delta)

	if ai_state != AIState.SEARCH:
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, 0.0, 1.0 - exp(-6.0 * delta))
	_move_along_path(delta, speed)

	var real_velocity := get_real_velocity()
	var real_speed := Vector2(real_velocity.x, real_velocity.z).length()
	visual.head_yaw = _head_pivot.rotation.y
	visual.animate(delta, real_speed, clampf(real_speed / chase_speed, 0.0, 1.2))
	_chime_before_stairs()
	_update_spatial_audio(delta, to_player.length())


## Игрок на расстоянии вытянутой руки, на том же этаже и не за стеной.
func _can_catch(to_player: Vector3) -> bool:
	return (
		can_catch
		and _player.controls_enabled
		and not ChapterManager.is_player_ghost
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
	_is_rushing = false
	_agent.target_position = point
	# Путь пересчитывается, только когда у агента спросят следующую точку
	_agent.get_next_path_position()
	_investigate_time_left = investigate_slack + _agent.get_path_length() / (investigate_speed * investigate_pace)
	_set_state(AIState.INVESTIGATE)


## Шум или свет фонаря рядом: Звонарь идёт к этой точке и по пути разворачивается к ней.
func _on_disturbance(point: Vector3, radius: float) -> void:
	# В погоне Звонарь верит глазам, а не слуху, а от осады его не отвлечь
	if ai_state in [AIState.INACTIVE, AIState.CHASE, AIState.SIEGE, AIState.ERRAND] or _caught_emitted:
		return
	if ai_state != AIState.INVESTIGATE:
		_play_alert_toll()
	_start_investigation(point)
	_is_rushing = radius >= rush_noise_radius and absf(point.y - global_position.y) > catch_height


func _get_investigate_speed() -> float:
	if _is_rushing and absf(last_known_pos.y - global_position.y) < catch_height:
		_is_rushing = false
	var is_player_ahead := _is_on_stairs(_player.global_position.y) and _flat_distance(_player.global_position, global_position) < stair_shaft_width
	return cross_floor_rush_speed if _is_rushing and not is_player_ahead else investigate_speed


## Скорость на этом шаге осады.
func _advance_siege(delta: float) -> float:
	if _siege_warning_left < 0.0:
		if not _agent.is_navigation_finished():
			return investigate_speed
		_siege_warning_left = siege_warning_sec
		toll()
		create_tween().tween_callback(toll).set_delay(siege_toll_gap)
		siege_warned.emit()
	_turn_towards(_siege_exit, delta)
	_siege_warning_left -= delta
	if _siege_warning_left <= 0.0:
		_start_investigation(_siege_exit)
	return 0.0


func _enter_search() -> void:
	_set_state(AIState.SEARCH)
	_search_timer = search_duration
	# Если до шума или света не дойти, Звонарь осматривается в его сторону
	var offset := last_known_pos - global_position
	var is_out_of_reach := _flat_distance(last_known_pos, global_position) > catch_distance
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
	_agent.target_position = _route[index].global_position


func _find_nearest_patrol_index() -> int:
	var nearest := 0
	for i in range(_route.size()):
		if (
			global_position.distance_squared_to(_route[i].global_position)
			< global_position.distance_squared_to(_route[nearest].global_position)
		):
			nearest = i
	return nearest


## Игрок наверху дольше форы — обход идёт и по эмпорам, спустился — сразу обратно в неф. Тревогу смена маршрута не прерывает.
func _update_route(delta: float) -> void:
	var height := _player.global_position.y
	if height <= downstairs_height:
		_time_upstairs = 0.0
		_time_on_stairs = 0.0
		if _route != patrol_points:
			_upper_grace = upper_patrol_regrace_sec
			_switch_route(patrol_points)
		return
	if height >= upstairs_height:
		_time_upstairs += delta
		_time_on_stairs = 0.0
	else:
		_time_on_stairs += delta
	var is_due := _time_upstairs >= _upper_grace or _time_on_stairs >= stair_linger_sec
	if _route == patrol_points and is_due and not upper_patrol_points.is_empty():
		_switch_route(upper_patrol_points)


func _switch_route(route: Array[Marker3D]) -> void:
	_route = route
	if ai_state != AIState.PATROL:
		return
	var index := _find_nearest_patrol_index()
	if route == upper_patrol_points and global_position.y < upstairs_height:
		index = _find_upper_entry()
	_go_to_patrol_point(index)


## Верхняя точка, до которой ближе всего идти: с неё он и начинает, поднимаясь по ближней башне.
func _find_upper_entry() -> int:
	var best := 0
	var best_length := INF
	for i: int in _route.size():
		var point := _route[i].global_position
		if point.y < upstairs_height:
			continue
		var length := get_path_length_to(point)
		if length < best_length:
			best = i
			best_length = length
	return best


## Сколько метров ему идти до точки, считая лестницы.
func get_path_length_to(point: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(_agent.get_navigation_map(), global_position, point, true)
	var length := 0.0
	for i: int in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return length


func _is_on_stairs(height: float) -> bool:
	if height < floor_heights[0] or height > floor_heights[-1]:
		return false
	return floor_heights.all(func(level: float) -> bool: return absf(height - level) > floor_margin)


## Обход ведёт в башню, где сейчас игрок. Разминуться на винтовой лестнице негде, поэтому какое-то время он туда не идёт.
func _is_stair_occupied(delta: float) -> bool:
	if not _is_on_stairs(_player.global_position.y):
		_stair_avoid_left = stair_avoid_max_sec
		return false
	_stair_avoid_left -= delta
	if _stair_avoid_left <= 0.0 or _is_on_stairs(global_position.y):
		return false
	for point: Vector3 in _agent.get_current_navigation_path():
		if _is_on_stairs(point.y) and _flat_distance(point, _player.global_position) < stair_shaft_width:
			return true
	return false


## Следующая точка маршрута на этом же этаже. Нет такой — он ждёт на месте.
func _skip_to_same_floor() -> bool:
	for step: int in range(1, _route.size()):
		var index := (_patrol_idx + step) % _route.size()
		if absf(_route[index].global_position.y - global_position.y) < catch_height:
			_go_to_patrol_point(index)
			return true
	return false


func _trigger_catch() -> void:
	if _caught_emitted:
		return
	_caught_emitted = true
	velocity = Vector3.ZERO
	player_caught.emit()


func _play_alert_toll() -> void:
	if _alert_cooldown_left > 0.0:
		visual.shake_bell()
		return
	_alert_cooldown_left = alert_cooldown
	toll()


func _play_chime(pitch: float = 1.0) -> void:
	chime_3d.pitch_scale = pitch
	chime_3d.play()


## Перед каждой лестницей колокольчик звучит обязательно: игрок в башне успевает понять, с какой стороны он идёт.
func _chime_before_stairs() -> void:
	if ai_state == AIState.CHASE or _is_on_stairs(global_position.y):
		return
	if not _are_stairs_ahead():
		_is_stair_chimed = false
	elif not _is_stair_chimed:
		_is_stair_chimed = true
		_play_chime(stair_chime_pitch.x if global_position.y < downstairs_height else stair_chime_pitch.y)
		_chime_timer = stair_chime_interval


func _are_stairs_ahead() -> bool:
	if _agent.is_navigation_finished():
		return false
	var path := _agent.get_current_navigation_path()
	var from := global_position
	var distance := 0.0
	for i: int in range(_agent.get_current_navigation_path_index(), path.size()):
		distance += from.distance_to(path[i])
		from = path[i]
		if distance > stair_chime_distance:
			return false
		if _is_on_stairs(path[i].y):
			return true
	return false


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Пока ИИ остановлен, клип может доигрывать шаг: он не звучит.
func _on_visual_footstep() -> void:
	if is_physics_processing():
		_play_footstep()


func _play_footstep() -> void:
	# Глухой шаг значит, что игрока закрывает камень: вспышка отсюда его не выдаст
	AudioManager.set_bellringer_behind_stone(not perception.has_line_of_sight())
	footstep_3d.volume_db = step_volume_alert_db if ai_state in [AIState.CHASE, AIState.INVESTIGATE, AIState.SIEGE] else step_volume_calm_db
	footstep_3d.play()


func _update_spatial_audio(delta: float, dist_to_player: float) -> void:
	# Periodic muffled metallic bell chime / chain rattle so player can track it in darkness
	_chime_timer -= delta
	if _chime_timer <= 0.0:
		_play_chime()
		var is_alerted := ai_state in [AIState.CHASE, AIState.INVESTIGATE, AIState.SIEGE]
		var interval := chime_interval_alert if is_alerted else chime_interval_calm
		_chime_timer = stair_chime_interval if _is_on_stairs(global_position.y) else _rng.randf_range(interval.x, interval.y)

	update_threat(dist_to_player)


## Пульс и дыхание игрока. На настиле звонницы Звонаря ведёт схватка, она зовёт это сама.
func update_threat(distance: float) -> void:
	if _player.controls_enabled:
		AudioManager.set_threat(distance, _get_tension(distance))
	else:
		AudioManager.clear_threat()


## Насколько страшно игроку, от 0 до 1. От этого зависит пульс.
func _get_tension(distance: float) -> float:
	var bonus := 0.0
	match ai_state:
		AIState.CHASE:
			bonus = tension_chase_bonus
		AIState.INVESTIGATE, AIState.SIEGE:
			bonus = tension_investigate_bonus
		AIState.SEARCH:
			bonus = tension_search_bonus
	var proximity := clampf(1.0 - (distance - tension_near_distance) / tension_falloff, 0.0, 1.0)
	return clampf(proximity + bonus, 0.0, 1.0)
