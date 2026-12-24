class_name KillSequence
extends Node
## Сцена смерти от Звонаря: захват за горло, замах, удар колоколом в камеру.

## Удар пришёлся в камеру: пора показать экран смерти.
signal struck

## На каком расстоянии от игрока встаёт Звонарь.
@export var strike_distance: float = 1.40
## На лестнице взгляд поднимается или опускается вслед за Звонарём, но не больше чем на столько градусов.
@export_range(0.0, 60.0) var max_slope_pitch_deg: float = 40.0

var _tween: Tween


func play(player: PlayerController, killer: FacelessBellringer) -> void:
	player.set_controls_enabled(false)
	player.set_lantern_viewmodel_visible(false)
	player.set_kill_light_dimmed(true)
	player.set_kill_tremble(0.0)
	killer.set_physics_process(false)

	# Звонарь встаёт вплотную перед игроком, оба поворачиваются друг к другу
	var to_killer := killer.global_position - player.global_position
	to_killer.y = 0.0
	if to_killer.length_squared() < 0.001:
		to_killer = -player.global_transform.basis.z
		to_killer.y = 0.0
	to_killer = to_killer.normalized()
	var player_yaw := _nearest_yaw(player.rotation.y, atan2(-to_killer.x, -to_killer.z))
	var killer_yaw := _nearest_yaw(killer.rotation.y, atan2(to_killer.x, to_killer.z))
	var strike_position := player.global_position + to_killer * strike_distance
	# На лестнице Звонарь стоит на своей ступени, а не на высоте игрока
	strike_position.y = killer.global_position.y
	killer.start_kill_strike_animation(strike_position, killer_yaw)
	var max_slope := deg_to_rad(max_slope_pitch_deg)
	var slope_pitch := clampf(atan2(strike_position.y - player.global_position.y, strike_distance), -max_slope, max_slope)

	stop()
	_tween = create_tween()

	# 0.00–0.45 с: взгляд рвётся вверх, левая рука хватает за горло
	_tween.set_parallel(true)
	_tween.tween_property(player, "rotation:y", player_yaw, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(player.head, "rotation:x", slope_pitch + 0.28, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(player.camera, "rotation:z", 0.0, 0.14)
	_tween.set_parallel(false)
	_tween.tween_interval(0.04)
	_tween.tween_callback(func() -> void:
		player.add_camera_shake(0.45)
		player.set_kill_tremble(0.012)
	)
	_tween.set_parallel(true)
	_tween.tween_property(player.head, "position:y", 1.74, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(player.camera, "rotation:z", -0.055, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.set_parallel(false)

	# 0.45–0.85 с: колокол поднимается над головой
	_tween.tween_callback(killer.play_bell_raise_sfx)
	_tween.set_parallel(true)
	_tween.tween_property(player.head, "rotation:x", slope_pitch + 0.44, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(player.head, "position:y", 1.79, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(player.camera, "rotation:z", -0.075, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.set_parallel(false)

	# 0.85–1.05 с: удар в камеру
	_tween.tween_interval(0.20)
	_tween.tween_callback(func() -> void:
		player.set_kill_tremble(0.0)
		player.add_camera_shake(1.0)
		struck.emit()
	)
	_tween.set_parallel(true)
	_tween.tween_property(player.head, "rotation:x", slope_pitch - 0.14, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(player.camera, "rotation:z", 0.16, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


## Тот же угол, но без лишнего оборота относительно текущего.
func _nearest_yaw(from: float, to: float) -> float:
	return from + wrapf(to - from, -PI, PI)
