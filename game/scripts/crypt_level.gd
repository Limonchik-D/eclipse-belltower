extends Node3D

enum GameState { TITLE, PLAYING, PAUSED, CAUGHT, ENDED }

const TOTAL_SEALS := 3
const ACT_TWO_SPAWN_POS := Vector3(0.0, 2.60, -23.4)

@onready var player: CharacterBody3D = $Player
@onready var bellringer: CharacterBody3D = $FacelessBellringer
@onready var title_camera: Camera3D = $TitleCamera
@onready var winch_lever: StaticBody3D = $Interactables/WinchLever
@onready var portcullis_gate: StaticBody3D = $Interactables/PortcullisGate
@onready var nave_trigger: Area3D = $Interactables/NaveTrigger
@onready var belltower_door: Node3D = $Interactables/BelltowerDoor
@onready var iron_seal_left: StaticBody3D = $Interactables/IronSealLeft
@onready var iron_seal_right: StaticBody3D = $Interactables/IronSealRight
@onready var iron_seal_altar: StaticBody3D = $Interactables/IronSealAltar
@onready var hud: CanvasLayer = $HUD
@onready var post_rect: ColorRect = $PostProcessLayer/MangaPostRect

@onready var lightning_light_left: SpotLight3D = $Lighting/LightningLeft
@onready var lightning_light_right: SpotLight3D = $Lighting/LightningRight
@onready var nave_lightning: SpotLight3D = $Lighting/NaveLightning
@onready var nave_lightning_left: SpotLight3D = $Lighting/NaveLightningLeft
@onready var nave_lightning_right: SpotLight3D = $Lighting/NaveLightningRight
@onready var nave_lightning_far: SpotLight3D = $Lighting/NaveLightningFar
@onready var window_panes: Node3D = $CryptGeometry/WindowPanes
@onready var nave_window_panes: Node3D = $CathedralNave/NaveWindowPanes

@onready var ambience_player: AudioStreamPlayer = $Audio/AmbiencePlayer
@onready var thunder_player: AudioStreamPlayer = $Audio/ThunderPlayer
@onready var drip_player: AudioStreamPlayer = $Audio/DripPlayer
@onready var bell_player: AudioStreamPlayer = $Audio/FuneralBellPlayer
@onready var catch_sfx_player: AudioStreamPlayer = $Audio/CatchSfxPlayer

@onready var crypt_ash: GPUParticles3D = $Atmosphere/CryptAshParticles
@onready var gate_dust: GPUParticles3D = $Atmosphere/GateDustParticles

var state: GameState = GameState.TITLE
var _rng := RandomNumberGenerator.new()
var _lightning_timer: float = 4.2
var _drip_timer: float = 2.8
var _thunder_streams: Array[AudioStream] = []
var _audio_started: bool = false
var _audio_unlocked_by_gesture: bool = false
var _mat_window_dark: Material
var _mat_window_flash: Material
var _post_mat: ShaderMaterial = null
var _lightning_intensity: float = 0.0
var _title_cam_time: float = 0.0
var _title_cam_base_pos: Vector3

var _act_two_started: bool = false
var _seals_broken: int = 0


