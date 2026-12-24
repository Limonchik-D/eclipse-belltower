extends SceneTree
## Собирает библиотеку клипов Звонаря из bellringer.glb: петли и метки шагов. Запуск из корня репозитория после импорта:
## godot --headless --path game -s res://tools/build_bellringer_library.gd
## Повторять после каждой пересборки .glb: ручные правки меток в .res при этом теряются, менять их нужно здесь.

const SOURCE: String = "res://assets/models/bellringer.glb"
const TARGET: String = "res://assets/animations/bellringer.res"
const LOOPED: Array[StringName] = [&"idle", &"search", &"patrol", &"chase"]
## Когда каблук касается пола, секунды клипа: левая нога, правая.
const FOOTSTEPS: Dictionary[StringName, Array] = {&"patrol": [0.45, 1.19], &"chase": [0.30, 0.71]}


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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET.get_base_dir()))
	var error := ResourceSaver.save(library, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s" % [TARGET, error_string(error)])
	model.free()
	quit(0 if error == OK else 1)
