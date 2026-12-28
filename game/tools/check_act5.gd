extends SceneTree
## Автопроверка Акта V (фазы 6А, 6Б и 6В): переход из Акта IV, сохранение и «Продолжить», панель отладки, проход двора и дороги, дренажная арка в трёх судьбах, брешь и завал ворот, соответствие двору Акта IV, рана и след крови, обе ветки до DawnPanoramaSpot, рана от звонницы до двора, подход к порталу, сторожка и лом, дорога к рассвету без обхода и обе концовки до меню, рассвет, титры и «Живи.», погода и молнии, лёгкость геометрии, чистота цвета.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act5.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- save, -- dev, -- walk, -- limp, -- saved, -- abandoned, -- arch, -- bounds, -- same, -- weather, -- build, -- wound, -- portal, -- lodge, -- pry, -- trigger, -- ending, -- finale, -- palette, -- dawn в конце команды.
## Цвет кадра headless не рисует: части palette и dawn нужны ещё раз с окном, той же командой без --headless.
## Аргумент запуска проверяется отдельно: -- arg --act=5

const FRAME: float = 1.0 / 60.0
const LOAD_LIMIT_MS: int = 40000
const TITLE: String = "АКТ V — ВЫЙТИ ЖИВЫМ"
const CONTINUE: String = "Продолжить (Акт V)"
const MODELS: String = "res://assets/models/"
## От башенки вокруг склепа к арке: середина тропы.
const TO_ARCH: Array[Vector3] = [Vector3(27.6, 0, -39.9), Vector3(28.7, 0, -35.4), Vector3(28.9, 0, -30.0), Vector3(29.8, 0, -25.0), Vector3(32.6, 0, -20.9), Vector3(37.2, 0, -18.9), Vector3(41.6, 0, -18.3), Vector3(45.4, 0, -19.7), Vector3(48.2, 0, -23.5), Vector3(50.8, 0, -29.0), Vector3(51.8, 0, -34.5), Vector3(53.4, 0, -39.0), Vector3(55.0, 0, -41.0)]
const TO_GATE: Array[Vector3] = [Vector3(27.6, 0, -39.9), Vector3(28.7, 0, -35.4), Vector3(28.9, 0, -30.0), Vector3(29.8, 0, -25.0), Vector3(32.6, 0, -20.9), Vector3(31.8, 0, -13.5), Vector3(33.6, 0, -6.8), Vector3(35.6, 0, -4.0)]
const TO_BREACH: Array[Vector3] = [Vector3(33.6, 0, -6.8), Vector3(39.4, 0, -2.6), Vector3(44.6, 0, -1.0), Vector3(49.2, 0, -1.2), Vector3(52.6, 0, -3.0), Vector3(54.4, 0, -5.6)]
## Та же тропа дальше вдоль ограды: от бреши мимо плиты к арке.
const BREACH_TO_ARCH: Array[Vector3] = [Vector3(54.9, 0, -9.4), Vector3(55.0, 0, -13.0), Vector3(54.9, 0, -17.0), Vector3(54.6, 0, -20.6), Vector3(52.8, 0, -23.4), Vector3(51.4, 0, -26.0), Vector3(50.8, 0, -29.0), Vector3(51.8, 0, -34.5), Vector3(53.4, 0, -39.0), Vector3(55.0, 0, -41.0)]
## Сквозь арку на дорогу и по ней почти до зоны финала. Дальше — _walk_into_dawn: в зоне управление забирает сцена.
const TO_PANORAMA: Array[Vector3] = [Vector3(58.3, 0, -41.0), Vector3(62.3, 0, -37.6), Vector3(62.7, 0, -22.0)]
## Вся дорога от арки до пригорка, пока финал выключен.
const WHOLE_ROAD: Array[Vector3] = [Vector3(58.3, 0, -41.0), Vector3(62.3, 0, -37.6), Vector3(62.7, 0, -22.0), Vector3(62.9, 0, -10.0), Vector3(64.1, 0, 2.0), Vector3(66.0, 0, 14.0), Vector3(66.6, 0, 28.5)]
## Начало зоны финала по Z: от арки и от бреши.
const DAWN_EDGE: Dictionary[int, float] = {1: -13.0, 2: 7.0}
## Где герой оказывается за оградой: после перелаза и за аркой.
const OUTSIDE: Dictionary[int, Vector3] = {1: Vector3(58.6, 0.1, -41.0), 2: Vector3(58.2, 0.1, -5.4)}
const GATE_THOUGHT: String = "Ноги не держат. Но стоять на коленях больше нельзя."
const FAREWELL: String = "Он всё-таки вырвал решётку… Оставил проход открытым. Спасибо тебе."
const ROAD_THOUGHT: String = "Темнота осталась. Но огонь был во мне."
const FINAL_TEXT: String = "Темнота никуда не ушла.\nИ никто свыше не пришёл забрать мою боль.\n\nНо я всё ещё стою на ногах.\nИ огонь, который я сжимал в руке, с самого начала горел не в фонаре.\n\nНе жди знамений. Верь себе.\nИ если увидишь во тьме другого — не проходи мимо."
## Что обязано быть на экране титров по лицензиям.
const ATTRIBUTIONS: Array[String] = ["Created with Hi3D", "«Thunder-FP33-2XB3-STEREO_25-05-2010» by Duophonic", "https://freesound.org/s/97757/", "CC BY 4.0", "Spectral (SIL OFL 1.1) · Noto Sans (SIL OFL 1.1)", "Godot Engine 4 · Blender · Mixamo", "Limonchik", "D.M. · MMXXVI", "Эта история собиралась шаг за шагом, без спешки и компромиссов — ради одной этой тишины в конце."]
## Подход к южному фасаду: откуда идёт игрок и где кончается видимый камень (X). Капсула — 0.56 м.
const FACADE: Array[Array] = [["портал", Vector3(29.0, 0, -49.0), 23.92], ["портал слева", Vector3(29.0, 0, -48.2), 23.92], ["портал справа", Vector3(29.0, 0, -49.8), 23.92], ["стена западнее портала", Vector3(29.0, 0, -45.4), 24.9], ["стена восточнее портала", Vector3(29.0, 0, -52.6), 24.9]]
## Куда упирается игрок: точка и направление. За край зоны он выйти не должен.
const PUSHES: Array[Array] = [
	["завал ворот", Vector3(37.2, 0, -4.0), Vector3(0, 0, 1)], ["завал сбоку", Vector3(33.4, 0, -1.0), Vector3(0.6, 0, 1)], ["завал с юга", Vector3(43.6, 0, 1.0), Vector3(-1, 0, 0.7)], ["брешь", Vector3(54.7, 0, -5.6), Vector3(1, 0, 0)],
	["угол ограды", Vector3(55.3, 0, 3.2), Vector3(1, 0, 1)], ["изгородь", Vector3(46.3, 0, -40.0), Vector3(1, 0, 0)], ["за склепом", Vector3(45.3, 0, -35.6), Vector3(1, 0, 0.1)], ["за сторожкой", Vector3(55.3, 0, -44.6), Vector3(0, 0, -1)], ["внутри сторожки", Vector3(51.9, 0.1, -49.7), Vector3(1, 0, -0.4)],
	["восточная ограда", Vector3(33.0, 0, -59.0), Vector3(0.2, 0, -1)], ["между башней и оградой", Vector3(30.0, 0, 2.6), Vector3(-0.2, 0, 1)],
	["дорога на запад", Vector3(52.5, 1.4, 64.2), Vector3(-1, 0, 0.45)], ["обочина поворота", Vector3(65.5, 0.5, 52.0), Vector3(1, 0, 0.8)], ["изгородь за углом", Vector3(49.5, 1.0, 55.0), Vector3(-1, 0, 0)], ["угол ограды снаружи", Vector3(52.0, 0.5, 52.0), Vector3(0, 0, -1)], ["дорога на восток", Vector3(64.6, 0, -43.0), Vector3(0.3, 0, -1)], ["восток от бреши", Vector3(63.0, 0, -9.0), Vector3(0.0, 0, -1)], ["пустошь", Vector3(67.7, 0, 6.0), Vector3(1, 0, 0)], ["пустошь на востоке", Vector3(66.7, 0, -30.0), Vector3(1, 0, -0.3)], ["обочина у фасада", Vector3(58.7, 0, 46.0), Vector3(-0.8, 0, 1)],
]
const PALETTE_VIEWS: Array[Array] = [
	["у башенки", Vector3(26.0, 0.5, -39.9), Vector3(36.0, 1.0, -32.0)], ["пролом в парапете", Vector3(32.0, 0, -24.0), Vector3(18.0, 19.0, -34.0)], ["ворота", Vector3(36.2, 0, -4.4), Vector3(37.2, 2.4, 5.0)],
	["арка", Vector3(52.9, 0, -40.0), Vector3(56.2, 0.9, -41.1)], ["брешь", Vector3(51.2, 0, -6.5), Vector3(56.7, 1.2, -5.4)], ["просвет над дорогой", Vector3(63.0, 0.1, -2.0), Vector3(65.8, 4.0, 39.0)], ["панорама", Vector3(65.8, 1.3, 39.0), Vector3(16.0, 19.0, -8.0)], ["сторожка", Vector3(51.4, 0.12, -49.6), Vector3(53.0, 0.9, -48.0)], ["портал", Vector3(29.0, 0.1, -49.0), Vector3(24.0, 1.8, -49.0)],
	["плита от бреши", Vector3(54.4, 0.1, -5.6), Vector3(53.5, 0.4, -10.4)], ["колодец", Vector3(50.0, 0.1, -49.6), Vector3(46.4, 0.9, -48.8)], ["решётка у арки", Vector3(53.6, 0.1, -41.2), Vector3(55.2, 1.35, -41.9)],
]

