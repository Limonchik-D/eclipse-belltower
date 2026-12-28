extends SceneTree
## Автопроверка Акта III: дверь из Акта II и судьба Послушника в темноте, автосохранение, титр, план собора, статуя и убранство капелл, хроника, «Венец Капелл» и портал Башни, обход Звонаря, погоня, органы чувств, вспышки и панель отладки.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act3.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- leave, -- save, -- plan, -- chronicle, -- arrival, -- dev, -- patrol, -- chase, -- tombs, -- senses и -- puzzle в конце команды.
## Аргумент запуска проверяется отдельно: -- arg --act=2

const FRAME: float = 1.0 / 60.0
const CHASE_LIMIT: float = 15.0
## Обход длиной около 200 м на 1.9 м/с. Дольше этого — Звонарь где-то застрял.
const PATROL_LIMIT: float = 170.0
## Доля обхода, когда вспышка выдала бы игрока в лучшем месте укрытия, %. Открытое место — 13–16%.
const SHELTER_EXPOSURE: float = 2.5
## Западные ниши рукавов видны издалека сквозь арку бокового прохода: полуукрытие, вдвое лучше открытого места.
const HALF_SHELTER_EXPOSURE: float = 6.5
## За статуей взгляд закрывает её камень. Полоса узкая, до статуи здесь было 16%.
const STATUE_SHADOW_EXPOSURE: float = 10.0
## Читатель эпитафии стоит за плечом арки или за ракой: заметно тише открытого места.
const READER_EXPOSURE: float = 11.0
## Читатель хроники виден не чаще, чем игрок на открытом месте.
const CHRONICLE_READER_EXPOSURE: float = 16.0
## Столько секунд хватает стамины.
const SPRINT_SEC: float = 3.4
const MAX_STILL: float = 0.5
## Центр полукружия Хоров, вокруг него идёт Деамбулаторий.
const APSE: Vector3 = Vector3(0.0, 0.0, -22.2)
const OPEN_SPOT: Vector3 = Vector3(0.0, 0.0, -3.6)
## Здесь игрок не мешает обходу: глухой торец южного бокового прохода за западной дверью.
const AWAY: Vector3 = Vector3(8.6, 0.0, 13.0)
## Свободное место перед гробницей, в координатах капеллы.
const CHAPEL_FLOOR: Vector3 = Vector3(-2.2, 0.0, -0.3)
## Место читателя хроники и эпитафий, в координатах пюпитра.
const READER: Vector3 = Vector3(0.0, 0.05, 0.95)
const CHRONICLE: String = "Мы сами сковали небо в час Затмения. Без солнца нет ни завтра, ни сомнений — один лишь звон и покой."
const CHRONICLE_THOUGHT: String = "Они заперли небо своими руками. Ради покоя."
const EPITAPH: String = "Она закрыла глаза последней — и фонарь в её руках так и не погас."
const EPITAPHS: Array[Array] = [
	["КАПЕЛЛА I · НАСТОЯТЕЛЬ КОНРАД", "Погребён в 1355 году. Тот, кто держит посох на крышке, первым скрепил обет Вечной Ночи. Ансельма похоронили на 23 года позже."],
	["КАПЕЛЛА II · БРАТ АНСЕЛЬМ", "Крышку сдвинули в поисках его писем. Он спорил с Конрадом и укрывал сомневающихся. Варфоломея похоронили на 13 лет раньше Ансельма."],
	["КАПЕЛЛА III · ДИАКОН ЛУКА", "Погребён в 1374 году. Прятал масло и фитили под пустым триптихом. Лишь один сжигал чужие фонари — тот, чьё имя сбито с камня."],
	["КАПЕЛЛА IV · ЕПИСКОП ВАРФОЛОМЕЙ", "Оставил в камне лазы для беглецов. Он отверг обет и ушёл до ночи Затмения. Трое достойных не предали свет."],
	["КАПЕЛЛА V · ИМЯ СБИТО", "1369 год. Имя стёрто его же рукой, когда он выбрал колокол вместо лица. Гроб пуст. Он велел гасить каждый огонь."],
]
## Прописные числа, которых в эпитафиях больше нет.
const NUMBER_WORDS: Array[String] = ["надцат", "двадцат", "тридцат", "сорок", "десят"]
const PLAQUE: Array = ["ЗАСОВ КОЛОКОЛЬНИ", "Опусти три рычага — от самого раннего года к позднему. Достойны лишь те трое, кто НЕ скрепил обет Вечной Ночи и не сжёг чужой фонарь."]
const NEEDS_LIGHT: String = "Открой фонарь, чтобы прочесть"
## Где стоит игрок у рычага, в координатах капеллы.
const LEVER_STAND: Vector3 = Vector3(-1.75, 0.05, 1.75)
const LEVER_GRIP: Vector3 = Vector3(-1.0, 1.35, 1.9)
const LOAD_LIMIT_MS: int = 40000
## Звонарь далеко и смотрит в сторону: не мешает читать и дёргать.
const FAR_POST: Vector3 = Vector3(0.0, 0.0, 9.0)
const PORTAL_LINE: String = "Путь к Колокольне заперт засовом капелл"

var _failed: int = 0
var _total: int = 0
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _hud: Node
var _chapters: Node
var _audio: Node
var _bellringer: CharacterBody3D
var _perception: Node3D
var _ai_states: Dictionary
var _caught: bool = false
var _noises: int = 0
var _glows: int = 0
## Сколько кадров Звонарь был внутри камня или мебели и где впервые.
var _inside_frames: int = 0
var _inside_spot: Vector3
## Узел ветки Б, за звуками которого следит проверка ухода.
var _branch: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_audio = root.get_node("AudioManager")
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "leave" in parts:
		await _check_leave()
	if parts.is_empty() or "save" in parts:
		await _check_save()
	if parts.is_empty() or "plan" in parts:
		await _check_plan()
		await _check_portal()
	if parts.is_empty() or "chronicle" in parts:
		await _check_chronicle()
	if parts.is_empty() or "arrival" in parts:
		await _check_arrival()
	if parts.is_empty() or "dev" in parts:
		await _check_dev_panel()
	if "arg" in parts:
		_check("Аргумент --act=2 запускает Акт II без записи прогресса", _chapters._direct_act == 2 and _chapters.is_debug_launch)
	if parts.is_empty() or "patrol" in parts:
		await _check_patrol()
	if parts.is_empty() or "chase" in parts:
		await _check_chase()
	if parts.is_empty() or "tombs" in parts:
		await _check_tombs()
	if parts.is_empty() or "numbers" in parts:
		_check_numbers()
	if parts.is_empty() or "puzzle" in parts:
		await _check_reading()
		await _check_levers()
		await _check_series()
		await _check_hearing()
		await _check_finale()
	if parts.is_empty() or "journal" in parts:
		await _check_journal()
	if parts.is_empty() or "senses" in parts:
		await _check_senses()
		await _check_flash()
	# Ошибка скрипта обрывает часть молча: ни одной проверки — тоже провал
	if _total == 0:
		_check("Проверки выполнены", false)
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


## Игрок уходит через настоящую дверь. Случаи: не встретил, встретил и ушёл, уже звал, развязка уже началась, освободил.
func _check_leave() -> void:
	for case: String in ["не встретил", "ушёл", "уже звал", "развязка идёт", "развязка идёт, загрузка долгая", "развязка идёт, удар на загрузке", "освободил"]:
		var title := "Уход, %s: " % case
		await _open_act(2)
		_shell.lightning.set_process(false)
		_bellringer.set_physics_process(false)
		var niche: Node3D = _act.get_node("NoviceNiche")
		_branch = niche.abandonment
		var states: Dictionary = niche.get_script().get_script_constant_map()["State"]
		var door: Node3D = _act.get_node("CathedralNave/BelltowerPassage/TranseptDoor")
		if case == "не встретил":
			_check("Дверь стоит в проходе за Вратами, подсказка есть", tr(door.get_interact_prompt()) == "{interact} — открыть дверь")
		_player.global_position = Vector3(0.0, 2.6, -72.0)
		match case:
			"ушёл":
				niche.state = states["LEFT"]
			"уже звал":
				niche.state = states["MET"]
				_branch._has_called_out = true
			"развязка идёт", "развязка идёт, загрузка долгая", "развязка идёт, удар на загрузке":
				niche.state = states["LEFT"]
				_bellringer.global_position = _branch.global_position
				_branch._take_novice()
				await _wait(1.0)
			"освободил":
				niche.state = states["FREED"]
				_chapters.novice_fate = 1
		var heard: Dictionary[String, bool] = {}
		var watch := func() -> void:
			if not is_instance_valid(_branch):
				return
			for sfx: String in ["RattleSfx", "CallOutSfx", "PleaSfx", "GrilleSfx", "CrySfx", "StrikeSfx"]:
				if (_branch.get_node(sfx) as AudioStreamPlayer3D).playing:
					heard[sfx] = true
			if is_instance_valid(_bellringer) and _bellringer.alert_3d.playing:
				heard["Toll"] = true
			if (_audio.find_child("PlayerFootsteps", true, false) as AudioStreamPlayer).playing:
				heard["Steps"] = true
		var pleas := {"count": 0, "was_playing": false}
		var count_pleas := func() -> void:
			var is_playing: bool = is_instance_valid(_branch) and (_branch.get_node("PleaSfx") as AudioStreamPlayer3D).playing
			pleas.count += int(is_playing and not pleas.was_playing)
			pleas.was_playing = is_playing
		physics_frame.connect(watch)
		physics_frame.connect(count_pleas)
		_chapters.debug_load_delay = 2.5 if case.ends_with("долгая") else 6.0 if case.ends_with("на загрузке") else 0.0
		await _stand(Vector3(0.0, 2.6, -74.4), door.global_position + Vector3.UP * 1.5)
		_tap("interact")
		await _frames(5)
		var time := await _until_loaded(func() -> bool: return _chapters.current_act == 3)
		physics_frame.disconnect(watch)
		physics_frame.disconnect(count_pleas)
		_chapters.debug_load_delay = 0.0
		if case.begins_with("развязка идёт"):
			_check(title + "доиграла с того же места, не сначала", pleas.count == 1 and not heard.has("RattleSfx") and not heard.has("CallOutSfx"), "мольба %d раз" % pleas.count)
		var is_told := not case in ["не встретил", "освободил"]
		_check(title + "Акт III открылся с экрана в темноте", _chapters.current_act == 3 and is_equal_approx(_shell._fade_rect.modulate.a, 1.0), "через %.1f с" % time)
		_check(title + "в темноте слышны шаги", heard.has("Steps"))
		_check(title + ("развязка прозвучала целиком" if is_told else "развязки не слышно"),
			(["GrilleSfx", "Toll", "CrySfx", "StrikeSfx"].all(func(sfx: String) -> bool: return heard.has(sfx))) == is_told
			and (is_told or not heard.has("RattleSfx")), str(heard.keys()))
		if case in ["ушёл", "уже звал"]:
			_check(title + "зовёт один раз за игру", heard.has("CallOutSfx") == (case == "ушёл") and heard.has("PleaSfx") == (case == "уже звал"))
		var fate: int = {"не встретил": 0, "освободил": 1}.get(case, 2)
		var file := ConfigFile.new()
		file.load(_chapters._save_path)
		_check(title + "судьба записана в сохранение Акта III", _chapters.novice_fate == fate and file.get_value("progress", "novice_fate", -1) == fate and file.get_value("progress", "current_act", -1) == 3,
			"судьба %d" % _chapters.novice_fate)
		await _until(func() -> bool: return _shell.state == 1, 5.0)
		await _frames(2)
		_find()
		_check(title + "Акт II выгружен, дверь за спиной закрыта", root.find_children("Act2*", "", true, false).is_empty() and _act.name.begins_with("Act3")
			and _act.get_node("Interactables/ArrivalDoor").get_interact_prompt() == "" and _act.get_node("Interactables/ArrivalDoor/CloseSfx").playing)
		_check(title + ("Звонаря ещё нет" if is_told else "Звонарь в обходе"), _bellringer.visible != is_told and _chapters.is_novice_just_lost == is_told)
		if case == "не встретил":
			await _check_entrance()


