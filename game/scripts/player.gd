class_name PlayerController
extends CharacterBody3D

signal lantern_toggled(is_open: bool)
signal interact_prompt_changed(prompt_text: String)
## Запас сил от 0 до 1.
signal stamina_changed(ratio: float)
## Шум, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)
## Под прицелом другой предмет. null — ничего.
signal look_target_changed(target: Node)
## Удержание E от 0 до 1. 0 — отпущено или сорвалось.
signal hold_progress_changed(ratio: float)
## Обессиленный герой попробовал бежать и не смог.
signal sprint_refused

@export var walk_speed: float = 2.7
@export_group("Спринт")
@export var sprint_speed: float = 4.3
## На сколько секунд непрерывного бега хватает полного запаса сил.
@export var stamina_duration: float = 3.5
## За сколько секунд пустой запас восстанавливается полностью.
@export var stamina_recovery_duration: float = 5.0
## Пауза после бега, прежде чем силы начнут возвращаться.
@export var stamina_recovery_delay: float = 0.6
## После полного истощения бежать снова можно только с этой доли запаса.
@export_range(0.0, 1.0) var sprint_restart_ratio: float = 0.25
## Как далеко слышен один шаг на бегу.
@export var sprint_noise_radius: float = 14.0
## Насколько шаг на бегу громче обычного.
@export var sprint_step_boost_db: float = 4.0
@export_group("Ранение")
## Раненый бежит медленнее, но всё ещё быстрее погони (3.6).
@export var wounded_sprint_speed: float = 3.9
## Хромота: на каждый второй шаг взгляд проседает и кренится, а сам шаг тише.
@export var limp_dip: float = 0.045
@export var limp_roll_deg: float = 1.5
@export var limp_step_db: float = -4.0
## С какой доли просадки шаг считается шагом раненой ноги.
@export_range(0.0, 1.0) var limp_step_threshold: float = 0.3
## Как быстро гаснет толчок от удара.
@export var shove_damping: float = 6.0
@export_group("Из последних сил")
## Акт V и спуск к нему: бежать герой уже не может, только хромает. Шаг раненой ногой медленнее на долю weak_limp_drag, в среднем выходит около 1.8 м/с.
@export var weak_walk_speed: float = 1.95
@export_range(0.0, 0.5) var weak_limp_drag: float = 0.2
## Шаги короче и чаще, чем положено при такой скорости.
@export var weak_step_rate: float = 1.45
@export var weak_limp_dip: float = 0.09
@export var weak_limp_roll_deg: float = 3.6
## Крен в другую сторону, пока опора на здоровой ноге: доля от крена раненой.
@export_range(0.0, 1.0) var weak_counter_roll: float = 0.25
@export_group("Взгляд ведёт сцена")
## На сколько градусов надо двинуть взгляд самому, чтобы доводка тут же отпустила камеру.
@export var steer_release_deg: float = 3.0
## Пока герой вглядывается вдаль, фонарь опущен из кадра на столько метров.
@export var zoom_lantern_drop: float = 0.5
@export_group("Фонарь")
## Как далеко слышен щелчок шторки фонаря.
@export var lantern_toggle_noise_radius: float = 5.5
## Подобранный фонарь поднимается в кадр: за сколько секунд и с какой глубины, м.
@export var lantern_raise_duration: float = 0.8
@export var lantern_raise_depth: float = 0.6
## У стены или двери фонарь отходит к груди: насколько быстро, не дальше скольких метров и сколько метров вниз на метр назад.
@export var lantern_wall_damping: float = 12.0
@export var lantern_wall_max_shift: float = 0.32
@export var lantern_wall_drop: float = 0.2
@export_group("Удержание E")
## На сколько метров можно сдвинуться, пока держишь E. Дальше удержание срывается.
@export var hold_move_tolerance: float = 0.5
@export_group("")
@export var mouse_sensitivity: float = 0.0024
@export var gamepad_look_speed: float = 2.2
@export var gravity: float = 16.0
@export var bob_frequency: float = 7.8
@export var bob_amplitude: float = 0.048
## Настройка «Покачивание камеры: сниженное»: доля обычного размаха головы и крена хромоты.
@export_range(0.0, 1.0) var reduced_sway: float = 0.4
## Физика идёт 60 раз в секунду, кадры — чаще: между шагами камера плывёт сама. Если герой за шаг ушёл дальше, это перенос, и камера встаёт на место сразу.
@export var glide_max_distance: float = 0.5
@export var lantern_max_sway_deg: float = 6.5
@export var lantern_max_tilt_deg: float = 4.5
@export var lantern_sway_damping: float = 7.0
@export var lantern_bob_damping: float = 8.0
## Материал железа фонаря в руке: по нему видно, открыта ли шторка.
@export var viewmodel_material: ShaderMaterial
## Сколько крови на кольце и цепи фонаря, когда рука ранена.
@export_range(0.0, 1.0) var lantern_blood: float = 0.72
## Куда смотрят враги, проверяя видимость игрока: голова и корпус.
@export var sight_points: Array[Marker3D] = []

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var _base_fov: float = camera.fov
@onready var audio_listener: AudioListener3D = $Head/Camera3D/AudioListener3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var manga_post: MangaPostProcess = $Head/Camera3D/MangaPostProcess
@onready var lantern_rig: Node3D = $Head/Camera3D/LanternRig
## Короткий толстый луч от глаз к фонарю размером с сам фонарь. Видит стены и двери, но не низкую мебель и не невидимые барьеры.
@onready var _lantern_wall_cast: ShapeCast3D = $Head/Camera3D/LanternWallCast
@onready var lantern_model: Node3D = $Head/Camera3D/LanternRig/LanternModel
@onready var spot_light: SpotLight3D = $Head/Camera3D/LanternSpot
@onready var omni_light: OmniLight3D = $Head/Camera3D/LanternOmni

