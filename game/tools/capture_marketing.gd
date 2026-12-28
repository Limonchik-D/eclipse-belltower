extends SceneTree
## Съёмка скриншотов и роликов для Steam и TikTok. Игра играет сама себя: сцены ставятся из этого файла, подписей и панелей в кадре нет.
## Один снимок — один запуск. Скриншот пишется в marketing/steam, запуск из корня репозитория:
## godot --path game --fixed-fps 60 -s res://tools/capture_marketing.gd -- shot=nave_lightning
## Отрывок для ролика — то же с --write-movie звук.avi и clips=папка: движок пишет в AVI только 1280×720, поэтому кадры 1920×1080 сохраняются отдельно, а из AVI берётся звук.
## Всем сразу управляет tools/build_marketing.py: он и снимает, и режет, и сводит.
## Файлы игрока не трогает: запуск через -s, как у автотестов. В сборку не попадает вместе со всей папкой tools/.

const SIZE: Vector2i = Vector2i(1920, 1080)
## Кадр для TikTok и Shorts, аргумент tall.
const TALL_SIZE: Vector2i = Vector2i(1080, 1920)
const FRAME: float = 1.0 / 60.0
## Для «До»: эти поверхности становятся глиной, а эти без туши не нужны.
const CLAY_SHADERS: Array[String] = ["manga_surface.gdshader", "manga_relief.gdshader", "manga_bellringer.gdshader", "manga_viewmodel.gdshader", "manga_void.gdshader"]
const INK_ONLY_SHADERS: Array[String] = ["manga_viewmodel_outline.gdshader", "manga_halo.gdshader"]

var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _bellringer: Node3D
var _chapters: Node
var _audio: Node
var _out: String = ProjectSettings.globalize_path("res://").path_join("../marketing/steam")
## Папка для кадров отрывков.
var _clips: String = ""
## Имя отрывка, который сейчас пишется, и кадр, с которого он начался.
var _clip: String = ""
var _clip_start: int = 0
var _look: Vector3
## Съёмка для «До / После»: голые модели без туши.
var _is_bare: bool = false
var _is_tall: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_audio = root.get_node("AudioManager")
	var shot := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("shot="):
			shot = argument.trim_prefix("shot=")
		elif argument.begins_with("out="):
			_out = argument.trim_prefix("out=")
		elif argument.begins_with("clips="):
			_clips = argument.trim_prefix("clips=")
		elif argument == "bare":
			_is_bare = true
		elif argument == "tall":
			_is_tall = true
	# Кадр ровно 1920×1080, даже если монитор меньше
	root.borderless = true
	root.size = TALL_SIZE if _is_tall else SIZE
	# Гром в игре под CC BY: в роликах вместо него свой колокол
	_audio.thunder._base_db = -80.0
	_audio.thunder.volume_db = -80.0
	seed(7)
	await call("_shot_" + shot)
	print("СНЯТО %s, кадр %s, окно %s" % [shot, root.get_texture().get_image().get_size(), root.size])
	quit()


# --- Скриншоты ---

func _shot_nave_lightning() -> void:
	await _open(2)
	_pose_bellringer(Vector3(-0.8, 2.55, -35.2), PI)
	await _stand(Vector3(0.0, 2.6, -30.4), Vector3(-0.1, 4.7, -38.0))
	await _strike_and_snap("01_nave_lightning_bellringer")


func _shot_crimson() -> void:
	await _open(4, 1, 1)
	await _wound()
	await _wait(1.1)
	await _aim_for(0.05, _bellringer.global_position + Vector3.UP * 0.55)
	await _snap("02_belfry_crimson_break")


func _shot_chapels() -> void:
	await _open(3)
	await _stand(Vector3(0.5, 0.1, -27.8), Vector3(-0.5, 2.0, -33.0))
	await _snap("03_chapels_puzzle_lantern")


func _shot_dawn() -> void:
	await _open(5, 1, 3)
	await _watch_dawn()
	await _wait(2.3)
	await _snap("04_dawn_panorama")


func _shot_crypt() -> void:
	await _open(1)
	await _stand(Vector3(1.9, 0.1, 2.6), Vector3(-1.0, 0.9, -2.4))
	await _snap("05_crypt_awakening")


func _shot_novice() -> void:
	await _open(2)
	await _stand(Vector3(10.0, 14.2, -48.7), Vector3(12.8, 14.9, -48.9))
	await _snap("06_novice_choice")