## Сначала вспышка, потом титр. Первая вспышка игрока не выдаёт.
func _check_entrance() -> void:
	# Звонарь стоит на оси зала лицом к игроку: выдать может только вспышка
	_bellringer.set_physics_process(false)
	_place_bellringer(Vector3.ZERO, PI)
	var flash := {"count": 0, "title_before": false}
	_shell.lightning.flashed.connect(func() -> void: flash.count += 1)
	var time := await _until(func() -> bool:
		flash.title_before = flash.title_before or _hud.act_title.visible
		return flash.count > 0, 4.0)
	_check("Вход: вспышка раньше титра", flash.count == 1 and not flash.title_before, "через %.2f с" % time)
	await _frames(3)
	_check("Вход: первая вспышка не выдаёт игрока", flash.count == 1 and not _perception.is_player_detected)
	await _wait(_act.act_title_delay + 0.3)
	_check("Вход: титр «%s»" % tr(_act.act_title), _hud.act_title.visible and tr(_act.act_title).begins_with("АКТ III — "))
	_shell.lightning.strike()
	await _until(func() -> bool: return flash.count > 1, 2.0)
	await _frames(2)
	_check("Вход: следующая на том же месте выдаёт", _perception.is_player_detected)
	_check("Вход: алого и рассвета нет", _chapters.red_accent_intensity == 0.0 and _chapters.dawn_tint_intensity == 0.0)