var controls_enabled: bool = false
## Игрок рассматривает гравюру: стоит на месте и не отвечает на ввод, но враги видят его как обычно.
var is_reading: bool = false
var lantern_open: bool = true
## В Крипте герой приходит в себя без фонаря.
var has_lantern: bool = true
## Запас сил от 0 до 1.
var stamina: float = 1.0
var is_sprinting: bool = false
## Бежать герой уже не может: двор Акта V и лестничная башенка перед ним.
var is_weak: bool = false
## Насколько рана взяла своё: 0 — хромает, но дерётся, 1 — еле идёт. От неё зависят скорость, шаг и крен.
var weakness: float = 0.0
## Вес раненой ноги в этот миг: 0 — опора на здоровую, 1 — нога подломилась.
var limp: float = 0.0
## Скорость не выше этой, м/с: так герой тянет груз.
var speed_limit: float = INF
## Чем звучит шаг: имя узла в AudioManager.tscn.
var footstep_event: StringName = &"PlayerFootsteps"
## Сцена ведёт героя: направление шага в мире. Пока не ноль, он идёт сам, а клавиши и взгляд игрока молчат. Работает при выключенном управлении.
var guided_way: Vector3 = Vector3.ZERO
## Груз в руках: пока он есть, E достаётся ему, куда бы игрок ни смотрел.
var burden: Node
## На сколько метров опущен фонарь, пока руки заняты.
var burden_lantern_drop: float = 0.0

var _recovery_delay_left: float = 0.0
var _is_exhausted: bool = false
var _pitch: float = 0.0
var _bob_phase: float = 0.0
## Куда шаг качнул голову и где она сейчас: камера без сглаживания и дрожи.
var _bob_target: Vector3
var _bob_position: Vector3
var _roll_target: float = 0.0
## Где герой стоял на прошлом и на последнем шаге физики.
var _glide_from: Vector3
var _glide_to: Vector3
var _last_step_sin: float = 0.0
var _flicker_time: float = 0.0
var _breath_time: float = 0.0
var _lantern_bob_phase: float = 0.0
var _move_blend: float = 0.0
var _head_base_y: float = 1.58
var _kill_tremble: float = 0.0
var _kill_light_dimmed: bool = false
var _shake_trauma: float = 0.0
var _shove: Vector3
var _steer_tween: Tween
var _steer_fought: float = 0.0
## Узкий угол обзора делает взгляд медленнее во столько же раз.
var _look_scale: float = 1.0
var _zoom_drop: float = 0.0
# Яркость открытого фонаря задаётся на узлах LanternSpot и LanternOmni в Player.tscn
var _lantern_spot_energy: float = 0.0
var _lantern_omni_energy: float = 0.0
var _rig_base_pos: Vector3
var _rig_base_rot: Vector3
var _shutter_pivot: Node3D = null
var _lantern_core: MeshInstance3D = null
var _shutter_angle_current: float = -1.85
var _shutter_angle_target: float = -1.85
var _current_prompt: String = ""
var _look_target: Node
var _hold_target: Node
var _hold_time: float = 0.0
var _hold_start: Vector3
var _rng := RandomNumberGenerator.new()

