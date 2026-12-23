extends SceneTree
## Заглушка главного меню до Veo: 12 кадров крипты с поворотом камеры на равные углы. Нужно окно, headless не рисует:
## godot --path game --resolution 1280x720 -s res://tools/render_menu_placeholder.gd
## Кадры — серый PNG в assets/ui/menu/.

const OUT: String = "res://assets/ui/menu/crypt_placeholder_%02d.png"
const COUNT: int = 12
const YAW_FROM_DEG: float = 24.0
const YAW_TO_DEG: float = -24.0
const EYE: Vector3 = Vector3(0.0, 1.7, 8.4)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act: Node = (load("res://scenes/acts/Act1_Crypt.tscn") as PackedScene).instantiate()
	act.set_script(null)
	root.add_child(act)
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.position = EYE
	camera.rotation_order = EULER_ORDER_YXZ
	camera.rotation_degrees.x = 5.0
	root.add_child(camera)
	camera.add_child((load("res://scenes/MangaPostProcess.tscn") as PackedScene).instantiate())
	camera.make_current()
	# Свет стоит на месте, поворачивается только взгляд: тени между кадрами не ползут
	var light := SpotLight3D.new()
	light.position = EYE + Vector3(0.9, 1.0, 0.6)
	light.rotation_degrees = Vector3(-6.0, 6.0, 0.0)
	light.light_energy = 5.0
	light.spot_range = 24.0
	light.spot_angle = 60.0
	light.shadow_enabled = true
	root.add_child(light)
	for i: int in COUNT:
		camera.rotation_degrees.y = lerpf(YAW_FROM_DEG, YAW_TO_DEG, i / float(COUNT - 1))
		for frame: int in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_L8)
		image.save_png(OUT % (i + 1))
	print("Готово: %d кадров %s" % [COUNT, root.size])
	quit()