func _check_save() -> void:
	_check("Автотест не трогает сохранение игрока", _chapters._save_path != _chapters.SAVE_PATH and _chapters._save_path.contains("test"))
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	await _open_act(2)
	_chapters.novice_fate = 1
	await _chapters.change_act(3)
	_chapters.return_to_title()
	await _wait(0.5)
	_chapters._read_save()
	_shell = current_scene
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	var button: Button = menu.get_node("%ContinueButton")
	_check("Меню: «Продолжить (Акт III)»", button.visible and tr(button.text) == "Продолжить (Акт III)" and button.has_focus(), tr(button.text))
	_check("Меню: судьба до «Продолжить» не решена", _chapters.novice_fate == 0)
	button.pressed.emit()
	# Акт грузится в фоне по настоящим часам, а не по игровым
	var deadline := Time.get_ticks_msec() + 60000
	while (current_scene == null or current_scene == _shell or current_scene.state != 1) and Time.get_ticks_msec() < deadline:
		await process_frame
	await _wait(1.2)
	_find()
	_check("Продолжить: Акт III с начала, управление и фонарь при игроке", _chapters.current_act == 3 and _player.controls_enabled and _player.has_lantern and not _shell._fade_rect.visible)
	_check("Продолжить: игрок у входа, судьба Послушника сохранена", _player.global_position.distance_to(_act.entry_point.global_position) < 0.5 and _chapters.novice_fate == 1)
	_check("Продолжить: Звонарь сразу в обходе", _bellringer.visible and _bellringer.ai_state == _ai_states["PATROL"] and not _chapters.is_novice_just_lost)
	_check("Файл игрока не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)


## Всё, что обещает план: маркеры фаз 4Б–4В, лампы, тени, окклюдеры, бюджет.
func _check_plan() -> void:
	await _open_act(3)
	_bellringer.set_physics_process(false)
	var missing: Array[String] = []
	for i: int in range(1, 6):
		for spot: String in ["TombSpot", "LecternSpot", "LeverSpot", "RelicSpot"]:
			if not _act.get_node_or_null("Cathedral/Chapels/Chapel_%d/%s" % [i, spot]) is Marker3D:
				missing.append("%d/%s" % [i, spot])
	var plinth := _act.get_node("Cathedral/Choir/StatuePlinth/StatuePlinthSpot") as Marker3D
	_check("Пять капелл, в каждой четыре маркера; маркер статуи", missing.is_empty() and plinth != null, str(missing))
	_check("Маркер статуи стоит на верху постамента", absf(_drop(plinth.global_position + Vector3.UP * 0.5) - plinth.global_position.y) < 0.03, "%.2f м" % plinth.global_position.y)
	_check_statue(plinth)
	_check_furnishing()
	var wrong_lights: Array[String] = []
	for light: Light3D in _act.find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D and light.editor_only:
			continue
		if light.shadow_enabled or (light is SpotLight3D and light.spot_angle > 60.0):
			wrong_lights.append(light.name)
	_check("Лампы: без теней и не шире 60°", wrong_lights.is_empty(), str(wrong_lights))
	var shadows: Dictionary[String, bool] = {}
	var wide_view: Dictionary[String, bool] = {}
	var no_lod: Dictionary[String, bool] = {}
	var small: Array[String] = ["VaultWeb", "Ribs", "Arch", "Detail", "Trim", "Tracery", "Glass", "Shafts", "Carving", "Chain", "Bolt", "Keepers", "Counterweight", "IronLeft", "IronRight", "Mensa",
		"Shards", "Slab", "Dark", "Frame", "Spikes", "Lamp", "Cloth", "Rod", "Bands", "Locks", "Straps", "Iron", "Board", "Corbel", "Bell", "Plate", "Lever", "Weight", "Ratchet", "Field", "Relief"]
	for mesh: MeshInstance3D in _act.get_node("Cathedral").find_children("*", "MeshInstance3D", true, false) + _act.get_node("Interactables").find_children("*", "MeshInstance3D", true, false):
		var path := mesh.mesh.resource_path
		if path.contains("act3_") and mesh.name in small and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows[path] = true
		if path.contains("act3_") and mesh.name == "Carving" and mesh.visibility_range_end > 32.0 or (mesh.name == "Carving" and is_zero_approx(mesh.visibility_range_end)):
			wide_view[path] = true
	_check("Мелкий декор не бросает теней", shadows.is_empty(), str(shadows.keys()))
	_check("Резьба скамей гаснет не дальше 32 м", wide_view.is_empty(), str(wide_view.keys()))
	for file: String in DirAccess.get_files_at("res://assets/models"):
		if file.begins_with("act3_") and file.ends_with(".import") and not FileAccess.get_file_as_string("res://assets/models/" + file).contains("meshes/generate_lods=true"):
			no_lod[file] = true
	_check("LOD у всех модулей включён", no_lod.is_empty(), str(no_lod.keys()))
	_check("Окклюдеры расставлены", _act.find_children("*", "OccluderInstance3D", true, false).size() >= 30, "%d" % _act.find_children("*", "OccluderInstance3D", true, false).size())
	# Подсвечники и паутина не висят и не входят в камень
	var bad_props: Array[String] = []
	for prop: Node3D in _act.get_node("Props").get_children():
		if prop.scene_file_path.ends_with("Candelabra.tscn"):
			var gap := _gap_to_stone(prop.global_position + Vector3.UP * 1.0)
			if gap < 0.39 or absf(_drop(prop.global_position + Vector3.UP * 0.3) - prop.global_position.y) > 0.02:
				bad_props.append("%s %.2f м" % [prop.name, gap])
	_check("Канделябры стоят на полу, зазор от камня есть", bad_props.is_empty(), str(bad_props))


## Статуя: рост, лицо на запад, стоит на постаменте, камень закрывает взгляд.
func _check_statue(plinth: Marker3D) -> void:
	var meshes := _act.find_children("WeepingStatue", "MeshInstance3D", true, false)
	_check("Статуя одна", meshes.size() == 1)
	var statue := meshes[0] as MeshInstance3D
	var box := statue.get_aabb()
	var triangles := 0
	for surface: int in statue.mesh.get_surface_count():
		triangles += (statue.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check("Статуя: 2.8–3.2 м, 4000–5000 треугольников", box.size.y > 2.8 and box.size.y < 3.2 and triangles >= 4000 and triangles <= 5000, "%.2f м, %d" % [box.size.y, triangles])
	_check("Статуя: стоит на постаменте, лицо на запад", absf(statue.global_position.y + box.position.y - plinth.global_position.y) < 0.03 and statue.global_basis.z.normalized().dot(Vector3.BACK) > 0.99)
	_check("Статуя: шейдер manga_relief", (statue.get_active_material(0) as ShaderMaterial).shader.resource_path.ends_with("manga_relief.gdshader"))
	var body := _act.find_child("WeepingStatue", true, false) as StaticBody3D
	_check("Статуя и постамент: слой 5", body.collision_layer & 16 != 0 and (_act.get_node("Cathedral/Choir/StatuePlinth") as StaticBody3D).collision_layer & 16 != 0)


## Гробницы, паломники и декор ниш: слой 5, маркеры фазы 4В свободны, цепи держатся за камень.
func _check_furnishing() -> void:
	var space := root.world_3d.direct_space_state
	var kinds: Dictionary[String, bool] = {}
	var wrong: Array[String] = []
	for i: int in range(1, 6):
		var tomb := _act.get_node("Cathedral/Chapels/Chapel_%d/Tomb" % i) as StaticBody3D
		kinds[tomb.scene_file_path] = true
		if tomb.collision_layer != 16 or tomb.global_position.distance_to(_in_chapel(i, tomb.get_node("../TombSpot").position)) > 0.3:
			wrong.append(tomb.scene_file_path)
	_check("В пяти капеллах пять разных гробниц у TombSpot, слой 5", kinds.size() == 5 and wrong.is_empty(), str(wrong))
	var blocked: Array[String] = []
	for i: int in range(1, 6):
		# Пюпитр, рычаг и проходы: здесь встанет игрок
		var chapel: Node3D = _act.get_node("Cathedral/Chapels/Chapel_%d" % i)
		var spots: Array[Vector3] = [chapel.to_local(_reader_spot(i)), Vector3(-1.6, 0.0, -1.85), Vector3(-1.48, 0.0, 1.92), Vector3(-2.0, 0.0, 1.9)]
		# У глухой боковой стены прохода нет, место занимает пюпитр
		if chapel.get_node("SideS").scene_file_path.ends_with("ChapelSideDoor.tscn"):
			spots.append(Vector3(-2.0, 0.0, -1.9))
		for spot: Vector3 in spots:
			var shape := CylinderShape3D.new()
			shape.radius = 0.4
			shape.height = 1.4
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.transform = Transform3D(Basis.IDENTITY, _in_chapel(i, spot) + Vector3.UP * 0.9)
			query.collision_mask = 17
			if not space.intersect_shape(query, 1).is_empty():
				blocked.append("капелла %d %s" % [i, spot])
	_check("Место читателя, место у рычага, плечи арок и проходы свободны", blocked.is_empty(), str(blocked))
	var kneeling: Array[Node] = _act.find_children("PilgrimKneeling", "Node3D", true, false).filter(func(node: Node) -> bool: return not node is MeshInstance3D)
	var crawling: Array[Node] = _act.find_children("PilgrimCrawling", "Node3D", true, false).filter(func(node: Node) -> bool: return not node is MeshInstance3D)
	_check("Паломники: 2–3 «Покорных», 1–2 «Боровшихся»", kneeling.size() in [2, 3] and crawling.size() in [1, 2], "%d и %d" % [kneeling.size(), crawling.size()])
	var loose: Array[String] = []
	for pilgrim: Node3D in kneeling:
		var from := pilgrim.to_global(Vector3(-0.3, 0.312, 0.45))
		var query := PhysicsRayQueryParameters3D.create(from, from + pilgrim.global_basis.z * 0.5, 17, [(pilgrim.get_node("Base") as StaticBody3D).get_rid()])
		if space.intersect_ray(query).is_empty():
			loose.append(str(pilgrim.get_parent().name))
	_check("Плиты цепей «Покорных» лежат на камне", loose.is_empty(), str(loose))
	var low: Array[String] = []
	for wall: String in ["TranseptNorth/WallWest", "TranseptNorth/WallEast", "TranseptSouth/WallWest", "TranseptSouth/WallEast"]:
		for mesh: MeshInstance3D in _act.get_node("Cathedral/%s/NicheDecor" % wall).find_children("*", "MeshInstance3D", true, false):
			if (mesh.global_transform * mesh.get_aabb()).position.y < 1.9:
				low.append(wall)
	_check("Декор ниш выше головы игрока", low.is_empty(), str(low))
	var far: Array[String] = []
	for mesh: MeshInstance3D in _act.get_node("Cathedral").find_children("*", "MeshInstance3D", true, false) + _act.get_node("Interactables/TowerPlaque/Model").find_children("*", "MeshInstance3D", true, false):
		var is_new := ["tomb", "shrine", "hearse", "ledger", "lamp", "drape", "collar", "niche_", "epitaph", "chain_stone", "chapel_lever", "tower_plaque"].any(func(part: String) -> bool: return mesh.mesh.resource_path.contains("act3_") and mesh.mesh.resource_path.get_file().contains(part))
		if is_new and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (mesh.visibility_range_end < 28.0 or mesh.visibility_range_end > 32.0):
			far.append(mesh.mesh.resource_path)
	_check("Мелкий декор капелл и ниш гаснет на 28–32 м", far.is_empty(), str(far))


## Хроника: карточка, кадр-вспышка, мысль. Один раз. Звонарь обрывает чтение, поимка — вспышку и мысль.
func _check_chronicle() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	_place_bellringer(Vector3(0.0, 0.0, 9.0), 0.0)
	await _wait(3.0)
	var chronicle: Node3D = _act.get_node("Interactables/Chronicle")
	var card: CanvasLayer = chronicle.card
	var flash: CanvasLayer = _act.get_node("PanicFlashOverlay")
	var look: Vector3 = chronicle.to_global(Vector3(0.0, 1.1, 0.0))
	await _stand(chronicle.to_global(READER), look)
	_check("Хроника: подсказка", _prompt() == "E — прочесть хронику", _prompt())
	_check("Хроника: заголовок и текст, не больше 25 слов", tr(card.title) == "ХРОНИКА ПОСЛЕДНЕЙ СЛУЖБЫ" and tr(card.caption) == CHRONICLE and _words(CHRONICLE) <= 25, "%d слов" % _words(CHRONICLE))
	# Звонарь подошёл: книга закрывается, откровения нет
	_tap("interact")
	await _wait(0.3)
	_check("Хроника: E открывает карточку, игрок стоит", card.is_open and _player.is_reading)
	_place_bellringer(chronicle.to_global(READER) + Vector3(0.5, 0.0, 2.0), 0.0)
	await _frames(3)
	_check("Хроника: Звонарь рядом закрывает книгу без вспышки", not card.is_open and not flash.is_flashing and not _player.is_reading and not _act._is_chronicle_read)
	# Боковой проход рядом, но за глухой преградой
	_place_bellringer(Vector3(7.3, 0.0, -20.1), 0.0)
	var aside := _flat(_bellringer.global_position, _player.global_position)
	await _stand(chronicle.to_global(READER), look)
	_tap("interact")
	await _wait(0.5)
	_check("Хроника: Звонарь за преградой чтению не мешает", card.is_open and aside < _act.panel_threat_distance, "%.1f м" % aside)
	_place_bellringer(Vector3(0.0, 0.0, 9.0), 0.0)
	# Поимка между вспышкой и мыслью
	_tap("interact")
	await _frames(3)
	_check("Хроника: закрыл сам — кадр flash_03", flash.is_flashing and flash.get_node("Frame").texture.resource_path.ends_with("flash_03_eclipse_ritual.png"))
	_hud.clear()
	_act._on_player_caught()
	await _wait(1.6)
	_check("Поимка обрывает вспышку и мысль", not flash.is_flashing and not _hud.line_panel.visible and not _act._is_chronicle_read)
	_shell._on_retry_requested()
	_bellringer.set_physics_process(false)
	_place_bellringer(Vector3(0.0, 0.0, 9.0), 0.0)
	await _stand(chronicle.to_global(READER), look)
	_tap("interact")
	await _wait(0.6)
	_tap("interact")
	await _wait(0.5)
	_tap("interact")
	await _wait(1.5)
	_check("Открыл книгу снова до мысли: ни вспышки, ни мысли под карточкой", card.is_open and not flash.is_flashing and not _hud.line_panel.visible and not _act._is_chronicle_read)
	_tap("interact")
	await _frames(1)
	var shown := await _until(func() -> bool: return not flash.is_flashing, 2.0)
	_check("После возрождения всё повторяется: вспышка 0.35 с", absf(shown - 0.35) < 0.06, "%.2f с" % shown)
	var pause := await _until(func() -> bool: return _hud.line_panel.visible, 3.0)
	_check("Мысль №4 через 0.6 с после вспышки", absf(pause - 0.6) < 0.08 and tr(_hud.line_label.text).contains(CHRONICLE_THOUGHT), "%.2f с, %s" % [pause, tr(_hud.line_label.text)])
	_hud.clear()
	await _stand(chronicle.to_global(READER), look)
	_tap("interact")
	await _wait(0.6)
	_tap("interact")
	await _wait(1.3)
	_check("Второе чтение: ни вспышки, ни мысли", not card.is_open and not flash.is_flashing and not _hud.line_panel.visible)
	var epitaph: Node3D = _act.get_node("Cathedral/Choir/StatuePlinth/Epitaph")
	await _stand(Vector3(0.0, 0.05, -20.1), epitaph.global_position)
	_check("Эпитафия: подсказка", _prompt() == "E — прочесть надпись", _prompt())
	_tap("interact")
	await _wait(0.4)
	_check("Эпитафия: строка, не больше 20 слов", tr(_hud.line_label.text).contains(EPITAPH) and _words(EPITAPH) <= 20, tr(_hud.line_label.text))


func _words(text: String) -> int:
	return Array(text.split(" ", false)).filter(func(word: String) -> bool: return word != "—").size()


## Развязка ветки Б только что прозвучала: Звонаря нет 20 секунд, потом он выходит издалека и невидимо для игрока.
func _check_arrival() -> void:
	await _open_act(2)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	var niche: Node3D = _act.get_node("NoviceNiche")
	niche.state = niche.get_script().get_script_constant_map()["State"]["LEFT"]
	_player.global_position = Vector3(0.0, 2.6, -72.0)
	_chapters.change_act(3)
	await _until_loaded(func() -> bool: return _chapters.current_act == 3 and _shell.state == 1)
	_find()
	_shell.lightning.set_process(false)
	_check("После развязки: Звонаря нет, задержка %.0f с" % _act.act3_post_abandon_delay_sec, not _bellringer.visible and _bellringer.ai_state == _ai_states["INACTIVE"] and is_equal_approx(_act.act3_post_abandon_delay_sec, 20.0))
	_check("Невидимый Звонарь не загораживает дорогу", _bellringer.collision_layer == 0)
	_player.set_physics_process(false)
	var chimes: Array[float] = []
	var time := 0.0
	var count := 0
	while time < 30.0 and not _bellringer.visible:
		await physics_frame
		time += FRAME
		if _act._emerge_chimes > count and _bellringer.chime_3d.playing:
			count = _act._emerge_chimes
			chimes.append(time)
	var spot := _bellringer.global_position
	_check("Выход через 20 с", absf(time - 20.0) < 0.3, "%.2f с" % time)
	_check("Перед выходом два удара колокольчика", chimes.size() == 2 and absf(chimes[0] - 17.0) < 0.1 and absf(chimes[1] - 18.6) < 0.1, str(chimes))
	_check("Вышел за плечом капеллы, далеко и не на глазах", spot.z < -29.0 and _flat(spot, _player.global_position) > 35.0 and _act._is_hidden_from_player(spot), "%s, %.0f м" % [spot, _flat(spot, _player.global_position)])
	_check("Сразу в обходе, звук колокольчика обычный", _bellringer.ai_state == _ai_states["PATROL"] and _bellringer.collision_layer != 0 and _bellringer.chime_3d.max_distance == _bellringer._chime_distance)
	await _wait(6.0)
	_check("Идёт, а не стоит", _flat(spot, _bellringer.global_position) > 5.0, "%.1f м" % _flat(spot, _bellringer.global_position))
	# Игрок ждёт прямо у капелл: Звонарь выходит из другой и не на глазах
	for index: int in range(2, 5):
		await _restart_wait(_ring(36.0 * (index - 3), 6.0))
		await _until(func() -> bool: return _bellringer.visible, 8.0)
		var distance := _flat(_bellringer.global_position, _player.global_position)
		_check("Игрок у капеллы %d: выход не на глазах" % index, _bellringer.visible and distance >= _act.emerge_min_distance and _act._is_hidden_from_player(_bellringer.global_position), "%s, %.1f м" % [_bellringer.global_position, distance])
	var stuck: Array[String] = []
	_bellringer.set_active(false)
	for radius: float in [4.5, 6.0, 7.5]:
		for degrees: int in range(-90, 91, 6):
			_player.global_position = _ring(degrees, radius)
			await physics_frame
			if _act._find_emerge_point() == null:
				stuck.append("%d° %.1f м" % [degrees, radius])
	_check("С любого места кольца есть невидимый выход", stuck.is_empty(), str(stuck))
	# Пауза держит отсчёт
	await _restart_wait(_act.entry_point.global_position)
	paused = true
	var before: float = _act._emerge_left
	for i: int in 60:
		await physics_frame
	paused = false
	_check("Пауза останавливает отсчёт", is_equal_approx(before, _act._emerge_left))
	# Открыта хроника — ждёт
	var chronicle: Node3D = _act.get_node("Interactables/Chronicle")
	_act._emerge_left = 3.2
	_act._emerge_chimes = 0
	_player.set_physics_process(true)
	await _stand(chronicle.to_global(READER), chronicle.to_global(Vector3(0.0, 1.1, 0.0)))
	_tap("interact")
	await _wait(6.0)
	_check("Пока игрок читает, Звонаря нет", chronicle.card.is_open and not _bellringer.visible)
	_tap("interact")
	var after := await _until(func() -> bool: return _bellringer.visible, 10.0)
	_check("Дочитал: Звонарь выходит после мысли", _act._is_chronicle_read and after > 3.0, "через %.1f с" % after)
	# Возрождение отменяет ожидание
	await _restart_wait(_act.entry_point.global_position)
	_chapters.respawn()
	await _frames(2)
	_check("Возрождение: Звонарь на обычном старте", _bellringer.visible and _act._emerge_left < 0.0 and _flat(_bellringer.global_position, _bellringer._start_transform.origin) < 0.5)


func _restart_wait(spot: Vector3) -> void:
	_bellringer.set_active(false)
	_player.set_physics_process(false)
	_player.global_position = spot
	_act._emerge_left = 3.2
	_act._emerge_chimes = 0
	await _frames(2)


## F9: открывается в меню, в игре и на паузе, запускает акты с выбранной судьбой и не трогает сохранение.
func _check_dev_panel() -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "current_act", 2)
	file.set_value("progress", "novice_fate", 1)
	file.save(_chapters._save_path)
	_chapters._read_save()
	var save := FileAccess.get_file_as_bytes(_chapters._save_path)
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	_chapters.return_to_title()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 0)
	await _frames(3)
	var panel: CanvasLayer = current_scene.get_node("DevPanel")
	var focus := root.gui_get_focus_owner()
	_check("Панель закрыта, пока не нажали F9", not panel.visible)
	_press_f9()
	await _frames(2)
	_check("F9 в главном меню открывает панель", panel.visible and focus != null and root.gui_get_focus_owner() != focus)
	_press_f9()
	await _frames(2)
	_check("Второе F9 закрывает, выбранный пункт меню на месте", not panel.visible and current_scene.state == 0 and root.gui_get_focus_owner() == focus)
	for step: Array in [[1, 0], [2, 1], [3, 2]]:
		_press_f9()
		await _frames(2)
		panel = current_scene.get_node("DevPanel")
		(panel._fate_buttons[step[1]] as Button).button_pressed = true
		var old := current_scene.get_instance_id()
		(panel._act_buttons[step[0] - 1] as Button).pressed.emit()
		await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
		await _wait(1.2)
		_check("Кнопка: Акт %d, судьба %d" % step, _chapters.current_act == step[0] and _chapters.novice_fate == step[1] and _chapters.is_debug_launch and not paused)
	_find()
	_check("Судьба «Брошен» из панели задержки не даёт", _bellringer.visible)
	panel = current_scene.get_node("DevPanel")
	_press_f9()
	await _frames(2)
	_check("F9 в игре: пауза под панелью", panel.visible and paused)
	(panel._ghost_button as Button).button_pressed = true
	_tap("pause_game")
	await _frames(2)
	_check("Esc закрывает панель, игра идёт дальше", not panel.visible and not paused and _shell.state == 1 and _player.controls_enabled)
	# Невидимость
	_shell.lightning.set_process(false)
	_player.set_physics_process(false)
	_player.set_lantern_open(true)
	for is_ghost: bool in [true, false]:
		_chapters.is_player_ghost = is_ghost
		_player.global_position = OPEN_SPOT
		_place_bellringer(OPEN_SPOT + Vector3(0.0, 0.0, 1.0), 0.0)
		_bellringer.set_physics_process(true)
		await _wait(0.5)
		_perception.on_lightning_flash()
		_check("Невидимость %s: Звонарь %s" % (["включена", "проходит мимо"] if is_ghost else ["выключена", "ловит"]), _caught != is_ghost and (_perception.is_player_detected != is_ghost or _caught))
	_shell._pause()
	await _frames(2)
	_press_f9()
	await _frames(2)
	_check("F9 на паузе открывает панель поверх меню", panel.visible)
	_press_f9()
	await _frames(2)
	_check("Закрыли панель — меню паузы на месте", not panel.visible and paused and _shell.state == 2)
	_shell._resume()
	# Отладочный Акт II → Акт III: переход настоящий, записи нет
	_chapters.launch_debug(2, 0)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	await _chapters.change_act(3)
	_check("Переход в отладочном запуске не пишет сохранение", _chapters.current_act == 3 and FileAccess.get_file_as_bytes(_chapters._save_path) == save and _chapters.saved_act == 2)
	_check("Файл игрока не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)
	_chapters.is_player_ghost = true
	_chapters.return_to_title()
	await _wait(0.5)
	_check("Главное меню снимает отладочную пометку и невидимость", not _chapters.is_debug_launch and not _chapters.is_player_ghost and tr(current_scene.get_node("MenuLayer/InteractiveMenu/%ContinueButton").text) == "Продолжить (Акт II)")


func _press_f9() -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F9
		event.keycode = KEY_F9
		event.pressed = is_pressed
		Input.parse_input_event(event)


## Обставленные капеллы и пюпитр: 64 погони и поиск карманов, куда игрок влезает, а Звонарь не достаёт.
func _check_tombs() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	physics_frame.connect(_track_inside)
	var map: RID = _bellringer._agent.get_navigation_map()
	var caught := 0
	var longest := 0.0
	var total := 0
	for i: int in range(1, 6):
		for player_spot: Vector3 in [Vector3(-2.8, 0.0, 1.5), Vector3(-2.8, 0.0, -1.5), Vector3(-1.48, 0.0, 1.8), CHAPEL_FLOOR]:
			for start: Vector3 in [Vector3(3.0, 0.0, 0.0), Vector3(2.0, 0.0, 2.6), Vector3(2.0, 0.0, -2.6)]:
				var player_pos := _on_navmesh(map, _in_chapel(i, player_spot))
				var time := await _chase(player_pos, _on_navmesh(map, _in_chapel(i, start)))
				total += 1
				caught += int(time >= 0.0)
				longest = maxf(longest, time)
				if time < 0.0:
					print("  не пойман: капелла %d, игрок %s, начало %s" % [i, player_spot, start])
	var chronicle: Vector3 = (_act.get_node("Interactables/Chronicle") as Node3D).global_position
	for i: int in 4:
		var side := Vector3(1.6, 0.0, 0.6).rotated(Vector3.UP, TAU * i / 4.0)
		var time := await _chase(_on_navmesh(map, chronicle + side), _on_navmesh(map, chronicle - side * 1.6))
		total += 1
		caught += int(time >= 0.0)
		longest = maxf(longest, time)
	_check("Погоня вокруг гробниц и пюпитра", caught == 64 and total == 64, "%d из %d, дольше всех %.2f с" % [caught, total, longest])
	_report_inside("Погоня в капеллах")
	var pockets: Array[String] = []
	for i: int in range(1, 6):
		var farthest := 0.0
		for spot: Vector3 in _walkable_floor(i):
			var near := _on_navmesh(map, spot)
			farthest = maxf(farthest, _flat(spot, near))
			var ray := PhysicsRayQueryParameters3D.create(near + Vector3.UP * 1.6, spot + Vector3.UP * 1.6, 1)
			if _flat(spot, near) > _bellringer.catch_distance - 0.1 or not root.world_3d.direct_space_state.intersect_ray(ray).is_empty():
				pockets.append("капелла %d %s, %.2f м" % [i, spot, _flat(spot, near)])
		print("  капелла %d: дальше всего от пути Звонаря %.2f м" % [i, farthest])
	_check("В капеллах нет карманов, где Звонарь не достанет", pockets.is_empty(), "%d %s" % [pockets.size(), str(pockets.slice(0, 5))])


## Куда игрок доходит своим телом от середины капеллы, сетка 0.2 м.
func _walkable_floor(index: int) -> Array[Vector3]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = (_player.get_node("CollisionShape3D") as CollisionShape3D).shape
	query.collision_mask = 17
	query.exclude = [_player.get_rid(), _bellringer.get_rid()]
	var found: Array[Vector3] = []
	var queue: Array[Vector2i] = [Vector2i(0, 0)]
	var seen: Dictionary[Vector2i, bool] = {Vector2i(0, 0): true}
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var local := CHAPEL_FLOOR + Vector3(cell.x * 0.2, 0.0, cell.y * 0.2)
		if local.x > -0.9 or local.x < -5.6 or absf(local.z) > 2.6:
			continue
		var spot := _in_chapel(index, local)
		query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.93)
		if not root.world_3d.direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		found.append(spot)
		for next: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(cell + next):
				seen[cell + next] = true
				queue.append(cell + next)
	return found


