extends SceneTree
## Автопроверка Акта V (фаза 6А): переход из Акта IV, сохранение и «Продолжить», панель отладки, проход двора и дороги, дренажная арка в трёх судьбах, брешь и завал ворот, соответствие двору Акта IV, погода и молнии, лёгкость геометрии, чистота цвета.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act5.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- save, -- dev, -- walk, -- arch, -- bounds, -- same, -- weather, -- build, -- palette в конце команды.
## Цвет кадра headless не рисует: часть palette нужна ещё раз с окном, той же командой без --headless.
## Аргумент запуска проверяется отдельно: -- arg --act=5

const FRAME: float = 1.0 / 60.0
const LOAD_LIMIT_MS: int = 40000
const TITLE: String = "АКТ V — ВЫЙТИ ЖИВЫМ"
const CONTINUE: String = "Продолжить (Акт V)"
const MODELS: String = "res://assets/models/"
## От башенки вокруг склепа к арке: середина тропы.
const TO_ARCH: Array[Vector3] = [Vector3(27.6, 0, -39.9), Vector3(28.7, 0, -35.4), Vector3(28.9, 0, -30.0), Vector3(29.8, 0, -25.0), Vector3(32.6, 0, -20.9), Vector3(37.2, 0, -18.9), Vector3(41.6, 0, -18.3), Vector3(45.4, 0, -19.7), Vector3(48.2, 0, -23.5), Vector3(50.8, 0, -29.0), Vector3(51.8, 0, -34.5), Vector3(53.4, 0, -39.0), Vector3(55.0, 0, -41.0)]
const TO_GATE: Array[Vector3] = [Vector3(27.6, 0, -39.9), Vector3(28.7, 0, -35.4), Vector3(28.9, 0, -30.0), Vector3(29.8, 0, -25.0), Vector3(32.6, 0, -20.9), Vector3(31.8, 0, -13.5), Vector3(33.6, 0, -6.8), Vector3(35.6, 0, -4.0)]
const TO_BREACH: Array[Vector3] = [Vector3(33.6, 0, -6.8), Vector3(40.4, 0, -5.4), Vector3(48.0, 0, -4.4), Vector3(54.9, 0, -5.6)]
## Сквозь арку на дорогу и по ней до места последнего взгляда.
const TO_PANORAMA: Array[Vector3] = [Vector3(58.3, 0, -41.0), Vector3(62.3, 0, -37.6), Vector3(62.7, 0, -22.0), Vector3(62.9, 0, -10.0), Vector3(64.1, 0, 2.0), Vector3(66.4, 0, 15.0), Vector3(68.2, 0, 27.5), Vector3(68.7, 0, 38.0), Vector3(66.9, 0, 45.5)]
## Куда упирается игрок: точка и направление. За край зоны он выйти не должен.
const PUSHES: Array[Array] = [
	["завал ворот", Vector3(37.2, 0, -4.0), Vector3(0, 0, 1)], ["завал сбоку", Vector3(33.4, 0, -1.0), Vector3(0.6, 0, 1)], ["завал с юга", Vector3(43.6, 0, 1.0), Vector3(-1, 0, 0.7)], ["брешь", Vector3(54.7, 0, -5.6), Vector3(1, 0, 0)],
	["угол ограды", Vector3(55.3, 0, 3.2), Vector3(1, 0, 1)], ["изгородь", Vector3(46.3, 0, -40.0), Vector3(1, 0, 0)], ["за склепом", Vector3(45.3, 0, -35.6), Vector3(1, 0, 0.1)], ["за сторожкой", Vector3(55.3, 0, -44.6), Vector3(0, 0, -1)],
	["восточная ограда", Vector3(33.0, 0, -59.0), Vector3(0.2, 0, -1)], ["между башней и оградой", Vector3(30.0, 0, 2.6), Vector3(-0.2, 0, 1)],
	["дорога на запад", Vector3(66.7, 0, 46.0), Vector3(-0.05, 0, 1)], ["дорога на восток", Vector3(65.1, 0, -50.0), Vector3(0.3, 0, -1)], ["пустошь", Vector3(67.7, 0, 6.0), Vector3(1, 0, 0)], ["пустошь на востоке", Vector3(66.7, 0, -30.0), Vector3(1, 0, -0.3)], ["обочина у фасада", Vector3(58.7, 0, 46.0), Vector3(-0.8, 0, 1)],
]
const PALETTE_VIEWS: Array[Array] = [
	["у башенки", Vector3(26.0, 0.5, -39.9), Vector3(36.0, 1.0, -32.0)], ["пролом в парапете", Vector3(32.0, 0, -24.0), Vector3(18.0, 19.0, -34.0)], ["ворота", Vector3(36.2, 0, -4.4), Vector3(37.2, 2.4, 5.0)],
	["арка", Vector3(52.9, 0, -40.0), Vector3(56.2, 0.9, -41.1)], ["брешь", Vector3(51.2, 0, -6.5), Vector3(56.7, 1.2, -5.4)], ["панорама", Vector3(66.9, 0, 45.5), Vector3(19.0, 14.5, -1.0)],
]

