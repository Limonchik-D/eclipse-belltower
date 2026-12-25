class_name PortcullisGate
extends StaticBody3D

signal gate_opening
signal gate_opened
## Решётка поднялась на столько метров от закрытого положения.
signal lift_changed(height: float)

@export var open_height: float = 3.55
@export var open_duration: float = 3.6
@export_group("Рывок без клина")
@export var jolt_height: float = 0.07
## Подъём и падение, с. Подъём кончается вместе со срывом храповика: WinchLever.slip_duration.
@export var jolt_rise_duration: float = 0.3
@export var jolt_drop_duration: float = 0.07

@onready var gate_collider: CollisionShape3D = $CollisionShape3D
@onready var grind_sfx: AudioStreamPlayer3D = $GrindSfx

var is_open: bool = false
var _start_y: float = 0.0


func _ready() -> void:
	_start_y = position.y


func open_gate() -> void:
	if is_open:
		return
	is_open = true
	emit_signal("gate_opening")
	if grind_sfx != null and is_inside_tree():
		grind_sfx.play()

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_set_lift, 0.0, open_height, open_duration)
	tw.tween_callback(_on_gate_finished)


## Решётка приподнялась и рухнула обратно.
func jolt() -> void:
	var tw := create_tween()
	tw.tween_method(_set_lift, 0.0, jolt_height, jolt_rise_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_lift, jolt_height, 0.0, jolt_drop_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _set_lift(height: float) -> void:
	position.y = _start_y + height
	lift_changed.emit(height)


func _on_gate_finished() -> void:
	if not is_inside_tree():
		return
	if gate_collider != null:
		gate_collider.disabled = true
	emit_signal("gate_opened")