## Портал отвечает на E и в него нельзя войти. Игрок обходит весь план своим телом и не проваливается.
func _check_portal() -> void:
	var door: Node3D = _act.get_node("Interactables/TowerDoor")
	await _stand(Vector3(-12.6, 0.05, 0.0), door.global_position + Vector3(0.5, 1.6, 0.0))
	_check("Портал: подсказка есть", _prompt() != "", _prompt())
	_tap("interact")
	await _wait(0.4)
	_check("Портал: «%s»" % PORTAL_LINE, tr(_hud.line_label.text).contains(PORTAL_LINE), tr(_hud.line_label.text))
	# Взгляд Звонаря сквозь створки не проходит
	var ray := PhysicsRayQueryParameters3D.create(Vector3(-12.0, 1.5, 0.0), Vector3(-18.0, 1.5, 0.0), 1)
	_check("Портал закрыт камнем для взгляда", not root.world_3d.direct_space_state.intersect_ray(ray).is_empty())
	# Игрок толкается во все стороны из каждой точки плана: наружу не выйти
	_player.set_physics_process(false)
	var starts: Array[Node] = _act.get_node("PatrolRoute").get_children()
	for i: int in range(1, 6):
		var floor_spot := Marker3D.new()
		floor_spot.name = "Капелла%d" % i
		_act.add_child(floor_spot)
		floor_spot.global_position = _in_chapel(i, CHAPEL_FLOOR)
		starts.append(floor_spot)
	var escaped: Array[String] = []
	for start: Node3D in starts:
		for i: int in 16:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			_player.global_position = start.global_position + Vector3.UP * 0.05
			for step: int in 240:
				_player.velocity = direction * 8.0 + Vector3.DOWN * 2.0
				_player.move_and_slide()
			var spot := _player.global_position
			var is_inside := absf(spot.x) < 14.9 and spot.z < 14.2 and spot.z > -38.0 and spot.y > -0.1 and spot.y < 1.0
			if not is_inside:
				escaped.append("%s %d° → %s" % [start.name, i * 22, spot])
		await physics_frame
	_check("Из собора нельзя выйти и провалиться", escaped.is_empty(), str(escaped.slice(0, 4)))
	_player.set_physics_process(true)


## Полный круг своим ходом и ещё первые точки второго.
func _check_patrol() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	_player.global_position = AWAY
	_bellringer.reset_patrol()
	physics_frame.connect(_track_inside)
	var points: Array[Marker3D] = _bellringer.patrol_points
	var visited: Dictionary[Marker3D, bool] = {}
	var still := 0.0
	var stops := 0
	var longest_still := 0.0
	var time := 0.0
	var travelled := 0.0
	var last := _bellringer.global_position
	var states: Dictionary[int, bool] = {}
	var highest := 0.0
	var shelters := _shelters()
	var seen: Dictionary[String, float] = {}
	await _wait(1.0)
	while time < PATROL_LIMIT and (visited.size() < points.size() or _bellringer._patrol_idx < 3):
		await physics_frame
		time += FRAME
		travelled += last.distance_to(_bellringer.global_position)
		last = _bellringer.global_position
		states[_bellringer.ai_state] = true
		highest = maxf(highest, absf(_bellringer.global_position.y))
		for shelter: Array in shelters:
			for i: int in shelter[1].size():
				if _would_flash_reveal(shelter[1][i]):
					var key := "%s/%d" % [shelter[0], i]
					seen[key] = seen.get(key, 0.0) + FRAME
		if _bellringer.velocity.length() < 0.3 or _bellringer.get_real_velocity().length() < 0.3:
			still += FRAME
			longest_still = maxf(longest_still, still)
			stops += int(still > MAX_STILL and still - FRAME <= MAX_STILL)
		else:
			still = 0.0
		for point: Marker3D in points:
			if _flat(point.global_position, _bellringer.global_position) < 1.0:
				visited[point] = true
	_check("Полный обход: все точки", visited.size() == points.size(), "%d из %d за %.0f с, %.0f м, средняя %.2f м/с" % [visited.size(), points.size(), time, travelled, travelled / time])
	_check("Обход: остановок дольше %.1f с нет" % MAX_STILL, stops == 0, "%d, дольше всего %.2f с" % [stops, longest_still])
	_check("Обход: всё время патруль, пол под ногами", states.keys() == [_ai_states["PATROL"]] and highest < 0.1, "отклонение по высоте %.2f м" % highest)
	_report_inside("Обход")
	# В каждом укрытии есть место, которое вспышка почти никогда не выдаёт
	for shelter: Array in shelters:
		var best := INF
		var text: Array[String] = []
		for i: int in shelter[1].size():
			var part: float = seen.get("%s/%d" % [shelter[0], i], 0.0) / time * 100.0
			best = minf(best, part)
			text.append("%.1f%%" % part)
		_check("Под вспышкой за круг: %s" % shelter[0], best <= shelter[2] if shelter[2] > 0.0 else best > HALF_SHELTER_EXPOSURE * 1.5, ", ".join(text))


