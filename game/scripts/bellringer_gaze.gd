class_name BellringerGaze
extends SkeletonModifier3D
## Поворачивает капюшон туда, куда смотрит ИИ. Работает после AnimationTree: взгляд главнее клипа.
## Наклон и покачивание головы остаются из клипа, меняется только поворот вокруг вертикали.

@export var visual: BellringerVisual
@export var neck_bone: StringName = &"Neck"
@export var head_bone: StringName = &"Head"
## Какую часть поворота берёт на себя шея, чтобы капюшон не проворачивался на плечах.
@export_range(0.0, 1.0) var neck_share: float = 0.4


func _process_modification_with_delta(_delta: float) -> void:
	_turn_to_gaze(neck_bone, neck_share)
	_turn_to_gaze(head_bone, 1.0)


func _turn_to_gaze(bone_name: StringName, share: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(bone)
	# В исходной позе лицо модели смотрит вдоль +Z скелета
	var face := pose.basis * (skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.BACK)
	var turn := wrapf(visual.head_yaw - atan2(face.x, face.z), -PI, PI) * share
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(Vector3.UP, turn) * pose.basis, pose.origin))