func _ready() -> void:
	_rng.randomize()
	_ensure_audio_buses_unmuted()
	_title_cam_base_pos = title_camera.position
	_thunder_streams = [
		load("res://assets/audio/thunder_1.wav"),
		load("res://assets/audio/thunder_2.wav"),
	]
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_mat_window_dark = dark_mat
	_mat_window_flash = load("res://assets/shaders/mat_emissive_white.tres")
	_post_mat = post_rect.material as ShaderMaterial

	# Apply monochrome ink manga shaders to all imported GLB props & static geometry
	MangaStyle.apply_smart_manga_materials($CryptGeometry)
	MangaStyle.apply_smart_manga_materials($Props)
	MangaStyle.apply_smart_manga_materials($CathedralCorridor)
	MangaStyle.apply_smart_manga_materials($CathedralNave)

	_set_window_flash(0.0)

	# Wire signals
	hud.start_requested.connect(_start_game)
	hud.resume_requested.connect(_resume_game)
	hud.restart_requested.connect(_restart_game)
	hud.retry_act_two_requested.connect(_respawn_act_two)

	player.lantern_toggled.connect(hud.set_lantern_open)
	player.interact_prompt_changed.connect(hud.set_interact_prompt)
	player.first_input_received.connect(_on_user_audio_gesture)

	if bellringer != null:
		bellringer.set_player(player)
		bellringer.player_caught.connect(_on_player_caught)

	winch_lever.lever_pulled.connect(_on_lever_pulled)
	portcullis_gate.gate_opening.connect(_on_gate_opening)
	portcullis_gate.gate_opened.connect(_on_gate_opened)
	nave_trigger.body_entered.connect(_on_nave_entered)

	iron_seal_left.seal_broken.connect(_on_seal_broken)
	iron_seal_right.seal_broken.connect(_on_seal_broken)
	iron_seal_altar.seal_broken.connect(_on_seal_broken)
	belltower_door.door_opening.connect(_on_belltower_door_opening)
	belltower_door.door_opened.connect(_on_belltower_door_opened)

	if ambience_player != null and ambience_player.stream is AudioStreamMP3:
		(ambience_player.stream as AudioStreamMP3).loop = true
	ambience_player.finished.connect(func():
		if is_inside_tree():
			ambience_player.play()
	)

	# Start in atmospheric title screen looking down the vaulted crypt
	title_camera.current = true
	player.set_controls_enabled(false)
	hud.show_title_screen()
	hud.set_lantern_open(player.lantern_open)

	# Defer ambient audio start by two process frames to avoid scene-entry hitches
	_deferred_audio_boot()


func _ensure_audio_buses_unmuted() -> void:
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, 0.0)
	var footsteps_idx := AudioServer.get_bus_index("Footsteps")
	if footsteps_idx != -1:
		AudioServer.set_bus_mute(footsteps_idx, false)
		AudioServer.set_bus_volume_db(footsteps_idx, 0.0)


func _deferred_audio_boot() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_ensure_ambience_playing(false)


func _on_user_audio_gesture() -> void:
	_ensure_ambience_playing(true)


func _ensure_ambience_playing(from_user_gesture: bool = false) -> void:
	if not is_inside_tree():
		return
	_ensure_audio_buses_unmuted()
	if ambience_player == null:
		return
	if from_user_gesture and not _audio_unlocked_by_gesture:
		_audio_unlocked_by_gesture = true
		_audio_started = true
		# Force-restart ambience on first real user gesture so suspended browser WebAudio unlocks cleanly
		var pos := ambience_player.get_playback_position() if ambience_player.playing else 0.0
		ambience_player.stop()
		ambience_player.play(pos)
		if bellringer != null and _act_two_started and bellringer.has_method("ensure_audio_unlocked"):
			bellringer.call("ensure_audio_unlocked")
		return
	if not ambience_player.playing:
		ambience_player.play()
	_audio_started = true


func _start_game() -> void:
	_ensure_ambience_playing(true)
	state = GameState.PLAYING
	title_camera.current = false
	var title_light := title_camera.get_node_or_null("TitleKeyLight") as Light3D
	if title_light != null:
		title_light.visible = false
	player.camera.current = true
	player.activate_audio_listener()
	player.set_controls_enabled(true)
	hud.show_gameplay_hud()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.show_ephemeral_notice("Подземная крипта — найдите рычаг, чтобы поднять решётку ворот", 4.0)