var _failed: int = 0
var _total: int = 0
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _hud: Node
var _chapters: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	var parts := OS.get_cmdline_user_args()
	var steps: Dictionary[String, Callable] = {
		"save": _check_save, "dev": _check_dev_panel, "walk": _check_walk, "arch": _check_arch, "bounds": _check_bounds, "same": _check_same_yard, "weather": _check_weather, "build": _check_build, "palette": _check_palette,
	}
	if "arg" in parts:
		_check("Аргумент --act=5: отладочный запуск с записями паломника", _chapters._direct_act == 5 and _chapters.is_debug_launch and _chapters.has_journal)
	for part: String in steps:
		if parts.is_empty() or part in parts:
			await steps[part].call()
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


func _saved(key: String) -> Variant:
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	return file.get_value("progress", key, null)


## Настоящий уход через дверь башенки, запись на диск, титр, «Продолжить (Акт V)» и сохранение прежней фазы.
func _check_save() -> void:
	_check("Автотест не трогает сохранение игрока", _chapters._save_path != _chapters.SAVE_PATH and _chapters._save_path.contains("test"))
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	await _open_act(4)
	_chapters.novice_fate = 1
	_chapters.has_journal = true
	_chapters.player_wounded = true
	_chapters.bellringer_defeated = true
	_chapters.red_accent_intensity = 1.0
	var descent: Node = _act.get_node("Interactables/Descent")
	_act._on_descent()
	_check("Дверь башенки: переход начался, второй раз не нажать", _chapters.is_changing_act and descent.is_done)
	await _until_loaded(func() -> bool: return _chapters.current_act == 5 and not _chapters.is_changing_act)
	_find()
	_check("Переход: Акт V, Акт IV выгружен, экрана конца акта нет", _act.name == "Act5_Courtyard_Dawn" and _shell.find_children("Act4*", "", true, false).is_empty() and not _shell.get_node("MenuLayer/ActEndScreen").visible)
	_check("Переход: рана, поверженный Звонарь, алый, судьба, записи", _chapters.player_wounded and _chapters.bellringer_defeated and _chapters.red_accent_intensity == 1.0 and _chapters.novice_fate == 1 and _chapters.has_journal)
	_check("Рассвет ещё не начался", _chapters.dawn_tint_intensity == 0.0 and _act.get_node("StormSky").cloud_clearing == 0.0)
	_check("Сохранено: акт 5, completed_act 4, судьба, записи", _saved("current_act") == 5 and _saved("completed_act") == 4 and _saved("novice_fate") == 1 and _saved("has_journal") == true)
	_check("Игрок на площадке у закрытой двери, лицом во двор", _player.global_position.distance_to(_act.entry_point.global_position) < 0.6 and -_player.global_basis.z.x > 0.95, str(_player.global_position))
	_check("Камера видит холмы за собором", _player.camera.far == _act.camera_far)
	var titles: Array[String] = []
	var time := await _until(func() -> bool:
		for label: Label in _hud.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text == TITLE:
				titles.append(label.text)
		return not titles.is_empty(), 8.0)
	_check("Титр акта — уже во дворе", not titles.is_empty(), "через %.1f с" % time)
	for source: String in ["действительное сохранение", "сохранение фазы 5В: Акт IV пройден, Акта V ещё не было"]:
		if source.begins_with("сохранение"):
			var file := ConfigFile.new()
			for pair: Array in [["current_act", 4], ["completed_act", 4], ["novice_fate", 1], ["has_journal", true]]:
				file.set_value("progress", pair[0], pair[1])
			file.save(_chapters._save_path)
		_chapters.return_to_title()
		await _wait(0.5)
		_chapters._read_save()
		_shell = current_scene
		var button: Button = _shell.get_node("MenuLayer/InteractiveMenu/%ContinueButton")
		_shell._main_menu.open(_chapters.saved_act)
		_check("Меню, %s: «%s»" % [source, CONTINUE], button.visible and button.text == CONTINUE, button.text)
		var old := _shell.get_instance_id()
		button.pressed.emit()
		await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
		await _wait(1.0)
		_find()
		_check("«Продолжить»: двор, рана, алый, судьба, записи", _chapters.current_act == 5 and _player.controls_enabled and _chapters.player_wounded and _chapters.bellringer_defeated and _chapters.red_accent_intensity == 1.0 and _chapters.novice_fate == 1 and _chapters.has_journal and _act._arch_open.visible)
	_check("Файл игрока не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)


func _check_dev_panel() -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "current_act", 2)
	file.save(_chapters._save_path)
	_chapters._read_save()
	var save := FileAccess.get_file_as_bytes(_chapters._save_path)
	_chapters.return_to_title()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 0)
	await _frames(3)
	for fate: int in [1, 2, 0]:
		_press_f9()
		await _frames(2)
		var panel: CanvasLayer = current_scene.get_node("DevPanel")
		var button: Button = panel._act_buttons[4]
		if fate == 1:
			_check("Панель F9: кнопка «Акт V (Двор)»", panel.visible and button.text == "Акт V (Двор)" and button.is_visible_in_tree(), button.text)
			_check("Панель помещается в экран", panel.get_node("Center/Panel").get_global_rect().end.y <= root.get_visible_rect().size.y, str(panel.get_node("Center/Panel").get_global_rect()))
		else:
			_check("F9 в Акте V: выбрана его кнопка", root.gui_get_focus_owner() == button)
		(panel._fate_buttons[fate] as Button).button_pressed = true
		var old := current_scene.get_instance_id()
		button.pressed.emit()
		await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
		await _wait(1.2)
		_find()
		_check("Из панели, судьба %d: двор, рана, алый, записи" % fate, _chapters.current_act == 5 and _chapters.novice_fate == fate and _chapters.is_debug_launch and _chapters.player_wounded and _chapters.red_accent_intensity == 1.0 and _chapters.has_journal and not paused)
		_check("Из панели, судьба %d: арка %s" % [fate, "открыта" if fate == 1 else "под замком"], _act._arch_open.visible == (fate == 1) and _act._arch_locked.visible == (fate != 1) and _act._arch_lock_shape.disabled == (fate == 1))
		_check("Из панели, судьба %d: сохранение не тронуто" % fate, FileAccess.get_file_as_bytes(_chapters._save_path) == save)
	_chapters.return_to_title()
	await _wait(0.5)