## Игрок за камнем, Звонарь в погоне с другой стороны: четыре пилона и четыре колонны полукружия, по 64 случая. Потом бегство по кольцу.
func _check_chase() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	physics_frame.connect(_track_inside)
	var map: RID = _bellringer._agent.get_navigation_map()
	var groups: Array[Array] = [["вокруг пилонов", ["Crossing/PierNW", "Crossing/PierNE", "Crossing/PierSW", "Crossing/PierSE"], 2.2, 3.4],
		["вокруг колонн запада", ["WestBays/PierN2", "WestBays/PierS2"], 1.7, 2.8]]
	for group: Array in groups:
		var caught := 0
		var total := 0
		var longest := 0.0
		var per_pier: int = 64 / group[1].size()
		for pier: String in group[1]:
			var center: Vector3 = (_act.get_node("Cathedral/" + pier) as Node3D).global_position
			for i: int in per_pier:
				var angle := TAU * (i % 8) / 8.0
				var start_angle := angle + PI + deg_to_rad((i / 8 - per_pier / 16.0 + 0.5) * 30.0)
				var player_pos := _on_navmesh(map, center + Vector3(cos(angle), 0.0, sin(angle)) * group[2])
				var start := _on_navmesh(map, center + Vector3(cos(start_angle), 0.0, sin(start_angle)) * group[3])
				var time := await _chase(player_pos, start)
				total += 1
				if time < 0.0:
					print("  не пойман: %s, игрок %s, Звонарь %s" % [pier, player_pos, start])
				else:
					caught += 1
					longest = maxf(longest, time)
		_check("Погоня %s" % group[0], caught == 64 and total == 64, "%d из %d, дольше всех %.2f с" % [caught, total, longest])
	# Кольцо: 8 мест игрока × 8 мест Звонаря по дуге Деамбулатория, между ними изломы и колонны
	var ring_caught := 0
	var ring_longest := 0.0
	for i: int in 8:
		for j: int in 8:
			var player_pos := _on_navmesh(map, _ring(-80.0 + 160.0 * i / 7.0, 7.4))
			var start_deg := -80.0 + 160.0 * j / 7.0
			var start := _on_navmesh(map, _ring(start_deg if j != i else start_deg + (25.0 if i < 4 else -25.0), 7.0))
			var time := await _chase(player_pos, start)
			if time < 0.0:
				print("  не пойман: кольцо, игрок %s, Звонарь %s" % [player_pos, start])
			else:
				ring_caught += 1
				ring_longest = maxf(ring_longest, time)
	_check("Погоня по Деамбулаторию", ring_caught == 64, "%d из 64, дольше всех %.2f с" % [ring_caught, ring_longest])
	# Утварь Хоров и канделябры: Звонарь обходит, а не упирается
	var props_caught := 0
	var props_total := 0
	var obstacles: Array[Node3D] = [_act.get_node("Cathedral/Choir/HighAltar"), _act.get_node("Cathedral/Choir/StatuePlinth")]
	for prop: Node3D in _act.get_node("Props").get_children():
		if prop.scene_file_path.ends_with("Candelabra.tscn"):
			obstacles.append(prop)
	for obstacle: Node3D in obstacles:
		for i: int in 4:
			var side := Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 2.4
			var player_pos := _on_navmesh(map, obstacle.global_position + side)
			var time := await _chase(player_pos, _on_navmesh(map, obstacle.global_position - side))
			props_total += 1
			if time < 0.0:
				print("  не пойман: %s, сторона %d, игрок %s" % [obstacle.name, i, player_pos])
			props_caught += int(time >= 0.0)
	_check("Погоня вокруг алтаря, постамента и канделябров", props_caught == props_total, "%d из %d" % [props_caught, props_total])
	await _check_spots_reachable(map)
	await _check_escape()
	_report_inside("Погоня")


## Из ниш и капелл Звонарь достаёт: укрытие прячет от взгляда, но не спасает, если он уже видел, куда игрок зашёл.
func _check_spots_reachable(map: RID) -> void:
	var spots: Dictionary[String, Vector3] = {}
	for i: int in range(1, 6):
		spots["капелла %d" % i] = _reader_spot(i)
	for niche: Array in _niches():
		spots[niche[0]] = niche[1]
	var lost: Array[String] = []
	for spot: String in spots:
		var center := _on_navmesh(map, spots[spot])
		var start := NavigationServer3D.map_get_closest_point(map, center + (Vector3(0.0, 0.0, center.z) - center).normalized() * 5.0)
		if await _chase(spots[spot], start) < 0.0:
			lost.append("%s: Звонарь в %.2f м" % [spot, _flat(_bellringer.global_position, spots[spot])])
	_check("Погоня в капеллы и ниши", lost.is_empty(), "%d мест %s" % [spots.size(), str(lost)])


## Бегство по кольцу от капеллы I к V: спринтом от погони уходят, шагом — нет.
func _check_escape() -> void:
	for is_sprint: bool in [true, false]:
		var speed: float = _player.sprint_speed if is_sprint else _player.walk_speed
		var degrees := -85.0
		_player.set_lantern_open(true)
		_player.global_position = _ring(degrees, 7.2)
		var start := _ring(degrees, 7.2) + Vector3(0.0, 0.0, 3.6)
		_place_bellringer(start, 0.0)
		_bellringer.set_physics_process(true)
		_bellringer.last_known_pos = _player.global_position
		_bellringer._set_state(_ai_states["CHASE"])
		var time := 0.0
		while time < SPRINT_SEC:
			degrees += rad_to_deg(speed * FRAME / 7.2)
			_player.global_position = _ring(degrees, 7.2)
			await physics_frame
			time += FRAME
			if _caught:
				break
		var gap := _flat(_player.global_position, _bellringer.global_position)
		if is_sprint:
			_check("Бегство по кольцу спринтом: разрыв растёт", not _caught and gap > 3.6, "%.1f м через %.1f с" % [gap, time])
		else:
			_check("Бегство по кольцу шагом: Звонарь догоняет", _caught or gap < 2.0, "%.1f м через %.1f с" % [gap, time])
	_bellringer.set_physics_process(false)
	_player.set_lantern_open(false)


## Конус, боковое зрение и слух в новом зале. Звонарь стоит у восточных пилонов спиной к Хорам.
func _check_senses() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	_player.set_physics_process(false)
	await _frames(3)
	_check("Пороги: конус 120°, бок 170° и 9.5 м, спринт 14 м", is_equal_approx(_perception.view_angle_deg, 120.0) and is_equal_approx(_perception.peripheral_lantern_angle_deg, 170.0)
		and is_equal_approx(_perception.peripheral_lantern_range, 9.5) and is_equal_approx(_player.sprint_noise_radius, 14.0))
	# Взгляд на запад. Угол, расстояние, фонарь, обнаружен, замечен свет
	for step: Array in [[0.0, 15.0, true, true, false], [0.0, 15.0, false, false, false], [55.0, 6.0, true, true, false], [75.0, 7.0, true, false, true], [-75.0, 7.0, true, false, true],
			[90.0, 7.0, true, false, false], [75.0, 10.5, true, false, false], [180.0, 4.2, true, false, true], [180.0, 6.0, true, false, false]]:
		_place_bellringer(OPEN_SPOT + Vector3(0.0, 0.0, 1.6), PI)
		_player.set_lantern_open(step[2])
		_player.global_position = _around(step[0], step[1])
		await _frames(2)
		_glows = 0
		var is_detected := false
		for frame: int in 60:
			await physics_frame
			_perception.update(FRAME)
			is_detected = is_detected or _perception.is_player_detected
		_check("Взгляд: %.0f°, %.1f м, фонарь %s" % [step[0], step[1], "открыт" if step[2] else "закрыт"], is_detected == step[3] and (_glows > 0) == step[4], "обнаружен %s, свет %d" % [is_detected, _glows])
	for distance: float in [13.5, 14.5]:
		_place_bellringer(Vector3(0.0, 0.0, 9.0), 0.0)
		_player.global_position = Vector3(0.0, 0.0, 9.0 - distance)
		_noises = 0
		_player.noise_made.emit(_player.global_position, _player.sprint_noise_radius)
		_check("Спринт в %.1f м: %s" % [distance, "слышит" if distance < 14.0 else "не слышит"], (_noises == 1) == (distance < 14.0))


## Вспышка выдаёт в открытом Средокрестии и на оси Хоров, а за пилоном и преградой — нет. Фонарь закрыт. Ниши и капеллы проверяет обход.
func _check_flash() -> void:
	_player.set_lantern_open(false)
	var hidden := 0
	var exposed := 0
	var piers: Array[String] = ["NW", "NE", "SW", "SE"]
	for pier: String in piers:
		var center: Vector3 = (_act.get_node("Cathedral/Crossing/Pier" + pier) as Node3D).global_position
		# Звонарь в середине зала, игрок на той же линии за пилоном, потом рядом с ним в рукаве
		var outward := center.normalized()
		hidden += int(not await _flash(Vector3.ZERO, center + outward * 1.6))
		exposed += int(await _flash(Vector3.ZERO, center + Vector3(signf(center.x) * 1.8, 0.0, -signf(center.z) * 2.4)))
	_check("Вспышка: за пилоном не выдаёт", hidden == 4, "%d из 4" % hidden)
	_check("Вспышка: рядом с пилоном выдаёт", exposed == 4, "%d из 4" % exposed)
	_check("Вспышка: открытое Средокрестие, 12 м", await _flash(Vector3(0.0, 0.0, 9.0), Vector3(0.0, 0.0, -3.0)))
	_check("Вспышка: рукав насквозь, 20 м", await _flash(Vector3(-10.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)))
	_check("Вспышка: ось Хоров от алтаря до Средокрестия", await _flash(Vector3(0.0, 0.0, -15.6), Vector3(0.0, 0.0, 0.0)))
	_check("Вспышка: за спиной не выдаёт", not await _flash(Vector3.ZERO, Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, -6.0)))
	var chapel_open := 0
	for i: int in range(1, 6):
		var chapel: Node3D = _act.get_node("Cathedral/Chapels/Chapel_%d" % i)
		chapel_open += int(await _flash(_ring(-108.0 + 36.0 * i, 7.0), chapel.to_global(Vector3(-2.4, 0.0, 0.0))))
	_check("Вспышка: посреди капеллы напротив входа выдаёт", chapel_open == 5, "%d из 5" % chapel_open)
	_check("Вспышка: через 72° кольца видно, через 144° — нет", await _flash(_ring(-36.0, 7.4), _ring(36.0, 7.4)) and not await _flash(_ring(-72.0, 7.4), _ring(72.0, 7.4)))
	# Преграда выше глаз Звонаря, парапет полукружия — ниже
	_check("Вспышка: преграда Хоров закрывает", not await _flash(Vector3(7.2, 0.0, -20.1), Vector3(3.4, 0.0, -20.1)))
	_check("Вспышка: поверх парапета полукружия видно", await _flash(_ring(36.0, 7.0), _ring(36.0, 3.2)))


## Название, места внутри, куда игрок входит всем телом (радиус 0.56 м), сколько процентов обхода они могут быть видны (0 — открытое место). В капеллах — оба простенка у входа.
func _shelters() -> Array[Array]:
	var list: Array[Array] = [["открытое Средокрестие", [Vector3.ZERO], 0.0], ["кольцо в просветах колонн", [_ring(-30.0, 6.2), _ring(30.0, 6.2)], 0.0],
		["тень за статуей", [_ring(0.0, 6.2)], STATUE_SHADOW_EXPOSURE]]
	for niche: Array in _niches():
		list.append([niche[0], niche[2], HALF_SHELTER_EXPOSURE if niche[0].ends_with("WallWest") else SHELTER_EXPOSURE])
	for i: int in range(1, 6):
		var chapel: Node3D = _act.get_node("Cathedral/Chapels/Chapel_%d" % i)
		list.append(["капелла %d" % i, [chapel.to_global(Vector3(-1.48, 0.0, 1.92)), chapel.to_global(Vector3(-1.48, 0.0, -1.92))], SHELTER_EXPOSURE])
		list.append(["читатель эпитафии %d" % i, [_reader_spot(i)], READER_EXPOSURE])
	list.append(["читатель хроники", [(_act.get_node("Interactables/Chronicle") as Node3D).to_global(READER)], CHRONICLE_READER_EXPOSURE])
	return list


## Сверкни сейчас молния — увидел бы Звонарь игрока, стоящего здесь? Тот же расчёт, что в BellringerPerception.
func _would_flash_reveal(spot: Vector3) -> bool:
	var eyes: Vector3 = _perception.global_position
	var gaze: Vector3 = -_perception.global_basis.z
	var offset := Vector3(spot.x - eyes.x, 0.0, spot.z - eyes.z)
	if rad_to_deg(Vector3(gaze.x, 0.0, gaze.z).angle_to(offset)) > _perception.view_angle_deg * 0.5:
		return false
	for point: Marker3D in _player.sight_points:
		var target := spot + point.global_position - _player.global_position
		if root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, target, _perception.sight_blockers)).is_empty():
			return true
	return false


