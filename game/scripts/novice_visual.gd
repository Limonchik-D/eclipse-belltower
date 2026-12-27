class_name NoviceVisual
extends Node3D
## Внешность Послушника: позы и повязка. Сценарий ниши командует отсюда и ничего не знает о костях и клипах.

## Корень дерева — AnimationNodeStateMachine. Имена состояний совпадают с именами клипов.
@export var animation_tree: AnimationTree
## Повязка — отдельный меш. Под ней лицо с глазами: видно что-то одно.
@export var blindfold: MeshInstance3D
@export var bare_face: Array[MeshInstance3D] = []
@export_group("Фонарь в руке")
@export var skeleton: Skeleton3D
## Место фонаря: крепление на кисти.
@export var lantern_hand: Node3D
@export var arm_bone: String = "mixamorig_LeftArm"
@export var head_bone: String = "mixamorig_Head"
## Рука с фонарём вперёд и вверх, голова вверх, градусы.
@export var arm_raise_deg: float = 75.0
@export var head_raise_deg: float = 22.0


func _ready() -> void:
	set_blindfolded(true)


func set_blindfolded(is_blindfolded: bool) -> void:
	blindfold.visible = is_blindfolded
	for part: MeshInstance3D in bare_face:
		part.visible = not is_blindfolded


func pose(state: StringName) -> void:
	(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).travel(state)


## Он уже на ногах и хромает. Дальше клип идёт не сам, а сколько скажут в advance(): так шаг можно привязать к пройденному пути.
func walk_by_hand() -> void:
	animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).start(&"limp_walk")


func advance(seconds: float) -> void:
	animation_tree.advance(seconds)


## Поверх клипа: 0 — рука опущена, 1 — фонарь и голова подняты. Вызывать после advance().
func raise_lantern(amount: float) -> void:
	if amount > 0.0:
		_pitch_bone(arm_bone, -arm_raise_deg * amount)
		_pitch_bone(head_bone, -head_raise_deg * amount)


## Наклон кости вокруг оси плеч. Лицо модели смотрит в +Z.
func _pitch_bone(bone: String, degrees: float) -> void:
	var index := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(index)).basis
	var turned := Basis(Vector3.RIGHT, deg_to_rad(degrees)) * skeleton.get_bone_global_pose(index).basis
	skeleton.set_bone_pose_rotation(index, (parent.inverse() * turned).get_rotation_quaternion())