## Раненый идёт шагом: к арке и сквозь неё на дорогу, к воротам, к бреши. Капли крови появляются по дороге.
func _check_walk() -> void:
	await _open_act(5, 1)
	var drops: Array = _act.get_node("BloodTrail").get_children()
	_check("Кровь ещё не видна", drops.filter(func(drop: Node3D) -> bool: return drop.visible).size() <= 1)
	var time := await _walk(TO_ARCH, 90.0)
	_check("От башенки до дренажной арки", time >= 0.0, "%.0f с, %s" % [time, _player.global_position.snappedf(0.1)])
	_check("Капли крови легли по тропе", drops.all(func(drop: Node3D) -> bool: return drop.visible), "%d из %d" % [drops.filter(func(drop: Node3D) -> bool: return drop.visible).size(), drops.size()])
	var lowest := {"eyes": INF, "gap": INF}
	var watch := func() -> void:
		var eyes: Vector3 = _player.camera.global_position
		if absf(eyes.x - 56.55) < 0.6:
			lowest.eyes = minf(lowest.eyes, eyes.y)
	physics_frame.connect(watch)
	time = await _walk(TO_PANORAMA, 90.0)
	physics_frame.disconnect(watch)
	_check("Сквозь арку на дорогу и до DawnPanoramaSpot", time >= 0.0, "%.0f с, %s" % [time, _player.global_position.snappedf(0.1)])
	_check("Под сводом голова опущена: он на высоте 1.71 м", lowest.eyes < 1.45, "глаза на %.2f м" % lowest.eyes)
	_check("За аркой голова снова поднята", absf(_player.head.position.y - 1.58) < 0.01, "%.2f" % _player.head.position.y)
	var spot: Marker3D = _act.get_node("Road/DawnPanoramaSpot")
	_check("DawnPanoramaSpot — там, куда дошёл игрок", _flat(spot.global_position, _player.global_position) < 0.5)
	_player.place_at(_act.entry_point.global_transform)
	time = await _walk(TO_GATE, 90.0)
	_check("От башенки до завала главных ворот", time >= 0.0, "%.0f с" % time)
	time = await _walk(TO_BREACH, 40.0)
	_check("От ворот до бреши", time >= 0.0, "%.0f с" % time)