var _failed: int = 0
var _total: int = 0
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _hud: Node
var _chapters: Node
## Последний _walk_into_dawn: сколько секунд шёл игрок до зоны финала и сколько вела сцена до разворота.
var _way_time: float = 0.0
var _lead_time: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	var parts := OS.get_cmdline_user_args()
	var steps: Dictionary[String, Callable] = {
		"save": _check_save, "dev": _check_dev_panel, "walk": _check_walk, "limp": _check_limp, "saved": _check_saved, "abandoned": _check_abandoned, "arch": _check_arch, "bounds": _check_bounds, "same": _check_same_yard, "weather": _check_weather, "build": _check_build, "wound": _check_wound, "portal": _check_portal, "lodge": _check_lodge, "pry": _check_pry, "trigger": _check_trigger, "ending": _check_ending, "finale": _check_finale, "palette": _check_palette, "dawn": _check_dawn_palette,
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
	_check("Переход: Акт V, Акт IV выгружен, экрана конца акта нет", _act.name == "Act5_Courtyard_Dawn" and _shell.find_children("Act4*", "", true, false).is_empty() and not _shell.get_node("MenuLayer/CreditsScreen").visible)
	_check("Переход: рана, поверженный Звонарь, алый, судьба, записи", _chapters.player_wounded and _chapters.bellringer_defeated and _chapters.red_accent_intensity == 1.0 and _chapters.novice_fate == 1 and _chapters.has_journal)
	_check("Рассвет ещё не начался", _chapters.dawn_tint_intensity == 0.0 and _chapters.dawn_amber_intensity == 0.0 and _act.get_node("StormSky").cloud_clearing == 0.0)
	_check("Сохранено: акт 5, completed_act 4, судьба, записи", _saved("current_act") == 5 and _saved("completed_act") == 4 and _saved("novice_fate") == 1 and _saved("has_journal") == true)
	_check("Игрок на площадке у закрытой двери, лицом во двор", _player.global_position.distance_to(_act.entry_point.global_position) < 0.6 and -_player.global_basis.z.x > 0.95, str(_player.global_position))
	_check("Камера видит холмы за собором", _player.camera.far == _act.camera_far)
	var titles: Array[String] = []
	var time := await _until(func() -> bool:
		for label: Label in _hud.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and tr(label.text) == TITLE:
				titles.append(tr(label.text))
		return not titles.is_empty(), 8.0)
	_check("Титр акта — уже во дворе", not titles.is_empty(), "через %.1f с" % time)
	await _wait(3.0)
	_check("[J] на старте не горит: новых записей ещё нет", not _hud.new_clue_indicator.visible)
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
		_check("Меню, %s: «%s»" % [source, CONTINUE], button.visible and tr(button.text) == CONTINUE, tr(button.text))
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
			_check("Панель F9: кнопка «К рассвету (6В)»", panel._dawn_button.is_visible_in_tree() and tr(panel._dawn_button.text) == "К рассвету (6В)")
			_check("Панель F9: кнопка «Акт V (Двор)»", panel.visible and tr(button.text) == "Акт V (Двор)" and button.is_visible_in_tree(), tr(button.text))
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


## Раненый идёт шагом: к арке и сквозь неё на дорогу, к воротам, к бреши. 
func _check_walk() -> void:
	await _open_act(5, 1)
	var time := await _walk(TO_ARCH, 90.0)
	_check("От башенки до дренажной арки", time >= 0.0, "%.0f с, %s" % [time, _player.global_position.snappedf(0.1)])
	var lowest := {"eyes": INF, "gap": INF}
	var watch := func() -> void:
		var eyes: Vector3 = _player.camera.global_position
		if absf(eyes.x - 56.55) < 0.6:
			lowest.eyes = minf(lowest.eyes, eyes.y)
	physics_frame.connect(watch)
	_act._dawn.set_physics_process(false)
	time = await _walk(WHOLE_ROAD, 90.0)
	physics_frame.disconnect(watch)
	_check("Сквозь арку на дорогу и к пригорку", time >= 0.0, "%.0f с, %s" % [time, _player.global_position.snappedf(0.1)])
	_check("Под сводом голова опущена: он на высоте 1.71 м", lowest.eyes < 1.45, "глаза на %.2f м" % lowest.eyes)
	_check("За аркой голова снова поднята", absf(_player.head.position.y - 1.58) < 0.01, "%.2f" % _player.head.position.y)
	_player.place_at(_act.entry_point.global_transform)
	time = await _walk(TO_GATE, 90.0)
	_check("От башенки до завала главных ворот", time >= 0.0, "%.0f с" % time)
	time = await _walk(TO_BREACH, 40.0)
	_check("От ворот до бреши", time >= 0.0, "%.0f с" % time)
	time = await _walk(BREACH_TO_ARCH, 60.0)
	_check("Тропа вдоль ограды: брешь → плита → арка", time >= 0.0, "%.0f с" % time)
	var well: Node3D = _act.get_node("Yard/Well")
	await _until(func() -> bool: return not _hud.is_line_shown(), 12.0)
	await _press_at(well.global_position + Vector3(2.0, 0, 1.2), well.global_position + Vector3.UP * 0.8, "E — заглянуть в колодец")
	_check("Колодец: слова о дне", _shown() == "Глубоко и черно. До дна не дотянуться.", _shown())
	await _push(Vector3(-2.0, 0, -1.2).normalized(), 2.0)
	_check("Колодец не проходим насквозь", _flat(_player.global_position, well.global_position) > 1.2 and _player.global_position.y < 0.3, str(_player.global_position.snappedf(0.1)))


## Рана: бега нет, шаг неровный, на фонаре кровь, след за спиной лежит на земле и не растёт без конца.
func _check_limp() -> void:
	await _open_act(5, 1)
	_act._dawn.set_physics_process(false)
	var wounded: Node = _act.get_node("Wounded")
	var iron: ShaderMaterial = _player.viewmodel_material
	_check("Герой обессилен, фонарь в крови", _player.is_weak and iron.get_shader_parameter(&"blood") == _player.lantern_blood)
	_player.global_position = Vector3(62.7, 0.2, -20.0)
	_player.rotation.y = PI
	await _wait(0.5)
	var seen := {"top": 0.0, "roll_min": 0.0, "roll_max": 0.0, "edge_min": 1.0, "edge_max": 0.0, "ran": false}
	var frame: ShaderMaterial = _act.get_node("Wounded/Vignette/Frame").material
	var watch := func() -> void:
		seen.top = maxf(seen.top, Vector2(_player.velocity.x, _player.velocity.z).length())
		seen.roll_min = minf(seen.roll_min, _player.camera.rotation.z)
		seen.roll_max = maxf(seen.roll_max, _player.camera.rotation.z)
		var edge: float = frame.get_shader_parameter(&"strength")
		seen.edge_min = minf(seen.edge_min, edge)
		seen.edge_max = maxf(seen.edge_max, edge)
		seen.ran = seen.ran or _player.is_sprinting
	Input.action_press("move_forward")
	await _wait(1.0)
	physics_frame.connect(watch)
	var from := _player.global_position
	for i: int in 16:
		Input.action_press("sprint")
		await _frames(24)
		Input.action_release("sprint")
		await _frames(6)
	physics_frame.disconnect(watch)
	Input.action_release("move_forward")
	var speed := _flat(from, _player.global_position) / 8.0
	_check("Shift не ускоряет: шаг 1.75–1.9 м/с", speed > 1.72 and speed < 1.92 and seen.top < 2.0 and not seen.ran, "в среднем %.2f, не больше %.2f" % [speed, seen.top])
	_check("Хриплый выдох не чаще раза в 2.5 с", wounded.gasp_count >= 3 and wounded.gasp_count <= 4, "%d за 8 с" % wounded.gasp_count)
	_check("Крен хромоты: на раненую ногу заметно больше", seen.roll_max > 2.0 * absf(seen.roll_min) and rad_to_deg(seen.roll_max) > 1.5, "%.1f° и %.1f°" % [rad_to_deg(seen.roll_max), rad_to_deg(seen.roll_min)])
	_check("Алые края пульсируют и остаются мягкими", seen.edge_max - seen.edge_min > 0.04 and seen.edge_min > 0.18 and seen.edge_max < 0.34, "%.2f–%.2f" % [seen.edge_min, seen.edge_max])
	_check("Рамка раны под субтитрами", _act.get_node("Wounded/Vignette").layer < _hud.layer)
	_check("Шаг по земле — грязь", _player.footstep_event == &"MudSteps", String(_player.footstep_event))
	_check("Дыхание слышно", wounded.get_node("Breath").playing and wounded.get_node("Breath").volume_db > -20.0)

	# След: пройти больше, чем вмещает пул. Скорость поднята только ради длины прогона
	var trail: Node3D = _act.get_node("BloodTrail")
	var usual: float = _player.weak_walk_speed
	_player.weak_walk_speed = 9.0
	while trail.laid_count < trail.pool_size + 12:
		var before: int = trail.laid_count
		await _walk([Vector3(68.6, 0, 36.0), Vector3(66.6, 0, 48.6), Vector3(60.4, 0, 58.1), Vector3(66.6, 0, 48.6), Vector3(68.6, 0, 36.0), Vector3(62.7, 0, -20.0)], 60.0)
		if trail.laid_count == before:
			break
	_player.weak_walk_speed = usual
	_check("Кольцевой пул: капель не больше предела", trail.get_child_count() == trail.pool_size and trail.pool_size <= 120 and trail.laid_count > trail.pool_size, "лежит %d, упало %d" % [trail.get_child_count(), trail.laid_count])
	_check_drops(trail, "дорога")
	await _open_act(5, 2)
	await _walk(TO_GATE, 90.0)
	await _walk(TO_BREACH, 60.0)
	trail = _act.get_node("BloodTrail")
	var gaps: Array[float] = []
	for i: int in range(1, trail.get_child_count()):
		gaps.append(_flat((trail.get_child(i) as Node3D).global_position, (trail.get_child(i - 1) as Node3D).global_position))
	gaps.sort()
	_check("Капля каждые 1.4–1.8 м", gaps.size() > 15 and gaps[0] > 1.0 and gaps[gaps.size() / 2] > 1.35 and gaps[gaps.size() / 2] < 1.95, "%d промежутков, середина %.2f, крайние %.2f и %.2f" % [gaps.size(), gaps[gaps.size() / 2], gaps[0], gaps[-1]])
	_check_drops(trail, "двор")
	_chapters.return_to_title()
	await _wait(0.5)
	_check("После акта фонарь чист", iron.get_shader_parameter(&"blood") == 0.0)


## Края и середина каждого пятна — у самой земли, которую видит игрок.
func _check_drops(trail: Node3D, place: String) -> void:
	var ground := VisibleGround.new(_act.get_node("Yard/Ground"), &"Water")
	var floating: Array[String] = []
	var worst := 0.0
	for drop: Node3D in trail.get_children():
		for offset: Vector3 in [Vector3.ZERO, Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)]:
			var at := drop.global_transform * offset
			var height := ground.get_height(at)
			# На ступенях башенки земли под каплей нет: там камень
			if is_nan(height) or at.x < 27.2:
				continue
			worst = maxf(worst, absf(at.y - height))
			if absf(at.y - height) > 0.065:
				floating.append("%s: %.3f" % [at.snappedf(0.1), at.y - height])
	_check("Парящих капель нет: %s" % place, floating.is_empty(), "худший зазор %.3f м %s" % [worst, floating])