func _shot_roof() -> void:
	await _open(4, 1, 2)
	await _stand(Vector3(7.4, 21.1, -14.0), Vector3(12.9, 30.0, -27.5))
	# Первая молния, потом тучи расходятся за горгульей
	while _act._miracle.amount < 0.55:
		await process_frame
	await _snap("07_roof_false_miracle")


## Меню на английском: скриншоты в Steam общие для всех языков. Русский вариант — рядом.
func _shot_menu() -> void:
	for language: String in ["en", "ru"]:
		root.get_node("GameSettings").language = language
		change_scene_to_file("res://scenes/Game.tscn")
		await scene_changed
		await _wait(3.2)
		await _snap("08_menu_3d" if language == "en" else "08_menu_3d_ru")


# --- Отрывки для GIF и роликов ---

## Темнота, щелчок шторки, вспышка — и он в четырёх метрах.
func _shot_hook() -> void:
	await _open(2)
	_player.set_lantern_open(false)
	_pose_bellringer(Vector3(-0.5, 2.55, -34.2), PI)
	await _stand(Vector3(0.0, 2.6, -30.4), Vector3(-0.2, 4.4, -35.0))
	_begin_clip("hook")
	await _wait(0.5)
	_player.toggle_lantern()
	await _wait(0.65)
	_shell.lightning.strike()
	await _wait(1.6)
	_end_clip()


## Фонарь горит, Звонарь идёт поперёк нефа. Шторка закрыта — он проходит мимо, шторка открыта — его уже нет рядом.
func _shot_stealth() -> void:
	await _open(2)
	_bellringer.set_active(true)
	_bellringer.global_position = Vector3(-4.6, 2.55, -36.6)
	_bellringer.reset_physics_interpolation()
	_bellringer.start_errand(Vector3(5.5, 2.55, -34.6), 2.4)
	await _stand(Vector3(0.6, 2.6, -29.4), Vector3(0.0, 4.2, -36.0))
	_begin_clip("stealth")
	await _wait(1.0)
	_player.toggle_lantern()
	await _wait(1.3)
	_player.toggle_lantern()
	await _wait(1.2)
	_end_clip()


## Две вспышки в темноте: в первой он далеко, во второй — уже рядом.
func _shot_reveal() -> void:
	await _open(2)
	_player.set_lantern_open(false)
	_pose_bellringer(Vector3(0.0, 2.55, -45.5), PI)
	await _stand(Vector3(0.0, 2.6, -30.3), Vector3(0.0, 4.9, -40.0))
	_begin_clip("reveal")
	await _wait(0.45)
	_shell.lightning.strike()
	await _wait(1.0)
	_pose_bellringer(Vector3(-0.2, 2.55, -33.8), PI)
	await _wait(0.45)
	_shell.lightning.strike()
	await _wait(1.3)
	_end_clip()


func _shot_rose() -> void:
	await _open(2)
	await _stand(Vector3(0.0, 2.6, -39.0), Vector3(0.0, 12.0, -14.0))
	_begin_clip("rose")
	await _wait(0.3)
	_shell.lightning.strike()
	_act._rose._project()
	await _glide(Vector3(0.0, 4.2, -39.0), Vector3(0.0, 4.6, -36.6), Vector3(0.0, 12.0, -14.0), Vector3(0.0, 14.0, -14.0), 3.4)
	_end_clip()


func _shot_crypt_clips() -> void:
	await _open(1)
	_begin_clip("crypt")
	await _glide(Vector3(2.4, 1.7, 3.4), Vector3(1.0, 1.7, 1.6), Vector3(-2.6, 1.6, -1.0), Vector3(-0.3, 0.2, -1.6), 3.2)
	_end_clip()
	await _stand(Vector3(0.9, 0.1, -5.4), Vector3(0.0, 2.0, -10.4))
	_begin_clip("portcullis")
	_act._portcullis_gate.open_gate()
	await _glide(Vector3(0.9, 1.7, -5.0), Vector3(0.3, 1.7, -7.4), Vector3(0.0, 1.8, -10.4), Vector3(0.0, 2.2, -12.0), 3.6)
	_end_clip()


func _shot_novice_clips() -> void:
	await _open(2)
	_begin_clip("novice")
	await _glide(Vector3(7.6, 15.9, -47.6), Vector3(10.1, 15.8, -48.7), Vector3(12.4, 15.0, -49.4), Vector3(12.8, 14.9, -49.3), 3.4)
	_end_clip()


