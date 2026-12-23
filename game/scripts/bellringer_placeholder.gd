class_name BellringerPlaceholder
extends BellringerVisual
## Временная модель из примитивов: качается и бьёт из кода. Уйдёт, когда в слот встанет скелетная модель.

@export var hood_pivot: Node3D
@export var left_arm: Node3D
@export var right_arm: Node3D

var _step_phase: float = 0.0
var _last_step_sin: float = 0.0
var _kill_tween: Tween

@onready var _left_arm_base_pos: Vector3 = left_arm.position


func animate(delta: float, speed: float, speed_ratio: float) -> void:
	super(delta, speed, speed_ratio)
	hood_pivot.rotation.y = head_yaw
	if speed > 0.2:
		_step_phase += delta * (3.4 + speed_ratio * 2.8)
		var s := sin(_step_phase)
		# Тяжёлый шаг с подволакиванием: стопа ложится в нижней точке
		if _last_step_sin >= -0.78 and s < -0.78:
			footstep.emit()
		_last_step_sin = s
		position.y = lerpf(position.y, absf(s) * 0.055 * speed_ratio, 1.0 - exp(-8.0 * delta))
		rotation.z = lerpf(rotation.z, cos(_step_phase * 0.5) * 0.055 * speed_ratio, 1.0 - exp(-6.0 * delta))
		rotation.x = lerpf(rotation.x, 0.04 + speed_ratio * 0.06, 1.0 - exp(-5.0 * delta))
	else:
		_step_phase += delta * 1.4
		position.y = lerpf(position.y, sin(_step_phase) * 0.015, 1.0 - exp(-4.0 * delta))
		rotation.z = lerpf(rotation.z, sin(_step_phase * 0.6) * 0.018, 1.0 - exp(-4.0 * delta))
		rotation.x = lerpf(rotation.x, 0.02, 1.0 - exp(-4.0 * delta))


func reset_pose() -> void:
	super()
	if _kill_tween != null:
		_kill_tween.kill()
	left_arm.position = _left_arm_base_pos
	left_arm.rotation = Vector3.ZERO
	right_arm.rotation = Vector3.ZERO
	hood_pivot.rotation = Vector3.ZERO
	position = Vector3.ZERO
	rotation = Vector3.ZERO


func play_kill_strike() -> void:
	super()
	_kill_tween = create_tween()

	# 0.00–0.43 с: левая рука хватает за горло
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(self, "rotation:x", 0.08, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(left_arm, "position", _left_arm_base_pos + Vector3(0.11, -0.07, -0.17), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_kill_tween.tween_property(left_arm, "rotation", Vector3(1.06, -0.34, 0.18), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kill_tween.set_parallel(false)
	_kill_tween.tween_interval(0.19)

	# 0.43–0.83 с: правая рука поднимает колокол над головой
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(self, "rotation:x", -0.06, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_tween.tween_property(right_arm, "rotation", Vector3(1.38, 0.28, -0.14), 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_kill_tween.tween_property(bell, "rotation", Vector3(-0.42, 0.0, -0.18), 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kill_tween.set_parallel(false)

	# 0.83–1.03 с: удар колоколом вниз, в камеру
	_kill_tween.set_parallel(true)
	_kill_tween.tween_property(self, "rotation:x", 0.16, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_kill_tween.tween_property(right_arm, "rotation", Vector3(-0.45, 0.42, 0.22), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_kill_tween.tween_property(bell, "rotation", Vector3(0.45, 0.0, 0.10), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
