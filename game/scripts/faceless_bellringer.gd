extends CharacterBody3D

signal player_caught
signal state_changed(new_state: int)

enum AIState { INACTIVE, PATROL, CHASE, INVESTIGATE, SEARCH }

@export var patrol_speed: float = 1.65
@export var investigate_speed: float = 2.90
@export var chase_speed: float = 3.12
@export var turn_speed: float = 5.4
@export var lantern_detect_range: float = 19.5
@export var dark_proximity_range: float = 2.05
@export var catch_distance: float = 1.35
@export var search_duration: float = 3.5
@export var nave_max_z: float = -24.2
@export var nave_min_z: float = -58.5
@export var nave_half_width: float = 10.6

@onready var model_root: Node3D = $ModelRoot
@onready var footstep_3d: AudioStreamPlayer3D = $FootstepPlayer3D
@onready var chime_3d: AudioStreamPlayer3D = $ChimePlayer3D
@onready var alert_3d: AudioStreamPlayer3D = $AlertPlayer3D
@onready var heartbeat_player: AudioStreamPlayer = $HeartbeatPlayer

var ai_state: AIState = AIState.INACTIVE
var last_known_pos: Vector3 = Vector3(7.2, 2.55, -48.2)

var _player: Node3D = null
var _rng := RandomNumberGenerator.new()

var _step_streams: Array[AudioStream] = []
var _bell_pivot: Node3D = null
var _hood_pivot: Node3D = null
var _left_arm_pivot: Node3D = null
var _right_arm_pivot: Node3D = null
var _kill_tween: Tween = null
var _kill_light: OmniLight3D = null
var _model_base_y: float = 0.0
var _left_arm_base_pos: Vector3 = Vector3.ZERO
var _lightning_expose_timer: float = 0.0

# Cathedral Nave aisle intersection graph (verified clear of pillars, buttresses, altar)
var _graph_nodes: Array[Vector3] = [
	Vector3(-7.2, 2.55, -25.8), # 0: SW
	Vector3(0.0, 2.55, -25.8),  # 1: S Center
	Vector3(7.2, 2.55, -25.8),  # 2: SE
	Vector3(-7.2, 2.55, -33.6), # 3: W1
	Vector3(0.0, 2.55, -33.6),  # 4: C1
	Vector3(7.2, 2.55, -33.6),  # 5: E1
	Vector3(-7.2, 2.55, -40.0), # 6: W2
	Vector3(0.0, 2.55, -40.0),  # 7: C2
	Vector3(7.2, 2.55, -40.0),  # 8: E2
	Vector3(-7.2, 2.55, -48.2), # 9: W3
	Vector3(0.0, 2.55, -48.2),  # 10: C3
	Vector3(7.2, 2.55, -48.2),  # 11: E3
	Vector3(-7.2, 2.55, -56.5), # 12: NW
	Vector3(0.0, 2.55, -56.5),  # 13: N Center
	Vector3(7.2, 2.55, -56.5),  # 14: NE
	Vector3(-9.1, 2.55, -40.0), # 15: Left Seal alcove
	Vector3(9.1, 2.55, -40.0),  # 16: Right Seal alcove
	Vector3(0.0, 2.55, -49.4),  # 17: Altar Seal front
]

var _graph_edges: Dictionary = {
	0: [1, 3],
	1: [0, 2, 4],
	2: [1, 5],
	3: [0, 4, 6],
	4: [1, 3, 5, 7],
	5: [2, 4, 8],
	6: [3, 7, 9, 15],
	7: [4, 6, 8, 10],
	8: [5, 7, 11, 16],
	9: [6, 10, 12],
	10: [7, 9, 11, 17],
	11: [8, 10, 14],
	12: [9, 13],
	13: [12, 14],
	14: [11, 13],
	15: [6],
	16: [8],
	17: [10],
}

# Patrol loop weaving cleanly between the cathedral columns
var _patrol_loop: Array[int] = [11, 8, 7, 6, 3, 4, 1, 2, 5, 8, 11, 14, 13, 12, 9, 6, 7, 10]
var _patrol_idx: int = 0
var _path_points: Array[Vector3] = []
var _start_pos: Vector3 = Vector3(7.2, 2.55, -48.2)

