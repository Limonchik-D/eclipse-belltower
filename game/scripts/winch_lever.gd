extends StaticBody3D

signal lever_pulled

@export var prompt_idle: String = "[E] Потянуть рычаг ворот"
@export var prompt_pulled: String = ""

@onready var model_root: Node3D = $WinchModel
@onready var sfx_player: AudioStreamPlayer3D = $LeverSfx

var is_pulled: bool = false
var _lever_pivot: Node3D = null


func _ready() -> void:
	MangaStyle.apply_smart_manga_materials(model_root)
	_lever_pivot = model_root.find_child("LeverPivot", true, false) as Node3D
	if _lever_pivot != null:
		_lever_pivot.rotation.x = deg_to_rad(-32.0)


func get_interact_prompt() -> String:
	return prompt_pulled if is_pulled else prompt_idle


func interact() -> void:
	if is_pulled:
		return
	is_pulled = true
	if sfx_player != null and is_inside_tree():
		sfx_player.play()
	if _lever_pivot != null:
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_lever_pivot, "rotation:x", deg_to_rad(42.0), 0.72)
	emit_signal("lever_pulled")
