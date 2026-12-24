class_name NoviceVisual
extends Node3D
## Внешность Послушника: позы и повязка. Сценарий ниши командует отсюда и ничего не знает о костях и клипах.

## Корень дерева — AnimationNodeStateMachine. Имена состояний совпадают с именами клипов.
@export var animation_tree: AnimationTree
## Повязка — отдельный меш. Под ней лицо с глазами: видно что-то одно.
@export var blindfold: MeshInstance3D
@export var bare_face: Array[MeshInstance3D] = []


func _ready() -> void:
	set_blindfolded(true)


func set_blindfolded(is_blindfolded: bool) -> void:
	blindfold.visible = is_blindfolded
	for part: MeshInstance3D in bare_face:
		part.visible = not is_blindfolded


func pose(state: StringName) -> void:
	(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).travel(state)
