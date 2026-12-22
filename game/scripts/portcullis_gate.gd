extends StaticBody3D

signal gate_opening
signal gate_opened

@export var open_height: float = 3.55
@export var open_duration: float = 3.6

@onready var model_root: Node3D = $GateModel
@onready var gate_collider: CollisionShape3D = $CollisionShape3D
@onready var grind_sfx: AudioStreamPlayer3D = $GrindSfx

var is_open: bool = false
var _start_y: float = 0.0


func _ready() -> void:
	_start_y = position.y
	MangaStyle.apply_smart_manga_materials(model_root)


func open_gate() -> void:
	if is_open:
		return
	is_open = true
	emit_signal("gate_opening")
	if grind_sfx != null and is_inside_tree():
		grind_sfx.play()

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "position:y", _start_y + open_height, open_duration)
	tw.tween_callback(_on_gate_finished)


func _on_gate_finished() -> void:
	if not is_inside_tree():
		return
	if gate_collider != null:
		gate_collider.disabled = true
	emit_signal("gate_opened")
