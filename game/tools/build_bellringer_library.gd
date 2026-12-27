extends SceneTree
## Собирает библиотеку клипов Звонаря из bellringer.glb: петли, метки шагов и клип ring_bell, которого в .glb нет. Запуск из корня репозитория после импорта:
## godot --headless --path game -s res://tools/build_bellringer_library.gd
## Повторять после каждой пересборки .glb: ручные правки меток в .res при этом теряются, менять их нужно здесь.

const SOURCE: String = "res://assets/models/bellringer.glb"
const TARGET: String = "res://assets/animations/bellringer.res"
const LOOPED: Array[StringName] = [&"idle", &"search", &"patrol", &"chase"]
## Когда каблук касается пола, секунды клипа: левая нога, правая.
const FOOTSTEPS: Dictionary[StringName, Array] = {&"patrol": [0.45, 1.19], &"chase": [0.30, 0.71]}
## Звон на настиле: первая поза стойки, руки подняты к верёвке под языком колокола. Период равен toll_interval схватки,
## руки внизу на RING_TOLL_AT секунде: это telegraph_sec схватки, удар колокола приходится сюда.
const RING_PERIOD: float = 2.7
const RING_TOLL_AT: float = 1.2
const RING_STEP: float = 0.1
## За сколько секунд он тянет вниз и за сколько выпрямляется.
const RING_PULL_SEC: Vector2 = Vector2(0.65, 1.15)
## Запястья (левое; правое ниже на RING_GRIP), насколько тянет вниз и приседает, м. Модель смотрит в +Z.
const RING_WRIST: Vector3 = Vector3(0.05, 2.62, 0.2)
const RING_GRIP: float = 0.13
const RING_PULL: float = 0.3
const RING_CROUCH: float = 0.13
const RING_SHOULDER_DEG: float = 22.0
const RING_LEAN_DEG: float = 7.0


func _initialize() -> void:
	var model := (load(SOURCE) as PackedScene).instantiate()
	var source := model.get_node("AnimationPlayer") as AnimationPlayer
	var library := AnimationLibrary.new()
	for clip_name: StringName in source.get_animation_list():
		var clip := source.get_animation(clip_name).duplicate(true) as Animation
		clip.resource_name = clip_name
		clip.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOPED else Animation.LOOP_NONE
		if clip_name in FOOTSTEPS:
			# Корень дорожек — узел Model, скрипт с методом стоит на его родителе
			var track := clip.add_track(Animation.TYPE_METHOD)
			clip.track_set_path(track, NodePath(".."))
			for time: float in FOOTSTEPS[clip_name]:
				clip.track_insert_key(track, time, {"method": &"on_foot_down", "args": []})
		library.add_animation(clip_name, clip)
		print("%s: %.2f с, дорожек %d" % [clip_name, clip.length, clip.get_track_count()])
	library.add_animation(&"ring_bell", _build_ring(model.get_node("Armature/Skeleton3D") as Skeleton3D, source.get_animation(&"idle")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET.get_base_dir()))
	var error := ResourceSaver.save(library, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s" % [TARGET, error_string(error)])
	model.free()
	quit(0 if error == OK else 1)


func _build_ring(skeleton: Skeleton3D, idle: Animation) -> Animation:
	var clip := Animation.new()
	clip.resource_name = "ring_bell"
	clip.length = RING_PERIOD
	clip.loop_mode = Animation.LOOP_LINEAR
	var bones := skeleton.get_bone_count()
	for bone: int in bones:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Armature/Skeleton3D:" + skeleton.get_bone_name(bone)))
	var hips := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, ^"Armature/Skeleton3D:Hips")
	for key: int in roundi(RING_PERIOD / RING_STEP):
		var time := key * RING_STEP
		_pose_ring(skeleton, idle, _get_ring_pull(time))
		for bone: int in bones:
			clip.rotation_track_insert_key(bone, time, skeleton.get_bone_pose_rotation(bone))
		# Позиции в клипах хранятся делёнными на масштаб скелета
		clip.position_track_insert_key(hips, time, skeleton.get_bone_pose_position(skeleton.find_bone("Hips")) / skeleton.motion_scale)
	print("ring_bell: %.2f с, дорожек %d" % [clip.length, clip.get_track_count()])
	return clip