## Шесть укрытий: название, середина и места внутри. По две ниши в рукавах и по одной в боковых проходах Хоров.
func _niches() -> Array[Array]:
	var list: Array[Array] = []
	for arm: String in ["TranseptNorth", "TranseptSouth"]:
		for wall: String in ["WallWest", "WallEast"]:
			var node: Node3D = _act.get_node("Cathedral/%s/%s" % [arm, wall])
			var side := 1.0 if node.scene_file_path.ends_with("SideR.tscn") else -1.0
			list.append(["ниша %s/%s" % [arm, wall], node.to_global(Vector3(-1.6, 0.0, side * 2.35)),
				[-0.72, 0.0, 0.72].map(func(shift: float) -> Vector3: return node.to_global(Vector3(-1.82, 0.0, side * (2.35 + shift))))])
	for wall: String in ["WallN2", "WallS3"]:
		var node: Node3D = _act.get_node("Cathedral/ChoirAisles/" + wall)
		list.append(["ниша " + wall, node.to_global(Vector3(-1.2, 0.0, 0.0)), [-0.37, 0.0, 0.37].map(func(shift: float) -> Vector3: return node.to_global(Vector3(-1.32, 0.0, shift)))])
	return list


func _lever(index: int) -> Node3D:
	return _act.get_node("Cathedral/Chapels/Chapel_%d/Lever" % index)


func _open_quiet_act() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	_place_bellringer(FAR_POST, 0.0)
	await _wait(3.0)
	_hud.clear()


## Табличка и пять эпитафий: без света не читаются, при свете открывают карточку, мир не замирает.
func _check_reading() -> void:
	await _open_quiet_act()
	var panels: Array[Array] = [["Табличка", _act.get_node("Interactables/TowerPlaque"), Vector3(1.5, -1.57, 0.0), Vector3.ZERO, "E — прочесть надпись", PLAQUE]]
	for i: int in range(1, 6):
		panels.append(["Эпитафия %d" % i, _act.get_node("Cathedral/Chapels/Chapel_%d/Epitaph" % i), READER, Vector3(0.0, 1.1, 0.0), "E — прочесть эпитафию", EPITAPHS[i - 1]])
	var pictures: Dictionary[int, bool] = {hash((_act.get_node("Interactables/Chronicle").card.texture as Texture2D).get_image().get_data()): true}
	for panel: Array in panels:
		var item: Node3D = panel[1]
		var card: CanvasLayer = item.card
		_player.set_lantern_open(false)
		await _stand(item.to_global(panel[2]), item.to_global(panel[3]))
		var dark := _prompt()
		_tap("interact")
		await _frames(3)
		_check("%s: с закрытым фонарём не читается" % panel[0], dark == NEEDS_LIGHT and not card.is_open and not _player.is_reading, dark)
		_player.set_lantern_open(true)
		await _frames(3)
		var lit := _prompt()
		_tap("interact")
		await _wait(0.5)
		_check("%s: с открытым — карточка, мир идёт дальше" % panel[0], lit == panel[4] and card.is_open and _player.is_reading and not paused, lit)
		_check("%s: заголовок и текст, не больше 25 слов" % panel[0], tr(card.title) == panel[5][0] and tr(card.caption) == panel[5][1] and _words(tr(card.caption)) <= 25, "%d слов" % _words(tr(card.caption)))
		var plate: Control = card.get_node("%TitlePlate/Panel")
		_check("%s: плашка заголовка внутри рамки" % panel[0], plate.size.x <= 415.0, "%.0f px, кегль %d" % [plate.size.x, card._title_label.get_theme_font_size(&"font_size")])
		var picture: Image = card.texture.get_image()
		var is_unique := not pictures.has(hash(picture.get_data()))
		pictures[hash(picture.get_data())] = true
		_check("%s: своя картинка, серая L8 без сжатия" % panel[0], is_unique and picture.get_format() == Image.FORMAT_L8, "формат %d" % picture.get_format())
		_tap("interact")
		await _wait(0.4)
		_check("%s: E закрывает" % panel[0], not card.is_open and not _player.is_reading)
	# Звонарь обрывает чтение: вплотную всегда, до 6 м на виду, в погоне с любого места
	var epitaph: Node3D = panels[4][1]
	# Название, место Звонаря (капелла IV), погоня ли, закроется ли карточка
	for case: Array in [["погоня издалека", FAR_POST, true, true], ["5.2 м на виду", _in_chapel(4, Vector3(2.2, 0.0, 1.0)), false, true],
			["4.5 м за плечом арки", _in_chapel(4, Vector3(1.2, 0.0, -1.85)), false, false], ["7.5 м на виду", _in_chapel(4, Vector3(4.6, 0.0, 1.8)), false, false], ["2.5 м за стеной капеллы", _in_chapel(4, Vector3(-3.2, 0.0, -3.4)), false, true], ["далеко", FAR_POST, false, false]]:
		_place_bellringer(FAR_POST, 0.0)
		_bellringer._set_state(_ai_states["PATROL"])
		await _stand(epitaph.to_global(READER), epitaph.to_global(Vector3(0.0, 1.1, 0.0)))
		_tap("interact")
		await _wait(0.5)
		var was_open: bool = epitaph.card.is_open
		_place_bellringer(case[1], 0.0)
		if case[2]:
			_bellringer._set_state(_ai_states["CHASE"])
		await _frames(3)
		var gap := _bellringer.global_position.distance_to(_player.global_position)
		var is_seen: bool = _perception.has_line_of_sight()
		_check("Чтение и Звонарь: %s" % case[0], was_open and epitaph.card.is_open != case[3] and (is_seen or not case[0].contains("на виду")), "%.1f м, виден %s" % [gap, is_seen])
		epitaph.card.close()
	_bellringer._set_state(_ai_states["PATROL"])


## Удержание E живым игроком: рукоять, груз и цепь идут вместе, шум, фиксация, счётчик, мысль о порядке.
func _check_levers() -> void:
	await _open_quiet_act()
	var puzzle: Node3D = _act.get_node("ChapelPuzzle")
	var noises: Array[float] = []
	puzzle.noise_made.connect(func(_point: Vector3, radius: float) -> void: noises.append(radius))
	var first := true
	for i: int in range(1, 6):
		var lever := _lever(i)
		await _stand(_in_chapel(i, LEVER_STAND), _in_chapel(i, LEVER_GRIP))
		var prompt := _prompt()
		noises.clear()
		var weight_low: float = lever._weight.position.y
		# Отпустил раньше времени: рычаг возвращается
		_tap("interact")
		Input.action_press("interact")
		await _wait(0.9)
		var ring_shown: bool = _hud.hold_ring.visible
		Input.action_release("interact")
		await _wait(0.4)
		_check("Рычаг %d: подсказка, кольцо, отпустил — вернулся" % i, prompt == "E — опустить рычаг (Капелла %s)" % ["I", "II", "III", "IV", "V"][i - 1] and ring_shown and not lever.is_pulled and is_equal_approx(lever._weight.position.y, weight_low), prompt)
		if first:
			_check("Рычаг до чтения: мысль о порядке", tr(_hud.line_label.text).contains("Сначала нужно понять порядок.") and _hud.line_panel.visible, tr(_hud.line_label.text))
		else:
			_check("Рычаг %d: мысль не повторяется" % i, not _hud.line_panel.visible)
		_hud.clear()
		first = false
		noises.clear()
		_tap("interact")
		Input.action_press("interact")
		var time := await _until(func() -> bool: return lever.is_pulled, 3.0)
		Input.action_release("interact")
		await _frames(3)
		_check("Рычаг %d: 1.2 с, скрежет 7 м, лязг 23,5 м" % i, absf(time - 1.2) < 0.1 and noises.size() >= 3 and noises.slice(0, -1).all(func(radius: float) -> bool: return radius == 7.0) and noises[-1] == 23.5, "%.2f с, %s" % [time, noises])
		_check("Рычаг %d: груз и цепь поднялись, подсказка сменилась" % i, lever._weight.position.y > weight_low + 0.15 and is_equal_approx(lever._chain.position.y, lever._weight.position.y) and _prompt() == "Противовес опущен", _prompt())
		_check("Счётчик «Противовесы: 1 / 3»", _hud.seal_counter.visible and tr(_hud.seal_counter_label.text) == "Противовесы: 1 / 3", tr(_hud.seal_counter_label.text))
		await _wait(3.0)
		var is_held: bool = _hud.seal_counter.visible and _hud.seal_counter.modulate.a > 0.99
		await _wait(1.8)
		_check("Счётчик держится 3.5 с и гаснет", is_held and not _hud.seal_counter.visible)
		puzzle.reset_unfinished()
	# На паузе счётчик не тикает
	_lever(1).interact()
	await _wait(0.5)
	paused = true
	for i: int in 360:
		await physics_frame
	paused = false
	await _frames(2)
	_check("Счётчик переждал паузу", _hud.seal_counter.visible)
	puzzle.reset_unfinished()
	# Мысль о порядке молчит, только если прочитаны и табличка, и эпитафия. Карточку, закрытую погоней, игрок не прочёл
	_player.set_lantern_open(true)
	var plaque: Node3D = _act.get_node("Interactables/TowerPlaque")
	var epitaph: Node3D = _act.get_node("Cathedral/Chapels/Chapel_1/Epitaph")
	for step: Array in [["ничего", null, false, true], ["табличку, оборвала погоня", plaque, true, true], ["табличку", plaque, false, true], ["табличку и эпитафию", epitaph, false, false]]:
		if step[1] != null:
			step[1].interact()
			await _frames(3)
			if step[2]:
				_bellringer._set_state(_ai_states["CHASE"])
				await _frames(3)
				_bellringer._set_state(_ai_states["PATROL"])
			step[1].card.close()
			await _frames(2)
		_act._is_early_thought_shown = false
		_hud.clear()
		_lever(4).begin_hold()
		_lever(4).cancel_hold()
		_check("Прочитал %s: мысль о порядке %s" % [step[0], "звучит" if step[3] else "молчит"], _hud.line_panel.visible == step[3])
	_check("Погоня отмечает прочитанным только дочитанное", _act._is_plaque_read and _act._is_epitaph_read)


