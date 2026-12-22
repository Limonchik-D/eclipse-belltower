class_name FacelessBellringer
extends CharacterBody3D

signal player_caught
signal state_changed(new_state: int)

enum AIState { INACTIVE, PATROL, CHASE, INVESTIGATE, SEARCH }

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
## Через сколько секунд Звонарь бросает идти на шум и осматривается там, где стоит.
@export var investigate_timeout: float = 18.0
@export var search_duration: float = 3.5
## На сколько градусов в каждую сторону поворачиваются голова и корпус при осмотре.
@export var head_scan_angle_deg: float = 35.0
@export var body_scan_angle_deg: float = 26.0
@export_group("Звук")
## Тревожный удар колокола звучит не чаще одного раза за это время.
@export var alert_cooldown: float = 2.4
## Пауза между звонками колокольчика, от и до.
@export var chime_interval_calm: Vector2 = Vector2(3.4, 5.2)
@export var chime_interval_alert: Vector2 = Vector2(2.1, 3.1)
@export_group("")
## Маршрут патруля по порядку. Одну точку можно указать несколько раз.
@export var patrol_points: Array[Marker3D] = []

@onready var model_root: Node3D = $ModelRoot
@onready var footstep_3d: AudioStreamPlayer3D = $FootstepPlayer3D
@onready var chime_3d: AudioStreamPlayer3D = $ChimePlayer3D
@onready var alert_3d: AudioStreamPlayer3D = $AlertPlayer3D
@onready var heartbeat_player: AudioStreamPlayer = $HeartbeatPlayer
@onready var perception: BellringerPerception = $ModelRoot/HoodScanPivot/Perception
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _hood_pivot: Node3D = $ModelRoot/HoodScanPivot
@onready var _kill_light: OmniLight3D = $KillSequenceLight

var ai_state: AIState = AIState.INACTIVE
var last_known_pos: Vector3

var _player: PlayerController
var _rng := RandomNumberGenerator.new()

var _step_streams: Array[AudioStream] = []
var _bell_pivot: Node3D = null
var _left_arm_pivot: Node3D = null
var _right_arm_pivot: Node3D = null
var _kill_tween: Tween = null
var _model_base_y: float = 0.0
var _left_arm_base_pos: Vector3 = Vector3.ZERO
# Яркость света на пике сцены убийства задана на узле KillSequenceLight
var _kill_light_energy: float = 0.0
var _start_transform: Transform3D
var _patrol_idx: int = 0
var _is_nav_ready: bool = false

var _search_timer: float = 0.0
var _search_base_yaw: float = 0.0
var _investigate_timer: float = 0.0
var _chime_timer: float = 2.4
var _step_phase: float = 0.0
var _last_step_sin: float = 0.0
var _bell_swing_phase: float = 0.0
var _bell_alert_shake: float = 0.0
var _alert_cooldown_left: float = 0.0
var _caught_emitted: bool = false


func _ready() -> void:
	_rng.randomize()
	_start_transform = global_transform
	_kill_light_energy = _kill_light.light_energy
	perception.noise_heard.connect(_on_noise_heard)
	_model_base_y = model_root.position.y
	_step_streams = [
		load("res://assets/audio/bellringer_step_1.wav"),
		load("res://assets/audio/bellringer_step_2.wav"),
	]
	_bell_pivot = model_root.find_child("HandBellPivot", true, false) as Node3D
	_left_arm_pivot = model_root.find_child("LeftArmPivot", true, false) as Node3D
	_right_arm_pivot = model_root.find_child("RightArmPivot", true, false) as Node3D
	if _left_arm_pivot != null:
		_left_arm_base_pos = _left_arm_pivot.position

	if heartbeat_player != null:
		if heartbeat_player.stream is AudioStreamWAV:
			var wav := (heartbeat_player.stream as AudioStreamWAV).duplicate() as AudioStreamWAV
			if wav.format == AudioStreamWAV.FORMAT_16_BITS and wav.data.size() > 0:
				var bytes_per_frame := 4 if wav.stereo else 2
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = int(wav.data.size() / bytes_per_frame)
				heartbeat_player.stream = wav
		heartbeat_player.finished.connect(func():
			if is_inside_tree() and ai_state != AIState.INACTIVE and not _caught_emitted:
				heartbeat_player.play()
		)

	set_active(false)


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
		if heartbeat_player != null and heartbeat_player.playing:
			heartbeat_player.stop()
		return
	reset_patrol()


func _reset_kill_pose() -> void:
	if _kill_tween != null and _kill_tween.is_valid():
		_kill_tween.kill()
	if _left_arm_pivot != null:
		_left_arm_pivot.position = _left_arm_base_pos
		_left_arm_pivot.rotation = Vector3.ZERO
	if _right_arm_pivot != null:
		_right_arm_pivot.rotation = Vector3.ZERO
	if _bell_pivot != null:
		_bell_pivot.rotation = Vector3.ZERO
	_hood_pivot.rotation = Vector3.ZERO
	if model_root != null:
		model_root.position.y = _model_base_y
		model_root.rotation = Vector3.ZERO
	_kill_light.visible = false