func _shot_ambulatory() -> void:
	await _open(3)
	_begin_clip("ambulatory")
	await _glide(Vector3(7.2, 1.75, -17.5), Vector3(6.6, 1.75, -22.4), Vector3(6.4, 2.6, -28.0), Vector3(3.6, 2.4, -30.0), 3.4)
	_end_clip()
	var lever: Node3D = _act._puzzle.levers[2]
	var chapel := lever.global_position
	await _stand(Vector3(-0.8, 0.1, -33.9), chapel)
	_begin_clip("lever")
	lever.begin_hold()
	await _glide(Vector3(-0.7, 1.8, -34.0), Vector3(-1.0, 1.65, -33.4), chapel + Vector3(-0.3, 0.3, 0.0), chapel + Vector3(-0.3, 0.0, 0.0), 2.4)
	_end_clip()


func _shot_tower() -> void:
	await _open(4)
	_begin_clip("tower")
	await _glide(Vector3(3.9, 1.8, 3.9), Vector3(3.2, 4.2, 3.2), Vector3(0.0, 5.5, 0.0), Vector3(-0.3, 12.0, -0.3), 3.0)
	_end_clip()
	_begin_clip("clockwork")
	await _glide(Vector3(3.6, 8.7, 3.0), Vector3(3.4, 9.0, 0.4), Vector3(0.0, 9.4, 0.0), Vector3(-0.4, 10.6, -0.4), 3.0)
	_end_clip()


func _shot_belfry() -> void:
	await _open(4, 1, 1)
	_begin_clip("belfry")
	_strike_later(0.9)
	await _glide(Vector3(-4.0, 22.7, 3.6), Vector3(-3.6, 22.9, 0.6), Vector3(0.0, 23.4, 0.0), Vector3(0.6, 23.0, -0.6), 3.2)
	_end_clip()


## Ранение и падение колокола — одна схватка подряд, как в игре.
func _shot_duel() -> void:
	await _open(4, 1, 1)
	_strike_later(1.2)
	await _wound("wound")
	await _aim_for(1.8, _bellringer.global_position + Vector3.UP * 0.6)
	_end_clip()
	var duel: Node = _act._duel
	while not duel.is_window_open():
		await process_frame
	duel.bell.knock_wedge_out()
	await _stand(Vector3(-4.0, 21.1, 3.6), Vector3(0.0, 23.2, 0.0))
	await _wait(0.6)
	_begin_clip("collapse")
	duel._on_pin_struck()
	# Взгляд ведёт съёмка: сначала колокол, потом за ним вниз, в пролом
	await _glide(Vector3(-1.0, 23.3, 3.6), Vector3(-0.95, 23.4, 3.5), Vector3(0.3, 23.2, 0.0), Vector3(0.3, 23.0, 0.0), 0.9)
	await _glide(Vector3(-0.95, 23.4, 3.5), Vector3(-0.8, 23.6, 3.1), Vector3(0.3, 23.0, 0.0), Vector3(0.2, 18.6, 0.0), 1.2)
	await _glide(Vector3(-0.8, 23.6, 3.1), Vector3(-0.7, 23.6, 2.9), Vector3(0.2, 18.6, 0.0), Vector3(0.2, 17.8, 0.0), 1.4)
	_end_clip()


func _shot_roof_clip() -> void:
	await _open(4, 1, 2)
	await _stand(Vector3(6.6, 21.1, -11.5), Vector3(12.4, 29.6, -27.5))
	_begin_clip("roof")
	await _wait(3.6)
	_end_clip()


## Сначала герой хромает от камеры зрителя за кадром, потом возвращается по собственным каплям.
func _shot_trail() -> void:
	await _open(5)
	var start := _player.global_position
	await _walk(7.0, start + Vector3(30.0, -0.4, -3.0), start + Vector3(30.0, -0.4, -3.0))
	var home := start + Vector3(0.0, -0.4, 0.0)
	await _aim_for(0.6, home)
	_begin_clip("trail")
	_strike_later(1.0)
	await _walk(4.2, _ahead(home, 3.0), _ahead(home, 3.0), 3.0, home)
	_end_clip()


func _shot_dawn_clip() -> void:
	await _open(5, 1, 3)
	await _watch_dawn()
	_begin_clip("dawn")
	await _wait(6.0)
	_end_clip()