## Насколько верёвка вытянута вниз, 0–1.
func _get_ring_pull(time: float) -> float:
	var after := fposmod(time - RING_TOLL_AT, RING_PERIOD)
	return maxf(1.0 - smoothstep(0.0, RING_PULL_SEC.y, after), smoothstep(RING_PERIOD - RING_PULL_SEC.x, RING_PERIOD, after))


func _pose_ring(skeleton: Skeleton3D, idle: Animation, pull: float) -> void:
	for track: int in idle.get_track_count():
		var bone := skeleton.find_bone(idle.track_get_path(track).get_subname(0))
		match idle.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, idle.rotation_track_interpolate(track, 0.0))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, idle.position_track_interpolate(track, 0.0) * skeleton.motion_scale)
	var feet: Dictionary[String, Transform3D] = {}
	for side: String in ["Left", "Right"]:
		feet[side] = _get_global(skeleton, skeleton.find_bone(side + "Foot"))
	var hips := skeleton.find_bone("Hips")
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + Vector3.DOWN * RING_CROUCH * pull)
	_turn(skeleton, "Spine", Vector3.RIGHT, RING_LEAN_DEG * pull)
	for side: String in ["Left", "Right"]:
		var out := 1.0 if side == "Left" else -1.0
		_reach(skeleton, side + "UpperLeg", side + "LowerLeg", side + "Foot", feet[side].origin, Vector3(0.1 * out, 0.0, 1.0))
		_set_global_basis(skeleton, side + "Foot", feet[side].basis)
		_turn(skeleton, side + "Shoulder", Vector3.BACK, RING_SHOULDER_DEG * out)
		var wrist := Vector3(RING_WRIST.x * out, RING_WRIST.y - (0.0 if side == "Left" else RING_GRIP) - RING_PULL * pull, RING_WRIST.z)
		_reach(skeleton, side + "UpperArm", side + "LowerArm", side + "Hand", wrist, Vector3(out, -0.4, 0.5))


func _turn(skeleton: Skeleton3D, bone: String, axis: Vector3, degrees: float) -> void:
	_set_global_basis(skeleton, bone, Basis(axis, deg_to_rad(degrees)) * _get_global(skeleton, skeleton.find_bone(bone)).basis)


## Поза кости в осях скелета. Сам скелет вне кадра глобальные позы не пересчитывает.
func _get_global(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(bone)
	var parent := skeleton.get_bone_parent(bone)
	return pose if parent < 0 else _get_global(skeleton, parent) * pose


func _set_global_basis(skeleton: Skeleton3D, bone: String, basis: Basis) -> void:
	var index := skeleton.find_bone(bone)
	var parent := _get_global(skeleton, skeleton.get_bone_parent(index)).basis
	skeleton.set_bone_pose_rotation(index, (parent.inverse() * basis).get_rotation_quaternion())


## Два звена тянутся к цели, сустав между ними смотрит в сторону pole.
func _reach(skeleton: Skeleton3D, upper: String, lower: String, end: String, target: Vector3, pole: Vector3) -> void:
	var root := _get_global(skeleton, skeleton.find_bone(upper)).origin
	var joint := _get_global(skeleton, skeleton.find_bone(lower)).origin
	var tip := _get_global(skeleton, skeleton.find_bone(end)).origin
	var a := root.distance_to(joint)
	var b := joint.distance_to(tip)
	var way := target - root
	var length := clampf(way.length(), absf(a - b) + 0.01, a + b - 0.005)
	var along := way.normalized()
	var side := (pole - along * pole.dot(along)).normalized()
	var x := (a * a - b * b + length * length) / (2.0 * length)
	var elbow := root + along * x + side * sqrt(maxf(a * a - x * x, 0.0))
	_aim(skeleton, upper, joint - root, elbow - root)
	tip = _get_global(skeleton, skeleton.find_bone(end)).origin
	_aim(skeleton, lower, tip - elbow, root + along * length - elbow)


func _aim(skeleton: Skeleton3D, bone: String, from: Vector3, to: Vector3) -> void:
	_set_global_basis(skeleton, bone, Basis(Quaternion(from.normalized(), to.normalized())) * _get_global(skeleton, skeleton.find_bone(bone)).basis)