## Послушник спасён: Мысль №7, фонарь, карточка, реплика один раз, арка, дорога.
func _check_saved() -> void:
	await _open_act(5, 1)
	var said: Array[String] = []
	_act._farewell.thought_ready.connect(func(text: String) -> void: said.append(tr(text)))
	await _walk(TO_GATE, 90.0)
	_check("Мысль №7 у завала", _shown().contains(GATE_THOUGHT), _shown())
	await _until(func() -> bool: return not _hud.is_line_shown(), 12.0)
	await _press_at(Vector3(36.4, 0, -2.4), Vector3(37.2, 0.8, 3.0), "E — осмотреть завал")
	_check("E у завала: короткий осмотр, мысль не повторяется", _shown() == tr(_act.rubble_line), _shown())
	_player.place_at(_act.entry_point.global_transform)
	var slab: Node = _act.get_node("Yard/Breach/GraveSlab")
	_check("Спасён: плита и брешь ничего не просят", slab.get_interact_prompt().is_empty() and _act.get_node("Yard/Breach/InspectHandle").get_interact_prompt().is_empty())
	var time := await _walk(TO_ARCH.slice(0, -1), 90.0)
	var arch: Node3D = _act.get_node("Yard/DrainageArch")
	_check("Фонаря Послушника у арки нет, чужих ламп тоже", time >= 0.0 and arch.find_children("*antern*", "", true, false).is_empty() and arch.find_children("*", "Light3D", true, false).is_empty())
	var note: Node3D = _act._farewell.note
	var note_height: float = note.global_position.y
	_check("Записка на прутьях выдернутой решётки, 1.35–1.45 м", note.is_visible_in_tree() and note_height > 1.345 and note_height < 1.455 and note.find_children("Damp", "", true, false).is_empty(), "%.2f м" % note_height)
	await _look_from(Vector3(52.6, 0, -40.2), note.global_position)
	var camera: Camera3D = _player.camera
	var sight := PhysicsRayQueryParameters3D.create(camera.global_position, note.global_position + (camera.global_position - note.global_position).normalized() * 0.08, 1)
	_check("Записку видно с тропы за 3 м, ничто её не закрывает", camera.is_position_in_frustum(note.global_position) and _player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty())
	await _until(func() -> bool: return not _hud.is_line_shown(), 12.0)
	await _press_at(Vector3(54.4, 0, -39.8), note.global_position, "E — прочесть записку")
	await _wait(0.6)
	var card: Node = note.card
	_check("Записка открыта на карточке, шаг остановлен", card.is_open and tr(card.caption) == "Дорога свободна. Береги свой свет." and _player.is_reading, tr(card.caption))
	_check("Пока читает, реплики нет", said.is_empty())
	await _tap_interact()
	await _wait(1.6)
	_check("После записки — реплика о Послушнике", said == [FAREWELL] and _shown().contains(FAREWELL), _shown())
	time = await _walk([Vector3(55.0, 0, -41.0), TO_PANORAMA[0]], 20.0)
	time = await _walk(TO_PANORAMA.slice(1), 40.0)
	_check("SAVED: арка, дорога, DawnPanoramaSpot", time >= 0.0 and await _walk_into_dawn(), "%.0f с" % time)
	_check("SAVED: от арки до зоны финала не дольше 18 с", time + _way_time < 18.0, "%.1f с" % (time + _way_time))
	_check("Реплика звучала один раз", said.size() == 1, str(said))

	await _open_act(5, 1)
	var skipped: Array[String] = []
	_act._farewell.thought_ready.connect(func(text: String) -> void: skipped.append(tr(text)))
	_player.global_position = Vector3(53.4, 0.1, -39.6)
	await _walk([Vector3(55.0, 0, -41.0), Vector3(58.3, 0, -41.0), Vector3(55.0, 0, -41.0), Vector3(58.3, 0, -41.0)], 40.0)
	_check("Записку пропустил: реплика всё равно одна", skipped == [FAREWELL], str(skipped))