func _check_arch() -> void:
	for fate: int in [1, 2, 0]:
		await _open_act(5, fate)
		_player.global_position = Vector3(54.1, 0.1, -41.0)
		await _push(Vector3.RIGHT, 3.0)
		if fate == 1:
			_check("Спасён: проём свободен и на бегу", _player.global_position.x > 57.7, str(_player.global_position.snappedf(0.1)))
			_check("Спасён: отжатая решётка снаружи, места фонарика и записки на месте", _act.get_node("Yard/DrainageArch/StateSaved/GrillePried").global_position.x > 57.1 and _act.has_node("Yard/DrainageArch/NoviceLanternSpot") and _act.has_node("Yard/DrainageArch/NoviceNoteSpot"))
		else:
			_check("Судьба %d: решётка под замком не пускает" % fate, _player.global_position.x < 55.9, str(_player.global_position.snappedf(0.1)))
			_check("Судьба %d: отжатой решётки не видно" % fate, not _act.get_node("Yard/DrainageArch/StateSaved/GrillePried").is_visible_in_tree())


## Игрок упирается во все края: через завал, брешь и терновник в 6А не пройти, с земли не упасть.
func _check_bounds() -> void:
	await _open_act(5, 2)
	for push: Array in PUSHES:
		var from: Vector3 = push[1]
		_player.global_position = from + Vector3.UP * 0.25
		_player.velocity = Vector3.ZERO
		await _frames(6)
		for turn: float in [0.0, 0.7, -0.7]:
			await _push((push[2] as Vector3).rotated(Vector3.UP, turn), 2.6)
		var at := _player.global_position
		var is_inside_yard := at.x < 56.1 and at.x > 23.3 and at.z < 4.0 and at.z > -61.9
		var is_on_road := at.x > 57.0 and at.x < 77.3 and at.z > -58.0 and at.z < 53.4
		_check("Край: %s" % push[0], at.y > -0.4 and at.y < 1.9 and (is_inside_yard if from.x < 56.1 else is_on_road), str(at.snappedf(0.1)))