## «До / После»: один и тот же пролёт снимается дважды — с тушью и с аргументом bare без неё.
func _shot_fly_nave() -> void:
	await _open(2)
	_pose_bellringer(Vector3(-0.4, 2.55, -38.4), PI)
	_begin_clip("fly_nave")
	_strike_later(0.35)
	_strike_later(3.3)
	_strike_later(5.4)
	await _glide(Vector3(1.0, 5.4, -25.4), Vector3(0.3, 4.4, -35.0), Vector3(-0.6, 6.0, -40.0), Vector3(-0.4, 4.5, -40.0), 7.0)
	_end_clip()


func _shot_fly_belfry() -> void:
	await _open(4, 1, 1)
	var duel: Node = _act._duel
	_pose_bellringer(Vector3(2.9, 21.0, -3.4), 0.5)
	_chapters.player_wounded = true
	_chapters.red_accent_intensity = 1.0
	duel._hook_blood.show()
	for drop: Vector3 in [Vector3(3.3, 21.1, -1.2), Vector3(2.7, 21.1, -0.2), Vector3(3.6, 21.1, 0.7), Vector3(3.0, 21.1, -2.3)]:
		duel._spill(drop, 1.7)
	_begin_clip("fly_belfry")
	_strike_later(1.0)
	_strike_later(3.3)
	_strike_later(5.4)
	await _glide(Vector3(-3.6, 23.6, 3.9), Vector3(3.9, 22.8, 3.0), Vector3(0.0, 23.2, 0.0), Vector3(3.0, 21.9, -3.2), 7.0)
	_end_clip()


# --- Постановка ---

func _open(act: int, fate: int = 1, spot: int = 0) -> void:
	_chapters.launch_debug(act, fate, spot)
	await scene_changed
	_shell = current_scene
	_shell.hud.hide()
	while _shell.state != 1:
		await process_frame
	_act = _shell.act_level
	_player = _shell.player
	_bellringer = _act.get_node_or_null("FacelessBellringer")
	_chapters.is_player_ghost = true
	# Крупинка пепла у самого объектива на стоп-кадре читается как брак
	for ash: Node in _act.find_children("*Ash*", "GPUParticles3D", true, false):
		ash.hide()
	if act == 1 and _act.is_intro_playing:
		_skip_awakening()
	if _is_bare:
		_strip_ink()
	await _wait(3.6)
	_shell.lightning.hold(self)


## Герой уже встал и поднял фонарь.
func _skip_awakening() -> void:
	_act._awakening.skip()
	_act._floor_lantern.hide()
	_player.take_lantern()


## Голая сцена: без постобработки, вместо туши и штриховки — серая глина под ровным светом редактора.
func _strip_ink() -> void:
	_player.manga_post.hide()
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.62, 0.62, 0.62)
	clay.roughness = 0.95
	var dark_clay := clay.duplicate()
	dark_clay.albedo_color = Color(0.04, 0.04, 0.04)
	for mesh: GeometryInstance3D in current_scene.find_children("*", "GeometryInstance3D", true, false):
		var material := _get_material(mesh)
		if material == null:
			continue
		var shader: String = material.shader.resource_path.get_file()
		if shader in CLAY_SHADERS:
			# Фонарь в руке стоит вплотную к своей лампе: светлая глина на нём выгорает
			mesh.material_override = dark_clay if _player.is_ancestor_of(mesh) else clay
		elif shader in INK_ONLY_SHADERS:
			mesh.hide()
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	lamp.light_energy = 0.55
	current_scene.add_child(lamp)
	var world: WorldEnvironment = _act.find_children("*", "WorldEnvironment", true, false)[0]
	world.environment = world.environment.duplicate()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.35


func _get_material(mesh: GeometryInstance3D) -> ShaderMaterial:
	if mesh.material_override != null:
		return mesh.material_override as ShaderMaterial
	if mesh is MeshInstance3D and mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
		return mesh.get_active_material(0) as ShaderMaterial
	if mesh is MultiMeshInstance3D and mesh.multimesh != null and mesh.multimesh.mesh != null:
		return mesh.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	return null


func _pose_bellringer(spot: Vector3, yaw: float) -> void:
	_bellringer.set_active(true)
	_bellringer.set_physics_process(false)
	_bellringer.global_position = spot
	_bellringer.rotation = Vector3(0.0, yaw, 0.0)
	_bellringer.reset_physics_interpolation()