## Послушник брошен: замок, брешь, плита, перелаз, дорога.
func _check_abandoned() -> void:
	await _open_act(5, 2)
	var breach: Node3D = _act.get_node("Yard/Breach")
	var slab: Node3D = breach.slab
	await _press_at(Vector3(54.6, 0, -41.0), Vector3(56.2, 0.9, -41.0), "E — проверить решётку")
	_check("Арка заперта: лязг и слова", _shown() == tr(_act._arch_pry.lock_line) and _act._arch_pry._rattle.playing, _shown())
	_player.global_position = Vector3(53.6, 0.1, -5.6)
	await _press_at(Vector3(53.9, 0, -5.6), Vector3(56.5, 0.7, -5.6), "E — осмотреть брешь")
	_check("Брешь без плиты: нужна опора", _shown() == tr(_act.breach_line), _shown())
	var way_to_slab := _flat(slab.global_position, breach._place_spot.global_position)
	_check("Плита в 5–6.5 м от бреши", way_to_slab > 5.0 and way_to_slab <= 6.5, "%.1f м" % way_to_slab)
	var flash := {"beam": 0.0, "angle": INF}
	var watch_flash := func() -> void:
		var beam: SpotLight3D = breach.get_node("SlabFlash/Beam")
		if beam.visible and beam.light_energy >= flash.beam:
			flash.beam = beam.light_energy
			flash.angle = rad_to_deg((-_player.camera.global_basis.z).angle_to(slab.global_position - _player.camera.global_position))
	process_frame.connect(watch_flash)
	await _wait(2.4)
	process_frame.disconnect(watch_flash)
	_check("После осмотра бреши взгляд на плите, молния светит на неё", flash.beam > 1.0 and flash.angle < 8.0, str(flash))
	var twins: Array[String] = []
	for grave: CollisionShape3D in _act.get_node("Yard/Cemetery/Body").get_children():
		if _flat(grave.global_position, slab.global_position) < 3.5:
			twins.append(String(grave.name))
	for bush: Node3D in _act.get_node("Yard/Plants/Body").get_children():
		if _flat(bush.global_position, slab.global_position) < 3.5:
			twins.append(String(bush.name))
	_check("Вокруг плиты 3.5 м ни надгробий, ни кустов", twins.is_empty(), str(twins))
	var near := slab.global_position + Vector3(0.6, 0, 2.735)
	await _look_from(Vector3(near.x, 0, near.z), slab.global_position)
	_check("Подсказка плиты уже с 2.8 м", _player._current_prompt == "E — взяться за плиту", "%.2f м, «%s»" % [_flat(_player.global_position, slab.global_position), _player._current_prompt])
	await _press_at(Vector3(54.0, 0, -8.5), slab.global_position, "E — взяться за плиту")
	_check("Взялся за плиту", slab.is_held)
	await _wait(0.6)
	await _tap_interact()
	_check("Отпустил на месте", not slab.is_held and _player.burden == null and _player.speed_limit == INF)
	await _walk([Vector3(54.2, 0, -7.4)], 5.0)
	_check("Отпустив, свободно отошёл", _flat(_player.global_position, Vector3(54.2, 0, -7.4)) < 0.4)
	await _press_at(Vector3(54.0, 0, -8.5), slab.global_position, "E — взяться за плиту")
	await _wait(0.6)
	# Пятясь, лицом к плите, как задумано
	var seen := {"stuck": 0.0, "gap": 0.0, "scrape": -80.0}
	var start := slab.global_position
	var time := 0.0
	var is_let_go_midway := false
	while not slab.can_place() and time < 40.0:
		var way := Vector3(55.5, 0, -5.5) - _player.global_position
		_player.rotation.y = atan2(way.x, way.z)
		Input.action_press("move_back")
		await physics_frame
		time += FRAME
		seen.gap = maxf(seen.gap, _slab_gap(slab))
		seen.scrape = maxf(seen.scrape, slab.get_node("Scrape").volume_db)
		if not is_let_go_midway and _flat(start, slab.global_position) > 1.4:
			is_let_go_midway = true
			Input.action_release("move_back")
			await _tap_interact()
			_check("На полпути отпустил: плита лежит, скрежета нет", not slab.is_held and not slab.get_node("Scrape").playing)
			await _press_at(_player.global_position, slab.global_position, "E — взяться за плиту", false)
			await _wait(0.5)
	Input.action_release("move_back")
	var speed := _flat(start, slab.global_position) / time
	_check("Дотащил плиту до бреши", slab.can_place(), "%.0f с, в среднем %.2f м/с" % [time, speed])
	_check("Скорость волочения около 0.95 м/с", speed > 0.72 and speed < 1.05, "%.2f вместе со срывом и остановкой" % speed)
	_check("Скрежет слышен, плита не висит над землёй", seen.scrape > -14.0 and seen.gap < 0.09, "%.0f дБ, зазор %.3f" % [seen.scrape, seen.gap])
	_check("Подсказка у бреши", tr(slab.get_interact_prompt()) == tr(slab.prompt_place))
	await _tap_interact()
	await _wait(2.2)
	_check("Плита стоит у цоколя, управление вернулось", slab.is_placed and slab.global_position.distance_to(breach._place_spot.global_position) < 0.05 and _player.controls_enabled and not _act.is_intro_playing)
	_player.global_position = Vector3(53.7, 0.1, -5.6)
	await _push(Vector3.RIGHT, 3.0)
	_check("По плите просто так не взойти", _player.global_position.x < 55.0 and _player.global_position.y < 0.3, str(_player.global_position.snappedf(0.1)))
	await _look_from(Vector3(53.9, 0, -5.6), Vector3(56.2, 0.8, -5.6))
	_check("Подсказка перелаза", _player._current_prompt == "E — перелезть через ограду", _player._current_prompt)
	_set_interact(true)
	await _wait(0.7)
	var raised: float = _player.head.position.y
	_set_interact(false)
	await _wait(0.6)
	_check("Отпустил E раньше: шагнул назад", raised > 1.63 and absf(_player.head.position.y - 1.58) < 0.01 and not breach.is_over, "глаза %.2f, потом %.2f" % [raised, _player.head.position.y])
	for i: int in 4:
		_set_interact(true)
		await _wait(0.5)
		_set_interact(false)
		await _wait(0.1)
	await _wait(0.6)
	_check("Частые короткие нажатия E не поднимают голову", absf(_player.head.position.y - 1.58) < 0.01 and not breach.is_over, "глаза %.2f" % _player.head.position.y)
	_set_interact(true)
	await _until(func() -> bool: return breach.is_over, 3.0)
	_set_interact(false)
	_check("Удержание 1.4 с: перелаз начался, управление у сцены", breach.is_over and _act.is_intro_playing and not _player.controls_enabled)
	var climb := {"roll": 0.0, "pain": 0.0, "low": INF, "black": false, "pain_heard": false, "fall_heard": false}
	time = 0.0
	while _act.is_intro_playing and time < 12.0:
		await physics_frame
		time += FRAME
		climb.roll = maxf(climb.roll, absf(_player.camera.rotation.z))
		climb.pain = maxf(climb.pain, _act._wounded.pain)
		climb.low = minf(climb.low, _player.camera.global_position.y)
		climb.black = climb.black or breach._black.visible
		climb.pain_heard = climb.pain_heard or breach._pain_sound.playing
		climb.fall_heard = climb.fall_heard or breach._fall_sound.playing
	_check("Перелаз: боль, темнота, лицом у самой грязи", climb.pain > 0.9 and climb.black and climb.low < 0.45 and climb.roll > 0.6, str(climb))
	_check("Срыв и падение слышны", climb.pain_heard and climb.fall_heard)
	_check("Кровь на цоколе и пиках", breach._plinth_blood.is_visible_in_tree() and breach._pike_blood.is_visible_in_tree())
	await _wait(0.6)
	_check("Герой стоит на дороге", _player.controls_enabled and _player.global_position.x > 57.5 and _player.global_position.y < 0.3 and not breach._black.visible, "%.1f с, %s" % [time, _player.global_position.snappedf(0.1)])
	_check("Голова и дождь вернулись", absf(_player.head.position.y - 1.58) < 0.02 and absf(_player.camera.rotation.z) < 0.02 and absf(_act._rain_sound.volume_db - _act.rain_volume_db) < 1.5, "%.2f, %.1f дБ" % [_player.head.position.y, _act._rain_sound.volume_db])
	_check("Мысль №8 в грязи ещё не звучит", not _shown().contains(ROAD_THOUGHT))
	var to_hill: Vector3 = _act._dawn.spot.global_position - _player.global_position
	_check("Поднялся лицом к пригорку", rad_to_deg(Vector2(to_hill.x, to_hill.z).angle_to(Vector2(-_player.global_basis.z.x, -_player.global_basis.z.z))) < 15.0)
	# Отсчёт от конца сцены: с тех пор прошло 0.6 с ожидания
	var heard := {"at": -1.0, "clock": 0.6}
	var listen := func() -> void:
		heard.clock += FRAME
		if heard.at < 0.0 and _shown().contains(ROAD_THOUGHT):
			heard.at = heard.clock
	physics_frame.connect(listen)
	_check("ABANDONED: дорога, DawnPanoramaSpot", await _walk_into_dawn())
	_check("ABANDONED: от бреши до зоны финала 6–8 с", _way_time >= 6.0 and _way_time <= 8.0, "%.1f с" % _way_time)
	_check("Автоход до разворота 3.5–5 с", _lead_time >= 3.5 and _lead_time <= 5.0, "%.1f с" % _lead_time)
	_check("ABANDONED: Мысль №8 через 2.3–2.6 с после подъёма", heard.at >= 2.3 and heard.at <= 2.6, "через %.2f с" % heard.at)
	_check("ABANDONED: просвет над дорогой раскрылся", _act.get_node("StormSky").beacon == 1.0)
	physics_frame.disconnect(listen)


