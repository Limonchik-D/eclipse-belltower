class_name PickupItem
extends Node3D
## Предмет, который берут с собой по E: железный прут, клин лебёдки, фонарь. Что он даёт, решает акт.

signal taken

@export var prompt: String = ""
@export var item_name: String = ""
@export var icon: Texture2D

var is_taken: bool = false

@onready var _model: Node3D = $Model
@onready var _zone_shape: CollisionShape3D = $InteractZone/Col
@onready var _take_sfx: AudioStreamPlayer3D = $TakeSfx


func get_interact_prompt() -> String:
	return "" if is_taken else prompt


func interact() -> void:
	if is_taken:
		return
	is_taken = true
	_model.hide()
	_zone_shape.set_deferred(&"disabled", true)
	_take_sfx.play()
	taken.emit()


## Предмет снова на своём месте: акт начинает эпизод заново.
func put_back() -> void:
	is_taken = false
	_model.show()
	_zone_shape.set_deferred(&"disabled", false)
