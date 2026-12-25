extends SceneTree
## Собирает библиотеку клипов Послушника из novice.glb. Запуск из корня репозитория после импорта:
## godot --headless --path game -s res://tools/build_novice_library.gd
## Повторять после каждой пересборки .glb.

const SOURCE: String = "res://assets/models/novice.glb"
const TARGET: String = "res://assets/animations/novice.res"
const LOOPED: Array[StringName] = [&"kneeling_idle", &"praying", &"limp_walk", &"stoop_walk"]


func _initialize() -> void:
	var model := (load(SOURCE) as PackedScene).instantiate()
	var source := model.get_node("AnimationPlayer") as AnimationPlayer
	var library := AnimationLibrary.new()
	for clip_name: StringName in source.get_animation_list():
		var clip := source.get_animation(clip_name).duplicate(true) as Animation
		clip.resource_name = clip_name
		clip.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOPED else Animation.LOOP_NONE
		library.add_animation(clip_name, clip)
		print("%s: %.2f с, дорожек %d" % [clip_name, clip.length, clip.get_track_count()])
	var error := ResourceSaver.save(library, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s" % [TARGET, error_string(error)])
	model.free()
	quit(0 if error == OK else 1)