## Рана не переключается у двери: в схватке герой ещё бежит, на крыше и в башенке она растёт, во дворе Акта V продолжается с того же места.
func _check_wound() -> void:
	await _open_act(4)
	var iron: ShaderMaterial = _player.viewmodel_material
	var clean: Variant = iron.get_shader_parameter(&"blood")
	_check("До удара фонарь чист", (clean == null or clean == 0.0) and not _act._wounded.get_node("Vignette").visible)
	_chapters.player_wounded = true
	_chapters.red_accent_intensity = 1.0
	_act._duel.player_wounded.emit()
	await _wait(1.5)
	var frame: ShaderMaterial = _act._wounded.get_node("Vignette/Frame").material
	var edge: float = frame.get_shader_parameter(&"strength")
	_check("Удар на звоннице: кровь на фонаре сразу", iron.get_shader_parameter(&"blood") == _player.lantern_blood)
	_check("Схватка: виньетка около 18 %, герой ещё бежит 3.9 м/с", edge >= 0.16 and edge <= 0.22 and not _player.is_weak and is_equal_approx(_player.wounded_sprint_speed, 3.9), "%.2f" % edge)

	_chapters.launch_debug(4, 1, 2)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	await _until(func() -> bool: return _player.controls_enabled, 20.0)
	var wounded: Node = _act._wounded
	frame = wounded.get_node("Vignette/Frame").material
	await _wait(0.5)
	_check("На крыше: рана ещё лёгкая, бежать можно", wounded.severity < 0.2 and not _player.is_weak, "%.2f" % wounded.severity)
	var seen := {"last": frame.get_shader_parameter(&"strength"), "jump": 0.0, "back": 0.0, "severity": wounded.severity}
	var watch := func() -> void:
		if not is_instance_valid(_act) or _chapters.is_changing_act or not _act.is_inside_tree():
			return
		var state: Node = _act._wounded
		var now: float = (state.get_node("Vignette/Frame").material as ShaderMaterial).get_shader_parameter(&"strength")
		seen.jump = maxf(seen.jump, absf(now - seen.last))
		seen.last = now
		seen.back = maxf(seen.back, seen.severity - state.severity)
		seen.severity = state.severity
	physics_frame.connect(watch)
	var steps: Array[float] = [wounded.severity]
	var from := _player.global_position
	var top: Vector3 = _act._rain_sound.turret_top.global_position - Vector3.UP * 1.6
	_player.set_physics_process(false)
	for ratio: float in [0.5, 0.92]:
		_player.global_position = from.lerp(top, ratio)
		await _wait(2.0)
		steps.append(wounded.severity)
	_check("По крыше рана тяжелеет, бег ещё есть", steps[1] > steps[0] + 0.05 and steps[2] > steps[1] + 0.05 and not _player.is_weak, str(steps))
	for angle: int in [60, 250, 440]:
		var turn := deg_to_rad(angle)
		_player.global_position = Vector3(16.85 + 1.07 * sin(turn), 21.0 - 4.18 * clampf((angle - 34.0) / 429.0, 0.0, 1.0), -40.986 + 1.07 * cos(turn))
		await _wait(2.0)
		steps.append(wounded.severity)
	_check("В башенке бег отключён, рана растёт до конца", _player.is_weak and steps[4] > steps[3] and steps[5] > 0.93, str(steps.map(func(v: float) -> float: return snappedf(v, 0.01))))
	_check("Ни одного скачка: алые края и тяжесть меняются плавно", seen.jump < 0.02 and seen.back <= 0.0, "шаг за кадр до %.4f" % seen.jump)
	_player.set_physics_process(true)
	physics_frame.disconnect(watch)
	_act._on_descent()
	await _until_loaded(func() -> bool: return _chapters.current_act == 5 and not _chapters.is_changing_act)
	_find()
	await _wait(0.5)
	var after: float = (_act._wounded.get_node("Vignette/Frame").material as ShaderMaterial).get_shader_parameter(&"strength")
	_check("За дверью то же состояние", _act._wounded.severity == 1.0 and seen.severity > 0.97 and absf(after - seen.last) < 0.05 and _player.is_weak and iron.get_shader_parameter(&"blood") == _player.lantern_blood, "тяжесть %.2f → %.2f, края %.2f → %.2f" % [seen.severity, _act._wounded.severity, seen.last, after])


## Невидимых стен перед фасадом нет: игрок подходит вплотную к камню и встаёт на ступени портала.
func _check_portal() -> void:
	await _open_act(5, 1)
	for approach: Array in FACADE:
		_player.global_position = (approach[1] as Vector3) + Vector3.UP * 0.2
		_player.velocity = Vector3.ZERO
		await _frames(10)
		await _push(Vector3.LEFT, 5.0)
		var gap: float = _player.global_position.x - 0.56 - float(approach[2])
		_check("Подход: %s" % approach[0], gap > -0.08 and gap < 0.16, "до камня %.2f м, высота %.2f" % [gap, _player.global_position.y])
		if String(approach[0]) == "портал":
			_check("Герой стоит на верхней ступени портала", absf(_player.global_position.y - 0.24) < 0.06, "%.2f" % _player.global_position.y)


## Сторожка: вход, выход и то, что внутри в каждой ветке.
func _check_lodge() -> void:
	for fate: int in [1, 2, 0]:
		await _open_act(5, fate)
		var lodge: Node3D = _act._lodge
		await _wait(5.0)
		var said: Array[String] = []
		lodge.line_ready.connect(func(text: String) -> void: said.append(tr(text)))
		_player.global_position = Vector3(48.4, 0.15, -49.6)
		if fate == 1:
			_check("SAVED: дверь распахнута", lodge.is_door_open and lodge._door_handle.get_interact_prompt().is_empty())
		else:
			await _push(Vector3.RIGHT, 2.5)
			_check("Судьба %d: закрытая дверь не пускает" % fate, _player.global_position.x < 50.4, str(_player.global_position.snappedf(0.1)))
			await _press_at(Vector3(49.0, 0.1, -49.6), Vector3(50.5, 1.05, -49.6), "E — открыть дверь")
			_check("Судьба %d: дверь скрипит и открывается" % fate, lodge.is_door_open and lodge._door_sound.playing)
			await _wait(1.6)
		var time := await _walk([Vector3(49.4, 0, -49.6), Vector3(51.8, 0, -49.7), Vector3(52.6, 0, -50.4)], 14.0)
		_check("Судьба %d: вошёл" % fate, time >= 0.0 and absf(_player.global_position.y - 0.1) < 0.06, "%.1f с, %s" % [time, _player.global_position.snappedf(0.01)])
		await _wait(0.8)
		_check("Судьба %d: под крышей дождь глуше, капель внутри нет" % fate, _act._rain_filter.cutoff_hz < _act.indoor_cutoff_hz * 1.1, "%.0f Гц" % _act._rain_filter.cutoff_hz)
		if fate == 1:
			var cloth: Node3D = lodge.get_node("StateSaved/Blindfold")
			_check("SAVED: повязка на столе, ни лома, ни записи", cloth.is_visible_in_tree() and not lodge.crowbar.is_visible_in_tree() and not lodge.record.is_visible_in_tree())
			await _press_at(Vector3(51.7, 0.1, -49.4), cloth.global_position, "E — осмотреть повязку")
			await _wait(0.4)
			_check("SAVED: слова о повязке", said == ["Повязка с его глаз. Больше он её не наденет."] and _shown() == said[0], str(said))
			await _look_from(Vector3(52.4, 0.1, -50.6), Vector3(53.7, 0.9, -51.6))
			_check("SAVED: в углу брать нечего", _player._current_prompt.is_empty(), _player._current_prompt)
		else:
			var card: Node = lodge.record.card
			_check("Судьба %d: запись сторожа и лом, повязки нет" % fate, lodge.record.is_visible_in_tree() and lodge.crowbar.is_visible_in_tree() and not lodge.get_node("StateSaved/Blindfold").is_visible_in_tree())
			await _press_at(Vector3(51.7, 0.1, -49.3), lodge.record.global_position, "E — прочесть запись")
			await _wait(0.6)
			_check("Судьба %d: карточка записи, до 20 слов" % fate, card.is_open and tr(card.caption) == "Арку запер намертво. Ключ сбросил в колодец. Никто не выйдет." and tr(card.caption).split(" ").size() <= 20 and _player.is_reading, tr(card.caption))
			await _tap_interact()
			await _wait(0.8)
			await _press_at(Vector3(52.5, 0.1, -50.2), Vector3(53.77, 0.8, -51.6), "E — взять железный лом")
			await _wait(0.4)
			_check("Судьба %d: лом взят, плашка предмета" % fate, lodge.crowbar.is_taken and not lodge.crowbar.get_node("Model").visible and _hud.item_notice.visible and tr(_hud.item_label.text) == "Железный лом", tr(_hud.item_label.text))
		time = await _walk([Vector3(51.8, 0, -49.7), Vector3(49.4, 0, -49.6), Vector3(48.4, 0, -50.2)], 14.0)
		_check("Судьба %d: вышел, дождь снова в полную силу" % fate, time >= 0.0 and _act._rain_filter.cutoff_hz > 9000.0, "%.1f с, %.0f Гц" % [time, _act._rain_filter.cutoff_hz])