func _pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	player.set_controls_enabled(false)
	if bellringer != null and _act_two_started:
		bellringer.set_physics_process(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_pause_menu()


func _resume_game() -> void:
	if state != GameState.PAUSED:
		return
	_ensure_ambience_playing(true)
	state = GameState.PLAYING
	player.activate_audio_listener()
	player.set_controls_enabled(true)
	if bellringer != null and _act_two_started:
		bellringer.set_physics_process(true)
	hud.show_gameplay_hud()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _restart_game() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		if event.is_pressed():
			_ensure_ambience_playing(true)

	if event.is_action_pressed("pause_game"):
		if state == GameState.PLAYING:
			_pause_game()
			get_viewport().set_input_as_handled()
		elif state == GameState.PAUSED:
			_resume_game()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Subtle slow drift on title camera
	if state == GameState.TITLE:
		_title_cam_time += delta
		title_camera.position.x = _title_cam_base_pos.x + sin(_title_cam_time * 0.28) * 0.35
		title_camera.position.y = _title_cam_base_pos.y + sin(_title_cam_time * 0.41) * 0.10

	# Periodic distant lightning flashes through the high barred & cathedral windows
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_trigger_lightning_flash()
		_lightning_timer = _rng.randf_range(6.5, 13.5)

	if _lightning_intensity > 0.001:
		_lightning_intensity = maxf(0.0, _lightning_intensity - delta * 2.4)
		_set_window_flash(_lightning_intensity)

	# Periodic subterranean dripping water echoes
	_drip_timer -= delta
	if _drip_timer <= 0.0:
		if drip_player != null and is_inside_tree() and _audio_started:
			drip_player.pitch_scale = _rng.randf_range(0.82, 1.24)
			drip_player.volume_db = _rng.randf_range(-18.0, -11.0)
			drip_player.play()
		_drip_timer = _rng.randf_range(3.5, 8.2)


func _trigger_lightning_flash() -> void:
	# Double-flicker realistic storm flash
	var tw := create_tween()
	tw.tween_method(_set_window_flash, 0.0, 1.0, 0.05)
	tw.tween_callback(_notify_bellringer_lightning_flash)
	tw.tween_method(_set_window_flash, 1.0, 0.25, 0.09)
	tw.tween_method(_set_window_flash, 0.25, 0.95, 0.06)
	tw.tween_callback(_notify_bellringer_lightning_flash)
	tw.tween_method(_set_window_flash, 0.95, 0.0, 0.55)

	# Distant rumbling thunder slightly delayed after the flash
	var thunder_delay := _rng.randf_range(0.35, 1.1)
	var tw_audio := create_tween()
	tw_audio.tween_interval(thunder_delay)
	tw_audio.tween_callback(_play_thunder)


func _notify_bellringer_lightning_flash() -> void:
	if not is_inside_tree() or state != GameState.PLAYING or not _act_two_started:
		return
	if is_instance_valid(bellringer) and bellringer.is_inside_tree() and bellringer.has_method("on_lightning_flash"):
		bellringer.call("on_lightning_flash")


func _play_thunder() -> void:
	if not is_inside_tree() or thunder_player == null or _thunder_streams.is_empty():
		return
	if not _audio_started:
		return
	thunder_player.stream = _thunder_streams[_rng.randi_range(0, _thunder_streams.size() - 1)]
	thunder_player.pitch_scale = _rng.randf_range(0.88, 1.08)
	thunder_player.volume_db = _rng.randf_range(-7.5, -3.5)
	thunder_player.play()


func _set_window_flash(intensity: float) -> void:
	_lightning_intensity = intensity
	lightning_light_left.light_energy = intensity * 5.2
	lightning_light_right.light_energy = intensity * 5.2
	nave_lightning.light_energy = intensity * 7.5
	if nave_lightning_left != null:
		nave_lightning_left.light_energy = intensity * 8.5
	if nave_lightning_right != null:
		nave_lightning_right.light_energy = intensity * 8.5
	if nave_lightning_far != null:
		nave_lightning_far.light_energy = intensity * 9.0
	if _post_mat != null:
		_post_mat.set_shader_parameter("lightning_flash", intensity)
	var pane_mat: Material = _mat_window_flash if intensity > 0.18 else _mat_window_dark
	_apply_window_pane_material(window_panes, pane_mat)
	if nave_window_panes != null:
		_apply_window_pane_material(nave_window_panes, pane_mat)


func _apply_window_pane_material(node: Node, mat: Material) -> void:
	if node == null:
		return
	if node is MeshInstance3D and node.name.begins_with("WindowPane"):
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_window_pane_material(child, mat)


func _on_lever_pulled() -> void:
	hud.show_ephemeral_notice("Цепи пришли в движение... Тяжёлые ворота поднимаются", 3.6)
	portcullis_gate.open_gate()


func _on_gate_opening() -> void:
	player.add_camera_shake(0.55)
	if gate_dust != null:
		gate_dust.emitting = true


func _on_gate_opened() -> void:
	if not is_inside_tree():
		return
	hud.show_ephemeral_notice("Путь в каменный коридор к нефу собора открыт", 3.8)


func _on_nave_entered(body: Node3D) -> void:
	if _act_two_started or state != GameState.PLAYING or body != player:
		return
	_act_two_started = true

	# Deeper cavernous reverb for stone footsteps in the Cathedral Nave
	player.set_footstep_reverb(0.86, 0.52)

	# Activate The Faceless Bellringer stalking the Cathedral Nave
	if bellringer != null:
		bellringer.set_active(true)

	# Atmospheric lightning flash illuminating the vaulted hall silhouette
	_trigger_lightning_flash()
	hud.show_act_title("АКТ II — НЕФ СОБОРА", 3.0)
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)