# Smooth heavily damped mouse-turn lag (processed in _process for zero tick jitter)
var _turn_lag_target := Vector2.ZERO
var _turn_lag_current := Vector2.ZERO
var _current_sway := Vector2.ZERO
var _current_bob_offset := Vector3.ZERO

var _vm_open_factor: float = 1.0
## Насколько рука с фонарём ещё ниже кадра, м.
var _rig_drop: float = 0.0
## Насколько стена отодвинула фонарь назад, м.
var _wall_shift: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_head_base_y = head.position.y
	_lantern_spot_energy = spot_light.light_energy
	_lantern_omni_energy = omni_light.light_energy
	_rig_base_pos = lantern_rig.position
	_rig_base_rot = lantern_rig.rotation
	_shutter_pivot = lantern_model.find_child("ShutterPivot", true, false) as Node3D
	_lantern_core = lantern_model.find_child("LanternCore", true, false) as MeshInstance3D

	_apply_lantern_visuals(true)
	emit_signal("lantern_toggled", lantern_open)


func activate_audio_listener() -> void:
	if audio_listener != null and is_inside_tree():
		audio_listener.make_current()


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		velocity = Vector3.ZERO
		is_sprinting = false
		limp = 0.0
		_turn_lag_target = Vector2.ZERO
		_cancel_hold()
		_set_look_target(null)


## Шаг гаснет плавно, как при отпущенных клавишах.
func set_reading(enabled: bool) -> void:
	is_reading = enabled
	if enabled:
		_cancel_hold()
		_set_look_target(null)


func set_lantern_viewmodel_visible(is_visible: bool) -> void:
	if lantern_rig != null:
		lantern_rig.visible = is_visible and has_lantern


## Герой остаётся без фонаря: рука пуста, света нет, F молчит.
func drop_lantern() -> void:
	has_lantern = false
	lantern_rig.hide()
	set_lantern_open(false)