## Лом у запертой арки: плечо не держит, решётка остаётся закрытой, путь через брешь жив.
func _check_pry() -> void:
	await _open_act(5, 2)
	await _wait(5.0)
	var pry: Node3D = _act._arch_pry
	var bar: Node3D = pry._crowbar
	_act._lodge.crowbar.interact()
	_check("Лома у решётки ещё не видно", not bar.visible and not pry.has_failed)
	await _look_from(Vector3(54.6, 0, -41.0), Vector3(56.2, 0.9, -41.0))
	_check("С ломом подсказка другая", _player._current_prompt == "E — попробовать вырвать решётку", _player._current_prompt)
	_set_interact(true)
	await _wait(0.6)
	_check("Держит E: лом в решётке, металл скрежещет", bar.visible and pry._strain.playing)
	_set_interact(false)
	await _wait(0.5)
	_check("Отпустил раньше: ничего не случилось", not bar.visible and not pry._strain.playing and not pry.has_failed)
	var seen := {"pain": 0.0, "edge": 0.0, "shake": 0.0, "lean": 0.0, "back": 0.0, "roll": 0.0}
	var frame: ShaderMaterial = _act.get_node("Wounded/Vignette/Frame").material
	var rest: Vector3 = _player.camera.position
	var watch := func() -> void:
		seen.pain = maxf(seen.pain, _act._wounded.pain)
		seen.edge = maxf(seen.edge, frame.get_shader_parameter(&"strength"))
		seen.lean = maxf(seen.lean, -_player.head.position.z)
		seen.back = maxf(seen.back, _player.head.position.z)
		seen.roll = maxf(seen.roll, absf(_player.head.rotation.z))
		seen.shake = maxf(seen.shake, _player.camera.position.distance_to(rest) + _player.camera.rotation.length())
	physics_frame.connect(watch)
	_hud.show_item("Железный лом", null)
	var trail: Node3D = _act.get_node("BloodTrail")
	var drops: int = trail.laid_count
	_set_interact(true)
	var time := await _until(func() -> bool: return pry.has_failed, 3.0)
	_set_interact(false)
	_check("Срыв через 1.2 с удержания, хрип и удар железа", time > 1.0 and time < 1.45 and pry._pain.playing and pry._slip.playing, "%.2f с" % time)
	_check("Плашка «Железный лом» исчезла в миг срыва", not _hud.item_notice.is_visible_in_tree())
	_check("На камнях у ног свежая кровь", trail.laid_count - drops >= 1 and trail.laid_count - drops <= 2, "%d" % (trail.laid_count - drops))
	_check("Миг боли: управление у сцены", not _player.controls_enabled)
	time = await _until(func() -> bool: return _shown() == tr(pry.fail_line), 4.0)
	_check("Слова на выдохе, вся сцена около 2.5 с", time > 0.7 and time < 1.5, "%.2f с после срыва" % time)
	physics_frame.disconnect(watch)
	await _wait(0.6)
	_check("Управление и голова вернулись", _player.controls_enabled and _player.head.position.is_equal_approx(Vector3(0, _player.head.position.y, 0)) and absf(_player.head.rotation.z) < 0.001 and not _act.is_intro_playing, str(_player.head.position))
	_check("Навалился, рывок назад с креном, алые края 0.70–0.75", seen.pain > 0.9 and seen.edge > 0.70 and seen.edge <= 0.76 and seen.shake > 0.03 and seen.lean > 0.12 and seen.back > 0.3 and seen.roll > 0.2, str(seen))
	_check("Слова: «%s»" % tr(pry.fail_line), _shown() == "Плечо не держит… В одиночку не вырвать.", _shown())
	var ground: float = _act._ground.get_height(bar.global_position)
	_check("Лом остался лежать у решётки", bar.visible and bar.global_position.y - ground < 0.14 and bar.global_position.y > ground - 0.02, "над землёй %.3f м" % (bar.global_position.y - ground))
	await _until(func() -> bool: return not _hud.is_line_shown(), 12.0)
	await _press_at(Vector3(54.6, 0, -41.0), Vector3(56.2, 0.9, -41.0), "E — проверить решётку")
	_check("Дальше снова только замок", _shown() == tr(pry.lock_line), _shown())
	_player.global_position = Vector3(54.1, 0.1, -41.0)
	await _push(Vector3.RIGHT, 3.0)
	_check("Решётка непроходима", _player.global_position.x < 55.9, str(_player.global_position.snappedf(0.1)))
	_check("Плита и брешь по-прежнему ждут", tr(_act._breach.slab.get_interact_prompt()) == "{interact} — взяться за плиту" and not _act._breach.is_over)


## Мимо финала не пройти: зона накрывает всю ширину дороги, взгляд и направление шага не важны, назад на восток хода нет.
func _check_trigger() -> void:
	for fate: int in DAWN_EDGE:
		var edge := DAWN_EDGE[fate]
		var from := "от арки" if fate == 1 else "от бреши"
		await _open_act(5, fate)
		var dawn: Node3D = _act._dawn
		var trigger: Area3D = dawn._trigger
		if fate == 2:
			_check("Второй завал за брешью стоит", _act._breach_block.visible and not _act._breach_block_shape.disabled)
		dawn.set_physics_process(false)
		var speed: float = _player.weak_walk_speed
		_player.weak_walk_speed = 6.0
		var missed: Array[String] = []
		var crossed := 0
		for x: float in [57.6, 59.0, 61.0, 63.0, 65.0, 67.0, 69.0, 71.0, 73.0, 75.0, 76.4]:
			for turn: float in [-0.9, 0.0, 0.9]:
				_player.global_position = Vector3(x, 1.2, edge - 3.5)
				_player.velocity = Vector3.ZERO
				await _frames(4)
				var way := Vector3.BACK.rotated(Vector3.UP, turn)
				_player.rotation.y = atan2(-way.x, -way.z)
				Input.action_press("move_forward")
				for i: int in 150:
					await physics_frame
					# Полметра за чертой: физика отдаёт перекрытие кадром позже
					if _player.global_position.z > edge + 0.6:
						crossed += 1
						if not trigger.overlaps_body(_player):
							missed.append("%s" % _player.global_position.snappedf(0.1))
						break
				Input.action_release("move_forward")
		_player.weak_walk_speed = speed
		_check("Зона финала %s поймала героя по всей ширине дороги" % from, missed.is_empty() and crossed >= 22, "пересечений %d из 33, мимо: %s" % [crossed, missed])
		for start: Array in [["левый край, спиной к пригорку", 58.0, "move_back", 0.0], ["правый край, лицом к ограде", 72.0, "move_left", PI * 0.5], ["середина", 64.0, "move_forward", PI]]:
			await _open_act(5, fate)
			_player.global_position = Vector3(start[1], 1.2, edge - 2.5)
			_player.rotation.y = start[3]
			await _wait(0.5)
			Input.action_press(start[2])
			var time := await _until(func() -> bool: return _act._dawn.is_begun, 8.0)
			Input.action_release(start[2])
			await _until(func() -> bool: return not _act._dawn.is_physics_processing(), 14.0)
			await _wait(2.4)
			var spot: Marker3D = _act._dawn.spot
			_check("Финал %s берёт сам: %s" % [from, start[0]], time < 8.0 and _player.camera.global_position.distance_to(spot.global_position) < 0.06 and (-_player.camera.global_basis.z).angle_to(-spot.global_basis.z) < 0.03 and not _act._dawn._blink.visible, "%s" % _player.global_position.snappedf(0.1))


## Обе судьбы и F9 «К рассвету»: от выхода за ограду до «Живи.» и главного меню, управление — только «вперёд».
func _check_ending() -> void:
	for fate: int in [1, 2]:
		for is_debug: bool in [false, true]:
			var title := "%s, %s" % ["SAVED" if fate == 1 else "ABANDONED", "F9 «К рассвету»" if is_debug else "от ограды"]
			if is_debug:
				_chapters.launch_debug(5, fate, 3)
				await _frames(4)
				await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
				_find()
				await _until(func() -> bool: return _player.controls_enabled, 10.0)
				_check("%s: стоит до зоны финала" % title, not _act._dawn.is_begun and _player.global_position.z < DAWN_EDGE[fate])
			else:
				await _open_act(5, fate)
				_player.global_position = OUTSIDE[fate]
				if fate == 1:
					await _walk(TO_PANORAMA.slice(1), 40.0)
			var way: Vector3 = _act._dawn.spot.global_position - _player.global_position
			if not is_debug:
				_player.rotation.y = atan2(-way.x, -way.z)
			Input.action_press("move_forward")
			var time := await _until(func() -> bool: return _act._dawn.is_begun, 60.0)
			Input.action_release("move_forward")
			_check("%s: финал начался, шёл только вперёд" % title, _act._dawn.is_begun, "%.1f с" % time)
			await _until(func() -> bool: return _chapters.is_changing_act, 40.0)
			var credits: Control = _shell.get_node("MenuLayer/CreditsScreen")
			await _until_loaded(func() -> bool: return credits.visible)
			await _until(func() -> bool: return credits.phase == 2, 40.0)
			_tap_key(KEY_ESCAPE)
			await _until(func() -> bool: return credits._last_word.modulate.a >= 1.0, 12.0)
			_check("%s: «Живи.»" % title, tr(credits._last_word.text) == "Живи." and credits._last_word.is_visible_in_tree())
			var old := _shell.get_instance_id()
			await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 0)
			_check("%s: главное меню" % title, current_scene.get_node("MenuLayer/InteractiveMenu").visible and _chapters.dawn_amber_intensity == 0.0)