var _search_timer: float = 0.0
var _search_base_yaw: float = 0.0
var _investigate_timer: float = 0.0
var _chime_timer: float = 2.4
var _step_phase: float = 0.0
var _last_step_sin: float = 0.0
var _bell_swing_phase: float = 0.0
var _bell_alert_shake: float = 0.0
var _repath_timer: float = 0.0
var _sight_grace: float = 0.0
var _alert_cooldown: float = 0.0
var _caught_emitted: bool = false

# Smooth anti-stuck & obstacle-avoidance hysteresis state
var _prev_pos: Vector3 = Vector3.ZERO
var _blocked_timer: float = 0.0
var _severe_stuck_timer: float = 0.0
var _stuck_steer_timer: float = 0.0
var _stuck_steer_side: float = 1.0
var _stuck_steer_blend: float = 0.0
var _avoid_side: float = 1.0
var _avoid_lock_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_start_pos = global_position
	_prev_pos = global_position
	_model_base_y = model_root.position.y
	_step_streams = [
		load("res://assets/audio/bellringer_step_1.wav"),
		load("res://assets/audio/bellringer_step_2.wav"),
	]
	_apply_bellringer_materials()
	_bell_pivot = model_root.find_child("HandBellPivot", true, false) as Node3D
	_left_arm_pivot = model_root.find_child("LeftArmPivot", true, false) as Node3D
	_right_arm_pivot = model_root.find_child("RightArmPivot", true, false) as Node3D
	if _left_arm_pivot != null:
		_left_arm_base_pos = _left_arm_pivot.position
	_setup_hood_pivot()
	_setup_kill_light()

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


func _setup_kill_light() -> void:
	_kill_light = OmniLight3D.new()
	_kill_light.name = "KillSequenceLight"
	_kill_light.position = Vector3(0.35, 2.75, -1.35)
	_kill_light.light_color = Color(1.0, 1.0, 1.0, 1.0)
	_kill_light.light_energy = 0.0
	_kill_light.omni_range = 4.8
	_kill_light.omni_attenuation = 1.4
	_kill_light.shadow_enabled = false
	_kill_light.visible = false
	add_child(_kill_light)


func _setup_hood_pivot() -> void:
	var hood_outer := model_root.find_child("HoodOuter", true, false) as Node3D
	var hood_void := model_root.find_child("HoodVoid", true, false) as Node3D
	if hood_outer == null:
		return
	var parent_node := hood_outer.get_parent()
	if parent_node == null:
		return
	var pivot := Node3D.new()
	pivot.name = "HoodScanPivot"
	var pivot_pos := Vector3(0.0, 2.05, 0.0)
	if hood_outer is MeshInstance3D:
		var aabb := (hood_outer as MeshInstance3D).get_aabb()
		var center := aabb.get_center()
		pivot_pos = Vector3(center.x, aabb.position.y, center.z)
	pivot.position = pivot_pos
	parent_node.add_child(pivot)
	hood_outer.reparent(pivot, true)
	if hood_void != null and hood_void.get_parent() == parent_node:
		hood_void.reparent(pivot, true)
	_hood_pivot = pivot


func _apply_bellringer_materials() -> void:
	var mat_robe: Material = load("res://assets/shaders/mat_bellringer_robe.tres")
	var mat_iron: Material = load("res://assets/shaders/mat_bellringer_iron.tres")
	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_walk_materials(model_root, mat_robe, mat_iron, mat_void)