func _on_seal_broken(seal_index: int) -> void:
	_seals_broken = mini(_seals_broken + 1, TOTAL_SEALS)
	hud.update_seal_counter(_seals_broken, TOTAL_SEALS)
	player.add_camera_shake(0.52)

	# Alert the Bellringer to the loud metallic chain/bell noise at the player's position
	if bellringer != null and _act_two_started:
		var noise_pos := player.global_position if (is_instance_valid(player) and player.is_inside_tree()) else _get_seal_position(seal_index)
		bellringer.alert_to_noise(noise_pos)

	# Release one heavy chain on the Belltower double door
	if belltower_door != null:
		belltower_door.release_chain(_seals_broken)

	# Deep distant funeral bell toll right after the metallic chain snap
	var tw_bell := create_tween()
	tw_bell.tween_interval(0.38)
	tw_bell.tween_callback(_play_distant_bell)

	if _seals_broken >= TOTAL_SEALS:
		var tw_unlock := create_tween()
		tw_unlock.tween_interval(1.15)
		tw_unlock.tween_callback(func():
			if state == GameState.PLAYING and _seals_broken >= TOTAL_SEALS and is_instance_valid(belltower_door) and belltower_door.is_inside_tree():
				belltower_door.unlock_and_open()
		)
	else:
		var remaining := TOTAL_SEALS - _seals_broken
		var word := "печать" if remaining == 1 else "печати"
		hud.show_ephemeral_notice("Железная печать сорвана... Осталось: %d %s" % [remaining, word], 3.2)


func _get_seal_position(seal_index: int) -> Vector3:
	match seal_index:
		1:
			return iron_seal_left.global_position
		2:
			return iron_seal_right.global_position
		3:
			return iron_seal_altar.global_position
	return player.global_position


var _kill_seq_tween: Tween = null