## Фонарь поднят с пола: рука входит в кадр, шторка открывается сама.
func take_lantern() -> void:
	has_lantern = true
	lantern_rig.show()
	_rig_drop = lantern_raise_depth
	create_tween().tween_property(self, "_rig_drop", 0.0, lantern_raise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	toggle_lantern()


## Поза головы в сценах: высота глаз, наклон взгляда и крен, рад. С наклона взгляда игрок продолжит смотреть сам.
func set_head_pose(height: float, pitch: float, roll: float) -> void:
	head.position.y = height
	_pitch = pitch
	head.rotation.x = pitch
	camera.rotation.z = roll


## Сразу во всю силу или снова здоров. Плавно слабость наращивает WoundedState.
func set_weak(enabled: bool) -> void:
	is_weak = enabled
	weakness = 1.0 if enabled else 0.0


## Кровь с раненой руки стекла на кольцо, цепь и рёбра фонаря.
func set_lantern_bloody(enabled: bool) -> void:
	viewmodel_material.set_shader_parameter(&"blood", lantern_blood if enabled else 0.0)


## Всё, что акт поменял в герое, возвращается к обычному.
func clear_act_state() -> void:
	set_weak(false)
	set_lantern_bloody(false)
	speed_limit = INF
	footstep_event = &"PlayerFootsteps"
	burden = null
	burden_lantern_drop = 0.0
	guided_way = Vector3.ZERO


func set_kill_tremble(amount: float) -> void:
	_kill_tremble = maxf(0.0, amount)


func set_kill_light_dimmed(dimmed: bool) -> void:
	_kill_light_dimmed = dimmed
	if dimmed:
		spot_light.light_energy = 0.0
		omni_light.light_energy = 0.0


## Возрождение после смерти: новое место, полный запас сил, фонарь всегда открыт.
func respawn_at(point: Transform3D) -> void:
	place_at(point)
	_recovery_delay_left = 0.0
	_is_exhausted = false
	_set_stamina(1.0)
	set_lantern_open(true)


## Перенос в другую точку. Фонарь и запас сил не меняются.
func place_at(point: Transform3D) -> void:
	global_position = point.origin
	rotation = Vector3(0.0, point.basis.get_euler().y, 0.0)
	_pitch = 0.0
	head.position = Vector3(0.0, _head_base_y, 0.0)
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_move_blend = 0.0
	_turn_lag_target = Vector2.ZERO
	_turn_lag_current = Vector2.ZERO
	_current_sway = Vector2.ZERO
	_current_bob_offset = Vector3.ZERO
	_wall_shift = 0.0
	_shake_trauma = 0.0
	_kill_tremble = 0.0
	_shove = Vector3.ZERO
	stop_steering()
	_kill_light_dimmed = false
	lantern_rig.visible = has_lantern
	lantern_rig.position = _rig_base_pos
	lantern_rig.rotation = _rig_base_rot
	_reset_glide()
	reset_physics_interpolation()
	_set_prompt("")


## Штатная интерполяция движка сгладила бы и поворот, а он идёт от мыши каждый кадр: взгляд стал бы вязким и рваным.
## Поэтому на Player она выключена, а место камеры между шагами физики считаем сами. Поворот остаётся мгновенным.
func _get_glide() -> Vector3:
	var behind := _glide_from.lerp(_glide_to, Engine.get_physics_interpolation_fraction()) - global_position
	return Vector3.ZERO if behind.length() > glide_max_distance else head.global_basis.inverse() * behind


func _reset_glide() -> void:
	_bob_target = Vector3.ZERO
	_bob_position = Vector3.ZERO
	_roll_target = 0.0
	_glide_from = global_position
	_glide_to = global_position


## Мгновенно и без звука, в отличие от toggle_lantern().
func set_lantern_open(is_open: bool) -> void:
	if lantern_open == is_open:
		return
	lantern_open = is_open
	_shutter_angle_target = -1.85 if lantern_open else 0.0
	_apply_lantern_visuals(true)
	lantern_toggled.emit(lantern_open)


func add_camera_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


## Удар отбрасывает, но управление остаётся: игрок может тут же бежать.
func shove(push: Vector3) -> void:
	_shove = push


## Мягко довернуть взгляд к точке. Управление остаётся: стоит игроку самому повести взгляд, и доводка отпускает.
func steer_look(point: Vector3, seconds: float) -> void:
	stop_steering()
	_steer_fought = 0.0
	var way := point - camera.global_position
	var yaw := atan2(-way.x, -way.z)
	var pitch := atan2(way.y, Vector2(way.x, way.z).length())
	var from := Vector2(rotation.y, _pitch)
	_steer_tween = create_tween().set_ignore_time_scale()
	_steer_tween.tween_method(func(ratio: float) -> void:
		rotation.y = lerp_angle(from.x, yaw, ratio)
		_pitch = lerpf(from.y, pitch, ratio)
		head.rotation.x = _pitch
	, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func stop_steering() -> void:
	if _steer_tween != null:
		_steer_tween.kill()
		_steer_tween = null


## Вглядеться вдаль: 0 — обычный угол обзора, 1 — fov. Взглядом по-прежнему управляет игрок.
func set_zoom(amount: float, fov: float) -> void:
	camera.fov = lerpf(_base_fov, fov, amount)
	_look_scale = tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(_base_fov) * 0.5)
	_zoom_drop = zoom_lantern_drop * amount


## Игрок повёл взгляд сам, рад.
func _fight_steering(turn: float) -> void:
	_steer_fought += rad_to_deg(turn)
	if _steer_fought > steer_release_deg:
		stop_steering()


func toggle_lantern() -> void:
	lantern_open = not lantern_open
	_shutter_angle_target = -1.85 if lantern_open else 0.0
	_apply_lantern_visuals(false)
	AudioManager.play(&"LanternOpen" if lantern_open else &"LanternClose")
	noise_made.emit(global_position, lantern_toggle_noise_radius)
	emit_signal("lantern_toggled", lantern_open)


func _apply_lantern_visuals(instant: bool) -> void:
	if instant:
		_shutter_angle_current = -1.85 if lantern_open else 0.0
		_vm_open_factor = 1.0 if lantern_open else 0.0
		if _shutter_pivot != null:
			_shutter_pivot.rotation.y = _shutter_angle_current
		_update_viewmodel_open_factor(_vm_open_factor)
	if _lantern_core != null:
		_lantern_core.visible = lantern_open
	if not lantern_open:
		spot_light.light_energy = 0.0
		omni_light.light_energy = 0.0


func _update_viewmodel_open_factor(factor: float) -> void:
	if viewmodel_material != null:
		viewmodel_material.set_shader_parameter("lantern_open_factor", factor)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or is_reading:
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var yaw_delta := -mm.relative.x * mouse_sensitivity * GameSettings.mouse_look * _look_scale
		var pitch_delta := -mm.relative.y * mouse_sensitivity * GameSettings.mouse_look * _look_scale * _get_pitch_sign()
		_fight_steering(absf(yaw_delta) + absf(pitch_delta))
		rotate_y(yaw_delta)
		var prev_pitch := _pitch
		_pitch = clampf(_pitch + pitch_delta, deg_to_rad(-78.0), deg_to_rad(78.0))
		head.rotation.x = _pitch

		var max_sway_z := deg_to_rad(lantern_max_sway_deg)
		var max_tilt_x := deg_to_rad(lantern_max_tilt_deg)
		_turn_lag_target.x = clampf(_turn_lag_target.x - clampf(yaw_delta, -0.10, 0.10) * 0.42, -max_sway_z, max_sway_z)
		_turn_lag_target.y = clampf(_turn_lag_target.y + clampf(_pitch - prev_pitch, -0.08, 0.08) * 0.30, -max_tilt_x, max_tilt_x)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			if has_lantern:
				toggle_lantern()
			return

	if event.is_action_pressed("toggle_lantern") and has_lantern:
		toggle_lantern()
		return

	if event.is_action_pressed("interact"):
		_try_interact()
		return


## Инверсия оси Y переворачивает и мышь, и стик.
func _get_pitch_sign() -> float:
	return -1.0 if GameSettings.invert_y else 1.0


func _physics_process(delta: float) -> void:
	var is_guided := guided_way != Vector3.ZERO
	_glide_from = _glide_to
	_glide_to = global_position
	if not controls_enabled and not is_guided:
		return
	# Луч взаимодействия считает от настоящего места камеры
	camera.position = _bob_position

	# Optional gamepad right-stick look
	var stick_speed := gamepad_look_speed * GameSettings.stick_look * _look_scale if controls_enabled else 0.0
	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var look_y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var max_sway_z := deg_to_rad(lantern_max_sway_deg)
	var max_tilt_x := deg_to_rad(lantern_max_tilt_deg)
	if absf(look_x) > 0.18 and not is_reading:
		var joy_yaw := -look_x * stick_speed * delta
		_fight_steering(absf(joy_yaw))
		rotate_y(joy_yaw)
		_turn_lag_target.x = clampf(_turn_lag_target.x - joy_yaw * 0.42, -max_sway_z, max_sway_z)
	if absf(look_y) > 0.18 and not is_reading:
		var prev_pitch := _pitch
		_fight_steering(absf(look_y * stick_speed * delta))
		_pitch = clampf(_pitch - look_y * stick_speed * delta * _get_pitch_sign(), deg_to_rad(-78.0), deg_to_rad(78.0))
		head.rotation.x = _pitch
		_turn_lag_target.y = clampf(_turn_lag_target.y + (_pitch - prev_pitch) * 0.30, -max_tilt_x, max_tilt_x)

	# Gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Horizontal movement
	var input_vec := Vector2.ZERO if is_reading or not controls_enabled else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_update_sprint(delta, input_vec.length_squared() > 0.01)
	var run_speed := wounded_sprint_speed if ChapterManager.player_wounded else sprint_speed
	var move_speed := run_speed if is_sprinting else walk_speed
	move_speed = lerpf(move_speed, weak_walk_speed * (1.0 - weak_limp_drag * limp), weakness)
	move_speed = minf(move_speed, speed_limit)
	var move_dir := guided_way if is_guided else (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var move_damp := 1.0 - exp(-10.0 * delta)
	var stop_damp := 1.0 - exp(-12.0 * delta)
	if move_dir.length_squared() > 0.001:
		velocity.x = lerpf(velocity.x, move_dir.x * move_speed, move_damp)
		velocity.z = lerpf(velocity.z, move_dir.z * move_speed, move_damp)
	else:
		velocity.x = lerpf(velocity.x, 0.0, stop_damp)
		velocity.z = lerpf(velocity.z, 0.0, stop_damp)

	move_and_slide()
	if _shove.length_squared() > 0.01:
		move_and_collide(_shove * delta)
		_shove *= exp(-shove_damping * delta)
	_glide_to = global_position

	# Smooth head bob and heavy leather boot footsteps
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var cam_target_pos := Vector3.ZERO
	limp = 0.0
	var roll := 0.0
	if is_on_floor() and horiz_speed > 0.35:
		var speed_ratio := clampf(horiz_speed / walk_speed, 0.0, sprint_speed / walk_speed)
		_bob_phase += delta * bob_frequency * speed_ratio * lerpf(1.0, weak_step_rate, weakness)
		var sin_bob := sin(_bob_phase)
		var cos_half := cos(_bob_phase * 0.5)
		cam_target_pos = Vector3(
			cos_half * bob_amplitude * 0.55,
			sin_bob * bob_amplitude,
			0.0
		)
		if ChapterManager.player_wounded:
			limp = pow(maxf(cos_half, 0.0), 2.0)
			cam_target_pos.y -= limp * lerpf(limp_dip, weak_limp_dip, weakness)
			roll = limp * deg_to_rad(lerpf(limp_roll_deg, weak_limp_roll_deg, weakness))
			roll -= pow(maxf(-cos_half, 0.0), 2.0) * deg_to_rad(weak_limp_roll_deg) * weak_counter_roll * weakness
		# Trigger footstep at bottom of stride
		if _last_step_sin >= -0.75 and sin_bob < -0.75:
			var step_db := sprint_step_boost_db if is_sprinting else 0.0
			# Раненую ногу герой бережёт: ступает тише
			AudioManager.play(footstep_event, step_db + (limp_step_db if limp > limp_step_threshold else 0.0))
			if is_sprinting:
				noise_made.emit(global_position, sprint_noise_radius)
		_last_step_sin = sin_bob

	if GameSettings.is_sway_reduced:
		cam_target_pos *= reduced_sway
		roll *= reduced_sway
	_bob_target = cam_target_pos
	_roll_target = roll

	if not is_reading and controls_enabled:
		_set_look_target(_find_interactable())
	_update_hold(delta)


func _process(delta: float) -> void:
	_flicker_time += delta
	_breath_time += delta

	if controls_enabled or guided_way != Vector3.ZERO:
		var cam_damp := 1.0 - exp(-9.0 * delta)
		_bob_position = _bob_position.lerp(_bob_target, cam_damp)
		if ChapterManager.player_wounded:
			camera.rotation.z = lerpf(camera.rotation.z, _roll_target, cam_damp)

	# Camera trauma shake & kill-sequence throat-grab trembling (active even when controls are locked)
	if not controls_enabled and guided_way == Vector3.ZERO:
		var offset := Vector3.ZERO
		if _kill_tremble > 0.0005:
			offset.x += _rng.randf_range(-_kill_tremble, _kill_tremble)
			offset.y += _rng.randf_range(-_kill_tremble, _kill_tremble)
		if _shake_trauma > 0.001:
			var s := _shake_trauma * _shake_trauma * 0.075
			offset.x += _rng.randf_range(-s, s)
			offset.y += _rng.randf_range(-s, s)
			_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.1)
		_bob_target = Vector3.ZERO
		_bob_position = offset
	elif _shake_trauma > 0.001:
		var s := _shake_trauma * _shake_trauma * 0.055
		_bob_position.x += _rng.randf_range(-s, s)
		_bob_position.y += _rng.randf_range(-s, s)
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 0.9)
	camera.position = _bob_position + _get_glide()

	# --- Clean, steady hanging lantern motion (updated per render frame for zero jitter) ---
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var target_move_blend := 0.0
	if controls_enabled and is_on_floor() and horiz_speed > 0.2:
		target_move_blend = clampf((horiz_speed - 0.2) / maxf(walk_speed - 0.2, 0.1), 0.0, 1.0)
	_move_blend = lerpf(_move_blend, target_move_blend, 1.0 - exp(-7.5 * delta))

	# Single clean, low-frequency pendulum bob ONLY while moving
	var bob_pos := Vector3.ZERO
	var bob_roll_z := 0.0
	if _move_blend > 0.005:
		_lantern_bob_phase += delta * (bob_frequency * 0.5) * (0.45 + 0.55 * _move_blend)
		var s := sin(_lantern_bob_phase)
		var c2 := cos(_lantern_bob_phase * 2.0)
		bob_pos.x = s * 0.0085 * _move_blend
		bob_pos.y = -c2 * 0.0065 * _move_blend
		bob_roll_z = s * deg_to_rad(2.3) * _move_blend

	# Barely perceptible gentle vertical breathing sway when standing still (zero rotational wobble)
	var idle_weight := 1.0 - _move_blend
	var breath_y := sin(_breath_time * 1.05) * 0.0018 * idle_weight
	var target_pos_offset := Vector3(bob_pos.x, bob_pos.y + breath_y, 0.0)

	# Smooth heavily damped lag when turning the mouse
	var max_sway_z := deg_to_rad(lantern_max_sway_deg)
	var max_tilt_x := deg_to_rad(lantern_max_tilt_deg)
	_turn_lag_target = _turn_lag_target.lerp(Vector2.ZERO, 1.0 - exp(-5.8 * delta))
	_turn_lag_current = _turn_lag_current.lerp(_turn_lag_target, 1.0 - exp(-9.0 * delta))

	var target_sway := Vector2(
		clampf(bob_roll_z + _turn_lag_current.x, -max_sway_z, max_sway_z),
		clampf(_turn_lag_current.y, -max_tilt_x, max_tilt_x)
	)
	_current_sway = _current_sway.lerp(target_sway, 1.0 - exp(-lantern_sway_damping * delta))
	_current_bob_offset = _current_bob_offset.lerp(target_pos_offset, 1.0 - exp(-lantern_bob_damping * delta))

	var reach := _lantern_wall_cast.target_position
	var blocked := minf(reach.length() * (1.0 - _lantern_wall_cast.get_closest_collision_safe_fraction()), lantern_wall_max_shift)
	_wall_shift = lerpf(_wall_shift, blocked, 1.0 - exp(-lantern_wall_damping * delta))
	var wall_offset := (Vector3.DOWN * lantern_wall_drop - reach.normalized()) * _wall_shift

	lantern_rig.position = _rig_base_pos + _current_bob_offset + Vector3.DOWN * (_rig_drop + _zoom_drop + burden_lantern_drop) + wall_offset
	lantern_rig.rotation = Vector3(
		_rig_base_rot.x + _current_sway.y,
		_rig_base_rot.y,
		_rig_base_rot.z + _current_sway.x
	)

	# Lantern shutter rotation & realistic flame flicker
	_shutter_angle_current = lerpf(_shutter_angle_current, _shutter_angle_target, 1.0 - exp(-14.0 * delta))
	if _shutter_pivot != null:
		_shutter_pivot.rotation.y = _shutter_angle_current

	if lantern_open and not _kill_light_dimmed:
		var f1 := sin(_flicker_time * 13.7) * 0.06
		var f2 := sin(_flicker_time * 27.3 + 1.3) * 0.04
		var f3 := sin(_flicker_time * 5.1) * 0.05
		var flicker := 1.0 + f1 + f2 + f3
		spot_light.light_energy = lerpf(spot_light.light_energy, _lantern_spot_energy * flicker, 1.0 - exp(-18.0 * delta))
		omni_light.light_energy = lerpf(omni_light.light_energy, _lantern_omni_energy * flicker, 1.0 - exp(-18.0 * delta))
		_vm_open_factor = lerpf(_vm_open_factor, clampf(0.95 + (flicker - 1.0) * 1.1, 0.82, 1.18), 1.0 - exp(-16.0 * delta))
	else:
		spot_light.light_energy = lerpf(spot_light.light_energy, 0.0, 1.0 - exp(-20.0 * delta))
		omni_light.light_energy = lerpf(omni_light.light_energy, 0.0, 1.0 - exp(-20.0 * delta))
		_vm_open_factor = lerpf(_vm_open_factor, 0.0, 1.0 - exp(-16.0 * delta))
	_update_viewmodel_open_factor(_vm_open_factor)