func _walk_materials(node: Node, mat_robe: Material, mat_iron: Material, mat_void: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var lname := mi.name.to_lower()
		if lname.contains("void"):
			mi.material_override = mat_void
		elif lname.contains("bell") or lname.contains("chain"):
			mi.material_override = mat_iron
		else:
			mi.material_override = mat_robe
	for child in node.get_children():
		_walk_materials(child, mat_robe, mat_iron, mat_void)


func set_player(p: Node3D) -> void:
	_player = p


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
	if _hood_pivot != null:
		_hood_pivot.rotation = Vector3.ZERO
	if model_root != null:
		model_root.position.y = _model_base_y
		model_root.rotation = Vector3.ZERO
	if _kill_light != null:
		_kill_light.light_energy = 0.0
		_kill_light.visible = false


func start_kill_strike_animation(target_pos: Vector3, target_yaw: float) -> void:
	_reset_kill_pose()
	if heartbeat_player != null and heartbeat_player.playing:
		heartbeat_player.stop()

	# Illuminate Bellringer dramatically during the close-up kill sequence even if lantern was closed
	if _kill_light != null:
		_kill_light.visible = true
		_kill_light.light_energy = 0.0

	_kill_tween = create_tween()

	# --- Step 1 (0.00s - 0.45s): Step close, face player, lunge LEFT arm directly into camera/throat ---
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(self, "global_position", target_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(self, "rotation:y", target_yaw, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(model_root, "rotation:x", 0.08, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _kill_light != null:
		_kill_tween.tween_property(_kill_light, "light_energy", 0.62, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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


func ensure_audio_unlocked() -> void:
	if ai_state == AIState.INACTIVE or _caught_emitted or not is_inside_tree():
		return
	if heartbeat_player != null:
		var pos := heartbeat_player.get_playback_position() if heartbeat_player.playing else 0.0
		heartbeat_player.stop()
		heartbeat_player.play(pos)


func reset_patrol() -> void:
	_reset_kill_pose()
	global_position = _start_pos
	_prev_pos = _start_pos
	rotation.y = 0.0
	velocity = Vector3.ZERO
	_caught_emitted = false
	_patrol_idx = 0
	_search_timer = 0.0
	_investigate_timer = 0.0
	_sight_grace = 0.0
	_alert_cooldown = 0.0
	_lightning_expose_timer = 0.0
	_chime_timer = 2.0
	_blocked_timer = 0.0
	_severe_stuck_timer = 0.0
	_stuck_steer_timer = 0.0
	_stuck_steer_blend = 0.0
	_avoid_lock_timer = 0.0
	last_known_pos = _start_pos
	if _hood_pivot != null:
		_hood_pivot.rotation.y = 0.0
	_set_state(AIState.PATROL)
	_build_path_to(_graph_nodes[_patrol_loop[_patrol_idx]])
	if heartbeat_player != null and is_inside_tree():
		heartbeat_player.volume_db = -42.0
		if not heartbeat_player.playing:
			heartbeat_player.play()


func alert_to_noise(noise_pos: Vector3) -> void:
	if ai_state == AIState.INACTIVE or _caught_emitted:
		return
	var clamped_pos := _clamp_to_nave(noise_pos)
	last_known_pos = clamped_pos
	_investigate_timer = 0.0
	if ai_state != AIState.CHASE:
		_set_state(AIState.INVESTIGATE)
		_play_alert_toll()
	_build_path_to(last_known_pos)


func on_lightning_flash() -> void:
	# Instant vision check during a lightning flash: even if the player's lantern is CLOSED,
	# the Bellringer spots them if there is unobstructed line of sight (not hidden behind pillars/walls/cover).
	if ai_state == AIState.INACTIVE or _caught_emitted or not is_inside_tree():
		return
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var p_pos := _player.global_position
	var player_in_nave := p_pos.z < -22.2 and _is_player_controllable()
	if not player_in_nave:
		return
	if not _has_line_of_sight(p_pos):
		return

	_lightning_expose_timer = 0.35
	last_known_pos = _clamp_to_nave(p_pos)
	_investigate_timer = 0.0
	var was_chasing := (ai_state == AIState.CHASE)
	if not was_chasing:
		var should_toll := (ai_state == AIState.PATROL or ai_state == AIState.SEARCH)
		_set_state(AIState.CHASE)
		if should_toll:
			_play_alert_toll()
	_build_path_to(last_known_pos)
	_repath_timer = 0.28


func _set_state(new_state: AIState) -> void:
	if ai_state == new_state:
		return
	ai_state = new_state
	if ai_state != AIState.INVESTIGATE:
		_investigate_timer = 0.0
	emit_signal("state_changed", ai_state)


func _physics_process(delta: float) -> void:
	if ai_state == AIState.INACTIVE or _caught_emitted:
		return

	_alert_cooldown = maxf(0.0, _alert_cooldown - delta)
	_repath_timer = maxf(0.0, _repath_timer - delta)
	_bell_alert_shake = maxf(0.0, _bell_alert_shake - delta * 1.4)
	_lightning_expose_timer = maxf(0.0, _lightning_expose_timer - delta)
	_avoid_lock_timer = maxf(0.0, _avoid_lock_timer - delta)

	var player_in_nave := false
	var can_see_player := false
	var dist_to_player := 999.0

	if is_instance_valid(_player) and _player.is_inside_tree():
		var p_pos := _player.global_position
		player_in_nave = p_pos.z < -22.2 and _is_player_controllable()
		var flat_delta := Vector2(p_pos.x - global_position.x, p_pos.z - global_position.z)
		dist_to_player = flat_delta.length()

		if player_in_nave:
			# Check catch radius first
			if dist_to_player <= catch_distance and absf(p_pos.y - global_position.y) < 2.2:
				_trigger_catch()
				return

			can_see_player = _check_detection(p_pos, dist_to_player)

	# --- Strict State Machine Detection Transitions ---
	if can_see_player:
		# Continuously save player's position into last_known_pos whenever spotted
		last_known_pos = _clamp_to_nave(_player.global_position)
		_sight_grace += delta
		var immediate := (dist_to_player < 7.0 or ai_state != AIState.PATROL or _lightning_expose_timer > 0.0)
		var required_grace := 0.0 if immediate else 0.14
		if _sight_grace >= required_grace:
			var was_chasing := (ai_state == AIState.CHASE)
			if not was_chasing:
				var should_toll := (ai_state == AIState.PATROL or ai_state == AIState.SEARCH)
				_set_state(AIState.CHASE)
				if should_toll:
					_play_alert_toll()
				_build_path_to(last_known_pos)
				_repath_timer = 0.30
			elif _repath_timer <= 0.0:
				_repath_timer = 0.30
				_build_path_to(last_known_pos)
	else:
		_sight_grace = maxf(0.0, _sight_grace - delta * 2.5)
		# CRITICAL STEALTH RULE: losing sight or lantern closing during CHASE
		# switches to INVESTIGATE and keeps moving briskly all the way to last_known_pos.
		if ai_state == AIState.CHASE:
			_set_state(AIState.INVESTIGATE)
			_investigate_timer = 0.0
			_build_path_to(last_known_pos)

	# --- State Behavior Execution ---
	var move_speed := 0.0
	var wants_to_move := false

	match ai_state:
		AIState.PATROL:
			move_speed = patrol_speed
			wants_to_move = true
			if _path_points.is_empty():
				_patrol_idx = (_patrol_idx + 1) % _patrol_loop.size()
				_build_path_to(_graph_nodes[_patrol_loop[_patrol_idx]])
			_follow_path(delta, move_speed)

		AIState.CHASE:
			move_speed = chase_speed
			wants_to_move = true
			if _has_direct_floor_clearance(last_known_pos):
				_steer_toward(last_known_pos, delta, move_speed)
			elif not _path_points.is_empty():
				_follow_path(delta, move_speed)
			else:
				_build_path_to(last_known_pos)
				_steer_toward(last_known_pos, delta, move_speed)

		AIState.INVESTIGATE:
			move_speed = investigate_speed
			wants_to_move = true
			_investigate_timer += delta
			var dist_to_lkp := Vector2(last_known_pos.x - global_position.x, last_known_pos.z - global_position.z).length()
			if dist_to_lkp <= 0.95 or _investigate_timer > 18.0:
				_enter_search()
				wants_to_move = false
			elif _path_points.is_empty():
				if _has_direct_floor_clearance(last_known_pos):
					_steer_toward(last_known_pos, delta, move_speed)
				else:
					_build_path_to(last_known_pos)
					if not _path_points.is_empty():
						_follow_path(delta, move_speed)
					else:
						_steer_toward(last_known_pos, delta, move_speed)
			else:
				_follow_path(delta, move_speed)

		AIState.SEARCH:
			move_speed = 0.0
			wants_to_move = false
			velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-8.0 * delta))
			velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-8.0 * delta))
			_search_timer -= delta
			var elapsed := search_duration - _search_timer
			# Slow menacing left-right scan with hooded head + subtle body turn
			var head_scan := sin(elapsed * 1.85) * 0.62
			var body_scan := sin(elapsed * 1.15) * 0.45
			rotation.y = lerp_angle(rotation.y, _search_base_yaw + body_scan, 1.0 - exp(-3.2 * delta))
			if _hood_pivot != null:
				_hood_pivot.rotation.y = lerpf(_hood_pivot.rotation.y, head_scan, 1.0 - exp(-5.0 * delta))
			if _search_timer <= 0.0:
				_set_state(AIState.PATROL)
				_patrol_idx = _find_nearest_patrol_index(global_position)
				_build_path_to(_graph_nodes[_patrol_loop[_patrol_idx]])

	# Smoothly return hooded head to forward facing outside SEARCH
	if ai_state != AIState.SEARCH and _hood_pivot != null:
		_hood_pivot.rotation.y = lerpf(_hood_pivot.rotation.y, 0.0, 1.0 - exp(-6.0 * delta))

	# Apply gravity & slide
	if not is_on_floor():
		velocity.y -= 16.0 * delta
	else:
		velocity.y = 0.0

	var pos_before := global_position
	move_and_slide()

	# Strictly enforce Cathedral Nave bounds (never enters staircase or crypt)
	if global_position.z > nave_max_z:
		global_position.z = nave_max_z
		if velocity.z > 0.0:
			velocity.z = 0.0
	global_position.x = clampf(global_position.x, -nave_half_width, nave_half_width)
	global_position.z = maxf(global_position.z, nave_min_z)

	# --- Anti-stuck sideways steering fallback ---
	var actual_horiz_disp := Vector2(global_position.x - pos_before.x, global_position.z - pos_before.z).length()
	var actual_horiz_speed := actual_horiz_disp / maxf(delta, 0.0001)
	_update_anti_stuck(delta, wants_to_move, move_speed, actual_horiz_speed)
	_prev_pos = global_position

	var anim_speed := minf(Vector2(velocity.x, velocity.z).length(), maxf(actual_horiz_speed, 0.25))
	_update_visual_animation(delta, anim_speed)
	_update_spatial_audio(delta, anim_speed, dist_to_player, player_in_nave)


func _update_anti_stuck(delta: float, wants_to_move: bool, desired_speed: float, actual_speed: float) -> void:
	if not wants_to_move or desired_speed < 0.4:
		_blocked_timer = 0.0
		_severe_stuck_timer = 0.0
		_stuck_steer_timer = maxf(0.0, _stuck_steer_timer - delta * 2.0)
		_stuck_steer_blend = lerpf(_stuck_steer_blend, 0.0, 1.0 - exp(-6.0 * delta))
		return

	if actual_speed < desired_speed * 0.22:
		_blocked_timer += delta
		_severe_stuck_timer += delta
		if _blocked_timer >= 0.45 and _stuck_steer_timer <= 0.0:
			_stuck_steer_side = _choose_clear_slide_side()
			_stuck_steer_timer = 0.85
			_blocked_timer = 0.0
		if _severe_stuck_timer >= 1.5:
			# Re-route via nearest clear aisle node if wedged in a tight corner
			var nearest_id := _find_nearest_graph_node(global_position)
			var goal_pt := last_known_pos if (ai_state == AIState.INVESTIGATE or ai_state == AIState.CHASE) else _graph_nodes[_patrol_loop[_patrol_idx]]
			_build_path_to(goal_pt)
			if _path_points.is_empty() or _path_points[0].distance_to(_graph_nodes[nearest_id]) > 0.5:
				_path_points.insert(0, _graph_nodes[nearest_id])
			_stuck_steer_side = -_stuck_steer_side
			_stuck_steer_timer = 0.9
			_severe_stuck_timer = 0.0
	else:
		_blocked_timer = maxf(0.0, _blocked_timer - delta * 2.0)
		_severe_stuck_timer = maxf(0.0, _severe_stuck_timer - delta * 1.5)

	if _stuck_steer_timer > 0.0:
		_stuck_steer_timer = maxf(0.0, _stuck_steer_timer - delta)
		_stuck_steer_blend = lerpf(_stuck_steer_blend, 1.0, 1.0 - exp(-8.0 * delta))
	else:
		_stuck_steer_blend = lerpf(_stuck_steer_blend, 0.0, 1.0 - exp(-5.0 * delta))


func _choose_clear_slide_side() -> float:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return -_stuck_steer_side
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3(0.0, 0.0, -1.0)
	else:
		forward = forward.normalized()
	var right := Vector3(-forward.z, 0.0, forward.x)
	var origin := global_position + Vector3(0.0, 0.85, 0.0)

	var q_r := PhysicsRayQueryParameters3D.create(origin, origin + right * 2.2, 1)
	q_r.exclude = [get_rid()]
	var q_l := PhysicsRayQueryParameters3D.create(origin, origin - right * 2.2, 1)
	q_l.exclude = [get_rid()]

	var hit_r := space_state.intersect_ray(q_r)
	var hit_l := space_state.intersect_ray(q_l)
	var dist_r := 2.2 if hit_r.is_empty() else origin.distance_to(hit_r["position"] as Vector3)
	var dist_l := 2.2 if hit_l.is_empty() else origin.distance_to(hit_l["position"] as Vector3)

	if absf(dist_r - dist_l) > 0.25:
		return 1.0 if dist_r > dist_l else -1.0
	return -_stuck_steer_side


func _is_player_controllable() -> bool:
	if _player == null:
		return false
	if "controls_enabled" in _player:
		return bool(_player.get("controls_enabled"))
	return true


func _is_player_lantern_open() -> bool:
	if _player == null:
		return false
	if "lantern_open" in _player:
		return bool(_player.get("lantern_open"))
	return true


func _check_detection(p_pos: Vector3, flat_dist: float) -> bool:
	# Lightning flash briefly exposes the player across the entire nave even if lantern is closed
	if _lightning_expose_timer > 0.0:
		return _has_line_of_sight(p_pos)
	var lantern_is_open := _is_player_lantern_open()
	if lantern_is_open:
		if flat_dist > lantern_detect_range:
			return false
		return _has_line_of_sight(p_pos)
	else:
		# Nearly blind in total darkness unless the player walks directly into it
		if flat_dist > dark_proximity_range:
			return false
		return _has_line_of_sight(p_pos)


func _has_line_of_sight(p_pos: Vector3) -> bool:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return false
	var from_pt := global_position + Vector3(0.0, 2.15, 0.0)
	var to_pt := p_pos + Vector3(0.0, 1.38, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1)
	query.exclude = [get_rid()]
	var hit := space_state.intersect_ray(query)
	return hit.is_empty()


func _has_direct_floor_clearance(target: Vector3) -> bool:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return false
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if flat.length_squared() < 0.01:
		return true
	var dir := flat.normalized()
	var right := Vector3(-dir.z, 0.0, dir.x)
	var base_from := global_position + Vector3(0.0, 0.85, 0.0)
	var base_to := Vector3(target.x, global_position.y + 0.85, target.z)
	# Cast center + shoulder-width parallel rays on Layer 1 so pillars/altar corners trigger A* routing cleanly
	for offset: float in [0.0, -0.44, 0.44]:
		var shift: Vector3 = right * offset
		var query := PhysicsRayQueryParameters3D.create(base_from + shift, base_to + shift, 1)
		query.exclude = [get_rid()]
		if not space_state.intersect_ray(query).is_empty():
			return false
	return true


func _follow_path(delta: float, speed: float) -> void:
	while not _path_points.is_empty():
		var next_pt := _path_points[0]
		var flat_dist := Vector2(next_pt.x - global_position.x, next_pt.z - global_position.z).length()
		var arrive_radius := 0.82 if _path_points.size() == 1 else 0.72
		if flat_dist < arrive_radius:
			_path_points.remove_at(0)
		else:
			break

	if _path_points.is_empty():
		return
	_steer_toward(_path_points[0], delta, speed)


func _steer_toward(target: Vector3, delta: float, speed: float) -> void:
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to_target.length_squared() < 0.001:
		return
	var desired_dir := to_target.normalized()

	# Multi-whisker obstacle avoidance with side-commitment hysteresis on Layer 1 (pillars/walls/altar/pedestals)
	var space_state := get_world_3d().direct_space_state
	if space_state != null:
		var origin := global_position + Vector3(0.0, 0.85, 0.0)
		var left_dir := desired_dir.rotated(Vector3.UP, 0.54)
		var right_dir := desired_dir.rotated(Vector3.UP, -0.54)
		var wide_l := desired_dir.rotated(Vector3.UP, 1.08)
		var wide_r := desired_dir.rotated(Vector3.UP, -1.08)

		var q_c := PhysicsRayQueryParameters3D.create(origin, origin + desired_dir * 1.35, 1)
		q_c.exclude = [get_rid()]
		var q_l := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * 1.45, 1)
		q_l.exclude = [get_rid()]
		var q_r := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * 1.45, 1)
		q_r.exclude = [get_rid()]

		var hit_c := space_state.intersect_ray(q_c)
		var hit_l := space_state.intersect_ray(q_l)
		var hit_r := space_state.intersect_ray(q_r)
		var has_c := not hit_c.is_empty()
		var has_l := not hit_l.is_empty()
		var has_r := not hit_r.is_empty()

		if has_c or has_l or has_r:
			if has_l and not has_r and not has_c:
				_avoid_side = 1.0
				_avoid_lock_timer = 0.32
			elif has_r and not has_l and not has_c:
				_avoid_side = -1.0
				_avoid_lock_timer = 0.32
			elif _avoid_lock_timer <= 0.0:
				# Approaching obstacle head-on or both whiskers hit: commit to wider-open side
				var q_wl := PhysicsRayQueryParameters3D.create(origin, origin + wide_l * 1.9, 1)
				q_wl.exclude = [get_rid()]
				var q_wr := PhysicsRayQueryParameters3D.create(origin, origin + wide_r * 1.9, 1)
				q_wr.exclude = [get_rid()]
				var h_wl := space_state.intersect_ray(q_wl)
				var h_wr := space_state.intersect_ray(q_wr)
				var d_l := 1.9 if h_wl.is_empty() else origin.distance_to(h_wl["position"] as Vector3)
				var d_r := 1.9 if h_wr.is_empty() else origin.distance_to(h_wr["position"] as Vector3)
				_avoid_side = 1.0 if d_r >= d_l else -1.0
				_avoid_lock_timer = 0.48
			var side_vec := Vector3(-desired_dir.z, 0.0, desired_dir.x) * _avoid_side
			var steer_weight := 1.15 if has_c else 0.72
			desired_dir = (desired_dir + side_vec * steer_weight).normalized()

	# Smooth sideways slide offset when anti-stuck fallback is active
	if _stuck_steer_blend > 0.01:
		var side_vec := Vector3(-desired_dir.z, 0.0, desired_dir.x) * _stuck_steer_side
		desired_dir = (desired_dir * (1.0 - 0.55 * _stuck_steer_blend) + side_vec * (0.95 * _stuck_steer_blend)).normalized()

	var damp := 1.0 - exp(-6.8 * delta)
	velocity.x = lerpf(velocity.x, desired_dir.x * speed, damp)
	velocity.z = lerpf(velocity.z, desired_dir.z * speed, damp)

	# Face travel direction (-Z is forward in Godot)
	var target_yaw := atan2(-desired_dir.x, -desired_dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func _enter_search() -> void:
	_set_state(AIState.SEARCH)
	_search_timer = search_duration
	_search_base_yaw = rotation.y
	_path_points.clear()
	_play_chime()


func _trigger_catch() -> void:
	if _caught_emitted:
		return
	_caught_emitted = true
	velocity = Vector3.ZERO
	if heartbeat_player != null and heartbeat_player.playing:
		heartbeat_player.stop()
	emit_signal("player_caught")


func _play_alert_toll() -> void:
	_bell_alert_shake = 1.0
	if _alert_cooldown > 0.0:
		return
	_alert_cooldown = 2.4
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


func _update_spatial_audio(delta: float, _horiz_speed: float, dist_to_player: float, player_in_nave: bool) -> void:
	# Periodic muffled metallic bell chime / chain rattle so player can track it in darkness
	_chime_timer -= delta
	if _chime_timer <= 0.0:
		_play_chime()
		if ai_state == AIState.CHASE or ai_state == AIState.INVESTIGATE:
			_chime_timer = _rng.randf_range(2.1, 3.1)
		else:
			_chime_timer = _rng.randf_range(3.4, 5.2)

	# Low pulsing tension / heartbeat sound scaling with proximity and chase/investigate state
	if heartbeat_player != null and is_inside_tree():
		if not player_in_nave:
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


func _clamp_to_nave(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(pos.x, -nave_half_width, nave_half_width),
		2.55,
		clampf(pos.z, nave_min_z, nave_max_z)
	)


func _find_nearest_graph_node(pos: Vector3) -> int:
	var best_idx := 0
	var best_d2 := INF
	for i in range(_graph_nodes.size()):
		var d2 := Vector2(_graph_nodes[i].x - pos.x, _graph_nodes[i].z - pos.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func _find_nearest_patrol_index(pos: Vector3) -> int:
	var best_i := 0
	var best_d2 := INF
	for i in range(_patrol_loop.size()):
		var pt := _graph_nodes[_patrol_loop[i]]
		var d2 := Vector2(pt.x - pos.x, pt.z - pos.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	return best_i


func _build_path_to(goal: Vector3) -> void:
	var clamped_goal := _clamp_to_nave(goal)
	_path_points.clear()

	# If short & unobstructed, go straight
	if global_position.distance_to(clamped_goal) < 7.5 and _has_direct_floor_clearance(clamped_goal):
		_path_points.append(clamped_goal)
		return

	var start_id := _find_nearest_graph_node(global_position)
	var goal_id := _find_nearest_graph_node(clamped_goal)

	# A* on the Cathedral Nave aisle graph
	var open_set: Array[int] = [start_id]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start_id: 0.0}
	var f_score: Dictionary = {start_id: _graph_nodes[start_id].distance_to(_graph_nodes[goal_id])}
	var closed: Dictionary = {}

	while not open_set.is_empty():
		var current := open_set[0]
		var best_f: float = f_score.get(current, INF)
		for cand in open_set:
			var cf: float = f_score.get(cand, INF)
			if cf < best_f:
				best_f = cf
				current = cand

		if current == goal_id:
			var rev_ids: Array[int] = [current]
			while came_from.has(current):
				current = int(came_from[current])
				rev_ids.append(current)
			rev_ids.reverse()
			for nid in rev_ids:
				_path_points.append(_graph_nodes[nid])
			if _path_points.is_empty() or _path_points[-1].distance_to(clamped_goal) > 0.65:
				_path_points.append(clamped_goal)
			return

		open_set.erase(current)
		closed[current] = true

		var neighbors: Array = _graph_edges.get(current, [])
		for nb_var in neighbors:
			var nb := int(nb_var)
			if closed.has(nb):
				continue
			var tent_g: float = float(g_score.get(current, INF)) + _graph_nodes[current].distance_to(_graph_nodes[nb])
			if tent_g < float(g_score.get(nb, INF)):
				came_from[nb] = current
				g_score[nb] = tent_g
				f_score[nb] = tent_g + _graph_nodes[nb].distance_to(_graph_nodes[goal_id])
				if not open_set.has(nb):
					open_set.append(nb)

	_path_points.append(clamped_goal)