## Порядок: из 60 троек подходит одна. Неверная срывает цепи, верная снимает засов навсегда, смерть сбрасывает незаконченную.
func _check_series() -> void:
	await _open_quiet_act()
	var puzzle: Node3D = _act.get_node("ChapelPuzzle")
	var door: Node3D = _act.get_node("Interactables/TowerDoor")
	var right: Array[String] = []
	var tried := 0
	for a: int in range(1, 6):
		for b: int in range(1, 6):
			for c: int in range(1, 6):
				if a == b or b == c or a == c:
					continue
				for i: int in [a, b, c]:
					_lever(i).interact()
				tried += 1
				if puzzle.chapels_solved:
					right.append("%d-%d-%d" % [a, b, c])
				puzzle.chapels_solved = false
				puzzle.reset_unfinished()
	door.reset_door()
	_hud.clear()
	_check("Из 60 троек верна одна: IV → III → II", tried == 60 and right == ["4-3-2"], str(right))
	var noises: Array[float] = []
	puzzle.noise_made.connect(func(_point: Vector3, radius: float) -> void: noises.append(radius))
	var is_first := true
	for series: Array in [[1, 2, 3], [2, 3, 4], [3, 4, 2], [4, 3, 5]]:
		for i: int in series.slice(0, 2):
			_lever(i).interact()
			await _wait(1.0)
		var text: String = _hud.seal_counter_label.text
		var step: float = door._lift
		_lever(series[2]).interact()
		var is_silent: bool = not _hud.seal_counter.visible
		noises.clear()
		await _wait(0.7)
		_check("Тройка %s: счётчик 2 / 3, на третьем молчит, 0.8 с тишины" % [series], text == "Противовесы: 2 / 3" and is_silent and noises.is_empty() and step > 0.4 and _lever(series[2]).is_pulled, "%s, засов %.2f м" % [text, step])
		await _wait(0.2)
		_check("Тройка %s: срыв слышно на 45 м" % [series], noises == [45.0] and (_audio.find_child("ChapelLeversReset", true, false) as AudioStreamPlayer).playing, str(noises))
		_check("Тройка %s: мысль %s" % [series, "звучит" if is_first else "не повторяется"], (_hud.line_panel.visible and tr(_hud.line_label.text).contains("Цепи сорвались обратно. Не те имена — или не тот порядок.")) == is_first)
		await _wait(0.8)
		var raised: bool = [1, 2, 3, 4, 5].all(func(i: int) -> bool: return not _lever(i).is_pulled and is_zero_approx(_lever(i)._pull))
		_check("Тройка %s: рычаги вверху, засов на месте, цепи ещё ходят" % [series], raised and is_zero_approx(door._lift) and not _lever(1).can_hold() and not door.is_unlocked)
		await _wait(1.2)
		_check("Тройка %s: через 2.2 с после срыва ещё не поддаются" % [series], not _lever(1).can_hold())
		await _wait(1.0)
		_check("Тройка %s: рычаги снова поддаются" % [series], _lever(1).can_hold())
		_hud.clear()
		is_first = false
	# Смерть посреди серии и смерть в паузе перед срывом
	for count: int in [1, 2, 3]:
		for i: int in range(1, count + 1):
			_lever(i).interact()
		await _wait(0.5)
		_chapters.respawn()
		noises.clear()
		await _wait(1.2)
		_check("Смерть при %d / 3: серия сброшена, срыва нет" % count, noises.is_empty() and is_zero_approx(door._lift) and _lever(1).can_hold() and [1, 2, 3].all(func(i: int) -> bool: return not _lever(i).is_pulled))
		_bellringer.set_physics_process(false)
		_place_bellringer(FAR_POST, 0.0)
	# Звонарь поймал в тишине перед срывом: цепи не гремят поверх сцены смерти, мысль о неудаче не пропала
	_hud.clear()
	_act._is_failure_thought_shown = false
	for i: int in [1, 2, 3]:
		_lever(i).interact()
	await _wait(0.3)
	noises.clear()
	_act._on_player_caught()
	await _wait(6.0)
	_check("Пойман перед срывом: срыва нет, мысль не потрачена", _shell.state == 4 and noises.is_empty() and not _act._is_failure_thought_shown)
	_hud.retry_requested.emit()
	await _rest_after_respawn()
	# Пойман в тишине после верной тройки: о засове герой скажет после возрождения
	for i: int in [4, 3, 2]:
		_lever(i).interact()
	await _wait(0.3)
	_act._on_player_caught()
	await _wait(6.0)
	_hud.retry_requested.emit()
	await _wait(0.3)
	_check("Пойман сразу после верной тройки: мысль о засове после возрождения", door.is_unlocked and _hud.line_panel.is_visible_in_tree() and tr(_hud.line_label.text).contains("Засов на севере отошёл."))
	await _rest_after_respawn()
	_chapters.respawn()
	await _wait(0.3)
	_check("Второй раз мысль о засове не звучит", not _hud.line_panel.visible)
	await _rest_after_respawn()
	puzzle.chapels_solved = false
	puzzle.reset_unfinished()
	door.reset_door()
	door.is_unlocked = false
	door.reset_door()
	for i: int in [4, 3, 2]:
		_lever(i).interact()
		await _wait(0.6)
	await _wait(0.4)
	_check("Верная тройка: засов снят, мысль", puzzle.chapels_solved and door.is_unlocked and tr(_hud.line_label.text).contains("Засов на севере отошёл. Путь в колокольню открыт."), tr(_hud.line_label.text))
	await _wait(3.0)
	var bolt := door.get_node("Model/Bolt") as MeshInstance3D
	var weight := door.get_node("Model/Counterweight") as MeshInstance3D
	var bolt_box := bolt.global_transform * bolt.get_aabb()
	var weight_box := weight.global_transform * weight.get_aabb()
	_check("Засов ушёл вверх в пазах, груз почти у пола", bolt_box.position.y > 3.1 and bolt_box.end.y < 4.0 and weight_box.position.y > 0.05 and weight_box.position.y < 0.5, "брус %.2f–%.2f, груз от %.2f" % [bolt_box.position.y, bolt_box.end.y, weight_box.position.y])
	_check("Цепи держат брус и груз", absf(_chain_end(door.get_node("BoltChainL")) - bolt.position.y - 1.89) < 0.05 and absf(_chain_end(door.get_node("WeightChain")) - weight.position.y - 3.43) < 0.05)
	_chapters.respawn()
	await _frames(5)
	_check("Смерть после решения: рычаги внизу, засов снят", puzzle.chapels_solved and door.is_unlocked and is_equal_approx(door._lift, door.full_lift) and [4, 3, 2].all(func(i: int) -> bool: return _lever(i).is_pulled) and not _lever(1).can_hold())


func _rest_after_respawn() -> void:
	await _wait(1.0)
	_bellringer.set_physics_process(false)
	_place_bellringer(FAR_POST, 0.0)
	_shell.lightning.set_process(false)
	_hud.clear()


func _chain_end(chain: Path3D) -> float:
	return chain.position.y + chain.curve.get_point_position(1).y


## Кто слышит рычаги, и доходит ли Звонарь до каждого своим ходом от каждой точки обхода, откуда слышно.
func _check_hearing() -> void:
	await _open_quiet_act()
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	_player.global_position = AWAY
	physics_frame.connect(_track_inside)
	var pulled := 0
	var reset := 0
	var lost: Array[String] = []
	var walks := 0
	var slowest := 0.0
	var deaf := {"pull": {}, "reset": {}}
	for i: int in range(1, 6):
		var point: Vector3 = _lever(i).get_noise_point()
		for patrol: Marker3D in _bellringer.patrol_points:
			_place_bellringer(patrol.global_position, 0.0)
			_bellringer._set_state(_ai_states["PATROL"])
			_noises = 0
			_perception.hear_noise(point, _lever(i).lever_pull_noise_radius)
			var hears := _noises > 0
			pulled += int(hears)
			if not hears:
				deaf.pull[str(patrol.name)] = deaf.pull.get(str(patrol.name), 0) + 1
			_noises = 0
			_perception.hear_noise(point, _act.get_node("ChapelPuzzle").lever_reset_noise_radius)
			reset += int(_noises > 0)
			if _noises == 0:
				deaf.reset[str(patrol.name)] = deaf.reset.get(str(patrol.name), 0) + 1
			if not hears:
				continue
			_perception.reset()
			_check_quiet(_bellringer.ai_state == _ai_states["INVESTIGATE"], "рычаг %d, %s: не расследует" % [i, patrol.name], lost)
			_bellringer.set_physics_process(true)
			walks += 1
			var time := await _until(func() -> bool: return _flat(_bellringer.global_position, point) < 1.3, 30.0)
			slowest = maxf(slowest, time)
			_check_quiet(time < 30.0, "рычаг %d от %s: остановился в %.1f м" % [i, patrol.name, _flat(_bellringer.global_position, point)], lost)
			_bellringer.set_physics_process(false)
	print("  не слышат рычаг: %s" % deaf.pull)
	print("  не слышат срыв: %s" % deaf.reset)
	_check("Лязг слышно от %d из 75 пар «рычаг — точка обхода», срыв от %d" % [pulled, reset], pulled == 50 and reset == 75)
	_check("Звонарь доходит до каждого рычага", lost.is_empty() and walks == pulled, "%d раз, дольше всего %.1f с %s" % [walks, slowest, str(lost.slice(0, 4))])
	_report_inside("Дорога к рычагам")


func _check_quiet(ok: bool, text: String, list: Array[String]) -> void:
	if not ok:
		list.append(text)


## Портал: открыть, уйти в темноту, оказаться в Акте IV, рубеж в сохранении, главное меню.
func _check_finale() -> void:
	await _open_quiet_act()
	var door: Node3D = _act.get_node("Interactables/TowerDoor")
	for i: int in [4, 3, 2]:
		_lever(i).interact()
	await _wait(4.0)
	await _stand(Vector3(-12.4, 0.05, 0.0), door.global_position + Vector3(0.2, 1.5, 0.0))
	_check("Портал отперт: подсказка", _prompt() == "E — открыть врата колокольни", _prompt())
	_place_bellringer(Vector3(-10.0, 0.0, 0.0), 0.0)
	_tap("interact")
	await _frames(3)
	_check("Портал открывается: скрип и буря", door._is_opening and (_audio.find_child("StairDoorOpen", true, false) as AudioStreamPlayer).playing and (door.get_node("WindSfx") as AudioStreamPlayer3D).playing)
	_act._on_player_caught()
	# Игрок ещё может ходить: успел открыть табличку рядом
	_place_bellringer(FAR_POST, 0.0)
	_act.get_node("Interactables/TowerPlaque").interact()
	await _frames(2)
	_check("Табличка открылась, пока створки идут", _act.get_node("Interactables/TowerPlaque").card.is_open)
	_check("За порогом Звонарь не ловит", _shell.state != 4)
	_tap("pause_game")
	await _frames(3)
	_check("Esc за порогом паузу не ставит", not paused and not _shell.get_node("MenuLayer/PauseMenu").visible)
	await _until_loaded(func() -> bool: return is_instance_valid(_shell) and _shell.act_level != null and _shell.act_level != _act and _shell.state == 1)
	_check("За вратами — Акт IV, экрана конца акта нет", _chapters.current_act == 4 and _shell.act_level.name == "Act4_Belltower_Roof" and not _shell.get_node("MenuLayer/CreditsScreen").visible)
	await _wait(1.2)
	_check("Акт III выгружен, управление у игрока", not is_instance_valid(_act) and _shell.player.controls_enabled and not _shell._fade_rect.visible)
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	_check("Рубеж Акта IV записан", file.get_value("progress", "current_act", -1) == 4)
	_chapters.return_to_title()
	await _wait(0.5)
	_chapters._read_save()
	var resume: Button = current_scene.get_node("MenuLayer/InteractiveMenu/%ContinueButton")
	_check("Главное меню: «Продолжить (Акт IV)»", _chapters.saved_act == 4 and tr(resume.text) == "Продолжить (Акт IV)", tr(resume.text))