## Весь финал подряд, без отладки: Мысль №8, пригорок, рассвет, текст, титры, «Живи.», меню, сохранение.
func _check_finale() -> void:
	await _open_act(5, 1)
	await _wait(5.0)
	var heard := {"count": 0, "was": false}
	var listen := func() -> void:
		var now := is_instance_valid(_hud) and _shown().contains(ROAD_THOUGHT)
		heard.count += int(now and not heard.was)
		heard.was = now
	physics_frame.connect(listen)
	_player.global_position = Vector3(54.0, 0.1, -41.0)
	var time := await _walk(TO_PANORAMA.slice(0, 2), 20.0)
	# Сначала договаривает благодарность Послушнику, мысль её не перебивает
	await _until(func() -> bool: return _shown().contains(ROAD_THOUGHT), 14.0)
	_check("Мысль №8 за аркой", _shown().contains(ROAD_THOUGHT) and tr(_act.road_thought) == ROAD_THOUGHT, _shown())
	time = await _walk(TO_PANORAMA.slice(2), 20.0)
	var dawn: Node3D = _act._dawn
	var sky: WorldEnvironment = _act.get_node("StormSky")
	var rain: Node3D = _act._rain
	_check("До зоны финала гроза ещё идёт", time >= 0.0 and not dawn.is_begun and rain.thinning == 0.0 and _chapters.dawn_amber_intensity == 0.0)
	_check("Пригорок: герой оборачивается сам", await _walk_into_dawn() and rain.thinning > 0.5 and _act.is_intro_playing)
	var strikes := {"count": 0}
	_shell.lightning.flashed.connect(func() -> void: strikes.count += 1)
	await _wait(2.4)
	var spot: Marker3D = _act.get_node("Road/DawnPanoramaSpot")
	_check("Стоит на DawnPanoramaSpot, стрелка маркера — его взгляд", _player.camera.global_position.distance_to(spot.global_position) < 0.06 and (-_player.camera.global_basis.z).angle_to(-spot.global_basis.z) < 0.03, "%s, %.3f рад" % [_player.camera.global_position - spot.global_position, (-_player.camera.global_basis.z).angle_to(-spot.global_basis.z)])
	await _until(func() -> bool: return _chapters.dawn_amber_intensity >= 1.0, 9.0)
	_check("Тучи разошлись, янтарь полный", is_equal_approx(sky.cloud_clearing, 1.0) and is_equal_approx(_chapters.dawn_amber_intensity, 1.0) and is_equal_approx(sky.dawn_amber_intensity, 1.0))
	_check("Дождя не видно и не слышно, молний больше нет", rain.thinning >= 1.0 and not rain.visible and _act._rain_sound.volume_db < -50.0 and strikes.count == 0, "%.0f дБ" % _act._rain_sound.volume_db)
	var audio: Node = root.get_node("AudioManager")
	_check("Ветер в траве и ровный выдох", audio._events[&"CalmBreath"].playing and audio.find_child("DawnWind", true, false).playing)
	_check("Алые края погасли, фонарь ушёл из кадра", (_act.get_node("Wounded/Vignette/Frame").material as ShaderMaterial).get_shader_parameter(&"strength") < 0.01 and _player.burden_lantern_drop > 0.9)
	var points: Array[Vector3] = [Vector3(16, 28, -4), Vector3(24, 22, -2), Vector3(5, 22, -2)]
	for point: Vector3 in points:
		if not _player.camera.is_position_in_frustum(point):
			_check("Собор целиком в кадре", false, str(point))
	var credits: Control = _shell.get_node("MenuLayer/CreditsScreen")
	time = await _until(func() -> bool: return _chapters.is_changing_act, 9.0)
	_check("Чистая панорама 5–6 с без текста", time >= 5.0 and time <= 6.1 and not _hud.is_line_shown(), "%.1f с" % time)
	physics_frame.disconnect(listen)
	_check("Мысль №8 прозвучала один раз", heard.count == 1, str(heard.count))
	await _until_loaded(func() -> bool: return credits.visible)
	_check("Финальный текст на чёрном, мир выгружен", credits.phase == 1 and root.disable_3d and _shell.act_level == null)
	var paragraphs: Array = credits._paragraphs.map(func(label: Label) -> String: return tr(label.text))
	_check("Финальный текст дословно", "\n\n".join(paragraphs) == FINAL_TEXT)
	await _wait(2.8)
	_check("Абзацы проявляются по одному", credits._paragraphs[0].modulate.a > 0.9 and credits._paragraphs[2].modulate.a == 0.0)
	_check("Под текстом ветер и дыхание", audio._events[&"CalmBreath"].playing and audio.find_child("DawnWind", true, false).playing)
	_check("Сохранение: игра пройдена, completed_act 5", _saved("completed_act") == 5 and _saved("current_act") == 5)
	_tap_key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc на финальном тексте ничего не ломает", credits.phase == 1 and not paused)
	await _until(func() -> bool: return not audio._events[&"CalmBreath"].playing, 12.0)
	_check("Дыхание стихло ещё под текстом, до титров", credits.phase == 1 and not audio._events[&"CalmBreath"].playing and not audio._events[&"CreditsTheme"].playing)
	await _until(func() -> bool: return credits.phase == 2, 25.0)
	await _frames(3)
	var theme: AudioStreamPlayer = audio._events[&"CreditsTheme"]
	_check("Титры: тема началась с тишины, дыхания нет", theme.playing and theme.volume_db < -20.0 and not audio._events[&"CalmBreath"].playing, "%.0f дБ" % theme.volume_db)
	var lines := ""
	for label: Label in credits.get_node("Roll").find_children("*", "Label", true, false):
		lines += tr(label.text) + "\n"
	var missing := ATTRIBUTIONS.filter(func(line: String) -> bool: return not lines.contains(line))
	_check("Титры: имена, инструменты и все атрибуции", missing.is_empty() and lines.contains("КОЛОКОЛЬНЯ ЗАТМЕНИЯ") and lines.contains("ECLIPSE BELLTOWER"), "нет: %s" % [missing])
	_check("Титры: ни прежнего имени, ни сырых версий", not lines.contains("Давид") and not lines.contains("сырые версии") and not lines.contains("демо"))
	_check("Титры: заметка автора в готической рамке", lines.contains(tr(credits.content.note)) and lines.contains("Заметка автора и благодарности") and credits._note.has_node("GothicFrame"))
	_check("Пометка про Esc сначала скрыта", credits._hint.modulate.a == 0.0)
	var speeds: Array[float] = []
	for is_held: bool in [false, true]:
		_press_key(KEY_SPACE, is_held)
		await _frames(2)
		var at: float = credits._content.position.y
		await _wait(1.0)
		speeds.append(at - credits._content.position.y)
	_check("Пробел ускоряет титры в 3 раза", absf(speeds[1] / speeds[0] - 3.0) < 0.15, str(speeds))
	_press_key(KEY_SPACE, false)
	await _wait(2.4)
	_check("Титры: тема в полный голос, ветер рассвета уступил ей", is_equal_approx(theme.volume_db, audio._base_volumes[&"CreditsTheme"]) and not audio.find_child("DawnWind", true, false).playing and not audio._events[&"CalmBreath"].playing, "%.1f дБ" % theme.volume_db)
	_check("Через 3 с в углу пометка", credits._hint.modulate.a > 0.9 and tr(credits._hint.text).contains("Esc"), tr(credits._hint.text))
	_press_key(KEY_SPACE, true)
	await _until(func() -> bool: return credits._note_left < credits.note_hold_sec, 60.0)
	_press_key(KEY_SPACE, false)
	var rect: Rect2 = credits._note.get_global_rect()
	_check("Заметка автора остановилась посреди экрана и вся видна", rect.position.y > 20.0 and rect.end.y < credits.size.y - 20.0 and absf(rect.get_center().y - credits.size.y * 0.5) < 3.0, str(rect))
	_tap_key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc: сразу к последнему слову", credits.phase == 3 and credits._last_word.modulate.a == 0.0)
	await _wait(credits.silence_fade_sec + 0.3)
	_check("Тишина: не звучит ничего", _get_sounding().is_empty(), str(_get_sounding()))
	time = await _until(func() -> bool: return credits._last_word.modulate.a > 0.0, 5.0)
	_check("Тишина на чёрном 1.8 с", time > 1.3 and time < 1.7 and not credits._hint.visible and credits._roll.modulate.a == 0.0, "ещё %.1f с после угасания" % time)
	await _until(func() -> bool: return credits._last_word.modulate.a >= 1.0, 3.0)
	_check("«Живи.»", tr(credits._last_word.text) == "Живи." and credits._last_word.is_visible_in_tree())
	time = await _until(func() -> bool: return credits._last_word.modulate.a < 1.0, 6.0)
	_check("«Живи.» держится 3.5 с", absf(time - 3.5) < 0.2, "%.1f с" % time)
	var old := _shell.get_instance_id()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 0)
	_shell = current_scene
	await _frames(5)
	var menu: Node = _shell.get_node("MenuLayer/InteractiveMenu")
	var button: Button = menu.get_node("%ContinueButton")
	_check("Главное меню, рассвет сброшен", menu.visible and _chapters.dawn_amber_intensity == 0.0 and not _chapters.is_changing_act)
	_check("«Продолжить» после финала ведёт в Акт V", button.visible and tr(button.text) == CONTINUE, tr(button.text))
	old = _shell.get_instance_id()
	button.pressed.emit()
	await _until_loaded(func() -> bool: return _chapters.current_act == 5 and current_scene.get("state") == 1)
	_find()
	await _wait(1.0)
	_check("Акт V после титров начинается заново и чисто", _player.controls_enabled and not root.disable_3d and _player.is_weak and _act.get_node("StormSky").cloud_clearing == 0.0 and _act._rain.visible and absf(_player.camera.fov - 72.0) < 0.1 and not _shell.get_node("MenuLayer/CreditsScreen").visible)


## Всё, что сейчас слышно, кроме фоновых проигрывателей на нулевой громкости.
func _get_sounding() -> Array[String]:
	var names: Array[String] = []
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound: Node in root.find_children("*", kind, true, false):
			if sound.playing and sound.volume_db > -55.0:
				names.append(String(sound.name))
	return names


## Последние шаги к пригорку: в зоне финала управление забирает сцена, герой сам доходит до верха и начинает оборачиваться.
func _walk_into_dawn() -> bool:
	var spot: Marker3D = _act.get_node("Road/DawnPanoramaSpot")
	var time := 0.0
	Input.action_press("move_forward")
	while not _act._dawn.is_begun and time < 20.0:
		var to := spot.global_position - _player.global_position
		_player.rotation.y = atan2(-to.x, -to.z)
		await physics_frame
		time += FRAME
	Input.action_release("move_forward")
	_way_time = time
	_lead_time = await _until(func() -> bool: return not _act._dawn.is_physics_processing(), 14.0)
	return _act._dawn.is_begun and not _player.controls_enabled and _flat(_player.global_position, spot.global_position) < _act._dawn.reach_distance + 0.1