func start_kill_strike_animation(target_pos: Vector3, target_yaw: float) -> void:
	_reset_kill_pose()
	if heartbeat_player != null and heartbeat_player.playing:
		heartbeat_player.stop()

	# Illuminate Bellringer dramatically during the close-up kill sequence even if lantern was closed
	_kill_light.visible = true
	_kill_light.light_energy = 0.0

	_kill_tween = create_tween()

	# --- Step 1 (0.00s - 0.45s): Step close, face player, lunge LEFT arm directly into camera/throat ---
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(self, "global_position", target_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(self, "rotation:y", target_yaw, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(model_root, "rotation:x", 0.08, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(_kill_light, "light_energy", _kill_light_energy, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _left_arm_pivot != null:
		var grab_pos := _left_arm_base_pos + Vector3(0.11, -0.07, -0.17)
		_kill_tween.tween_property(_left_arm_pivot, "position", grab_pos, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_kill_tween.tween_property(_left_arm_pivot, "rotation", Vector3(1.06, -0.34, 0.18), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kill_tween.set_parallel(false)

	# Hold throat grab briefly until 0.45s
	_kill_tween.tween_interval(0.19)

	# --- Step 2 (0.45s - 0.85s): Raise RIGHT arm holding heavy iron bell high overhead ---
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(model_root, "rotation:x", -0.06, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _right_arm_pivot != null:
		_kill_tween.tween_property(_right_arm_pivot, "rotation", Vector3(1.38, 0.28, -0.14), 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _bell_pivot != null:
		_kill_tween.tween_property(_bell_pivot, "rotation", Vector3(-0.42, 0.0, -0.18), 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_tween.set_parallel(false)

	# --- Step 3 (0.85s - 1.05s): Violently swing iron bell straight down into the camera ---
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(model_root, "rotation:x", 0.16, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _right_arm_pivot != null:
		_kill_tween.tween_property(_right_arm_pivot, "rotation", Vector3(-0.45, 0.42, 0.22), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _bell_pivot != null:
		_kill_tween.tween_property(_bell_pivot, "rotation", Vector3(0.45, 0.0, 0.10), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_kill_tween.set_parallel(false)


func play_bell_raise_sfx() -> void:
	if chime_3d != null and is_inside_tree():
		chime_3d.pitch_scale = 0.78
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
	if heartbeat_player != null and is_inside_tree():
		heartbeat_player.volume_db = -42.0
		if not heartbeat_player.playing:
			heartbeat_player.play()


func _physics_process(delta: float) -> void:
	if _caught_emitted or not _is_navigation_ready():
		return
	_alert_cooldown_left = maxf(0.0, _alert_cooldown_left - delta)
	_bell_alert_shake = maxf(0.0, _bell_alert_shake - delta * 1.4)

	var to_player := _player.global_position - global_position
	var dist_to_player := Vector2(to_player.x, to_player.z).length()
	if _player.controls_enabled and dist_to_player <= catch_distance and absf(to_player.y) < catch_height:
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
			_investigate_timer += delta
			if _agent.is_navigation_finished() or _investigate_timer > investigate_timeout:
				_enter_search()
			else:
				speed = investigate_speed
		AIState.SEARCH:
			_look_around(delta)

	if ai_state != AIState.SEARCH:
		_hood_pivot.rotation.y = lerpf(_hood_pivot.rotation.y, 0.0, 1.0 - exp(-6.0 * delta))
	_move_along_path(delta, speed)

	var real_velocity := get_real_velocity()
	_update_visual_animation(delta, Vector2(real_velocity.x, real_velocity.z).length())
	_update_spatial_audio(delta, dist_to_player)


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
	if not direction.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-turn_speed * delta))

	var damp := 1.0 - exp(-6.8 * delta)
	velocity.x = lerpf(velocity.x, direction.x * speed, damp)
	velocity.z = lerpf(velocity.z, direction.z * speed, damp)
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()


func _set_state(new_state: AIState) -> void:
	if ai_state == new_state:
		return
	ai_state = new_state
	state_changed.emit(ai_state)


func _start_chase() -> void:
	if ai_state == AIState.CHASE:
		return
	if ai_state != AIState.INVESTIGATE:
		_play_alert_toll()
	_set_state(AIState.CHASE)


func _start_investigation(point: Vector3) -> void:
	last_known_pos = point
	_investigate_timer = 0.0
	_agent.target_position = point
	_set_state(AIState.INVESTIGATE)


func _on_noise_heard(noise_position: Vector3) -> void:
	# В погоне Звонарь верит глазам, а не слуху
	if ai_state == AIState.INACTIVE or ai_state == AIState.CHASE or _caught_emitted:
		return
	if ai_state != AIState.INVESTIGATE:
		_play_alert_toll()
	_start_investigation(noise_position)


func _enter_search() -> void:
	_set_state(AIState.SEARCH)
	_search_timer = search_duration
	_search_base_yaw = rotation.y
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
	_hood_pivot.rotation.y = lerpf(_hood_pivot.rotation.y, head_yaw, 1.0 - exp(-5.0 * delta))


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
	if heartbeat_player != null and heartbeat_player.playing:
		heartbeat_player.stop()
	player_caught.emit()


func _play_alert_toll() -> void:
	_bell_alert_shake = 1.0
	if _alert_cooldown_left > 0.0:
		return
	_alert_cooldown_left = alert_cooldown
	if alert_3d != null and is_inside_tree():
		alert_3d.pitch_scale = _rng.randf_range(0.92, 1.04)
		alert_3d.play()


func _play_chime() -> void:
	if chime_3d != null and is_inside_tree():
		chime_3d.pitch_scale = _rng.randf_range(0.88, 1.08)
		chime_3d.play()


func _play_footstep() -> void:
	if _step_streams.is_empty() or footstep_3d == null or not is_inside_tree():
		return
	footstep_3d.stream = _step_streams[_rng.randi_range(0, _step_streams.size() - 1)]
	footstep_3d.pitch_scale = _rng.randf_range(0.84, 1.02)
	footstep_3d.volume_db = 1.5 if (ai_state == AIState.CHASE or ai_state == AIState.INVESTIGATE) else -1.5
	footstep_3d.play()


func _update_visual_animation(delta: float, horiz_speed: float) -> void:
	var speed_ratio := clampf(horiz_speed / chase_speed, 0.0, 1.2)
	var stride_rate := 3.4 + speed_ratio * 2.8
	if horiz_speed > 0.2:
		_step_phase += delta * stride_rate
		var s := sin(_step_phase)
		# Heavy dragging footstep at trough of stride
		if _last_step_sin >= -0.78 and s < -0.78:
			_play_footstep()
		_last_step_sin = s

		var bob := absf(s) * 0.055 * speed_ratio
		var lurch_z := cos(_step_phase * 0.5) * 0.055 * speed_ratio
		var hunch_x := 0.04 + speed_ratio * 0.06
		model_root.position.y = lerpf(model_root.position.y, _model_base_y + bob, 1.0 - exp(-8.0 * delta))
		model_root.rotation.z = lerpf(model_root.rotation.z, lurch_z, 1.0 - exp(-6.0 * delta))
		model_root.rotation.x = lerpf(model_root.rotation.x, hunch_x, 1.0 - exp(-5.0 * delta))
	else:
		_step_phase += delta * 1.4
		model_root.position.y = lerpf(model_root.position.y, _model_base_y + sin(_step_phase) * 0.015, 1.0 - exp(-4.0 * delta))
		model_root.rotation.z = lerpf(model_root.rotation.z, sin(_step_phase * 0.6) * 0.018, 1.0 - exp(-4.0 * delta))
		model_root.rotation.x = lerpf(model_root.rotation.x, 0.02, 1.0 - exp(-4.0 * delta))

	# Swing the heavy rusted iron hand-bell / censer
	if _bell_pivot != null:
		_bell_swing_phase += delta * (3.0 + speed_ratio * 3.8 + _bell_alert_shake * 9.0)
		var amp := 0.14 + speed_ratio * 0.24 + _bell_alert_shake * 0.42
		_bell_pivot.rotation.z = sin(_bell_swing_phase) * amp
		_bell_pivot.rotation.x = cos(_bell_swing_phase * 0.7) * amp * 0.55


func _update_spatial_audio(delta: float, dist_to_player: float) -> void:
	# Periodic muffled metallic bell chime / chain rattle so player can track it in darkness
	_chime_timer -= delta
	if _chime_timer <= 0.0:
		_play_chime()
		var is_alerted := ai_state == AIState.CHASE or ai_state == AIState.INVESTIGATE
		var interval := chime_interval_alert if is_alerted else chime_interval_calm
		_chime_timer = _rng.randf_range(interval.x, interval.y)

	# Low pulsing tension / heartbeat sound scaling with proximity and chase/investigate state
	if heartbeat_player != null and is_inside_tree():
		if not _player.controls_enabled:
			heartbeat_player.volume_db = lerpf(heartbeat_player.volume_db, -55.0, 1.0 - exp(-4.0 * delta))
			return
		if not heartbeat_player.playing:
			heartbeat_player.play()
		var prox := clampf(1.0 - (dist_to_player - 2.5) / 18.0, 0.0, 1.0)
		var state_boost := 0.35 if ai_state == AIState.CHASE else (0.20 if ai_state == AIState.INVESTIGATE else (0.10 if ai_state == AIState.SEARCH else 0.0))
		var tension := clampf(prox + state_boost, 0.0, 1.0)
		var target_db := lerpf(-40.0, -3.0, pow(tension, 1.2))
		var target_pitch := lerpf(0.92, 1.42, tension)
		heartbeat_player.volume_db = lerpf(heartbeat_player.volume_db, target_db, 1.0 - exp(-4.5 * delta))
		heartbeat_player.pitch_scale = lerpf(heartbeat_player.pitch_scale, target_pitch, 1.0 - exp(-4.0 * delta))
