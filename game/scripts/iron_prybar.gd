class_name IronPrybar
extends Node3D
## Обломок кованого прута под рукой «Боровшегося». E берёт его: им сбивают ржавый замок камеры Послушника.

signal taken

@export var prompt: String = "E — взять железный прут"
@export var item_name: String = "Железный прут"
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