func _press_key(key: Key, is_pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _tap_key(key: Key) -> void:
	_press_key(key, true)
	_press_key(key, false)


## Насколько нижние углы плиты отстоят от видимой земли, м.
func _slab_gap(slab: Node3D) -> float:
	var ground: VisibleGround = _act._ground
	var worst := 0.0
	for corner: Vector3 in [Vector3(0.7, 0, 0.33), Vector3(0.7, 0, -0.33), Vector3(-0.7, 0, 0.33), Vector3(-0.7, 0, -0.33), Vector3.ZERO]:
		var at := slab.global_transform * corner
		# Первые полметра край ещё сползает с пня
		if slab.dragged > 0.6:
			worst = maxf(worst, absf(at.y - ground.get_height(at)))
	return worst


func _shown() -> String:
	return tr(_hud.line_label.text) if _hud.is_line_shown() else ""


## Встать, посмотреть, убедиться в подсказке и нажать E.
func _press_at(point: Vector3, target: Vector3, prompt: String, is_moving: bool = true) -> void:
	await _look_from(point if is_moving else _player.global_position, target)
	if _player._current_prompt != prompt:
		_check("Подсказка «%s»" % prompt, false, "«%s»" % _player._current_prompt)
	await _tap_interact()


func _look_from(point: Vector3, target: Vector3) -> void:
	await _stand(point, target)
	await _frames(20)


func _tap_interact() -> void:
	for is_pressed: bool in [true, false]:
		_set_interact(is_pressed)
		await _frames(4)


func _set_interact(is_pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _check_arch() -> void:
	for fate: int in [1, 2, 0]:
		await _open_act(5, fate)
		_player.global_position = Vector3(54.1, 0.1, -41.0)
		await _push(Vector3.RIGHT, 3.0)
		if fate == 1:
			_check("Спасён: проём свободен и на бегу", _player.global_position.x > 57.7, str(_player.global_position.snappedf(0.1)))
			_check("Спасён: отжатая решётка видна, записка на месте", _act.get_node("Yard/DrainageArch/StateSaved/GrillePried").is_visible_in_tree() and not _act._arch_pried_shape.disabled and _act.has_node("Yard/DrainageArch/NoviceNoteSpot"))
		else:
			_check("Судьба %d: решётка под замком не пускает" % fate, _player.global_position.x < 55.9, str(_player.global_position.snappedf(0.1)))
			_check("Судьба %d: отжатой решётки и записки нет" % fate, _act._arch_pried_shape.disabled and not _act.get_node("Yard/DrainageArch/StateSaved/GrillePried").is_visible_in_tree())


## Игрок упирается во все края: через завал, брешь и терновник в 6А не пройти, с земли не упасть.
func _check_bounds() -> void:
	await _open_act(5, 2)
	_act._dawn.set_physics_process(false)
	_act._lodge._open_door()
	await _wait(1.6)
	for push: Array in PUSHES:
		var from: Vector3 = push[1]
		_player.global_position = from + Vector3.UP * 0.25
		_player.velocity = Vector3.ZERO
		await _frames(6)
		for turn: float in [0.0, 0.7, -0.7]:
			await _push((push[2] as Vector3).rotated(Vector3.UP, turn), 2.6)
		var at := _player.global_position
		var is_inside_yard := at.x < 56.1 and at.x > 23.3 and at.z < 4.0 and at.z > -61.9
		var is_on_road := (at.x > 57.0 or at.z > 49.2) and at.x > 46.4 and at.x < 77.3 and at.z > -56.5 and at.z < 72.5
		_check("Край: %s" % push[0], at.y > -0.4 and at.y < 2.6 and (is_inside_yard if from.x < 56.1 and from.z < 48.0 else is_on_road), str(at.snappedf(0.1)))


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
	_check("Колодец там же, где его видно из пролома", _place(after.get_node("Yard/Well"), after).is_equal_approx(_place(before.get_node("Roof/Courtyard/Well"), before)))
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
	for part: String in ["Yard/Cemetery", "Yard/Plants", "Yard/IronFence", "Yard/Breach", "Yard/MainGates/RubbleHandle", "Yard/MainGates/Leaves", "Yard/DrainageArch", "Yard/Lodge/Furniture", "Yard/Lodge/Door", "Yard/Lodge/StateSaved", "Yard/Lodge/StateUntouched", "Yard/Well", "Road", "Horizon", "Cathedral/Roof/SouthTower", "Cathedral/Roof/Crossing/Spire"]:
		for item: GeometryInstance3D in _act.get_node(part).find_children("*", "GeometryInstance3D", true, false):
			var path := String(_act.get_path_to(item))
			if item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not (path.contains("SouthTower") and item.name == "Stone") and path != "Yard/Well/Model/Stone":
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
	for path: String in ["Yard/MainGates/GateThoughtSpot", "Road/DawnWakeSpot", "Yard/Breach/SlabPlaceSpot", "Yard/Breach/AsideSpot", "Yard/Breach/ClimbFromSpot", "Yard/Breach/ClimbOverSpot", "Yard/DrainageArch/NoviceNoteSpot", "Road/DawnPanoramaSpot", "Road/DawnDebugSpot", "Road/RoadsideSpot", "DawnFinale/CathedralSpot"]:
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
		_act._dawn.set_physics_process(false)
		if fate == 2:
			_act._breach._plinth_blood.show()
			_act._breach._pike_blood.show()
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
		_player.global_position = Vector3(28.9, 0.1, -29.0)
		await _frames(20)
		var fallen: int = _act.get_node("BloodTrail").laid_count
		await _walk([Vector3(28.7, 0, -36.0)], 12.0)
		# Камни мостовой движок хранит только с окном: headless эту пару «капля — камень» не видит
		var trail: Node3D = _act.get_node("BloodTrail")
		var highest := 0.0
		# Только капли этой прогулки: прежние остались на полу сторожки и ступенях портала
		var fresh: Array = trail.get_children().slice(-(trail.laid_count - fallen))
		for drop: Node3D in fresh:
			highest = maxf(highest, drop.global_position.y - _act._ground.get_height(drop.global_position))
		_check("Судьба %d: капли на мостовой лежат на камнях" % fate, fresh.size() >= 3 and highest < 0.075, "%d, выше земли до %.3f м" % [fresh.size(), highest])
		await _stand(Vector3(28.7, 0, -36.6), Vector3(28.9, 0, -33.4))
		await RenderingServer.frame_post_draw
		var blood := _count_colours(root.get_texture().get_image())
		_check("Судьба %d: кровь на тропе алая" % fate, blood.x > 50 and blood.y == 0, "алых %d, чужих %d" % [blood.x, blood.y])


## Кадр рассвета: серый, алый и бледный янтарь, и янтарь только в небе. Замеры с окном.
func _check_dawn_palette() -> void:
	if DisplayServer.get_name() == "headless":
		print("ПРОПУСК  Цвет рассвета: headless не рисует, нужен запуск с окном")
		return
	_chapters.launch_debug(5, 1, 3)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	_check("До пригорка янтаря нет", (await _count_dawn()).y == 0 and (await _count_dawn()).z == 0)
	_check("Дошёл до пригорка", await _walk_into_dawn())
	var foreign := 0
	for i: int in 6:
		foreign += (await _count_dawn()).z
		await _wait(1.2)
	_check("Пока светает, чужого цвета нет", foreign == 0, "%d" % foreign)
	await _until(func() -> bool: return _chapters.dawn_amber_intensity >= 1.0, 10.0)
	await _wait(0.5)
	var count := await _count_dawn()
	var size := root.get_texture().get_size()
	var share := count.y / (size.x * size.y)
	_check("Рассвет: янтарь виден и остаётся полосой", share > 0.015 and share < 0.16, "%.1f%% кадра" % (share * 100.0))
	_check("Рассвет: чужого цвета нет", count.z == 0, "алых %d, янтарных %d, чужих %d" % [count.x, count.y, count.z])
	# Небо заменено чёрным, рассвет остаётся полным: любая янтарная точка теперь лежала бы на соборе, ограде или земле
	var sky: WorldEnvironment = _act.get_node("StormSky")
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color.BLACK
	await _frames(4)
	count = await _count_dawn()
	_check("Собор, ограда и земля остаются тушью", count.y == 0 and count.x < 2000 and count.z == 0 and _chapters.dawn_amber_intensity == 1.0, "янтарных без неба %d, алых %d" % [count.y, count.x])


## x — алых, y — янтарных, z — точек любого другого цвета.
func _count_dawn() -> Vector3i:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	var count := Vector3i.ZERO
	for i: int in range(0, data.size(), 3):
		var r := data[i]
		var g := data[i + 1]
		var b := data[i + 2]
		if r == g and g == b:
			continue
		if r > g and r > b and absi(g - b) <= 3:
			count.x += 1
		# Янтарь: синего меньше всего, зелёный ближе к красному, насыщенность приглушённая
		elif r >= g and g >= b and r - g <= g - b + 2 and r - b <= 0.5 * r + 2:
			count.y += 1
		else:
			count.z += 1
	return count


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
	_tap_key(KEY_F9)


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
