extends SceneTree
## Картинки карточек: крупные планы самих предметов из сцен Актов II–IV. Нужно окно, headless не рисует:
## godot --path game -s res://tools/render_clue_cards.gd -- chronicle_last_service
## После «--» — имена картинок, без них перерисуются все.
## Надпись на камне у табличек на разных языках своя: «-- tower_plaque_card --language=ja» снимет tower_plaque_card_ja.png.
## Серые PNG 3:4 в assets/textures/. Перерисовать, если изменилась модель улики.

const OUT: String = "res://assets/textures/%s.png"
const SIZE: Vector2i = Vector2i(960, 1280)
const ACT_II: String = "res://scenes/acts/Act2_Nave_Emporia.tscn"
const ACT_III: String = "res://scenes/acts/Act3_Transept_Chapels.tscn"
const ACT_IV: String = "res://scenes/acts/Act4_Belltower_Roof.tscn"
## Имя картинки, сцена, предмет, глаз и точка взгляда в координатах предмета, угол зрения.
const SHOTS: Array[Array] = [
	["clue_rose_tablet", ACT_II, "SecondFloorPoints/RoseTablet", Vector3(0.0, 2.35, 1.95), Vector3(0.0, 1.14, 0.0), 40.0],
	["clue_lectern", ACT_II, "SecondFloorPoints/Clue_Lectern_N3", Vector3(0.0, 2.45, 1.2), Vector3(0.0, 1.02, 0.02), 47.0],
	["clue_relief", ACT_II, "SecondFloorPoints/Clue_Relief_S5", Vector3(0.35, 1.5, 3.1), Vector3(0.0, 1.38, 0.0), 46.0],
	["clue_step", ACT_II, "SecondFloorPoints/Clue_Crawling_N5", Vector3(-1.05, 1.75, 1.0), Vector3(0.12, 0.0, 0.85), 50.0],
	["tower_plaque_card", ACT_III, "Interactables/TowerPlaque", Vector3(1.9, 0.05, -0.25), Vector3(0.0, 0.05, 0.0), 42.0],
	["epitaph_chapel_1", ACT_III, "Cathedral/Chapels/Chapel_1/Tomb", Vector3(1.6, 2.3, 1.2), Vector3(0.0, 0.95, 0.0), 50.0],
	["epitaph_chapel_2", ACT_III, "Cathedral/Chapels/Chapel_2/Tomb", Vector3(1.6, 2.3, 1.2), Vector3(0.0, 0.8, 0.0), 50.0],
	["epitaph_chapel_3", ACT_III, "Cathedral/Chapels/Chapel_3/Tomb", Vector3(2.4, 1.6, 0.6), Vector3(0.0, 1.3, 0.0), 50.0],
	["epitaph_chapel_4", ACT_III, "Cathedral/Chapels/Chapel_4/Tomb", Vector3(2.7, 1.9, 1.5), Vector3(0.0, 1.05, 0.0), 54.0],
	["epitaph_chapel_5", ACT_III, "Cathedral/Chapels/Chapel_5/Tomb", Vector3(2.0, 2.3, -0.5), Vector3(0.0, 0.75, 0.0), 54.0],
	["chronicle_last_service", ACT_III, "Interactables/Chronicle", Vector3(-0.1, 2.2, 1.45), Vector3(0.0, 1.16, 0.0), 47.0],
	["predecessor_note", ACT_IV, "Interactables/PredecessorNote", Vector3(1.0, 1.35, 1.75), Vector3(0.16, 0.42, 0.1), 44.0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = SIZE
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.add_child((load("res://scenes/MangaPostProcess.tscn") as PackedScene).instantiate())
	camera.make_current()
	var light := SpotLight3D.new()
	light.light_energy = 5.0
	light.spot_range = 9.0
	light.spot_angle = 38.0
	light.shadow_enabled = true
	camera.add_child(light)
	light.position = Vector3(-0.5, 0.6, 0.0)
	var names := OS.get_cmdline_user_args()
	var suffix := ""
	for argument: String in names:
		if argument.begins_with("--language="):
			suffix = "_" + argument.trim_prefix("--language=")
			root.get_node("GameSettings").language = suffix.trim_prefix("_")
	var act: Node
	for shot: Array in SHOTS:
		if not names.is_empty() and not shot[0] in names:
			continue
		if act == null or act.scene_file_path != shot[1]:
			if act != null:
				act.free()
			act = (load(shot[1]) as PackedScene).instantiate()
			act.set_script(null)
			root.add_child(act)
		var item := act.get_node(shot[2]) as Node3D
		camera.look_at_from_position(item.to_global(shot[3]), item.to_global(shot[4]))
		camera.fov = shot[5]
		for frame: int in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_L8)
		image.save_png(OUT % (shot[0] + suffix))
		print("Готово: %s %s" % [shot[0] + suffix, root.size])
	quit()