func _update_sprint(delta: float, wants_to_move: bool) -> void:
	if is_weak:
		is_sprinting = false
		if wants_to_move and Input.is_action_just_pressed("sprint"):
			sprint_refused.emit()
		return
	is_sprinting = wants_to_move and not _is_exhausted and Input.is_action_pressed("sprint")
	if is_sprinting:
		_recovery_delay_left = stamina_recovery_delay
		_set_stamina(stamina - delta / stamina_duration)
		if stamina <= 0.0:
			_is_exhausted = true
			is_sprinting = false
		return
	_recovery_delay_left = maxf(0.0, _recovery_delay_left - delta)
	if _recovery_delay_left <= 0.0:
		_set_stamina(stamina + delta / stamina_recovery_duration)
	if stamina >= sprint_restart_ratio:
		_is_exhausted = false


func _set_stamina(value: float) -> void:
	var new_stamina := clampf(value, 0.0, 1.0)
	if new_stamina == stamina:
		return
	stamina = new_stamina
	stamina_changed.emit(stamina)


func _set_look_target(target: Node) -> void:
	_set_prompt(target.call("get_interact_prompt") if target != null else "")
	if target != _look_target:
		_look_target = target
		look_target_changed.emit(target)


## Обычный предмет срабатывает сразу, печать — после удержания.
func _try_interact() -> void:
	var target := _find_interactable()
	if target == null:
		return
	if not target.has_method("begin_hold"):
		target.call("interact")
		if not is_reading:
			_set_look_target(target)
	elif target.call("can_hold") and not is_sprinting:
		_hold_target = target
		_hold_time = 0.0
		_hold_start = global_position
		_hold_target.call("begin_hold")
	elif target.has_method("inspect"):
		target.call("inspect")


