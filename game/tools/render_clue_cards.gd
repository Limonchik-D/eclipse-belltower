extends SceneTree
## Картинки карточек «Света Окна-Розы»: крупные планы самих предметов из сцены Акта II. Нужно окно, headless не рисует:
## godot --path game -s res://tools/render_clue_cards.gd
## Серые PNG 3:4 в assets/textures/. Перерисовать, если изменилась модель улики.

const OUT: String = "res://assets/textures/%s.png"
const SIZE: Vector2i = Vector2i(960, 1280)
## Имя картинки, предмет, глаз и точка взгляда в координатах предмета, угол зрения.
const SHOTS: Array[Array] = [
	["clue_rose_tablet", "RoseTablet", Vector3(0.0, 2.35, 1.95), Vector3(0.0, 1.14, 0.0), 40.0],
	["clue_lectern", "Clue_Lectern_N3", Vector3(0.0, 2.45, 1.2), Vector3(0.0, 1.02, 0.02), 47.0],
	["clue_relief", "Clue_Relief_S5", Vector3(0.35, 1.5, 3.1), Vector3(0.0, 1.38, 0.0), 46.0],
	["clue_step", "Clue_Crawling_N5", Vector3(-1.05, 1.75, 1.0), Vector3(0.12, 0.0, 0.85), 50.0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = SIZE
	var act: Node = (load("res://scenes/acts/Act2_Nave_Emporia.tscn") as PackedScene).instantiate()
	act.set_script(null)
	root.add_child(act)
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
	for shot: Array in SHOTS:
		var item := act.get_node("SecondFloorPoints/" + shot[1]) as Node3D
		camera.look_at_from_position(item.to_global(shot[2]), item.to_global(shot[3]))
		camera.fov = shot[4]
		for frame: int in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_L8)
		image.save_png(OUT % shot[0])
	print("Готово: %d картинки %s" % [SHOTS.size(), root.size])
	quit()