## Записи паломника в Акте III: запасная книжка у входа, автозапись восьми улик, чистые листы в новом акте, флаг в сохранении.
func _check_journal() -> void:
	await _open_act(2)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	_chapters.has_journal = true
	var journal: CanvasLayer = _shell.get_node("JournalOverlay")
	journal.record("О СУДЬЕ", "Текст")
	await _frames(2)
	_check("Индикатор горит перед уходом из Акта II", _hud.new_clue_indicator.is_visible_in_tree())
	journal.get_node("%Notes").insert_text_at_caret("Заметка Акта II")
	await _chapters.change_act(3)
	_find()
	_check("Переход в Акт III: листы чистые, записи паломника при игроке", _chapters.has_journal and journal.get_node("%Entries").get_child_count() == 0 and journal.get_node("%Notes").text == "" and not journal.get_node("%Notes").has_undo() and journal.get_node("%EmptyLabel").visible)
	_check("Переход в Акт III: индикатор погас", _chapters.has_journal and not journal.has_new_entry() and not _hud.new_clue_indicator.visible)
	_check("Записи паломника есть: запасной книжки у входа нет", not is_instance_valid(_act.journal_pickup))
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	_check("Записи паломника отмечены в сохранении", file.get_value("progress", "has_journal", false) == true)
	for has_key: bool in [true, false]:
		if not has_key:
			file.erase_section_key("progress", "has_journal")
			file.save(_chapters._save_path)
		_chapters.return_to_title()
		await _wait(0.5)
		_check("Главное меню: записей паломника нет", not _chapters.has_journal)
		_chapters._read_save()
		var old := current_scene.get_instance_id()
		_chapters.continue_game()
		await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
		_find()
		await _wait(1.2)
		_check("«Продолжить», %s" % ("записи паломника взяты" if has_key else "старое сохранение без ключа: книжка лежит у входа"), _chapters.has_journal == has_key and is_instance_valid(_act.journal_pickup) != has_key)
	_chapters.launch_debug(3, 0)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	await _wait(1.2)
	_check("F9 в Акт III: записи паломника выданы сразу", _chapters.has_journal and not is_instance_valid(_act.journal_pickup))
	_chapters.return_to_title()
	await _wait(0.5)

	await _open_quiet_act()
	journal = _shell.get_node("JournalOverlay")
	var pickup: Node3D = _act.journal_pickup
	_check("Записей паломника нет: книжка у входа в Средокрестие", not _chapters.has_journal and pickup != null and pickup.global_position.distance_to(_act.entry_point.global_position) < 4.0)
	await _stand(pickup.global_position + Vector3(0.0, 0.05, 1.2), pickup.global_position + Vector3.UP * 0.05)
	_check("Книжка в Акте III: «E — взять записи паломника»", _prompt() == "E — взять записи паломника", _prompt())
	_tap("interact")
	await _frames(3)
	_check("Книжка в Акте III: взята, плашка на экране", _chapters.has_journal and tr(_hud.item_label.text) == "Записи паломника [J]" and _hud.item_notice.visible)
	await _check_new_clue(journal)
	var expected: Array[Array] = []
	var chronicle: Node3D = _act.get_node("Interactables/Chronicle")
	var statue: Node3D = _act.get_node("Cathedral/Choir/StatuePlinth/Epitaph")
	for round_index: int in 2:
		for i: int in [1, 4, 5, 2, 3]:
			await _read_with(_act.get_node("Cathedral/Chapels/Chapel_%d/Epitaph" % i), READER, Vector3(0.0, 1.1, 0.0))
			if round_index == 0:
				expected.append(EPITAPHS[i - 1])
		await _read_with(_act.get_node("Interactables/TowerPlaque"), Vector3(1.5, -1.57, 0.0), Vector3.ZERO)
		await _read_with(chronicle, READER, Vector3(0.0, 1.1, 0.0))
		statue.interact()
		await _frames(2)
	expected.append(PLAQUE)
	expected.append(["ХРОНИКА ПОСЛЕДНЕЙ СЛУЖБЫ", CHRONICLE])
	expected.append(["НА ПОСТАМЕНТЕ СТАТУИ", EPITAPH])
	var entries: Array[Array] = []
	for entry: Node in journal.get_node("%Entries").get_children():
		entries.append([tr(entry.get_node("Title").text), tr(entry.get_node("Text").text)])
	_check("Записи Акта III: восемь улик в порядке нахождения, дословно, без дублей", entries == expected, "%d" % entries.size())
	_place_bellringer(FAR_POST, 0.0)
	_tap("journal")
	await _wait(0.5)
	var scroll: ScrollContainer = journal.get_node("%Scroll")
	var page: Control = journal.get_node("%Entries")
	_check("Записи паломника: длинный список прокручивается, шире страницы не становится", journal.is_open and page.size.y > scroll.size.y and page.size.x <= scroll.size.x, "%.0f из %.0f" % [page.size.y, scroll.size.y])
	# Отсчёт выхода Звонаря книжка не держит: иначе он ждал бы вечно
	_check("Книжка не считается чтением улики", not _act._is_busy_reading())
	_chapters.complete_act()
	await _frames(3)
	_check("Затемнение конца акта закрывает записи паломника", not journal.is_open and not _player.is_reading)
	await _wait(3.0)


## Настоящая табличка Конрада: пока её читают, индикатора нет, потом он горит до открытия книжки.
func _check_new_clue(journal: CanvasLayer) -> void:
	var mark: Control = _hud.new_clue_indicator
	var epitaph: Node3D = _act.get_node("Cathedral/Chapels/Chapel_1/Epitaph")
	_place_bellringer(FAR_POST, 0.0)
	_check("Индикатор: до первой улики его нет", not mark.visible)
	await _stand(epitaph.to_global(READER), epitaph.to_global(Vector3(0.0, 1.1, 0.0)))
	_tap("interact")
	await _wait(0.5)
	_check("Табличка Конрада открыта: улика вписана, индикатора под карточкой нет", epitaph.card.is_open and tr(epitaph.card.title).contains("КОНРАД") and journal.has_new_entry() and not mark.visible, tr(epitaph.card.title))
	_tap("interact")
	await _wait(0.4)
	_check("Табличка Конрада прочитана: индикатор горит", not epitaph.card.is_open and mark.is_visible_in_tree())
	_tap("journal")
	await _frames(3)
	_check("Книжку открыли: индикатор погас", journal.is_open and not mark.visible)
	_tap("journal")
	await _frames(3)
	_check("Книжку закрыли: индикатор не вернулся", not journal.is_open and not mark.visible)


func _read_with(item: Node3D, reader: Vector3, target: Vector3) -> void:
	await _stand(item.to_global(reader), item.to_global(target))
	_tap("interact")
	await _wait(0.5)
	_tap("interact")
	await _wait(0.4)


func _reader_spot(chapel: int) -> Vector3:
	return (_act.get_node("Cathedral/Chapels/Chapel_%d/Epitaph" % chapel) as Node3D).to_global(Vector3(READER.x, 0.0, READER.z))


func _in_chapel(index: int, point: Vector3) -> Vector3:
	return (_act.get_node("Cathedral/Chapels/Chapel_%d" % index) as Node3D).to_global(point)


## Капсула чуть тоньше тела: касание стены не считается, вход в неё — считается.
func _track_inside() -> void:
	if not is_instance_valid(_bellringer) or not _bellringer.is_physics_processing():
		return
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 2.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _bellringer.global_position + Vector3.UP * 1.4)
	query.collision_mask = 17
	query.exclude = [_bellringer.get_rid(), _player.get_rid()]
	if not _bellringer.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		if _inside_frames == 0:
			_inside_spot = _bellringer.global_position
		_inside_frames += 1


func _report_inside(title: String) -> void:
	physics_frame.disconnect(_track_inside)
	_check(title + ": сквозь камень и мебель не проходит", _inside_frames == 0, "" if _inside_frames == 0 else "%d кадров, впервые %s" % [_inside_frames, _inside_spot])
	_inside_frames = 0


func _chase(player_pos: Vector3, start: Vector3) -> float:
	_player.global_position = player_pos
	_place_bellringer(start, atan2(start.x - player_pos.x, start.z - player_pos.z))
	_bellringer.set_physics_process(true)
	_bellringer.last_known_pos = player_pos
	_bellringer._set_state(_ai_states["CHASE"])
	var time := 0.0
	while time < CHASE_LIMIT:
		# Погоня по памяти: иначе, потеряв игрока, он ушёл бы искать
		if _bellringer.ai_state != _ai_states["CHASE"] and _bellringer.ai_state != _ai_states["INVESTIGATE"]:
			break
		await physics_frame
		time += FRAME
		if _caught:
			_bellringer.set_physics_process(false)
			return time
	_bellringer.set_physics_process(false)
	return -1.0


## Звонарь смотрит на игрока, если не сказано, куда ещё.
func _flash(bellringer_spot: Vector3, player_spot: Vector3, look_at: Vector3 = Vector3.INF) -> bool:
	var target := player_spot if look_at == Vector3.INF else look_at
	_place_bellringer(bellringer_spot, atan2(bellringer_spot.x - target.x, bellringer_spot.z - target.z))
	_player.global_position = player_spot
	await physics_frame
	await physics_frame
	_perception.on_lightning_flash()
	return _perception.is_player_detected


func _place_bellringer(spot: Vector3, yaw: float) -> void:
	_caught = false
	_bellringer._caught_emitted = false
	_bellringer.global_position = spot
	_bellringer.rotation = Vector3(0.0, yaw, 0.0)
	_bellringer.velocity = Vector3.ZERO
	_bellringer._head_pivot.rotation = Vector3.ZERO
	_perception.reset()


func _around(angle_deg: float, distance: float) -> Vector3:
	var gaze: Vector3 = -_perception.global_basis.z
	gaze.y = 0.0
	var point: Vector3 = _perception.global_position + gaze.normalized().rotated(Vector3.UP, deg_to_rad(angle_deg)) * distance
	return Vector3(point.x, _bellringer.global_position.y, point.z)


## Точка кольца: угол от востока к северу, радиус от центра полукружия.
func _ring(degrees: float, radius: float) -> Vector3:
	return APSE + Vector3(-sin(deg_to_rad(degrees)), 0.0, -cos(deg_to_rad(degrees))) * radius


func _on_navmesh(map: RID, point: Vector3) -> Vector3:
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return Vector3(snapped.x, point.y, snapped.z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Высота опоры под точкой.
func _drop(point: Vector3) -> float:
	var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 5.0, 1))
	return hit.position.y if not hit.is_empty() else INF


func _gap_to_stone(point: Vector3) -> float:
	var nearest := INF
	for i: int in 24:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + direction * 3.0, 1))
		if not hit.is_empty():
			nearest = minf(nearest, point.distance_to(hit.position))
	return nearest


## Новая игра сразу с нужного акта.
func _open_act(act: int) -> void:
	_chapters.launch_standalone(act)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	while not _bellringer._is_navigation_ready():
		await physics_frame


func _find() -> void:
	_shell = current_scene
	_act = _shell.act_level
	_player = _shell.player
	_hud = _shell.hud
	_bellringer = _act.get_node("FacelessBellringer")
	_perception = _bellringer.perception
	_ai_states = _bellringer.get_script().get_script_constant_map()["AIState"]
	# Поимка не запускает сцену смерти: проверка только отмечает её
	for connection: Dictionary in _bellringer.player_caught.get_connections():
		_bellringer.player_caught.disconnect(connection.callable)
	_bellringer.player_caught.connect(func() -> void: _caught = true)
	_perception.noise_heard.connect(func(_point: Vector3, _radius: float) -> void: _noises += 1)
	_perception.glow_noticed.connect(func(_point: Vector3) -> void: _glows += 1)


func _prompt() -> String:
	return tr(_hud.prompt_label.text) if _hud.prompt_panel.is_visible_in_tree() else ""


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	await _frames(20)
	var to: Vector3 = target - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_player.head.rotation.x = _player._pitch
	await _frames(4)


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func _until(condition: Callable, limit: float) -> float:
	var time := 0.0
	while time < limit and not condition.call():
		await physics_frame
		time += FRAME
	return time


## Загрузка идёт в реальном времени, а кадры headless бегут быстрее: предел — LOAD_LIMIT_MS настоящих миллисекунд. Возвращает игровое время.
func _until_loaded(condition: Callable) -> float:
	var deadline := Time.get_ticks_msec() + LOAD_LIMIT_MS
	var time := 0.0
	while Time.get_ticks_msec() < deadline and not condition.call():
		await physics_frame
		time += FRAME
	return time


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, false).timeout


## Смещения лет написаны цифрами, и по самим текстам карточек выходит прежний ответ: IV → III → II.
func _check_numbers() -> void:
	var numbers := RegEx.create_from_string("\\d+")
	var found: Array[Array] = []
	for i: int in range(1, 6):
		var epitaph: Node = (load("res://scenes/clues/EpitaphChapel%d.tscn" % i) as PackedScene).instantiate()
		var caption: String = tr(epitaph.get_node("Card").caption)
		epitaph.free()
		_check("Эпитафия %d: числа цифрами" % i, NUMBER_WORDS.all(func(word: String) -> bool: return not caption.to_lower().contains(word)), caption)
		found.append(numbers.search_all(caption).map(func(number: RegExMatch) -> int: return number.get_string().to_int()))
	_check("Эпитафии: 1355 и 23, 13, 1374, 1369", found == [[1355, 23], [13], [1374], [], [1369]], str(found))
	var anselm: int = found[0][0] + found[0][1]
	var bartholomew: int = anselm - found[1][0]
	_check("Год к году: IV → III → II", bartholomew < found[2][0] and found[2][0] < anselm, "%d, %d, %d" % [bartholomew, found[2][0], anselm])