## Удержание срывается, если отпустить E, отвести взгляд, отойти, побежать или если цель уже не достать.
func _update_hold(delta: float) -> void:
	if _hold_target == null:
		return
	var is_holding: bool = (
		Input.is_action_pressed("interact")
		and _look_target == _hold_target
		and not is_sprinting
		and global_position.distance_to(_hold_start) <= hold_move_tolerance
		and _hold_target.call("can_hold")
	)
	if not is_holding:
		_cancel_hold()
		return
	_hold_time += delta
	var duration: float = _hold_target.get("hold_duration")
	if _hold_time < duration:
		hold_progress_changed.emit(_hold_time / duration)
		return
	var target := _hold_target
	_hold_target = null
	hold_progress_changed.emit(0.0)
	target.call("interact")


func _cancel_hold() -> void:
	if _hold_target == null:
		return
	_hold_target.call("cancel_hold")
	_hold_target = null
	hold_progress_changed.emit(0.0)


func _find_interactable() -> Node:
	if burden != null:
		return burden
	if not interact_ray.is_colliding():
		return null
	var col := interact_ray.get_collider()
	var node: Node = col as Node
	while node != null:
		if node.has_method("interact"):
			return node
		node = node.get_parent()
	return null


func _set_prompt(raw_text: String) -> void:
	var text := GameSettings.fill_keys(raw_text)
	if text != _current_prompt:
		_current_prompt = text
		emit_signal("interact_prompt_changed", text)
