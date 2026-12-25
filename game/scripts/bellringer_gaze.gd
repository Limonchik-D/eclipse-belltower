class_name BellringerGaze
extends SkeletonModifier3D
## Поворачивает капюшон туда, куда смотрит ИИ. Работает после AnimationTree: взгляд главнее клипа.
## Покачивание головы остаётся из клипа: взгляд меняет поворот вокруг вертикали и добавляет наклон вниз.

@export var visual: BellringerVisual
@export var neck_bone: StringName = &"Neck"
@export var head_bone: StringName = &"Head"
## Какую часть поворота берёт на себя шея, чтобы капюшон не проворачивался на плечах.
@export_range(0.0, 1.0) var neck_share: float = 0.4


func _process_modification_with_delta(_delta: float) -> void:
	_turn_to_gaze(neck_bone, neck_share, neck_share)
	_turn_to_gaze(head_bone, 1.0, 1.0 - neck_share)


## Поворот отсчитывается от корпуса, поэтому голова доворачивает его целиком. Наклон складывается: шея уже опустила голову на свою долю.
func _turn_to_gaze(bone_name: StringName, yaw_share: float, pitch_share: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(bone)
	# В исходной позе лицо модели смотрит вдоль +Z скелета
	var face := pose.basis * (skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.BACK)
	var turn := wrapf(visual.head_yaw - atan2(face.x, face.z), -PI, PI) * yaw_share
	var side := Vector3.UP.cross(face.rotated(Vector3.UP, turn)).normalized()
	var gaze := Basis(side, visual.head_pitch * pitch_share) * Basis(Vector3.UP, turn)
	skeleton.set_bone_global_pose(bone, Transform3D(gaze * pose.basis, pose.origin))