func _stand(point: Vector3, target: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.place_at(Transform3D(Basis(), point))
	for i: int in 30:
		_aim(target)
		await process_frame


func _aim(target: Vector3) -> void:
	_look = target
	var way: Vector3 = target - _player.head.global_position
	_player.rotation.y = atan2(-way.x, -way.z)
	_player._pitch = atan2(way.y, Vector2(way.x, way.z).length())
	_player.head.rotation.x = _player._pitch


## Смотреть на место столько секунд: взгляд доходит до него плавно.
func _aim_for(seconds: float, target: Vector3) -> void:
	var from := _look
	var count := maxi(1, roundi(seconds / FRAME))
	for i: int in count:
		_aim(from.lerp(target, smoothstep(0.0, 0.5, float(i + 1) / count)))
		await process_frame


## Точка на земле в стольких метрах впереди по пути к месту.
func _ahead(place: Vector3, distance: float) -> Vector3:
	var way := place - _player.global_position
	way.y = 0.0
	return _player.global_position + way.normalized() * distance


## Герой идёт сам, с шагами и качкой. look_ahead — смотреть под ноги на столько метров вперёд по пути к way_to.
func _walk(seconds: float, look_from: Vector3, look_to: Vector3, look_ahead: float = 0.0, way_to: Vector3 = Vector3.ZERO) -> void:
	Input.action_press(&"move_forward")
	var count := roundi(seconds / FRAME)
	for i: int in count:
		_aim(_ahead(way_to, look_ahead) if look_ahead > 0.0 else look_from.lerp(look_to, smoothstep(0.0, 1.0, float(i) / count)))
		await process_frame
	Input.action_release(&"move_forward")


## Пролёт камеры: from и to — где глаза.
func _glide(from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, seconds: float) -> void:
	_player.set_physics_process(false)
	var count := roundi(seconds / FRAME)
	for i: int in count:
		var ratio := float(i) / count
		_player.global_position = from.lerp(to, ratio) - Vector3.UP * _player.head.position.y
		_player._reset_glide()
		_player.stop_steering()
		_aim(look_from.lerp(look_to, smoothstep(0.0, 1.0, ratio)))
		await process_frame
	_player.set_physics_process(true)


func _strike_later(seconds: float) -> void:
	create_timer(seconds).timeout.connect(_shell.lightning.strike)


## Герой уходит в финал сам, ждём разворота к собору.
func _watch_dawn() -> void:
	_act._dawn._begin()
	while _act._dawn.is_physics_processing():
		await process_frame
	await _wait(3.4)


func _wound(clip: String = "") -> void:
	var duel: Node = _act._duel
	_pose_bellringer(_act.get_node("SpawnPoints/BelfryDuelBellringer").global_position, 0.0)
	await _stand(_act.get_node("SpawnPoints/BelfryDuelPlayer").global_position, Vector3(-1.5, 22.6, -3.0))
	_bellringer.set_physics_process(true)
	duel._axe.is_taken = true
	duel._axe.hide()
	duel._start_hunt()
	if not clip.is_empty():
		_begin_clip(clip)
	while not _chapters.player_wounded:
		_aim(_bellringer.global_position + Vector3.UP * 1.5)
		await process_frame


# --- Запись ---

func _strike_and_snap(name: String) -> void:
	_shell.lightning.strike()
	await _wait(0.16)
	await _snap(name)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_out.path_join(name + ".png"))


func _begin_clip(name: String) -> void:
	_clip = name + ("_bare" if _is_bare else "") + ("_tall" if _is_tall else "")
	_clip_start = Engine.get_process_frames()
	if not _clips.is_empty():
		DirAccess.make_dir_recursive_absolute(_clips.path_join(_clip))
		RenderingServer.frame_post_draw.connect(_save_frame)


func _end_clip() -> void:
	if not _clips.is_empty():
		RenderingServer.frame_post_draw.disconnect(_save_frame)
	print("ОТРЫВОК %s %d %d" % [_clip, _clip_start, Engine.get_process_frames()])


func _save_frame() -> void:
	var number := Engine.get_process_frames() - _clip_start
	root.get_texture().get_image().save_jpg(_clips.path_join(_clip).path_join("%04d.jpg" % number), 0.97)


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds / FRAME):
		await process_frame