## Двор тот же, что виден с крыши Акта IV: узлы и надгробия стоят на тех же местах.
func _check_same_yard() -> void:
	var before: Node3D = (load("res://scenes/acts/Act4_Belltower_Roof.tscn") as PackedScene).instantiate()
	var after: Node3D = (load("res://scenes/acts/Act5_Courtyard_Dawn.tscn") as PackedScene).instantiate()
	var wrong: Array[String] = []
	var compared := 0
	for old: Node3D in before.get_node("Roof").find_children("*", "Node3D", true, false):
		var path := String(before.get_node("Roof").get_path_to(old))
		if not old.scene_file_path.begins_with(MODELS) and not old.scene_file_path.begins_with("res://scenes/architecture"):
			continue
		var copy := after.get_node_or_null("Cathedral/Roof/" + path) as Node3D
		if copy == null:
			continue
		compared += 1
		if not _place(old, before).is_equal_approx(_place(copy, after)):
			wrong.append(path)
	_check("Верх собора стоит точно как в Акте IV", compared >= 35 and wrong.is_empty(), "%d узлов, сдвинуты: %s" % [compared, wrong])
	var arch := _place(after.get_node("Yard/DrainageArch"), after).origin
	_check("Порог арки там же", arch.is_equal_approx(_place(before.get_node("Roof/Courtyard"), before).origin), str(arch))
	var turret := _place(before.get_node("Roof/StairTurret"), before).origin
	_check("Дверь — у подножия той же башенки", _flat(after.get_node("SpawnPoints/EntryPoint").position, turret) < 10.0 and absf(after.get_node("SpawnPoints/EntryPoint").position.z - turret.z) < 1.0)
	_check("Пролом парапета — над двором", _place(after.get_node("Cathedral/Roof/Nave/Bay5"), after).origin.is_equal_approx(_place(before.get_node("Roof/Nave/Bay5"), before).origin))
	before.free()
	after.free()


func _check_weather() -> void:
	await _open_act(5, 1)
	var rain: AudioStreamPlayer = _act.get_node("Atmosphere/StormRain")
	await _wait(2.5)
	_check("Морось звучит на шине Rain", rain.playing and rain.bus == &"Rain" and is_equal_approx(rain.volume_db, _act.rain_volume_db), "%.0f дБ" % rain.volume_db)
	_player.set_lantern_open(false)
	await _wait(0.5)
	_check("От фонаря морось не зависит", is_equal_approx(rain.volume_db, _act.rain_volume_db) and rain.playing)
	_player.set_lantern_open(true)
	_check("Дождь рисуется", _act.get_node("Atmosphere/Rain").visible and _act.get_node("Atmosphere/Rain/Drops").emitting)
	_check("Молнии раз в 12–20 с", _shell.lightning._interval == Vector2(12.0, 20.0), str(_shell.lightning._interval))
	var strikes: Array[float] = []
	var clock := {"time": 0.0}
	var tick := func() -> void: clock.time += FRAME
	var note := func() -> void: strikes.append(clock.time)
	physics_frame.connect(tick)
	_shell.lightning.flashed.connect(note)
	_shell.lightning.strike()
	await _until(func() -> bool: return strikes.size() == 1, 2.0)
	_check("Гром далёкий: позже вспышки на 2–4 с", _get_thunder_fault().is_empty(), _get_thunder_fault())
	await _until(func() -> bool: return strikes.size() >= 4, 70.0)
	physics_frame.disconnect(tick)
	var gaps: Array = range(1, strikes.size()).map(func(i: int) -> float: return snappedf(strikes[i] - strikes[i - 1], 0.1))
	_check("Паузы между вспышками", gaps.size() == 3 and gaps.min() > 11.5 and gaps.max() < 21.0, str(gaps))
	var sky: WorldEnvironment = _act.get_node("StormSky")
	var paint: ShaderMaterial = sky.environment.sky.sky_material
	sky.cloud_clearing = 0.6
	_check("Крючок рассвета: cloud_clearing доходит до неба", is_equal_approx(paint.get_shader_parameter(&"clearing"), 0.6))
	sky.cloud_clearing = 0.0
	_check("Врагов в акте нет", _act.find_children("*", "CharacterBody3D", true, false).is_empty())


## Пусто, если задержка в пределах; иначе — что не так.
func _get_thunder_fault() -> String:
	var delay: Vector2 = _act.thunder_delay
	return "" if delay.x >= 2.0 and delay.y <= 4.5 and not root.get_node("AudioManager").thunder.playing else "задержка %s, гремит %s" % [delay, root.get_node("AudioManager").thunder.playing]