func _on_player_caught() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.CAUGHT
	player.set_controls_enabled(false)
	player.set_lantern_viewmodel_visible(false)
	player.set_kill_light_dimmed(true)
	player.set_kill_tremble(0.0)
	hud.hide_for_kill_sequence()

	if bellringer != null:
		bellringer.set_physics_process(false)

	# Position Bellringer directly in front of the player at dramatic close range (~1.40m)
	var p_pos := player.global_position
	var b_pos := bellringer.global_position if bellringer != null else (p_pos + Vector3(0.0, 0.0, -1.40))
	var flat_to_b := Vector3(b_pos.x - p_pos.x, 0.0, b_pos.z - p_pos.z)
	if flat_to_b.length_squared() < 0.001:
		flat_to_b = -player.global_transform.basis.z
		flat_to_b.y = 0.0
	flat_to_b = flat_to_b.normalized()

	var target_b_pos := Vector3(
		clampf(p_pos.x + flat_to_b.x * 1.40, -10.2, 10.2),
		2.55,
		clampf(p_pos.z + flat_to_b.z * 1.40, -58.2, -24.4)
	)
	var player_target_yaw := atan2(-flat_to_b.x, -flat_to_b.z)
	var bellringer_target_yaw := atan2(flat_to_b.x, flat_to_b.z)

	# Compute shortest angular deltas so Tween rotates smoothly without spinning 360 deg
	var p_yaw_diff := wrapf(player_target_yaw - player.rotation.y, -PI, PI)
	var p_yaw_end := player.rotation.y + p_yaw_diff

	if bellringer != null:
		var b_yaw_diff := wrapf(bellringer_target_yaw - bellringer.rotation.y, -PI, PI)
		var b_yaw_end := bellringer.rotation.y + b_yaw_diff
		bellringer.start_kill_strike_animation(target_b_pos, b_yaw_end)

	if _kill_seq_tween != null and _kill_seq_tween.is_valid():
		_kill_seq_tween.kill()

	_kill_seq_tween = create_tween()

	# --- Step 1 (0.00s - 0.45s): Snap camera to look up at Bellringer; left arm grabs throat ---
	_kill_seq_tween.set_parallel(true)
	_kill_seq_tween.tween_property(player, "rotation:y", p_yaw_end, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_seq_tween.tween_property(player.head, "rotation:x", 0.28, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_seq_tween.tween_property(player.camera, "rotation:z", 0.0, 0.14)
	_kill_seq_tween.set_parallel(false)

	# 0.18s -> 0.22s: brief tension beat right before throat grab lands
	_kill_seq_tween.tween_interval(0.04)

	# 0.22s: Throat grab jolt, upward lift (+0.16m) and subtle trembling
	_kill_seq_tween.tween_callback(func():
		if not is_inside_tree() or state != GameState.CAUGHT:
			return
		player.add_camera_shake(0.45)
		player.set_kill_tremble(0.012)
	)
	_kill_seq_tween.set_parallel(true)
	_kill_seq_tween.tween_property(player.head, "position:y", 1.74, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kill_seq_tween.tween_property(player.camera, "rotation:z", -0.055, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_kill_seq_tween.set_parallel(false)

	# --- Step 2 (0.45s - 0.85s): Bellringer raises heavy iron bell high overhead ---
	_kill_seq_tween.tween_callback(func():
		if not is_inside_tree() or state != GameState.CAUGHT:
			return
		if bellringer != null and bellringer.has_method("play_bell_raise_sfx"):
			bellringer.call("play_bell_raise_sfx")
	)
	_kill_seq_tween.set_parallel(true)
	_kill_seq_tween.tween_property(player.head, "rotation:x", 0.44, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_seq_tween.tween_property(player.head, "position:y", 1.79, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_seq_tween.tween_property(player.camera, "rotation:z", -0.075, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_seq_tween.set_parallel(false)

	# --- Step 3 (0.85s - 1.05s): Bell violently swings straight down into camera ---
	_kill_seq_tween.tween_interval(0.20)
	_kill_seq_tween.tween_callback(func():
		if not is_inside_tree() or state != GameState.CAUGHT:
			return
		player.set_kill_tremble(0.0)
		player.add_camera_shake(1.0)
		if catch_sfx_player != null:
			catch_sfx_player.play()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hud.show_caught_overlay()
	)
	_kill_seq_tween.set_parallel(true)
	_kill_seq_tween.tween_property(player.head, "rotation:x", -0.14, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_kill_seq_tween.tween_property(player.camera, "rotation:z", 0.16, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_kill_seq_tween.set_parallel(false)


func _respawn_act_two() -> void:
	if state != GameState.CAUGHT:
		return
	if _kill_seq_tween != null and _kill_seq_tween.is_valid():
		_kill_seq_tween.kill()
	_ensure_ambience_playing(true)
	_seals_broken = 0

	# Reset all 3 Iron Seals and re-lock the Belltower Door (keeping Act I completed)
	if iron_seal_left != null:
		iron_seal_left.reset_seal()
	if iron_seal_right != null:
		iron_seal_right.reset_seal()
	if iron_seal_altar != null:
		iron_seal_altar.reset_seal()
	if belltower_door != null:
		belltower_door.reset_door()

	# Cleanly respawn player at the top of the nave staircase facing into the nave
	player.respawn_at(ACT_TWO_SPAWN_POS, 0.0, true)
	player.activate_audio_listener()
	player.set_footstep_reverb(0.86, 0.52)

	# Reset Bellringer patrol and arm poses
	if bellringer != null:
		bellringer.set_physics_process(true)
		bellringer.reset_patrol()

	state = GameState.PLAYING
	hud.hide_caught_overlay()
	hud.show_gameplay_hud()
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)
	player.set_controls_enabled(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.show_ephemeral_notice("Акт II начат заново — сорвите 3 железные печати, избегая Звонаря", 3.6)


func _play_distant_bell() -> void:
	if not is_inside_tree() or bell_player == null:
		return
	bell_player.pitch_scale = _rng.randf_range(0.92, 1.02)
	bell_player.volume_db = -2.5
	bell_player.play()


func _on_belltower_door_opening() -> void:
	player.add_camera_shake(0.75)
	_trigger_lightning_flash()
	hud.show_ephemeral_notice("Все печати сорваны — массивные врата Колокольни открываются...", 4.2)


func _on_belltower_door_opened() -> void:
	if not is_inside_tree():
		return
	hud.show_ephemeral_notice("Тёмный проход к Колокольне открыт", 3.6)