## Стандарт GT 1030: тени только у крупного, повторы — MultiMesh, LOD, окклюдеры. Лампы без цвета и без теней.
func _check_build() -> void:
	await _open_act(5, 1)
	var decor: Array[String] = []
	for part: String in ["Yard/Cemetery", "Yard/Plants", "Yard/IronFence", "Yard/Breach", "Yard/MainGates/Rubble", "Yard/MainGates/Leaves", "Yard/DrainageArch", "Road", "Horizon", "Cathedral/Roof/SouthTower", "Cathedral/Roof/Crossing/Spire"]:
		for item: GeometryInstance3D in _act.get_node(part).find_children("*", "GeometryInstance3D", true, false):
			var path := String(_act.get_path_to(item))
			if item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not (path.contains("SouthTower") and item.name == "Stone"):
				decor.append(path)
	_check("Мелкий декор и дальний силуэт теней не отбрасывают", decor.is_empty(), str(decor))
	var counts: Dictionary[String, int] = {}
	for multi: MultiMeshInstance3D in _act.find_children("*", "MultiMeshInstance3D", true, false):
		counts[String(multi.name)] = multi.multimesh.instance_count
	_check("Повторы — MultiMesh: ограда, могилы, деревья, трава", counts.size() == 16 and counts.values().min() > 0, str(counts))
	var no_lod: Array[String] = []
	for file: String in DirAccess.get_files_at(MODELS):
		if file.begins_with("act5_") and file.ends_with(".import"):
			var settings := ConfigFile.new()
			settings.load(MODELS + file)
			if settings.get_value("params", "meshes/generate_lods") != true:
				no_lod.append(file)
	_check("LOD у всех моделей act5_*", no_lod.is_empty(), str(no_lod))
	# Godot не всегда пересохраняет .res при новой сборке .glb: тогда в сцене стоит старая сетка. Лечится удалением .res и повторным импортом
	var stale: Array[String] = []
	for multi: MultiMeshInstance3D in _act.find_children("*", "MultiMeshInstance3D", true, false):
		var file := multi.multimesh.mesh.resource_path
		var model: Node = (load(file.get_basename() + ".glb") as PackedScene).instantiate()
		var source := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		if source.mesh.get_faces() != multi.multimesh.mesh.get_faces():
			stale.append(file)
		model.free()
	_check("Сетки MultiMesh совпадают со своими .glb", stale.is_empty(), str(stale))
	var occluders: Array = _act.find_children("*", "OccluderInstance3D", true, false).map(func(item: Node) -> String: return String(_act.get_path_to(item)))
	_check("Окклюдеры: собор, склеп, ограда", occluders.size() >= 7 and occluders.any(func(path: String) -> bool: return path.contains("Crypt")) and occluders.any(func(path: String) -> bool: return path.contains("SouthFence")), str(occluders))
	var wrong: Array[String] = []
	for lamp: Light3D in _act.find_children("*", "Light3D", true, false):
		if lamp.light_color != Color.WHITE or lamp.shadow_enabled:
			wrong.append(String(lamp.name))
	_check("Лампы белые и без теней", wrong.is_empty(), str(wrong))
	var missing: Array[String] = []
	for path: String in ["Yard/MainGates/GateThoughtSpot", "Yard/Breach/SlabPlaceSpot", "Yard/Breach/ClimbFromSpot", "Yard/Breach/ClimbOverSpot", "Yard/DrainageArch/NoviceLanternSpot", "Yard/DrainageArch/NoviceNoteSpot", "Road/DawnPanoramaSpot", "Road/RoadEndSpot"]:
		if not _act.get_node_or_null(path) is Marker3D:
			missing.append(path)
	_check("Маркеры для 6Б и 6В на месте", missing.is_empty(), str(missing))
	var gate: Vector3 = _act.get_node("Yard/MainGates").global_position
	_check("Главные ворота — в западной внешней ограде, а не у портала собора", gate.z > 0.0 and gate.x > 30.0 and gate.distance_to(_act.get_node("Cathedral/West/WestFront").global_position) > 20.0, str(gate))


func _check_palette() -> void:
	if DisplayServer.get_name() == "headless":
		print("ПРОПУСК  Цвет кадра: headless не рисует, нужен запуск с окном")
		return
	for fate: int in [1, 2]:
		await _open_act(5, fate)
		await _wait(5.0)
		_hud.clear()
		_shell.lightning.set_process(false)
		for view: Array in PALETTE_VIEWS:
			for is_flash: bool in [false, true]:
				await _stand(view[1], view[2])
				for i: int in 4:
					_shell.lightning.intensity_changed.emit(1.0 if is_flash else 0.0)
					await process_frame
				await RenderingServer.frame_post_draw
				var count := _count_colours(root.get_texture().get_image())
				_shell.lightning.intensity_changed.emit(0.0)
				_check("Судьба %d, %s, %s: чужого цвета нет" % [fate, view[0], "вспышка" if is_flash else "фонарь"], count.y == 0, "алых %d, чужих %d" % [count.x, count.y])
		for drop: Node3D in _act.get_node("BloodTrail").get_children():
			drop.show()
		await _stand(Vector3(28.7, 0, -36.6), Vector3(28.9, 0, -33.4))
		await RenderingServer.frame_post_draw
		var blood := _count_colours(root.get_texture().get_image())
		_check("Судьба %d: кровь на тропе алая" % fate, blood.x > 50 and blood.y == 0, "алых %d, чужих %d" % [blood.x, blood.y])


## x — алых точек, y — точек любого другого цвета.
func _count_colours(image: Image) -> Vector2i:
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	var count := Vector2i.ZERO
	for i: int in range(0, data.size(), 3):
		var r := data[i]
		var g := data[i + 1]
		var b := data[i + 2]
		if r == g and g == b:
			continue
		if r > g and r > b and absi(g - b) <= 3:
			count.x += 1
		else:
			count.y += 1
	return count


## Место узла относительно корня сцены, которая не в дереве.
func _place(node: Node3D, scene: Node3D) -> Transform3D:
	var place := Transform3D.IDENTITY
	var at: Node = node
	while at != scene:
		if at is Node3D:
			place = (at as Node3D).transform * place
		at = at.get_parent()
	return place


func _open_act(act: int, fate: int = 0) -> void:
	_chapters.launch_standalone(act)
	_chapters.novice_fate = fate
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()


func _find() -> void:
	_shell = current_scene
	_act = _shell.act_level
	_player = _shell.player
	_hud = _shell.hud


func _press_f9() -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F9
		event.keycode = KEY_F9
		event.pressed = is_pressed
		Input.parse_input_event(event)


## Игрок идёт обычным шагом через точки. Возвращает время; меньше нуля — застрял.
func _walk(points: Array[Vector3], limit: float) -> float:
	var time := 0.0
	Input.action_press("move_forward")
	for point: Vector3 in points:
		while _flat(_player.global_position, point) > 0.3 and time < limit:
			var to := point - _player.global_position
			_player.rotation.y = atan2(-to.x, -to.z)
			await physics_frame
			time += FRAME
	Input.action_release("move_forward")
	await _frames(12)
	return time if time < limit else -1.0


func _push(direction: Vector3, seconds: float) -> void:
	_player.rotation.y = atan2(-direction.x, -direction.z)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(seconds)
	Input.action_release("sprint")
	Input.action_release("move_forward")


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	await _frames(20)
	var to: Vector3 = target - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_player.head.rotation.x = _player._pitch
	await _frames(4)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _until(condition: Callable, limit: float) -> float:
	var time := 0.0
	while time < limit and not condition.call():
		await physics_frame
		time += FRAME
	return time


## Загрузка идёт в реальном времени, а кадры headless бегут быстрее: предел — LOAD_LIMIT_MS настоящих миллисекунд.
func _until_loaded(condition: Callable) -> void:
	var deadline := Time.get_ticks_msec() + LOAD_LIMIT_MS
	while Time.get_ticks_msec() < deadline and not condition.call():
		await physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, false).timeout
