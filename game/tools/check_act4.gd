extends SceneTree
## Автопроверка Акта IV: переход и сохранение, панель отладки, приход Звонаря, часовой привод трапа, проход пешком от врат до звонницы и по крыше, обход и погоня по ярусам, карманы, записка, свет и цвет, круг вокруг колокола, схватка на звоннице и её контрольная точка, обрушение настила и замедление, ливень по ярусам, гроза у двери на крышу, ложное чудо, наезд взгляда и Послушник во дворе, лестница башенки и спуск, чистота кладки и перил.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act4.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- save, -- dev, -- arrival, -- trap, -- walk, -- roof, -- patrol, -- chase, -- pockets, -- look, -- belfry, -- duel, -- retry, -- slow, -- rain, -- build, -- slide, -- banner, -- storm, -- miracle, -- sky, -- novice, -- descent, -- palette в конце команды.
## Цвет кадра headless не рисует: часть palette нужна ещё раз с окном, той же командой без --headless.
## Аргумент запуска проверяется отдельно: -- arg --act=4

const FRAME: float = 1.0 / 60.0
const LOAD_LIMIT_MS: int = 40000
## Через все четыре яруса около 125 м.
const CHASE_LIMIT: float = 60.0
const PATROL_LIMIT: float = 150.0
const FLOORS: Array[float] = [0.0, 7.0, 14.0, 21.0]
## Доля обхода, когда вспышка выдала бы игрока, %: в нише и за работой у механизма.
const NICHE_EXPOSURE: float = 6.5
## Замер ±1 %: на площадке марша Звонарь то задержится на полсекунды, то нет.
const WORK_EXPOSURE: float = 22.0
## Клин и стопор вместе с переходом между ними — около 6 с. Столько и ещё столько же механизм должен быть вне взгляда подряд.
const WORK_WINDOW: float = 12.0
## Предельный конус лампы, градусов.
const MAX_CONE: float = 60.0
const TITLE: String = "АКТ IV — СВЕТ, КОТОРОГО НЕ ЖДАЛИ"
const NOTE: String = "За окном серело. Я ударил в колокол. Снова черно. Рук не чую. Верёвку забрал. Колокол надо уронить."
## Путь игрока от врат до настила яруса 2, оттуда к клину и стопору.
const TO_TIER_2: Array[Vector3] = [Vector3(2.6, 0, -3.2), Vector3(3.0, 0, 2.6), Vector3(4.4, 0, 4.6), Vector3(3.0, 0, 4.6), Vector3(-4.6, 3.5, 4.6), Vector3(-4.6, 7, -4.4)]
const TO_WEDGE: Array[Vector3] = [Vector3(2.6, 7, -4.2), Vector3(3.2, 7, -1.9)]
const TO_PAWL: Array[Vector3] = [Vector3(3.0, 7, 2.2)]
const TO_TIER_3: Array[Vector3] = [Vector3(3.6, 7, 4.3), Vector3(2.6, 7, 4.6), Vector3(-4.6, 10.5, 4.6), Vector3(-4.6, 14, -4.4)]
const TO_BELFRY: Array[Vector3] = [Vector3(-2.8, 14, -4.3), Vector3(-2.4, 14, -3.1), Vector3(3.0, 14, -3.1), Vector3(3.2, 14, 2.4), Vector3(4.5, 14, 4.6), Vector3(-4.6, 17.5, 4.6), Vector3(-4.6, 21, -4.4)]
const TO_ROOF_DOOR: Array[Vector3] = [Vector3(3.4, 21, -4.2), Vector3(4.3, 21, -5.0)]
## По северному желобу, через конёк у горгульи, по южному желобу к башенке.
const RING: Array[Vector3] = [Vector3(3.7, 21, -3.7), Vector3(3.7, 21, 3.7), Vector3(-2.84, 21, 3.7), Vector3(-2.84, 21, -3.7)]
const AXE_SPOT: Vector3 = Vector3(2.4, 21.05, -3.7)
const WEDGE_SPOT: Vector3 = Vector3(-2.6, 21.05, 3.5)
const PIN_SPOT: Vector3 = Vector3(3.1, 21.05, 0.0)
## Марш: низ, верх и сторона перил. Конец — на полу за краем марша, мимо столба; старт — на SLIDE_INSET ближе, уже у перил.
const SLIDES: Dictionary[String, Array] = {
	"A": [Vector3(4.3, 0.0, 4.6), Vector3(-4.3, 3.5, 4.6), Vector3(0.0, 0.0, -1.0)],
	"B": [Vector3(-4.6, 3.5, 4.3), Vector3(-4.6, 7.0, -4.3), Vector3(1.0, 0.0, 0.0)],
}
const SLIDE_ANGLE: float = 35.0
const SLIDE_INSET: float = 1.1
## Предел изменения подъёма между соседними кадрами. На переходе с пола на пандус бегом оно само около 0.03 м.
const SLIDE_JERK: float = 0.045
const PALETTE_VIEWS: Array[Array] = [
	[Vector3(-2.6, 21.05, -4.2), Vector3(2.0, 22.5, -2.0), "звонница"],
	[Vector3(3.8, 21.05, 3.8), Vector3(0.0, 23.0, 0.0), "колокол"],
	[Vector3(4.55, 21.05, -9.5), Vector3(10.7, 24.0, -27.9), "крыша"],
	[Vector3(16.95, 21.05, -32.9), Vector3(55.0, 1.0, -37.0), "двор из пролома"],
	[Vector3(3.6, 21.05, 0.4), Vector3(2.3, 22.6, 1.1), "крюк на раме"],
]
const DESCENT_PROMPT: String = "E — выйти во двор собора"
const RAIL_MODELS: Array[String] = ["act4_rail_stone_2", "act4_rail_stone_4", "act4_rail_stone_7", "act4_rail_oak_2", "act4_rail_oak_4", "act4_rail_oak_7", "act4_rail_post", "act4_stair_stone"]
## Эти меши замкнуты целиком: на каждое ребро приходится встречное.
const CLOSED_MODELS: Array[Array] = [["act4_rail_stone_2", "Rail"], ["act4_rail_stone_4", "Rail"], ["act4_rail_stone_7", "Rail"], ["act4_rail_post", "Rail"], ["act4_stair_stone", "Rail"], ["act4_roof_door", "Oak"], ["act4_yard_door", "Oak"], ["act4_deck_threshold", "Oak"]]
## Глаза игрока на пути по крыше: порог, северный желоб, конёк, южный желоб.
const ECLIPSE_SPOTS: Array[Vector3] = [Vector3(4.6, 22.65, -7.0), Vector3(4.6, 22.65, -12.0), Vector3(4.6, 22.65, -20.0), Vector3(4.6, 22.65, -26.0), Vector3(7.7, 24.2, -24.0), Vector3(10.7, 25.4, -14.0), Vector3(10.7, 25.4, -20.0), Vector3(10.7, 25.4, -26.0), Vector3(13.7, 24.2, -28.0), Vector3(16.8, 22.65, -28.0), Vector3(16.8, 22.65, -34.0)]
const ROOF_THOUGHT: String = "Смотрит. Но рук не подаст."
const WOUND_THOUGHT: String = "Больно. Значит, я ещё здесь."
const ROOF: Array[Vector3] = [Vector3(4.55, 21, -8.5), Vector3(4.55, 21, -29.6), Vector3(10.7, 24, -29.8), Vector3(16.85, 21, -29.8), Vector3(16.85, 21, -39.2)]

var _failed: int = 0
var _total: int = 0
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _hud: Node
var _chapters: Node
var _bellringer: CharacterBody3D
var _perception: Node3D
var _clockwork: Node3D
var _gate: Node3D
var _ai_states: Dictionary
var _caught: bool = false
## Сколько кадров Звонарь был внутри камня или мебели и где впервые.
var _inside_frames: int = 0
var _inside_spot: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	var parts := OS.get_cmdline_user_args()
	var steps: Dictionary[String, Callable] = {
		"save": _check_save, "dev": _check_dev_panel, "arrival": _check_arrival, "trap": _check_trap, "walk": _check_walk,
		"roof": _check_roof, "patrol": _check_patrol, "chase": _check_chase, "pockets": _check_pockets, "look": _check_look,
		"belfry": _check_belfry, "duel": _check_duel, "retry": _check_retry, "slow": _check_slow_motion, "rain": _check_rain, "build": _check_build, "slide": _check_slide, "banner": _check_banner, "storm": _check_storm, "miracle": _check_miracle, "sky": _check_sky, "novice": _check_novice, "descent": _check_descent, "palette": _check_palette,
	}
	if "arg" in parts:
		_check("Аргумент --act=4: отладочный запуск с записями паломника", _chapters._direct_act == 4 and _chapters.is_debug_launch and _chapters.has_journal)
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


## Настоящий переход из Акта III, запись на диск, «Продолжить» и сохранения прежних фаз.
func _check_save() -> void:
	_check("Автотест не трогает сохранение игрока", _chapters._save_path != _chapters.SAVE_PATH and _chapters._save_path.contains("test"))
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	_chapters.launch_standalone(3)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_chapters.novice_fate = 1
	_chapters.has_journal = true
	var journal: CanvasLayer = current_scene.get_node("JournalOverlay")
	journal.record("О СУДЬЕ", "Текст")
	await _chapters.change_act(4)
	_find()
	_check("Переход: Акт IV, Акт III выгружен", _chapters.current_act == 4 and _shell.find_children("Act3*", "", true, false).is_empty())
	_check("Переход: судьба и записи паломника при игроке, листы чистые", _chapters.novice_fate == 1 and _chapters.has_journal and journal.get_node("%Entries").get_child_count() == 0)
	_check("Сохранено: акт 4, судьба, записи", _saved("current_act") == 4 and _saved("novice_fate") == 1 and _saved("has_journal") == true)
	_check("До ранения алый канал выключен", _chapters.red_accent_intensity == 0.0 and _chapters.dawn_tint_intensity == 0.0)
	_check("Камера видит шпиль", _player.camera.far == _act.camera_far)
	var far: float = _act._previous_far
	await _continue_from_title("АКТ IV: «Продолжить»")
	_check("Дальность камеры Акта IV из другого акта не остаётся", far > 0.0 and far < _act.camera_far)
	# Сохранение фазы 4В: Акт III пройден, а Акта IV в игре ещё не было
	for completed: int in [3, 0]:
		var file := ConfigFile.new()
		file.set_value("progress", "current_act", 3)
		file.set_value("progress", "novice_fate", 2)
		file.set_value("progress", "has_journal", true)
		if completed > 0:
			file.set_value("progress", "completed_act", completed)
		file.save(_chapters._save_path)
		_chapters._read_save()
		_check("Прежнее сохранение, %s" % ("Акт III пройден: продолжаем с Акта IV" if completed > 0 else "Акт III не пройден: продолжаем с него"), _chapters.saved_act == (4 if completed > 0 else 3) and _chapters._saved_fate == 2 and _chapters._saved_has_journal)
	# Сборка 4В писала рубеж, но «Записей паломника» ещё не знала
	for completed: int in [3, 0]:
		var file := ConfigFile.new()
		file.set_value("progress", "current_act", 3)
		if completed > 0:
			file.set_value("progress", "completed_act", completed)
		file.save(_chapters._save_path)
		_chapters._read_save()
		_check("Сохранение без ключа записей, %s" % ("Акт IV: они при игроке" if completed > 0 else "Акт III: книжка ждёт у входа"), _chapters._saved_has_journal == (completed > 0))
	_check("Файл игрока не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)


func _continue_from_title(title: String) -> void:
	_chapters.return_to_title()
	await _wait(0.5)
	_chapters._read_save()
	_shell = current_scene
	var button: Button = _shell.get_node("MenuLayer/InteractiveMenu/%ContinueButton")
	_shell._main_menu.open(_chapters.saved_act)
	_check(title + ": кнопка меню", button.visible and tr(button.text) == "Продолжить (Акт IV)", tr(button.text))
	var old := _shell.get_instance_id()
	button.pressed.emit()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
	await _wait(1.2)
	_find()
	_check(title + ": игрок у врат, судьба и записи на месте", _chapters.current_act == 4 and _player.controls_enabled and _player.global_position.distance_to(_act.entry_point.global_position) < 0.5 and _chapters.novice_fate == 1 and _chapters.has_journal)


func _check_dev_panel() -> void:
	var file := ConfigFile.new()
	file.set_value("progress", "current_act", 2)
	file.save(_chapters._save_path)
	_chapters._read_save()
	var save := FileAccess.get_file_as_bytes(_chapters._save_path)
	_chapters.return_to_title()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 0)
	await _frames(3)
	_press_f9()
	await _frames(2)
	var panel: CanvasLayer = current_scene.get_node("DevPanel")
	var button: Button = panel._act_buttons[3]
	_check("Панель F9: кнопка «Акт IV (Колокольня)»", panel.visible and tr(button.text) == "Акт IV (Колокольня)" and button.is_visible_in_tree(), tr(button.text))
	(panel._fate_buttons[2] as Button).button_pressed = true
	var old := current_scene.get_instance_id()
	button.pressed.emit()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
	await _wait(1.2)
	_find()
	_check("Из панели: Акт IV, судьба, записи паломника, отладочная пометка", _chapters.current_act == 4 and _chapters.novice_fate == 2 and _chapters.has_journal and _chapters.is_debug_launch)
	_check("Из панели: сохранение не тронуто", FileAccess.get_file_as_bytes(_chapters._save_path) == save)
	_check("В отладочном запуске дверь на крышу заперта, как в игре", not _act.get_node("Interactables/RoofDoor").is_unlocked)
	_press_f9()
	await _frames(2)
	_check("F9 в Акте IV: выбрана его кнопка", root.gui_get_focus_owner() == current_scene.get_node("DevPanel")._act_buttons[3])
	var belfry: Button = current_scene.get_node("DevPanel")._belfry_button
	_check("F9: кнопка «На звонницу (Ярус 4)»", tr(belfry.text) == "На звонницу (Ярус 4)" and belfry.is_visible_in_tree())
	old = current_scene.get_instance_id()
	belfry.pressed.emit()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
	await _wait(1.2)
	_find()
	_check("Со звонницы: игрок у входа, трап лежит, точка возрождения здесь", _player.global_position.distance_to(_belfry_spot()) < 0.5 and _clockwork.is_lowered() and _chapters._checkpoint_marker == _act.get_path_to(_act.get_node("SpawnPoints/CheckpointBelfry")) and _act._navigation.navigation_mesh == _act.lowered_navmesh)
	_check("Со звонницы: Звонаря нет, сохранение не тронуто", not _bellringer.visible and _act._emerge_left < 0.0 and FileAccess.get_file_as_bytes(_chapters._save_path) == save)
	await _check_roof_button(save)
	_chapters.return_to_title()
	await _wait(0.5)


## «На крышу (5В)»: схватка позади, рана, открытая дверь, судьба Послушника из панели.
func _check_roof_button(save: PackedByteArray) -> void:
	_press_f9()
	await _frames(2)
	var panel: CanvasLayer = current_scene.get_node("DevPanel")
	(panel._fate_buttons[1] as Button).button_pressed = true
	_check("F9: кнопка «На крышу (5В)»", tr(panel._roof_button.text) == "На крышу (5В)" and panel._roof_button.is_visible_in_tree())
	var old := current_scene.get_instance_id()
	panel._roof_button.pressed.emit()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
	await _wait(1.2)
	_find()
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	var duel: Node3D = _act._duel
	_check("На крышу: рана, алый, Звонарь повержен, судьба из панели", _chapters.player_wounded and _chapters.bellringer_defeated and _chapters.red_accent_intensity == 1.0 and _chapters.novice_fate == 1)
	_check("На крышу: дверь распахнута, игрок у порога", door.is_open and door._shape.disabled and _player.global_position.distance_to(_act.get_node("SpawnPoints/RoofLaunch").global_position) < 0.5)
	_check("На крышу: колокол на дне, топора и Звонаря нет, кровь у крюка", duel.bell.is_fallen and duel.bell._swing.global_position.y < 10.0 and not duel._axe.visible and not _bellringer.visible and duel._hook_blood.visible)
	_check("На крышу: сохранение не тронуто", _chapters.is_debug_launch and FileAccess.get_file_as_bytes(_chapters._save_path) == save)
	_check("На крышу: выйти можно сразу", await _walk([Vector3(4.55, 21, -8.0)], 4.0), str(_player.global_position))
	await _wait(8.0)
	_check("На крышу: Звонарь не приходит", not _bellringer.visible and _act._emerge_left < 0.0)


## Врата за спиной, вспышка, титр, приход Звонаря по высоте и по времени.
func _check_arrival() -> void:
	await _open_act(4)
	var flash := {"count": 0, "title_before": false}
	_shell.lightning.flashed.connect(func() -> void: flash.count += 1)
	await _until(func() -> bool:
		flash.title_before = flash.title_before or _hud.act_title.visible
		return flash.count > 0, 4.0)
	_check("Вход: вспышка раньше титра", flash.count == 1 and not flash.title_before)
	await _wait(_act.act_title_delay + 0.3)
	_check("Вход: титр", _hud.act_title.visible and tr(_act.act_title) == TITLE, tr(_act.act_title))
	_check("Врата за спиной закрыты", absf(angle_difference(_gate.get_node("LeafLeft").rotation.y, _gate._left_yaw)) < 0.001 and _gate.collision_layer == _gate.closed_layer)
	_check("Звонаря в башне ещё нет", not _bellringer.visible and _bellringer.ai_state == _ai_states["INACTIVE"])
	_shell.lightning.set_process(false)
	await _walk([Vector3(0.0, 0.0, -5.2), Vector3(0.0, 0.0, -9.0)], 3.0)
	_check("Сквозь врата игрок не проходит", _player.global_position.z > -7.4, "z %.2f" % _player.global_position.z)
	# По времени: игрок остался внизу, но в стороне
	_player.set_physics_process(false)
	_player.global_position = Vector3(6.2, 0.05, 0.0)
	_player.set_lantern_open(false)
	var chimes := {"count": 0, "was": false}
	var count := func() -> void:
		var is_playing: bool = _bellringer.chime_3d.playing and not _bellringer.visible
		chimes.count += int(is_playing and not chimes.was)
		chimes.was = is_playing
	physics_frame.connect(count)
	var left: float = _act._emerge_left
	var time := await _until(func() -> bool: return _bellringer.visible, _act.emerge_max_wait + 2.0)
	_check("Игрок медлит внизу: Звонарь приходит по времени", absf(time - left) < 0.3, "%.1f с" % time)
	_check("Перед приходом слышен колокольчик", chimes.count >= 1, "%d" % chimes.count)
	physics_frame.disconnect(count)
	await _frames(3)
	_check("Створки едва тронулись: взгляд сквозь них не проходит", _gate.collision_layer == _gate.closed_layer)
	physics_frame.connect(_track_inside)
	time = await _until(func() -> bool: return _bellringer.global_position.z > -5.0, 8.0)
	_check("Звонарь проходит во врата", time < 6.0, "%.1f с" % time)
	_report_inside("Врата")
	await _wait(_gate.stay_open_sec + _gate.close_duration + 0.5)
	_check("Врата за ним закрылись", _gate.collision_layer == _gate.closed_layer and absf(angle_difference(_gate.get_node("LeafRight").rotation.y, _gate._right_yaw)) < 0.001)
	# По высоте
	await _open_act(4)
	_shell.lightning.set_process(false)
	_player.set_physics_process(false)
	await _wait(1.0)
	_player.global_position = Vector3(-4.6, 7.05, -4.4)
	time = await _until(func() -> bool: return _bellringer.visible, 6.0)
	_check("Игрок поднялся: Звонарь приходит следом", absf(time - _act.emerge_chimes_sec.x) < 0.3, "%.1f с" % time)
	_check("Мысль о поднятой лестнице", tr(_hud.thought_label.text) == tr(_act.trap_thought) if "thought_label" in _hud else _act._is_trap_seen)
	# Возрождение
	_act.reset_to_checkpoint()
	await _frames(2)
	_check("После гибели: Звонаря нет, врата закрыты", not _bellringer.visible and _gate.collision_layer == _gate.closed_layer)
	time = await _until(func() -> bool: return _bellringer.visible, 10.0)
	_check("После гибели он возвращается не сразу", absf(time - _act.respawn_grace_sec) < 0.3, "%.1f с" % time)


## Клин и стопор настоящим удержанием E: сначала неверно, потом верно. Все детали обязаны двигаться согласованно.
func _check_trap() -> void:
	await _open_quiet_act()
	var noises: Array[Vector2] = []
	_clockwork.noise_made.connect(func(point: Vector3, radius: float) -> void: noises.append(Vector2(point.y, radius)))
	var states: Dictionary = _clockwork.get_script().get_script_constant_map()["State"]
	var map: RID = _bellringer._agent.get_navigation_map()
	var upper := Vector3(-4.3, 14.0, -4.3)
	_check("Трап поднят: Звонарю наверх пути нет", _path_miss(map, Vector3(0.6, 0.0, -4.0), upper) > 3.0)
	await _stand(Vector3(3.1, 7.05, 2.3), _clockwork.get_node("PawlHandle").global_position)
	_check("Стопор: подсказка", _prompt() == "E — сорвать стопор", _prompt())
	await _hold(1.5)
	_check("Стопор до клина не поддаётся", _clockwork.state == states["WEDGED"] and noises.size() == 1 and noises[0].y == _clockwork.jam_noise_radius and is_zero_approx(_clockwork._angle))
	await _stand(Vector3(3.1, 7.05, -1.9), _clockwork.get_node("WedgeHandle").global_position)
	_check("Клин: подсказка", _prompt() == "E — расшатать клин", _prompt())
	await _hold(0.6)
	await _frames(3)
	_check("Клин отпустили рано: он на месте", _clockwork.state == states["WEDGED"] and _clockwork._wedge.position.is_equal_approx(_clockwork._wedge_rest))
	await _hold(1.7)
	await _wait(0.6)
	_check("Клин выбит: лежит на настиле, трап просел на храповик", _clockwork.state == states["LATCHED"] and absf(_clockwork._wedge.global_position.y - 7.1) < 0.1 and is_equal_approx(rad_to_deg(_clockwork._angle), _clockwork.jerk_angle_deg))
	_check("Клин: лязг", noises.size() == 2 and noises[1].y == _clockwork.wedge_noise_radius)
	_check("Клин больше не берётся", _prompt() == "", _prompt())
	# Под трапом
	_player.global_position = Vector3(3.6, 7.05, 4.2)
	await _frames(10)
	await _stand(Vector3(3.6, 7.05, 4.0), _clockwork.get_node("PawlHandle").global_position)
	await _hold(1.6)
	_check("Из-под трапа стопор не сорвать", _clockwork.state == states["LATCHED"], _prompt())
	await _stand(Vector3(3.1, 7.05, 2.2), _clockwork.get_node("PawlHandle").global_position)
	var rest: float = _clockwork._counterweight.position.y
	var wheel: float = _clockwork._great_wheel.rotation.x
	var second: float = _clockwork._second_wheel.rotation.x
	await _hold(1.25)
	_check("Стопор сорван: трап пошёл вниз", _clockwork.state == states["FALLING"])
	await _frames(20)
	_check("Пока трап летит, под него не войти", not _clockwork._drop_barrier.disabled)
	var landed := await _until(func() -> bool: return _clockwork.state == states["LOWERED"], 3.0)
	await _wait(0.6)
	_check("Трап лёг", _clockwork.is_lowered() and is_equal_approx(rad_to_deg(_clockwork._angle), _clockwork.lowered_angle_deg) and _clockwork._drop_barrier.disabled, "за %.2f с" % (landed + 0.33))
	var foot: Vector3 = _clockwork._trap.to_global(Vector3(7.38, 0.0, 0.0))
	_check("Низ трапа на настиле яруса 2", absf(foot.y - 7.0) < 0.02 and foot.x < 3.1, "%s" % foot)
	var rise: float = _clockwork._counterweight.position.y - rest
	var turn: float = absf(_clockwork._great_wheel.rotation.x - wheel)
	_check("Противовес взлетел, колёса повернулись по числу зубьев", rise > 2.5 and turn > 1.5 and is_equal_approx(absf(_clockwork._second_wheel.rotation.x - second), turn * 44.0 / 20.0), "груз %.2f м, колесо %.2f рад" % [rise, turn])
	_check("Цепи держатся за проушины", _chain_end(_clockwork._trap_chain).distance_to(_clockwork._trap_eye.global_position) < 0.02 and _chain_end(_clockwork._weight_chain).distance_to(_clockwork._counterweight.global_position) < 0.08)
	_check("Грохот слышен по всей башне", noises.back() == Vector2(_clockwork._trap_foot.global_position.y, 50.0))
	await _wait(0.5)
	_check("Трап лежит: путь до звонницы есть", _path_miss(map, Vector3(0.6, 0.0, -4.0), upper) < 0.4 and _path_miss(map, Vector3(0.6, 0.0, -4.0), Vector3(-3.0, 21.0, -4.3)) < 0.4)
	_check("Контрольная точка на ярусе 2", _chapters._checkpoint_marker == _act.get_path_to(_act.get_node("SpawnPoints/CheckpointTrap")))
	# Записка Предшественника
	var note: Node3D = _act.get_node("Interactables/PredecessorNote")
	_player.set_lantern_open(false)
	await _wait(0.3)
	await _stand(note.to_global(Vector3(0.2, 0.05, 1.7)), note.to_global(Vector3(0.3, 0.4, 0.1)))
	_check("Записка: без света не читается", _prompt() == tr(note.prompt_dark), _prompt())
	_player.set_lantern_open(true)
	await _wait(0.4)
	_tap("interact")
	await _wait(0.4)
	var entries: Node = _shell.get_node("JournalOverlay").get_node("%Entries")
	_check("Записка: карточка, не длиннее 20 слов, сразу в записях", note.card.is_open and tr(note.card.caption) == NOTE and NOTE.split(" ", false).size() <= 20 and entries.get_child_count() == 1 and tr(entries.get_child(0).get_node("Text").text) == NOTE, "%d слов" % NOTE.split(" ", false).size())
	_place_bellringer(_player.global_position + Vector3(-2.0, 0.0, 0.0), 0.0)
	_bellringer.ai_state = _ai_states["PATROL"]
	await _frames(4)
	_check("Записка: Звонарь рядом захлопывает её", not note.card.is_open)
	# Гибель на лету
	await _open_quiet_act()
	_clockwork._knock_wedge_out()
	await _wait(0.4)
	_clockwork._release_pawl()
	await _wait(0.4)
	_act.reset_to_checkpoint()
	await _wait(0.4)
	_check("Гибель, пока трап падал: он уже лежит, путь открыт", _clockwork.is_lowered() and is_equal_approx(rad_to_deg(_clockwork._angle), _clockwork.lowered_angle_deg) and _act._navigation.navigation_mesh == _act.lowered_navmesh)


## От врат до запертой двери на крышу одними клавишами ходьбы, вместе с клином и стопором.
func _check_walk() -> void:
	await _open_quiet_act()
	_check("Пешком: ярус 1 → 2", await _walk(TO_TIER_2, 30.0), str(_player.global_position))
	_check("Пешком: к клину", await _walk(TO_WEDGE, 12.0), str(_player.global_position))
	await _stand(_player.global_position, _clockwork.get_node("WedgeHandle").global_position)
	await _hold(1.7)
	_check("Пешком: к стопору", await _walk(TO_PAWL, 8.0), str(_player.global_position))
	await _stand(_player.global_position, _clockwork.get_node("PawlHandle").global_position)
	await _hold(1.25)
	await _wait(2.2)
	_check("Пешком: трап упал", _clockwork.is_lowered())
	_check("Пешком: по трапу на ярус 3", await _walk(TO_TIER_3, 25.0), str(_player.global_position))
	_check("Пешком: мимо Предшественника на звонницу", await _walk(TO_BELFRY, 35.0), str(_player.global_position))
	_check("Пешком: к двери на крышу", await _walk(TO_ROOF_DOOR, 12.0), str(_player.global_position))
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	await _stand(_player.global_position, door.global_position + Vector3.UP * 1.5)
	_check("Дверь на крышу заперта", _prompt() == root.get_node("GameSettings").fill_keys(tr(door.prompt_locked)), _prompt())
	_tap("interact")
	await _frames(4)
	_check("Звонница: контрольная точка у входа", _chapters._checkpoint_marker == _act.get_path_to(_act.get_node("SpawnPoints/CheckpointBelfry")))
	_check("Дверь на крышу: мысль, створка на месте", not door.is_open and _hud.is_line_shown())
	# Края: сквозь перила и балки не провалиться
	var fell: Array[Vector3] = []
	for height: float in FLOORS.slice(1):
		for i: int in 16:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			_player.global_position = Vector3(2.9, height + 0.05, 0.0) if i < 8 else Vector3(-2.8, height + 0.05, 0.0)
			_player.velocity = Vector3.ZERO
			await _push(direction, 1.1)
			if _player.global_position.y < height - 0.3:
				fell.append(_player.global_position)
	_check("С ярусов не свалиться", fell.is_empty(), str(fell))


## Засов сорван: дверь открыта, крыша, горгулья, парапет, спуск и экран конца акта.
func _check_roof() -> void:
	_chapters.launch_debug(4, 1)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	_shell.lightning.set_process(false)
	_hold_emergence()
	await _wait(3.0)
	_check("Внизу крыша не рисуется", not _act._roof.visible)
	_player.global_position = Vector3(4.3, 21.05, -4.6)
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	door.burst_open()
	await _wait(door.bar_drop_duration + door.ajar_duration + 0.2)
	await _stand(_player.global_position, door.global_position + Vector3.UP * 1.5)
	_check("Дверь: «E — выйти на крышу»", _prompt() == "E — выйти на крышу" and _act._roof.visible, _prompt())
	_tap("interact")
	await _wait(door.open_duration + 0.3)
	_check("Крыша пешком: желоб, конёк у горгульи, южный желоб", await _walk(ROOF, 45.0), str(_player.global_position))
	# Башенка: винтовая лестница вниз и обратно настоящим шагом
	var steps := _get_turret_path()
	_check("Башенка: вниз по ступеням без заминок", await _walk(steps, 25.0) and _player.global_position.y < 17.0, str(_player.global_position))
	await _stand(_player.global_position, _act.get_node("Interactables/Descent").global_position)
	_check("Спуск: подсказка у нижней двери", _prompt() == DESCENT_PROMPT, _prompt())
	steps.reverse()
	steps.append(ROOF[-1])
	_check("Башенка: обратно наверх", await _walk(steps, 25.0), str(_player.global_position))
	_report_walls("Крыша", Vector3(4.55, 21.0, -20.0))
	# С крыши не упасть
	var fell: Array[Vector3] = []
	for spot: Vector3 in [Vector3(4.55, 21.05, -20.0), Vector3(16.85, 21.05, -20.0), Vector3(10.7, 24.0, -10.0), Vector3(10.7, 24.1, -40.0), Vector3(4.55, 21.05, -41.5), Vector3(16.85, 21.05, -37.5), Vector3(16.85, 21.05, -8.5)]:
		for i: int in 4:
			_player.global_position = spot
			_player.velocity = Vector3.ZERO
			await _push(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0), 4.0)
			if _player.global_position.y < 20.8:
				fell.append(_player.global_position)
	_check("С крыши не упасть", fell.is_empty(), str(fell))
	var gargoyle: Vector3 = (_act.get_node("Roof/Gargoyle") as Node3D).global_position + Vector3.UP * 2.0
	var query := PhysicsRayQueryParameters3D.create(Vector3(4.3, 22.6, -6.9), gargoyle, 17)
	var hit := root.world_3d.direct_space_state.intersect_ray(query)
	_check("Горгулья видна прямо из двери", hit.is_empty() or (hit.position as Vector3).distance_to(gargoyle) < 1.2)


## Такт 1: разрыв туч, столб и затишье издали, распад вблизи, одна мысль.
func _check_miracle() -> void:
	await _open_roof(1)
	var miracle: Node3D = _act._miracle
	var phases: Dictionary = miracle.get_script().get_script_constant_map()["Phase"]
	var ambience := AudioServer.get_bus_index(&"Ambience")
	var loud := AudioServer.get_bus_volume_db(ambience)
	var thoughts: Array[int] = [0]
	_hud.line_panel.visibility_changed.connect(func() -> void: thoughts[0] += int(_hud.line_panel.visible and tr(_hud.line_label.text).contains(ROOF_THOUGHT)))
	_check("Такт 1: в дверях чуда ещё нет", miracle.phase == phases["WAITING"] and not miracle._shaft.visible and miracle.amount == 0.0)
	await _stand(_player.global_position, Vector3(4.3, 22.6, 5.0))
	await _stand(Vector3(4.55, 21.05, -9.6), Vector3(4.55, 22.6, 0.0))
	await _wait(3.5)
	_check("Такт 1: спиной к горгулье свет не встаёт", miracle.phase == phases["WAITING"] and _act._roof_storm.has_struck)
	await _stand(_player.global_position, miracle.gargoyle.global_position + Vector3.UP * 1.5)
	await _until(func() -> bool: return miracle.phase == phases["SHINING"], 2.0)
	await _wait(miracle.open_sec + 0.2)
	_check("Такт 1: белого контура у горгульи нет", miracle.sculpt.get_instance_shader_parameter(&"shown") == 0.0)
	_check("Такт 1: взгляд вдоль конька раскрывает тучи и столб", miracle.amount == 1.0 and miracle._shaft.visible and miracle.sky._material.get_shader_parameter(&"rent") == 1.0)
	_check("Такт 1: ветер и ливень стихли, но не до нуля", AudioServer.get_bus_volume_db(ambience) < loud - 10.0 and AudioServer.get_bus_volume_db(ambience) > -60.0 and miracle.wind.volume_db < miracle._wind_db - 10.0, "%.0f дБ" % (AudioServer.get_bus_volume_db(ambience) - loud))
	var rain: AudioStreamPlayer = _act._rain_sound
	_check("Такт 1: ливень и глохнет, и слабеет", rain._filter.cutoff_hz < 1500.0, "%.0f Гц" % rain._filter.cutoff_hz)
	# Ливень уходит на второй план, но слышен: струи в столбе света видны
	_check("Такт 1: шум ливня уходит вместе с ветром до −17 дБ, но не пропадает", rain.volume_db > -18.0 and rain.volume_db < -16.5 and rain.playing, "%.1f дБ" % rain.volume_db)
	var sculpt: MeshInstance3D = _act.get_node("Roof/Gargoyle/Model/BrokenGargoyle")
	_check("Такт 1: горгулья — чёрный силуэт", sculpt.get_instance_shader_parameter(&"silhouette") == 1.0)
	# Силуэт стоит в луче с любого места желоба, откуда виден столб: иначе вблизи чёрная фигура пропала бы на чёрном небе
	var foot: Vector3 = miracle.global_position
	var axis: Vector3 = foot.direction_to(miracle._top.global_position)
	var torso: Vector3 = miracle.gargoyle.global_position + Vector3.UP * 2.0
	var worst := 0.0
	for z: float in range(-12, -26, -1):
		var eyes := Vector3(4.55, 22.63, z)
		var side := eyes.direction_to(torso).cross(axis).normalized()
		worst = maxf(worst, absf((foot - eyes).dot(side)))
	_check("Такт 1: силуэт стоит в луче, издали и вблизи", worst < miracle._shaft.mesh.bottom_radius * 0.6, "мимо оси до %.1f м" % worst)
	_check("Такт 1: столб без тени, молния ждёт, мысли ещё нет", miracle._shaft.cast_shadow == 0 and _shell.lightning.is_held and thoughts[0] == 0 and miracle._shaft.find_children("*", "Light3D", true, false).is_empty())
	var began: float = miracle._phase_time
	await _walk([Vector3(4.55, 21, -17.0)], 6.0)
	_check("Такт 1: до порога свет держится", miracle.phase == phases["SHINING"] and miracle.amount == 1.0, "%.1f м, %.1f с" % [miracle._get_distance(), miracle._phase_time - began])
	await _until(func() -> bool: return miracle._phase_time > miracle.min_hold_sec + 0.1, 5.0)
	_check("Такт 1: срок вышел, но издали столб стоит", miracle.phase == phases["SHINING"], "%.1f м" % miracle._get_distance())
	await _walk([Vector3(4.55, 21, -23.0)], 6.0)
	_check("Такт 1: ближе порога столб гаснет", miracle.phase == phases["FADING"] and miracle.fade_distance >= 7.5 and miracle.fade_distance <= 8.5 and miracle.min_hold_sec >= 3.5, "%.1f м" % miracle._get_distance())
	var flashes: Array[int] = [0]
	_shell.lightning.flashed.connect(func() -> void: flashes[0] += 1)
	var time := await _until(func() -> bool: return miracle.phase == phases["DARK"], 3.0)
	_check("Такт 1: погас за ~1.2 с, ветер вернулся", is_equal_approx(miracle.fade_sec, 1.2) and time < 1.3 and miracle.amount == 0.0 and not miracle._shaft.visible and is_equal_approx(AudioServer.get_bus_volume_db(ambience), loud) and is_equal_approx(miracle.wind.volume_db, miracle._wind_db))
	_check("Такт 1: ливень вернулся, силуэт снова камень", rain.volume_db > -0.5 and sculpt.get_instance_shader_parameter(&"silhouette") == 0.0 and sculpt.get_instance_shader_parameter(&"shown") == 1.0, "%.1f дБ" % rain.volume_db)
	await _stand(_player.global_position, Vector3(4.3, 22.6, 5.0))
	await _wait(1.0)
	_check("Такт 1: отвернулся — вспышка ждёт взгляда", flashes[0] == 0 and thoughts[0] == 0)
	await _stand(_player.global_position, miracle.gargoyle.global_position + Vector3.UP * 1.5)
	await _until(func() -> bool: return flashes[0] > 0, 0.5)
	time = await _until(func() -> bool: return thoughts[0] > 0, 2.0)
	_check("Такт 1: мысль №6 сразу за вспышкой", thoughts[0] == 1 and tr(miracle.thought) == ROOF_THOUGHT and time < miracle.thought_delay_sec + 0.1, "%.2f с" % time)
	_check("Такт 1: вспышка показала камень, молния снова идёт сама", flashes[0] == 1 and not _shell.lightning.is_held)
	await _wait(6.0)
	await _stand(Vector3(4.55, 21.05, -9.6), miracle.gargoyle.global_position)
	await _wait(1.5)
	await _walk([Vector3(4.55, 21, -21.0)], 8.0)
	await _wait(1.0)
	_check("Такт 1: чудо и мысль не повторяются", miracle.phase == phases["OVER"] and thoughts[0] == 1 and miracle.amount == 0.0)
	# Бегом прямо сквозь сцену, ни разу не взглянув
	await _open_roof(1)
	miracle = _act._miracle
	Input.action_press("sprint")
	await _walk([Vector3(4.55, 21, -16.5)], 6.0)
	_check("Такт 1: вблизи свет встаёт и без взгляда", miracle.phase == phases["SHINING"], "%.1f м" % miracle._get_distance())
	await _walk(ROOF.slice(1), 25.0)
	Input.action_release("sprint")
	# Капли крови падают вслед за игроком
	var drops: Array[Node] = _act.get_node("Roof/BloodTrail").get_children()
	_check_blood("Крыша", drops)
	_check("Капли на крыше: 4–6, без тени", drops.size() in range(4, 7) and drops.all(func(drop: MeshInstance3D) -> bool: return drop.cast_shadow == 0 and drop.visible))
	_check("Такт 1: пробежал мимо — всё погасло, буря на месте", miracle.phase == phases["OVER"] and miracle.amount == 0.0 and miracle.hush == 0.0)
	# Стоит и смотрит: тучи закрываются сами
	await _open_roof(1)
	miracle = _act._miracle
	await _stand(Vector3(4.55, 21.05, -9.6), miracle.gargoyle.global_position + Vector3.UP * 1.5)
	time = await _until(func() -> bool: return miracle.phase == phases["DARK"], miracle.max_shine_sec + 4.0)
	await _wait(1.0)
	_check("Такт 1: игрок не подходит — свет гаснет сам, мысль ждёт", miracle.phase == phases["DARK"] and not _hud.is_line_shown(), "%.1f с" % time)
	await _walk([Vector3(4.55, 21, -21.0)], 8.0)
	_check("Такт 1: подошёл — мысль пришла", miracle.phase == phases["OVER"] and _hud.is_line_shown())


## Идти некому: одна короткая вспышка через ~0.6 с взгляда, угол обзора не трогается, потом темно.
func _check_empty_yard(title: String, novice: Node3D, lines: Array[int]) -> void:
	var phases: Dictionary = novice.get_script().get_script_constant_map()["Phase"]
	var fov: float = _player.camera.fov
	var watch := {"flashes": 0, "seen": false, "fov": 0.0, "peak": 0.0}
	_shell.lightning.flashed.connect(func() -> void: watch.flashes += 1)
	var yard_light: SpotLight3D = _act.get_node("Lighting/LightningYard")
	var time := await _until(func() -> bool: return watch.flashes > 0, 3.0)
	_check(title + ": вспышка через ~0.6 с взгляда во двор", absf(time - novice.empty_look_sec) < 0.25, "%.2f с" % time)
	for i: int in roundi((novice.empty_sec + 1.0) * 60.0):
		await physics_frame
		watch.seen = watch.seen or novice.is_visible_in_tree()
		watch.fov = maxf(watch.fov, absf(_player.camera.fov - fov))
		if novice.phase == phases["EMPTY"]:
			watch.peak = maxf(watch.peak, yard_light.light_energy if yard_light.visible and novice._phase_time > 1.0 else 0.0)
	_check(title + ": камера не наезжает", watch.fov < 0.01 and novice.lookout.amount == 0.0, "угол ушёл на %.2f°" % watch.fov)
	_check(title + ": во дворе ничего не движется, герой молчит", not watch.seen and novice.phase == phases["OVER"] and lines[0] == 0)
	_check(title + ": вспышка одна, после неё снова темно, потом гроза идёт сама", watch.flashes == 1 and watch.peak == 0.0 and not _shell.lightning.is_held, "вспышек %d" % watch.flashes)


## Затмение открыто с крыши, молния бьёт в две фазы и каждый раз новая.
func _check_sky() -> void:
	await _open_roof(1)
	_act._miracle.set_physics_process(false)
	var sky: StormSky = _act.get_node("StormSky")
	_check("Затмение: 38–46° над горизонтом", sky.eclipse_elevation_deg >= 38.0 and sky.eclipse_elevation_deg <= 46.0, "%.0f°, азимут %.0f°" % [sky.eclipse_elevation_deg, sky.eclipse_azimuth_deg])
	var direction := sky.get_eclipse_direction()
	_check("Затмение: небо рисует его там же", direction.is_equal_approx(sky._material.get_shader_parameter(&"eclipse_direction")))
	var meshes: Array[Array] = []
	for mesh: MeshInstance3D in _act.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and mesh.layers & 4 > 0 or mesh.global_position.y > 20.0 and mesh.is_visible_in_tree():
			var faces := mesh.mesh.generate_triangle_mesh()
			if faces != null and not mesh.is_ancestor_of(sky) and not String(mesh.get_path()).contains("Rain") and mesh.name != "Shaft":
				meshes.append([mesh.global_transform * mesh.get_aabb(), faces, mesh.global_transform.affine_inverse()])
	var hidden: Array[Vector3] = []
	var side := direction.cross(Vector3.UP).normalized()
	# Диск с короной: 5° от середины
	var reach := deg_to_rad(5.0)
	for spot: Vector3 in ECLIPSE_SPOTS:
		for i: int in 9:
			var way := (direction + (side.rotated(direction, TAU * i / 8.0) * reach if i < 8 else Vector3.ZERO)).normalized()
			if meshes.any(func(item: Array) -> bool: return (item[0] as AABB).intersects_segment(spot, spot + way * 150.0) != null and not (item[1] as TriangleMesh).intersect_ray((item[2] as Transform3D) * spot, ((item[2] as Transform3D).basis * way).normalized()).is_empty()):
				hidden.append(spot)
				break
	_check("Затмение: диск с короной не закрыт ни от двери, ни на желобах, ни на коньке", hidden.is_empty() and meshes.size() > 50, "точек %d, закрыт из %s" % [ECLIPSE_SPOTS.size(), hidden])
	# Профиль вспышки, по кадрам
	var levels: Array[float] = []
	var struck: Array[float] = []
	var bolts: Array[Array] = []
	_shell.lightning.hold(self)
	_shell.lightning.intensity_changed.connect(func(level: float) -> void: levels.append(level))
	_shell.lightning.flashed.connect(func() -> void: struck.append(levels.back()))
	for i: int in 3:
		levels.clear()
		var frames := 0
		_shell.lightning.strike()
		while frames < 60:
			await physics_frame
			frames += 1
			if frames == 8:
				bolts.append([sky._material.get_shader_parameter(&"bolt_seed"), sky._material.get_shader_parameter(&"bolt_heading"), sky._material.get_shader_parameter(&"bolt")])
	var main := levels.find(1.0)
	var leader: float = levels.slice(0, main).max()
	var dip: float = levels.slice(levels.find(leader), main).min()
	var after := levels.slice(levels.rfind(1.0))
	var rises := range(1, after.size()).filter(func(i: int) -> bool: return after[i] > after[i - 1]).size()
	_check("Молния: лидер, провал, главный удар, неровное угасание", leader > 0.2 and leader < 0.5 and dip < leader and rises >= 1 and levels.back() == 0.0, "лидер %.2f, провал %.2f" % [leader, dip])
	_check("Молния: гром и враг — на самом ярком кадре, один раз за удар", struck.size() == 3 and struck.min() == 1.0, str(struck))
	_check("Молния: каждый разряд новый и виден целиком", bolts[0][0] != bolts[1][0] and bolts[1][0] != bolts[2][0] and bolts.all(func(bolt: Array) -> bool: return bolt[2] == 1.0 and absf((bolt[1] as Vector2).length() - 1.0) < 0.01))
	_check("Молния: погасла, канала в небе нет", sky._material.get_shader_parameter(&"bolt") == 0.0 and sky._material.get_shader_parameter(&"lightning_flash") == 0.0)


## Такт 2: спасённый Послушник идёт к арке, хромая. Если его нет, двор пуст. Герой молчит.
func _check_novice() -> void:
	for fate: int in [1, 2, 0]:
		await _open_roof(fate)
		var title: String = ["Не решена", "Спасён", "Брошен"][fate]
		var novice: Node3D = _act._novice_light
		# Гроза у двери и чудо сюда не вмешиваются: игрок пришёл не по крыше
		_act._miracle.set_physics_process(false)
		_act._roof_storm.set_physics_process(false)
		_shell.lightning.release(_act._roof_storm)
		var phases: Dictionary = novice.get_script().get_script_constant_map()["Phase"]
		await _stand(Vector3(16.85, 21.05, -25.0), novice.route[0].global_position)
		await _wait(2.0)
		_check(title + ": издали огонька нет", novice.phase == phases["WAITING"] and not novice.visible)
		await _stand(novice.lookout.global_position, Vector3(10.7, 24.0, -33.0))
		await _wait(2.0)
		_check(title + ": у пролома спиной ко двору — тоже, молния ждёт", novice.phase == phases["WAITING"] and _shell.lightning.is_held)
		_hud.show_thought("Проверка")
		await _stand(_player.global_position, novice.route[0].global_position)
		await _wait(2.0)
		_check(title + ": пока на экране мысль, двор тёмен", novice.phase == phases["WAITING"])
		_hud.clear()
		_player.set_reading(true)
		await _wait(2.5)
		_check(title + ": за книжкой взгляд не считается", novice.phase == phases["WAITING"])
		_player.set_reading(false)
		var lines: Array[int] = [0]
		_hud.line_panel.visibility_changed.connect(func() -> void: lines[0] += int(_hud.line_panel.visible))
		_check(title + ": решётка арки " + ("убрана" if fate == 1 else "на замке"), novice.grille.visible == (fate != 1))
		if fate != 1:
			await _check_empty_yard(title, novice, lines)
			continue
		# Огонёк выходит, когда взгляд ещё наезжает: яркость в первом кадре
		var first_glow: Array[float] = []
		await _until(func() -> bool:
			if novice.visible and first_glow.is_empty():
				first_glow.append(novice._flame.get_instance_shader_parameter(&"strength"))
			return novice.lookout.amount == 1.0, 3.0)
		_check(title + ": взгляд наехал до %.0f°" % novice.lookout.zoomed_fov, is_equal_approx(_player.camera.fov, novice.lookout.zoomed_fov) and absf(novice.lookout.zoomed_fov - 42.0) < 0.5)
		var visual: Node3D = novice.get_node("Novice")
		var skeleton: Skeleton3D = visual.skeleton
		var head := skeleton.find_bone("mixamorig_Head")
		var lantern: Node3D = novice.get_node("Lantern")
		await _until(func() -> bool: return novice.visible, 3.0)
		_check("Спасён: огонёк разгорается с нуля, а сам он уже на ногах", not first_glow.is_empty() and first_glow[0] < 0.1 and _anim(visual) == &"limp_walk", "%s, яркость %s" % [_anim(visual), first_glow])
		await _wait(novice.fade_in_sec + 0.2)
		_check("Спасён: идёт живой 3D-Послушник без повязки, огонёк горит", novice.visible and novice.phase == phases["WALKING"] and not visual.blindfold.visible and novice._flame.get_instance_shader_parameter(&"strength") > 0.8)
		var eyes: Vector3 = _player.camera.global_position
		_check("Спасён: от пролома до арки взгляд ничто не закрывает", _is_clear(eyes, novice.route[-2].global_position + Vector3.UP * 0.9))
		var heights := Vector2(INF, 0.0)
		var is_limping := true
		var time := 0.0
		await _wait(1.0)
		while novice.phase == phases["WALKING"] and time < 30.0:
			await physics_frame
			time += FRAME
			if novice.phase == phases["WALKING"]:
				var height: float = skeleton.to_global(skeleton.get_bone_global_pose(head).origin).y - novice.global_position.y
				heights = Vector2(minf(heights.x, height), maxf(heights.y, height))
				is_limping = is_limping and _anim(visual) == &"limp_walk"
		_check("Спасён: хромает до самой арки", is_limping and heights.y - heights.x > 0.03, "%.1f с, голова ходит на %.2f м" % [time, heights.y - heights.x])
		_check("Спасён: у арки на краю ограды", _flat(novice.global_position, novice.route[-2].global_position) < 0.35, str(novice.global_position))
		var spot: Vector3 = novice.global_position
		var low := lantern.global_position.y
		await _wait(novice.raise_times.z - 0.1)
		_check("Спасён: оглянулся на башню и приподнял фонарь", lantern.global_position.y - low > 0.2, "на %.2f м" % (lantern.global_position.y - low))
		await _wait(novice.pause_sec - novice.raise_times.z - 0.2)
		_check("Спасён: замер на 1.8–2.0 с", novice.phase == phases["PAUSED"] and novice.global_position == spot and novice.pause_sec >= 1.8 and novice.pause_sec <= 2.0)
		var top := 0.0
		var sill: float = novice.route[-2].global_position.x + 0.5
		time = 0.0
		while novice.phase != phases["GONE"] and time < 12.0:
			await physics_frame
			time += FRAME
			if novice.global_position.x > sill and novice.global_position.x < sill + 1.1:
				top = maxf(top, skeleton.to_global(skeleton.get_bone_global_pose(head).origin).y - novice.global_position.y)
		_check("Спасён: под сводом идёт согнувшись", _anim(visual) == &"stoop_walk" and top > 0.5 and top < 1.45, "голова на %.2f м" % top)
		_check("Спасён: ушёл за ограду и погас", not novice.visible and novice.global_position.x > novice.route[-2].global_position.x + 3.0 and not _is_clear(eyes, lantern.global_position))
		await _check_last_flash(novice, phases)
		_check("Спасён: герой молчит, у пролома молния снова идёт", lines[0] == 0 and not _shell.lightning.is_held)
		await _stand(Vector3(16.85, 21.05, -37.5), novice.route[0].global_position)
		await _wait(novice.lookout.out_sec + 0.4)
		_check("Отошёл от пролома: взгляд прежний", _player.camera.fov == _player._base_fov and _player._look_scale == 1.0, "%.0f°" % _player.camera.fov)
		await _stand(novice.lookout.global_position, novice.lookout.target.global_position)
		await _wait(3.0)
		_check("Спасён: взгляд наезжает снова, но второй раз никто не приходит", _player.camera.fov < 43.0 and not novice.visible and novice.phase == phases["OVER"])
		await _stand(novice.lookout.global_position, Vector3(10.7, 24.0, -33.0))
		await _wait(novice.lookout.out_sec + 0.4)
		_check("Отвернулся: взгляд прежний", _player.camera.fov == _player._base_fov)
		var lamp: OmniLight3D = novice.get_node("Lantern/Lamp")
		_check("Фонарь Послушника: без теней, малый радиус, светит только на двор", not lamp.shadow_enabled and lamp.omni_range <= 5.0 and lamp.light_cull_mask == 64 and _is_grey(lamp.light_color))
		var meshes := novice.find_children("*", "MeshInstance3D", true, false)
		_check("Послушник и фонарь: без тени, слой двора", meshes.size() >= 6 and meshes.all(func(mesh: MeshInstance3D) -> bool: return mesh.cast_shadow == 0 and mesh.layers == 64), "%d" % meshes.size())


## Послушника больше нет: миг темноты, одна холодная вспышка показывает открытую арку, потом снова темно.
func _check_last_flash(novice: Node3D, phases: Dictionary) -> void:
	var yard_light: SpotLight3D = _act.get_node("Lighting/LightningYard")
	var thunder: AudioStreamPlayer = root.get_node("AudioManager").thunder
	var watch := {"flashes": 0, "peak": 0.0, "late": 0.0, "rumble": -1.0}
	_shell.lightning.flashed.connect(func() -> void: watch.flashes += 1)
	_check("Спасён, вспышка: арка открыта, молнию держит темнота", not novice.grille.visible and _shell.lightning.is_held)
	var time := await _until(func() -> bool: return watch.flashes > 0, 6.0)
	_check("Спасён, вспышка: через 0.6–0.8 с после того, как он скрылся", time >= 0.6 and time <= 0.85, "%.2f с" % time)
	thunder.stop()
	time = 0.0
	while novice.phase == phases["EMPTY"] and time < 6.0:
		await physics_frame
		time += FRAME
		watch.peak = maxf(watch.peak, yard_light.light_energy if yard_light.visible else 0.0)
		watch.late = maxf(watch.late, yard_light.light_energy if yard_light.visible and time > 1.0 else 0.0)
		if thunder.playing and watch.rumble < 0.0:
			watch.rumble = time
	_check("Спасён, вспышка: осветила двор, одна, и снова темно", watch.flashes == 1 and watch.peak > 20.0 and watch.late == 0.0 and absf(time - novice.gone_dark_sec) < 0.2, "яркость %.0f, темно %.1f с" % [watch.peak, time])
	_check("Спасён, вспышка: гром далёкий", absf(watch.rumble - novice.gone_thunder_sec) < 0.1, "%.2f с" % watch.rumble)


## Порог крыши шагом и бегом: ливень открывается сразу и без провала, первая молния бьёт через миг, ложное чудо ждёт её и держится, пока его не разглядели.
func _check_storm() -> void:
	for is_running: bool in [false, true]:
		var title := "Бегом" if is_running else "Шагом"
		await _open_roof(1)
		var storm: Node3D = _act._roof_storm
		var miracle: Node3D = _act._miracle
		var phases: Dictionary = miracle.get_script().get_script_constant_map()["Phase"]
		var rain: AudioStreamPlayer = _act._rain_sound
		var sky: StormSky = storm.sky
		var thunder: AudioStreamPlayer = root.get_node("AudioManager").thunder
		_player.global_position = Vector3(4.3, 21.05, -4.9)
		await _wait(1.0)
		_check(title + ": в башне гроза прежняя, 8–15 с", not storm.has_struck and _shell.lightning._interval == Vector2(8.0, 15.0) and not _shell.lightning.is_held)
		thunder.stop()
		var watch := {"time": -FRAME, "bolt": -1.0, "flashes": 0, "open": -1.0, "full": 0.0, "shine": 0.0, "fade": INF, "rumble": -1.0, "lowest": 0.0, "half": -80.0, "drop": 0.0, "last": rain.volume_db}
		var bolt: Array[Vector2] = []
		var on_flash := func() -> void:
			watch.flashes += 1
			if watch.flashes == 1:
				watch.bolt = watch.time
				var way: Vector3 = (storm.bolt_target.global_position - _player.camera.global_position)
				bolt.append(sky._material.get_shader_parameter(&"bolt_heading"))
				bolt.append(Vector2(way.x, way.z).normalized())
				bolt.append(Vector2(sky._material.get_shader_parameter(&"bolt_seed"), storm.bolt_seed))
		_shell.lightning.flashed.connect(on_flash)
		if is_running:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		var limit := 0.0
		while _player.global_position.z > -28.8 and limit < 16.0:
			var way := Vector3(4.55, 21, -29.0) - _player.global_position
			_player.rotation.y = atan2(-way.x, -way.z)
			await physics_frame
			limit += FRAME
			if _player.global_position.z > -6.95:
				continue
			watch.time += FRAME
			if thunder.playing and watch.rumble < 0.0:
				watch.rumble = watch.time
			if miracle.phase == phases["WAITING"]:
				watch.lowest = minf(watch.lowest, rain.volume_db)
				watch.drop = maxf(watch.drop, watch.last - rain.volume_db)
				if watch.time <= 0.5:
					watch.half = rain.volume_db
			elif watch.open < 0.0:
				watch.open = watch.time
			watch.last = rain.volume_db
			watch.full += FRAME if miracle.amount >= 1.0 else 0.0
			watch.shine += FRAME if miracle.phase == phases["SHINING"] else 0.0
			if miracle.phase == phases["FADING"]:
				watch.fade = minf(watch.fade, miracle._get_distance()) if is_inf(watch.fade) else watch.fade
		Input.action_release("move_forward")
		Input.action_release("sprint")
		_shell.lightning.flashed.disconnect(on_flash)
		_check(title + ": у двери на крышу ливень не проваливается", watch.lowest > -2.7 and watch.drop < 0.01, "не тише %.1f дБ, спад до %.2f дБ" % [watch.lowest, watch.drop])
		_check(title + ": ливень открыт полностью за 0.5 с", watch.half > -0.3, "%.2f дБ" % watch.half)
		_check(title + ": первая молния через 1.0–1.5 с после порога, туда, куда задано", watch.bolt >= 1.0 and watch.bolt <= 1.5 and absf(bolt[0].angle_to(bolt[1])) < deg_to_rad(1.0) and is_equal_approx(bolt[2].x, bolt[2].y), "%.2f с" % watch.bolt)
		_check(title + ": гром этой молнии звучит до чуда", absf(watch.rumble - watch.bolt - storm.thunder_delay_sec) < 0.1 and watch.rumble < watch.open, "%.2f с" % watch.rumble)
		_check(title + ": чудо не раньше чем через секунду после молнии", watch.open - watch.bolt >= 0.98 and watch.open - watch.bolt < 1.5, "%.2f с" % (watch.open - watch.bolt))
		_check(title + ": столб виден достаточно долго", watch.full >= (2.0 if is_running else 2.9) and watch.shine >= (3.0 if is_running else 3.9), "полный свет %.1f с, до распада %.1f с, распад с %.1f м" % [watch.full, watch.shine, watch.fade])
		_check(title + ": на крыше гроза гуще", _shell.lightning._interval == storm.roof_interval and storm.roof_interval.x >= 4.0)
		_player.global_position = Vector3(4.3, 21.05, -4.6)
		await _frames(3)
		_check(title + ": вернулся в башню — гроза прежняя", _shell.lightning._interval == Vector2(8.0, 15.0))
	# Выглянул и вернулся: отсчёт начинается заново. Спиной молния немного ждёт, потом бьёт так, чтобы её было видно
	await _open_roof(1)
	var storm: Node3D = _act._roof_storm
	await _stand(Vector3(4.4, 21.05, -8.0), Vector3(4.4, 22.6, 5.0))
	await _wait(0.8)
	_check("Выглянул: первую молнию случайные не опередят", _shell.lightning.is_held and not storm.has_struck)
	_player.global_position = Vector3(4.3, 21.05, -4.6)
	await _wait(1.5)
	_check("Выглянул и вернулся: молния не ударила, гроза отпущена", not storm.has_struck and not _shell.lightning.is_held)
	await _stand(Vector3(4.4, 21.05, -8.0), Vector3(4.4, 22.6, 5.0))
	await _until(func() -> bool: return storm.has_struck, 4.0)
	await _frames(8)
	var heading: Vector2 = storm.sky._material.get_shader_parameter(&"bolt_heading")
	var gaze: Vector3 = -_player.camera.global_basis.z
	_check("Спиной к шпилю: молния подождала взгляда и ударила в поле зрения", absf(storm._time - storm.bolt_delay_sec - storm.gaze_wait_sec) < 0.1 and absf(rad_to_deg(heading.angle_to(Vector2(gaze.x, gaze.z))) - storm.gaze_offset_deg) < 1.0, "%.2f с" % storm._time)
	# Акт кончился посреди темноты: гроза следующего акта обычная
	var lightning: Node = _shell.lightning
	lightning.hold(storm)
	_act.free()
	_check("Акт ушёл: гроза снова обычная", not lightning.is_held and lightning._interval == Vector2(8.0, 15.0))


## Стяг за горгульей: при самом сильном ветре полотнище нигде не касается ни изваяния, ни пьедестала, а издали всё ещё продолжает плечо.
## Размах каждой точки считается по формуле шейдера banner_cloth: вдоль Z и по высоте.
func _check_banner() -> void:
	await _open_roof(1)
	var gargoyle: Node3D = _act.get_node("Roof/Gargoyle")
	var cloth: MeshInstance3D = _act.get_node("Roof/GargoyleBanner/Cloth")
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 30
	_act.add_child(body)
	for mesh: MeshInstance3D in gargoyle.find_children("*", "MeshInstance3D", true, false):
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		body.add_child(shape)
		shape.global_transform = mesh.global_transform
	await _frames(3)
	var material: ShaderMaterial = cloth.get_active_material(0)
	var sway: float = material.get_shader_parameter(&"sway") * 1.4
	var gust: float = material.get_shader_parameter(&"gust") * 1.5
	var arrays := cloth.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var gap := INF
	for margin: float in [0.0, 0.02, 0.05, 0.08, 0.1, 0.12, 0.15, 0.2, 0.3]:
		for i: int in range(0, order.size(), 3):
			var hull := ConvexPolygonShape3D.new()
			var corners := PackedVector3Array()
			for k: int in 3:
				var loose := pow(uvs[order[i + k]].x, 2.0)
				var reach := Vector3(margin, loose * gust + margin, loose * sway + margin)
				for corner: int in 8:
					corners.append(points[order[i + k]] + reach * Vector3(1.0 if corner & 1 else -1.0, 1.0 if corner & 2 else -1.0, 1.0 if corner & 4 else -1.0))
			hull.points = corners
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = hull
			query.margin = 0.0
			query.transform = cloth.global_transform
			query.collision_mask = 1 << 30
			if not root.world_3d.direct_space_state.intersect_shape(query, 1).is_empty():
				gap = minf(gap, margin)
				break
		if gap < INF:
			break
	body.queue_free()
	_check("Стяг: в самый сильный порыв между полотнищем и горгульей есть просвет", gap > 0.08, "не меньше %s м" % ("0.3" if is_inf(gap) else "%.2f" % gap))
	# С места, где игрок видит чудо, полотнище начинается у плеча и уходит вправо
	var eyes := Vector3(4.6, 22.65, -13.0)
	var side := eyes.direction_to(gargoyle.global_position).cross(Vector3.UP).normalized()
	var along := func(point: Vector3) -> float: return rad_to_deg(eyes.direction_to(point).dot(side))
	var torso: float = along.call(gargoyle.global_position)
	var ends := Vector2(INF, -INF)
	for point: Vector3 in points:
		var angle: float = along.call(cloth.global_transform * point)
		ends = Vector2(minf(ends.x, angle), maxf(ends.y, angle))
	_check("Стяг: издали он всё ещё вторая рука", ends.x - torso < 3.0 and ends.y - torso > 5.0, "от %.1f° до %.1f° правее пьедестала" % [ends.x - torso, ends.y - torso])


## Луч сквозь видимые модели двора, аркбутанов и парапета.
func _is_clear(from: Vector3, to: Vector3, part: String = "Roof") -> bool:
	for mesh: MeshInstance3D in _act.get_node(part).find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or not mesh.mesh is ArrayMesh or (mesh.global_transform * mesh.get_aabb()).intersects_segment(from, to) == null:
			continue
		var inverse := mesh.global_transform.affine_inverse()
		if not mesh.mesh.generate_triangle_mesh().intersect_segment(inverse * from, inverse * to).is_empty():
			return false
	return true


## Спуск открыт сразу, даже мимо парапета: рубеж в сохранении, экран конца акта, «Продолжить» ведёт в Акт IV.
func _check_descent() -> void:
	for is_debug: bool in [false, true]:
		if is_debug:
			# Уходит к спуску, не досмотрев Послушника
			await _open_roof(1)
			await _stand(_act._novice_light.lookout.global_position, _act._novice_light.lookout.target.global_position)
			_hud.clear()
			await _until(func() -> bool: return _act._novice_light.visible, 8.0)
			await _walk([ROOF[-1]] + _get_turret_path(), 30.0)
		else:
			await _open_act(4)
			_chapters.novice_fate = 1
			_chapters.has_journal = true
			_player.global_position = _get_turret_path()[-1] + Vector3.UP * 0.05
		_shell.lightning.set_process(false)
		var before := FileAccess.get_file_as_bytes(_chapters._save_path)
		await _stand(_player.global_position, _act.get_node("Interactables/Descent").global_position)
		_check("Спуск: замка нет", _prompt() == DESCENT_PROMPT, _prompt())
		var sound: Node = root.get_node("AudioManager")
		var footsteps: AudioStreamPlayer = sound._events[&"PlayerFootsteps"]
		var creak: AudioStreamPlayer = sound._events[&"TurretDoorOpen"]
		var seen := {"steps": 0, "last": INF, "leaf": 0.0, "rain": 0.0, "end": false}
		var watch := func() -> void:
			seen.end = seen.end or _shell.get_node("MenuLayer/CreditsScreen").visible
			var roof: Node = _shell.act_level
			if roof == null or roof.name != &"Act4_Belltower_Roof":
				return
			seen.leaf = maxf(seen.leaf, absf(roof._yard_leaf.rotation.y - roof._yard_leaf_closed))
			seen.rain = roof._rain_sound.volume_db
			if footsteps.playing and footsteps.volume_db < seen.last and _shell._fade_rect.modulate.a >= 1.0:
				seen.last = footsteps.volume_db
				seen.steps += 1
		physics_frame.connect(watch)
		await _hold(0.8)
		_check("Спуск: скрип створки", creak.playing)
		await _until_loaded(func() -> bool: return _chapters.current_act == 5 and not _chapters.is_changing_act)
		physics_frame.disconnect(watch)
		_check("Спуск: створка пошла, взгляд обычный", seen.leaf > 0.1 and _player.camera.fov == _player._base_fov and Engine.time_scale == 1.0)
		_check("Спуск: шаги во двор в темноте, всё тише", seen.steps >= 4, "%d" % seen.steps)
		_check("За дверью — Акт V, экрана конца акта нет", _shell.act_level.name == "Act5_Courtyard_Dawn" and not seen.end)
		_check("Спуск: ливень крыши ушёл вместе с шагами", seen.rain < -30.0, "%.0f дБ" % seen.rain)
		if is_debug:
			_check("Отладочный запуск: файл не изменился", FileAccess.get_file_as_bytes(_chapters._save_path) == before)
		else:
			_check("Сохранено: акт 5, completed_act 4, судьба, записи", _saved("current_act") == 5 and _saved("completed_act") == 4 and _saved("novice_fate") == 1 and _saved("has_journal") == true)
	await _check_yard_failure()
	_chapters.return_to_title()
	await _wait(0.5)


## Акт V не загрузился: игрок остался в башенке, дверь закрыта, спуститься можно снова.
func _check_yard_failure() -> void:
	await _open_act(4)
	_player.global_position = _get_turret_path()[-1] + Vector3.UP * 0.05
	_act._on_descent()
	_chapters.act_change_failed.emit(5)
	await _wait(3.0)
	_check("Двор не загрузился: дверь закрыта, подсказка вернулась", not _act._is_leaving and not _act.get_node("Interactables/Descent").is_done and absf(_act._yard_leaf.rotation.y - _act._yard_leaf_closed) < 0.01)
	await _until_loaded(func() -> bool: return not _chapters.is_changing_act)


## Полный нижний и полный верхний круг: Звонарь доходит до каждой точки, нигде не стоит и не режет углы.
func _check_patrol() -> void:
	for is_upper: bool in [false, true]:
		await _open_act(4)
		_shell.lightning.set_process(false)
		_player.set_physics_process(false)
		_player.set_lantern_open(false)
		_hold_emergence()
		_player.global_position = Vector3(8.6, 21.05, -12.0) if is_upper else Vector3(8.6, 7.05, -12.0)
		if is_upper:
			await _lower_trap()
		_bellringer.set_active(true)
		_bellringer.global_position = Vector3(0.6, 0.05, -4.0)
		_bellringer.upper_patrol_grace_sec = 0.0
		_bellringer._upper_grace = 0.0
		var route: Array = _bellringer.upper_patrol_points if is_upper else _bellringer.patrol_points
		physics_frame.connect(_track_inside)
		var visited: Dictionary[int, bool] = {}
		var spots := _hiding_spots(is_upper)
		var seen: Dictionary[Vector3, int] = {}
		var samples := 0
		var unseen := 0.0
		var window := 0.0
		var lead := -1.0
		var time := 0.0
		var still := 0.0
		var longest := 0.0
		var stuck := Vector3.ZERO
		var last := _bellringer.global_position
		while visited.size() < route.size() and time < PATROL_LIMIT:
			await physics_frame
			time += FRAME
			if Engine.get_physics_frames() % 10 == 0:
				samples += 1
				for spot: String in spots:
					for point: Vector3 in spots[spot]:
						seen[point] = seen.get(point, 0) + int(_would_flash_reveal(point))
				if not is_upper:
					var is_exposed := _would_flash_reveal(spots["у клина"][0]) or _would_flash_reveal(spots["у стопора"][0])
					if is_exposed and lead < 0.0:
						lead = unseen
					unseen = 0.0 if is_exposed else unseen + 10.0 * FRAME
					window = maxf(window, unseen)
			for i: int in route.size():
				if _bellringer.global_position.distance_to(route[i].global_position) < 0.8:
					visited[i] = true
			still = still + FRAME if _bellringer.global_position.distance_to(last) < 0.004 else 0.0
			if still > longest:
				longest = still
				stuck = _bellringer.global_position
			last = _bellringer.global_position
		var title := "Обход %s" % ("ярусов 2–3" if is_upper else "ярусов 1–2")
		_check(title + ": все точки пройдены", visited.size() == route.size(), "%d из %d за %.0f с" % [visited.size(), route.size(), time])
		for spot: String in spots:
			var exposure: float = 100.0 * spots[spot].map(func(point: Vector3) -> int: return seen[point]).min() / samples
			var limit := NICHE_EXPOSURE if spot.begins_with("ниша") else WORK_EXPOSURE
			_check("%s: вспышка выдаёт редко, %s" % [title, spot], exposure <= limit, "%.1f%% из %.0f%%" % [exposure, limit])
		if not is_upper:
			# Круг замкнут: конец обхода продолжается его началом
			window = maxf(window, unseen + maxf(lead, 0.0))
			_check(title + ": хватает времени на механизм", window >= WORK_WINDOW, "%.1f с подряд" % window)
		_check(title + ": не застревает", longest < 1.0, "стоял не дольше %.2f с у %s" % [longest, stuck])
		_report_inside(title)


## Места игрока на ярусах обхода: карманы ниш за косяками и ручки механизма.
func _hiding_spots(is_upper: bool) -> Dictionary[String, Array]:
	var spots: Dictionary[String, Array] = {}
	for niche: MeshInstance3D in _act.find_children("Niche", "MeshInstance3D", true, false):
		var box := niche.get_aabb()
		var tier := roundi(niche.global_position.y / 7.0)
		if tier in ([1, 2] if is_upper else [0, 1]):
			var corners: Array[Vector3] = []
			for side: float in [-1.0, 1.0]:
				var corner := niche.to_global(Vector3(-1.25, 0.0, (box.position.z if side < 0.0 else box.end.z) - side * 0.6))
				corners.append(Vector3(corner.x, tier * 7.0 + 0.05, corner.z))
			spots["ниша яруса %d у %s" % [tier + 1, Vector2(corners[0].x, corners[0].z).snappedf(0.1)]] = corners
	if not is_upper:
		spots["у клина"] = [Vector3(3.2, 7.05, -1.9)]
		spots["у стопора"] = [Vector3(3.0, 7.05, 2.2)]
	return spots


## Погоня с яруса на ярус и по тревоге на грохот трапа.
func _check_chase() -> void:
	await _open_quiet_act()
	await _lower_trap()
	_player.set_physics_process(false)
	var map: RID = _bellringer._agent.get_navigation_map()
	var spots: Array[Vector3] = [Vector3(0.6, 0, -4), Vector3(4.3, 0, 3), Vector3(-4.4, 0, -1), Vector3(-4.6, 3.5, 4.6), Vector3(-4.3, 7, -4.3), Vector3(3.3, 7, 0), Vector3(-2.85, 7, 2.8),
		Vector3(0.0, 8.9, 4.6), Vector3(-4.3, 14, -4.3), Vector3(3.1, 14, -2.6), Vector3(4.4, 14, 4.3), Vector3(-4.6, 17.5, 4.6), Vector3(-4.3, 21, -4.3), Vector3(4.0, 21, 4.0), Vector3(3.9, 21, -4.4)]
	physics_frame.connect(_track_inside)
	var caught := 0
	var total := 0
	var longest := 0.0
	for i: int in spots.size():
		for step: int in [1, 4, 8]:
			var from := NavigationServer3D.map_get_closest_point(map, spots[(i + step) % spots.size()])
			var time := await _chase(spots[i], from)
			total += 1
			if time < 0.0:
				print("  не пойман: игрок %s, Звонарь из %s, встал в %s" % [spots[i], from, _bellringer.global_position])
			else:
				caught += 1
				longest = maxf(longest, time)
	_check("Погоня по четырём ярусам", caught == total, "%d из %d, дольше всех %.1f с" % [caught, total, longest])
	_report_inside("Погоня")
	# Грохот: с каждой точки нижнего обхода он бежит к подножию трапа
	var late: Array[String] = []
	var slowest := 0.0
	_player.global_position = Vector3(8.6, 14.0, -12.0)
	for marker: Node3D in _act.get_node("PatrolRoute").get_children():
		_place_bellringer(marker.global_position, 0.0)
		_bellringer._set_state(_ai_states["PATROL"])
		_bellringer.set_physics_process(true)
		_perception.hear_noise(_clockwork._trap_foot.global_position, _clockwork.trap_noise_radius)
		var time := await _until(func() -> bool: return _bellringer.global_position.distance_to(_clockwork._trap_foot.global_position) < 1.2, 30.0)
		_bellringer.set_physics_process(false)
		slowest = maxf(slowest, time)
		if time >= 30.0:
			late.append(marker.name)
	_check("На грохот трапа Звонарь прибегает отовсюду", late.is_empty(), "дольше всего %.1f с %s" % [slowest, str(late)])


## Мест, куда игрок влезает, а Звонарь не достаёт, в башне нет: ни с поднятым трапом, ни с лежащим.
func _check_pockets() -> void:
	for is_lowered: bool in [false, true]:
		await _open_quiet_act()
		if is_lowered:
			await _lower_trap()
		_player.set_physics_process(false)
		_player.global_position = Vector3(0.0, 40.0, 0.0)
		await _frames(3)
		var reachable := _flood(is_lowered)
		var map: RID = _bellringer._agent.get_navigation_map()
		var pockets: Array[Vector3] = []
		for spot: Vector3 in reachable:
			var nearest := NavigationServer3D.map_get_closest_point(map, spot)
			if _flat(nearest, spot) > _bellringer.catch_distance or absf(nearest.y - spot.y) > _bellringer.catch_height:
				pockets.append(spot)
		var top := reachable.reduce(func(best: float, spot: Vector3) -> float: return maxf(best, spot.y), 0.0) as float
		_check("Трап %s: недосягаемых мест нет" % ("лежит" if is_lowered else "поднят"), pockets.is_empty() and reachable.size() > 500, "мест %d, карманов %d %s" % [reachable.size(), pockets.size(), str(pockets.slice(0, 8))])
		_check("Трап %s: игрок доходит до %s" % (["лежит", "звонницы"] if is_lowered else ["поднят", "яруса 2, не выше"]), top > 20.8 if is_lowered else top < 7.5, "%.1f м" % top)


## Заливка от входа шагом 0.25 м капсулой игрока: куда он вообще может дойти.
func _flood(_is_lowered: bool) -> Array[Vector3]:
	const STEP: float = 0.25
	var space := root.world_3d.direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.54
	capsule.height = 1.5
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = capsule
	fit.collision_mask = 17
	fit.exclude = [_player.get_rid(), _bellringer.get_rid()]
	var start := Vector3(0.0, 0.0, -4.25)
	var seen: Dictionary[Vector3i, bool] = {}
	var found: Array[Vector3] = [start]
	var index := 0
	while index < found.size():
		var from := found[index]
		index += 1
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var to := from + side * STEP
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.6, to + Vector3.DOWN * 0.6, 17))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			to.y = hit.position.y
			var key := Vector3i(roundi(to.x / STEP), roundi(to.y / 0.5), roundi(to.z / STEP))
			if seen.has(key) or absf(to.y - from.y) > 0.2:
				continue
			# Капсула стоит чуть выше пола: на уклоне её нижний край не должен цеплять марш
			fit.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * (0.24 + 0.75))
			if not space.intersect_shape(fit, 1).is_empty():
				continue
			seen[key] = true
			found.append(to)
	return found


## Правила света и сцены: конусы, тени, слои, цвет, LOD, окклюдеры.
func _check_look() -> void:
	await _open_quiet_act()
	var lights := _act.find_children("*", "Light3D", true, false)
	var bad_lights := lights.filter(func(light: Light3D) -> bool:
		return not light.editor_only and (not light is SpotLight3D and light.name != "KillSequenceLight" and not (light is OmniLight3D and light.omni_range <= 5.0) or light.shadow_enabled or not _is_grey(light.light_color) or (light is SpotLight3D and light.spot_angle > MAX_CONE)))
	_check("Лампы: конусы не шире 60°, без теней, белые", bad_lights.is_empty(), str(bad_lights))
	var masks: Dictionary[int, int] = {}
	for light: Node in _act.get_node("Lighting").get_children():
		masks[light.light_cull_mask] = masks.get(light.light_cull_mask, 0) + 1
	_check("Лампы разнесены по слоям: ярусы, звонница, крыша, горгулья, двор", masks.keys().size() == 5 and masks.values().max() <= 2, str(masks))
	var niches := _act.find_children("Niche", "MeshInstance3D", true, false)
	_check("Нутро ниш молния не освещает", niches.size() == 5 and niches.all(func(mesh: MeshInstance3D) -> bool: return mesh.layers == 16), "%d ниш" % niches.size())
	_check("Окклюдеры в перекрытиях и стенах", _act.find_children("*", "OccluderInstance3D", true, false).size() >= 40)
	var coloured: Array[String] = []
	var no_lod: Array[String] = []
	for mesh: MeshInstance3D in _act.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is ArrayMesh and mesh.mesh.get_faces().size() / 3 > 3000 and mesh.mesh.resource_path.is_empty() == false:
			var data: Dictionary = RenderingServer.mesh_get_surface(mesh.mesh.get_rid(), 0)
			if not data.has("lods") or (data["lods"] as Array).is_empty():
				no_lod.append(mesh.name)
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material == null:
				coloured.append(mesh.name)
	_check("У каждой детали есть материал", coloured.is_empty(), str(coloured.slice(0, 5)))
	_check("Плотные модели с LOD", no_lod.is_empty(), str(no_lod))
	var predecessor := _act.get_node("Interactables/PredecessorNote/Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check("Предшественник: без тени, 3500–4000 треугольников", predecessor.cast_shadow == 0 and predecessor.mesh.get_faces().size() / 3 in range(3500, 4001), "%d" % (predecessor.mesh.get_faces().size() / 3))
	for item: Array in [["Tower/Belfry/GreatBell/Swing/Bell/TowerGreatBell", "Колокол", 2.6, 3.0], ["Roof/Gargoyle/Model/BrokenGargoyle", "Горгулья", 2.6, 3.05]]:
		var mesh := _act.get_node(item[0]) as MeshInstance3D
		var height: float = mesh.get_aabb().end.y
		_check("%s: 4000–5000 треугольников, высота %.1f–%.1f м" % [item[1], item[2], item[3]], mesh.mesh.get_faces().size() / 3 in range(4000, 5001) and height >= item[2] and height <= item[3], "%d, %.2f м" % [mesh.mesh.get_faces().size() / 3, height])
	for path: String in ["Tower/Belfry/GreatBell/Swing/Headstock", "Tower/Belfry/GreatBell/Swing/Flywheel", "Tower/Belfry/GreatBell/Pin", "SpawnPoints/BelfryDuelPlayer", "SpawnPoints/CourtyardLookoutSpot", "SpawnPoints/Act5DescentSpot", "SpawnPoints/GargoyleSpot"]:
		_check("Для фаз 5Б–5В готово: %s" % path.get_file(), _act.has_node(path))
	for item: Array in [["Tower/Belfry/BelfryDuel/FrameHook", "Крюк на раме", 300], ["Roof/GargoyleBanner", "Стяг", 350], ["Roof/Courtyard/Yard", "Двор", 3500]]:
		var parts := _act.get_node(item[0]).find_children("*", "MeshInstance3D", true, false)
		var faces: int = parts.reduce(func(sum: int, part: MeshInstance3D) -> int: return sum + part.mesh.get_faces().size() / 3, 0)
		_check("%s: до %d треугольников, без тени" % [item[1], item[2]], faces > 0 and faces <= item[2] and parts.all(func(part: MeshInstance3D) -> bool: return part.cast_shadow == 0), "%d" % faces)


## Полный круг вокруг колокола: игрок шагом и бегом в обе стороны, Звонарь погоней. Никто нигде не цепляется.
func _check_belfry() -> void:
	await _open_quiet_act()
	await _lower_trap()
	_bellringer.set_active(false)
	for is_back: bool in [false, true]:
		for is_running: bool in [false, true]:
			var ring := RING.duplicate()
			if is_back:
				ring.reverse()
			ring.append(ring[0])
			_player.global_position = ring[0] + Vector3.UP * 0.05
			var slow := {"now": 0, "worst": 0, "spot": Vector3.ZERO}
			var watch := func() -> void:
				slow.now = slow.now + 1 if _player.get_real_velocity().length() < 1.6 else 0
				if slow.now > slow.worst:
					slow.worst = slow.now
					slow.spot = _player.global_position
			await _frames(10)
			physics_frame.connect(watch)
			if is_running:
				_player.stamina_duration = 60.0
				Input.action_press("sprint")
			var done := await _walk(ring.slice(1), 16.0)
			Input.action_release("sprint")
			physics_frame.disconnect(watch)
			_check("Круг вокруг колокола, игрок %s %s" % ["бегом" if is_running else "шагом", "по часовой" if is_back else "против часовой"], done and slow.worst < 24, "заминка %.2f с у %s" % [slow.worst * FRAME, slow.spot])
	# Звонарь: за точкой, которая всё время на четверть круга впереди
	_player.set_physics_process(false)
	_player.global_position = Vector3(0.0, 40.0, 0.0)
	for is_back: bool in [false, true]:
		_bellringer.set_active(true)
		_bellringer.can_catch = false
		var ring := RING.duplicate()
		if is_back:
			ring.reverse()
		ring.append(ring[0])
		_place_bellringer(ring[0], 0.0)
		physics_frame.connect(_track_inside)
		var time := 0.0
		var still := 0.0
		var longest := 0.0
		var last := _bellringer.global_position
		for point: Vector3 in ring.slice(1):
			_bellringer.start_errand(point, _bellringer.chase_speed)
			while _flat(_bellringer.global_position, point) > 0.9 and time < 30.0:
				await physics_frame
				time += FRAME
				still = still + FRAME if _bellringer.global_position.distance_to(last) < 0.01 else 0.0
				longest = maxf(longest, still)
				last = _bellringer.global_position
		_check("Круг вокруг колокола, Звонарь %s" % ("по часовой" if is_back else "против часовой"), time < 14.0 and longest < 0.3, "%.1f с, стоял %.2f с" % [time, longest])
		_report_inside("Круг Звонаря")
	_bellringer.set_active(false)
	_report_walls("Звонница", Vector3(3.6, 21.0, -3.7))


## Схватка от топора до открытой двери настоящими нажатиями E.
func _check_duel() -> void:
	await _open_belfry()
	var duel: Node3D = _act._duel
	var bell: Node3D = duel.bell
	var phases: Dictionary = duel.get_script().get_script_constant_map()["Phase"]
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	_check("До ранения: алого нет, герой цел", _chapters.red_accent_intensity == 0.0 and not _chapters.player_wounded and not _chapters.bellringer_defeated)
	await _stand(WEDGE_SPOT, bell.wedge_handle.global_position)
	_check("Клин без топора не взять", _prompt() == tr(duel.prompt_wedge_no_axe), _prompt())
	await _hold(1.5)
	_check("Клин без топора на месте", not bell.is_wedge_out)
	await _stand(PIN_SPOT, bell.pin_handle.global_position)
	_check("Штифт без топора не достать", _prompt() == tr(duel.prompt_pin_no_axe), _prompt())
	_tap("interact")
	await _wait(0.6)
	_check("Штифт без топора на месте", not bell.is_fallen)
	await _stand(AXE_SPOT, duel._axe.global_position)
	_check("Топор: подсказка", _prompt() == "E — вырвать топор", _prompt())
	var noises: Array[Vector3] = []
	duel.noise_made.connect(func(place: Vector3, radius: float) -> void: noises.append(Vector3(place.x, radius, place.z)))
	await _hold(0.5)
	_check("Топор отпустили рано: он в столбе и никто не слышал", not duel.has_axe() and noises.is_empty() and duel.phase == phases["WAITING"] and duel._axe._model.transform.is_equal_approx(duel._axe._model_rest))
	await _hold(duel._axe.hold_duration + 0.1)
	_check("Топор вырван за ~0.9 с: грохот на всю башню, 60 м", is_equal_approx(duel._axe.hold_duration, 0.9) and noises.size() == 1 and noises[0].y == 60.0, str(noises))
	_check("Топор взят: плашка с иконкой", duel.has_axe() and _hud.item_notice.visible and duel._axe.icon != null and not duel._axe._model.visible)
	_player.global_position = Vector3(3.6, 21.05, 3.6)
	var time := await _until(func() -> bool: return _bellringer.visible, 10.0)
	_check("Звонарь приходит с нижнего яруса не сразу", absf(time - duel.summon_sec) < 0.4 and _bellringer.global_position.y < 15.0, "%.1f с" % time)
	_caught = false
	time = await _until(func() -> bool: return duel.phase == phases["LUNGE"], 25.0)
	_check("Он находит игрока и замахивается", duel.phase == phases["LUNGE"], "%.1f с" % time)
	# Уворот
	_player.global_position = Vector3(-2.84, 21.05, -3.6)
	await _wait(duel.lunge_windup_sec + 0.1)
	_check("От замаха можно уйти: раны нет, охота идёт дальше", duel.phase == phases["HUNT"] and not _chapters.player_wounded and _chapters.red_accent_intensity == 0.0)
	time = await _until(func() -> bool: return _chapters.player_wounded, 20.0)
	await _frames(2)
	_check("Рана: удар ранит, а не убивает", _chapters.player_wounded and not _caught and _player.controls_enabled, "%.1f с" % time)
	_check("Рана: кадр-вспышка 0.40 с", duel._flash.is_flashing and duel._flash._frame.texture.resource_path.ends_with("flash_04_wound_crimson.png") and is_equal_approx(duel._flash.duration, 0.4))
	_check("Рана: виньетка под мыслями и плашками HUD", duel._vignette_layer.visible and duel._vignette_layer.layer < _hud.layer, "слой %d против %d" % [duel._vignette_layer.layer, _hud.layer])
	_check("Рана: кровь у крюка на раме", duel._hook_blood.visible)
	_check("Рана: кровь под ногами", duel._blood.get_child_count() >= 1)
	await _wait(duel.accent_rise_sec * 0.5)
	_check("Алый растёт плавно", _chapters.red_accent_intensity > 0.2 and _chapters.red_accent_intensity < 0.9, "%.2f" % _chapters.red_accent_intensity)
	await _wait(duel.accent_rise_sec * 0.5 + 0.1)
	_check("red_accent_intensity == 1.0", _chapters.red_accent_intensity == 1.0)
	await _wait(0.6)
	_check("Мысль №5", tr(_hud.line_label.text).contains(WOUND_THOUGHT) and tr(duel.wound_thought) == WOUND_THOUGHT, tr(_hud.line_label.text))
	# Хромота и скорость: замер на свободном полу у восточной стены
	_player.stamina_duration = 3.5
	await _until(func() -> bool: return duel.phase == phases["TO_ROPE"], 5.0)
	_caught = false
	_player.global_position = _bellringer.global_position + Vector3(0.5, 0.05, 0.0)
	await _wait(0.4)
	_check("По пути к верёвке он безвреден", not _caught)
	_check("Раненый бежит быстрее погони, но медленнее здорового", _player.wounded_sprint_speed > _bellringer.chase_speed and _player.wounded_sprint_speed < _player.sprint_speed)
	_player.global_position = Vector3(-2.7, 21.05, -4.4)
	_player.rotation.y = -PI * 0.5
	var limp := {"low": 0.0, "roll": 0.0, "speed": 0.0}
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i: int in 80:
		await physics_frame
		limp.low = minf(limp.low, _player.camera.position.y)
		limp.roll = maxf(limp.roll, _player.camera.rotation.z)
		limp.speed = maxf(limp.speed, _flat(_player.velocity, Vector3.ZERO))
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check("Хромота: взгляд проседает и кренится", limp.roll > deg_to_rad(0.6) and limp.low < -0.04, "крен %.1f°, просадка %.3f м" % [rad_to_deg(limp.roll), limp.low])
	_check("Раненый спринт", limp.speed > 3.7 and limp.speed < 4.0, "%.2f м/с" % limp.speed)
	_check("Кровь тянется следом", duel._blood.get_child_count() >= 3, "%d" % duel._blood.get_child_count())
	_check_blood("Звонница", duel._blood.get_children() + [duel._hook_blood.get_node("OnFloor")])
	# Окно без выбитого клина
	await _stand(PIN_SPOT, bell.pin_handle.global_position)
	await _until(func() -> bool: return duel.is_window_open(), 15.0)
	await _wait(0.2)
	_check("Окно открыто, но раму держит клин", _prompt() == tr(duel.prompt_pin_wedged), _prompt())
	_tap("interact")
	await _wait(0.5)
	_check("Штифт с клином не выбить", not bell.is_fallen and duel.phase == phases["RINGING"])
	time = await _until(func() -> bool: return duel.phase == phases["CHASE"], 12.0)
	await _frames(3)
	_check("Не успел: он сходит с настила и гонится насмерть", _bellringer.can_catch and _bellringer.ai_state == _ai_states["CHASE"], "%.1f с" % time)
	# Клин во время погони: Звонарь далеко
	_player.global_position = Vector3(0.0, 40.0, 0.0)
	_player.set_physics_process(false)
	await _until(func() -> bool: return duel.phase == phases["TO_ROPE"], 10.0)
	_check("Погоня кончается, он снова идёт звонить", duel.phase == phases["TO_ROPE"] and not _bellringer.can_catch)
	_player.set_physics_process(true)
	await _stand(WEDGE_SPOT, bell.wedge_handle.global_position)
	_check("Клин: подсказка", _prompt() == "E — выбить клин", _prompt())
	await _hold(0.7)
	await _frames(4)
	_check("Клин отпустили рано: он на месте", not bell.is_wedge_out and bell._wedge.position.is_equal_approx(bell._wedge_rest.origin))
	# Просвет может тут же закрыть удар колокола: Звонарь уже под ним
	var bright: Array[float] = [0.0, 0.0]
	var watch_seal := func() -> void:
		bright[0] = minf(bright[0], minf(duel._seal.dread, _player.manga_post.dread))
		bright[1] = maxf(bright[1], bell._tremor)
	physics_frame.connect(watch_seal)
	await _hold(1.35)
	await _wait(0.7)
	physics_frame.disconnect(watch_seal)
	_check("Клин выбит: колокол гудит и дрожит, тьма на миг отступила", bell._hum_sfx.stream != null and bright[1] > 0.9 and bright[0] < -0.6, "просвет %.2f" % bright[0])
	_check("Клин выбит: лежит на полу, тяга подпрыгнула", bell.is_wedge_out and absf(bell._wedge.global_position.y - 21.07) < 0.05 and bell._tie.position.y > bell._tie_rest.y + 0.08)
	var bell_sway := 0.0
	for i: int in 200:
		await physics_frame
		bell_sway = maxf(bell_sway, absf(rad_to_deg(bell._swing.rotation.x)))
	_check("Колокол закачался", bell_sway > 0.8, "%.1f°" % bell_sway)
	await _stand(PIN_SPOT, bell.pin_handle.global_position)
	_player.global_position = Vector3(0.0, 40.0, 0.0)
	_player.set_physics_process(false)
	await _until(func() -> bool: return duel.phase != phases["RINGING"], 12.0)
	# Клин выбит, но Звонарь не на настиле: колокол мимо него не уронить ни в одной фазе
	for name: String in ["CHASE", "TO_ROPE", "MOUNTING"]:
		await _until(func() -> bool: return duel.phase == phases[name], 30.0)
		var is_reached: bool = duel.phase == phases[name]
		var prompt: String = bell.pin_handle.prompt
		bell.pin_handle.interact()
		await _frames(2)
		_check("Вне окна (%s): штифт не поддаётся" % name, is_reached and not bell.is_fallen and duel.phase == phases[name] and tr(prompt) == tr(duel.prompt_pin_early), prompt)
	await _until(func() -> bool: return duel.is_window_open(), 30.0)
	_player.set_physics_process(true)
	await _stand(PIN_SPOT, bell.pin_handle.global_position)
	var axis: Vector3 = bell._swing.global_position
	_check("Окно: Звонарь стоит под колоколом", _flat(_bellringer.global_position, axis) < 0.3 and _bellringer.global_position.y < bell.get_lip_height() and bell.is_ringing, "в стороне на %.2f м" % _flat(_bellringer.global_position, axis))
	_check_ring_pose(bell)
	_check_chains_clear()
	_check("Окно: штифт отблёскивает и дрожит", bell.is_pin_glinting() and bell._pin_meshes[0].get_instance_shader_parameter(&"shown") > 0.0)
	_check("Настил цел: 12 кусков лежат и держат", bell._segments.size() == 12 and bell._segments.all(func(part: RigidBody3D) -> bool: return part.freeze and part.collision_layer > 0))
	_check("Окно: подсказка", _prompt() == "E — выбить главный штифт!", _prompt())
	var slow := {"min": 1.0, "frames": 0, "thaw": 0, "lip": 0.0, "at_break": 1.0}
	var watch_slow := func() -> void:
		slow.min = minf(slow.min, Engine.time_scale)
		slow.frames += int(Engine.time_scale < 1.0)
	physics_frame.connect(watch_slow)
	bell.deck_broken.connect(func() -> void:
		slow.thaw = bell._segments.filter(func(part: RigidBody3D) -> bool: return not part.freeze and part.collision_layer == 0 and part.collision_mask == 1).size()
		slow.lip = bell.get_lip_height() - bell._deck.global_position.y
		slow.at_break = Engine.time_scale)
	_tap("interact")
	await _wait(0.5)
	_check("Штифт выбит с одного удара", bell.is_fallen and duel.phase == phases["COLLAPSE"])
	time = await _until(func() -> bool: return _chapters.bellringer_defeated, 6.0)
	_check("Звонаря утянуло в колодец: bellringer_defeated", _chapters.bellringer_defeated and not _bellringer.visible and _bellringer.ai_state == _ai_states["INACTIVE"] and _bellringer.collision_layer == 0)
	_check("Доски сорвались, когда губа коснулась настила", slow.thaw == 12 and absf(slow.lip) < 0.25, "кусков %d, губа в %.2f м" % [slow.thaw, slow.lip])
	await _wait(1.0)
	physics_frame.disconnect(watch_slow)
	_check("Замедление: до 0.35 на 0.85–1.0 с, излом внутри, потом снова 1.0", absf(slow.min - 0.35) < 0.01 and slow.frames >= 50 and slow.frames <= 62 and slow.at_break < 0.5 and Engine.time_scale == 1.0, "%.2f, %.2f с, на изломе %.2f" % [slow.min, slow.frames * FRAME, slow.at_break])
	await _wait(4.0)
	var rest: Array = bell._segments.map(func(part: RigidBody3D) -> Vector3: return part.global_position)
	_check("Обломки настила на дне колодца и замерли", bell._segments.all(func(part: RigidBody3D) -> bool: return part.freeze and part.is_visible_in_tree()) and rest.all(func(at: Vector3) -> bool: return at.y < 3.5 and at.y > -0.2 and absf(at.x) < 6.0 and absf(at.z) < 6.0), "выше всех %.2f м" % rest.map(func(at: Vector3) -> float: return at.y).max())
	_check_wreck(bell)
	_check("Обломок сорвал засов: дверь приоткрыта", door.is_unlocked and absf(rad_to_deg(angle_difference(door._closed_yaw, door._leaf.rotation.y)) - door.ajar_angle_deg) < 0.5)
	_check("Штифт больше ничего не предлагает", _prompt() == "", _prompt())
	_check("Рана и алый остаются", _chapters.player_wounded and _chapters.red_accent_intensity == 1.0)
	await _wait(12.0)
	_check("Звон прекратился навсегда", not bell._toll_sfx.playing and not _bellringer.visible and not _bellringer.chime_3d.playing, "колокол %s, колокольчик %s" % [bell._toll_sfx.playing, _bellringer.chime_3d.playing])
	_check("Со звонницы к двери", await _walk([Vector3(3.6, 21, -3.7), Vector3(4.3, 21, -4.8)], 10.0))
	await _stand(_player.global_position, door.global_position + Vector3.UP * 1.5)
	_tap("interact")
	await _wait(door.open_duration + 0.3)
	_check("Крыша открыта: игрок выходит через дверь", await _walk([Vector3(4.55, 21, -9.5)], 8.0), str(_player.global_position))
	_check("Рана — и на крыше", _chapters.player_wounded)
	_chapters.return_to_title()
	await _wait(0.6)
	_check("Главное меню и новая игра: раны нет", not _chapters.player_wounded and not _chapters.bellringer_defeated and _chapters.red_accent_intensity == 0.0)


## Левый кулак на верёвке перед лицом, правая рука с колокольчиком опущена и отведена от тела.
func _check_ring_pose(bell: Node3D) -> void:
	var bones: Skeleton3D = _bellringer.find_children("*", "Skeleton3D", true, false)[0]
	var at := func(bone: String) -> Vector3: return bones.to_global(bones.get_bone_global_pose(bones.find_bone(bone)).origin)
	var palm: Vector3 = (at.call("LeftHand") + at.call("LeftMiddleProximal")) * 0.5
	var fist: Vector3 = at.call("LeftHand")
	var head: Vector3 = at.call("Head")
	_check("Окно: левый кулак держит верёвку", _anim(_bellringer.visual) == &"ring_bell" and _flat(palm, bell._rope.global_position) < 0.09, "ладонь в %.2f м от верёвки" % _flat(palm, bell._rope.global_position))
	_check("Окно: рука идёт перед лицом, а не сквозь него", _flat(fist, head) > 0.25, "%.2f м" % _flat(fist, head))
	var bell_hand: Vector3 = at.call("RightHand")
	_check("Окно: колокольчик опущен и отведён в сторону", bell_hand.y < head.y - 0.6 and _flat(bell_hand, _bellringer.global_position) > 0.5, "ниже головы на %.2f м, в стороне на %.2f м" % [head.y - bell_hand.y, _flat(bell_hand, _bellringer.global_position)])


## Дорога Звонаря под колокол и обратно свободна: ни одна цепь не проходит сквозь него.
func _check_chains_clear() -> void:
	var duel: Node3D = _act._duel
	var way: Array[Vector3] = [duel._deck_entry.global_position, duel._deck_edge.global_position, duel._deck_stand.global_position]
	var chains := _act.find_children("*", "Path3D", true, false).filter(func(path: Path3D) -> bool: return path.get_script() != null and path.is_visible_in_tree())
	var gap := INF
	var nearest := ""
	for i: int in way.size() - 1:
		for k: int in 21:
			var feet := way[i].lerp(way[i + 1], k / 20.0)
			for chain: Path3D in chains:
				for point: Vector3 in chain.curve.get_baked_points():
					var at := chain.to_global(point)
					if at.y > feet.y and at.y < feet.y + 2.3 and _flat(at, feet) < gap:
						gap = _flat(at, feet)
						nearest = "%s у %s" % [_act.get_path_to(chain), at.snappedf(0.01)]
	_check("Цепи: дорога Звонаря под колокол свободна", chains.size() > 2 and gap > 0.45, "ближе всех %s — %.2f м" % [nearest, gap])


## Пятна крови лежат на ровном полу: под краями та же высота, ступеней и обрывов рядом нет.
func _check_blood(title: String, drops: Array) -> void:
	var space := root.world_3d.direct_space_state
	var bad: Array[Vector3] = []
	for drop: BloodSplash in drops:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(drop.global_position + Vector3.UP * 0.2, drop.global_position + Vector3.DOWN * 0.2, 1))
		if hit.is_empty() or not drop.is_floor_flat(space, hit.position, drop.global_basis.x.length(), 1):
			bad.append(drop.global_position.snappedf(0.01))
	_check(title + ": пятна крови не висят и не режутся ступенями", bad.is_empty() and not drops.is_empty(), "пятен %d, плохих %s" % [drops.size(), bad])


## Колокол лежит на боку, ярмо и маховик — отдельно на полу, ничто не висит и не вложено друг в друга, вокруг груды можно пройти.
func _check_wreck(bell: Node3D) -> void:
	var lean := rad_to_deg(bell._swing.global_basis.y.angle_to(Vector3.UP))
	_check("Колокол лежит на боку", lean > 75.0 and lean < 125.0, "ось наклонена на %.0f°" % lean)
	var low: Array[float] = []
	for part: Node3D in [bell._bell, bell._headstock, bell._flywheel]:
		low.append(_lowest(part))
	_check("Колокол, ярмо и маховик лежат, а не висят", low[0] > -0.1 and low[0] < 0.36 and absf(low[1]) < 0.08 and absf(low[2]) < 0.08, "нижние точки %s" % str(low.map(func(y: float) -> float: return snappedf(y, 0.01))))
	var wheel := rad_to_deg(bell._flywheel.global_basis.x.angle_to(Vector3.UP))
	_check("Маховик лежит на полу под малым углом, рядом с колоколом", minf(wheel, 180.0 - wheel) < 25.0 and _flat(bell._flywheel.global_position, bell._bell.global_position) > 2.6 and bell._flywheel.get_parent() == bell, "наклон %.0f°, от колокола %.1f м" % [minf(wheel, 180.0 - wheel), _flat(bell._flywheel.global_position, bell._bell.global_position)])
	_check("Преграды груды включены", bell._wreck_shapes.size() == 3 and bell._wreck_shapes.all(func(shape: CollisionShape3D) -> bool: return not shape.disabled))


func _lowest(part: Node3D) -> float:
	var low := INF
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		for point: Vector3 in mesh.mesh.get_faces():
			low = minf(low, (mesh.global_transform * point).y)
	return low


## Гибель на ярусе 4 возвращает ко входу на звонницу, схватка начинается заново. Две попытки подряд, вторая — до победы.
func _check_retry() -> void:
	await _open_belfry()
	var duel: Node3D = _act._duel
	var bell: Node3D = duel.bell
	var phases: Dictionary = duel.get_script().get_script_constant_map()["Phase"]
	for attempt: int in 2:
		await _stand(AXE_SPOT, duel._axe.global_position)
		await _hold(1.0)
		_check("Попытка %d: топор взят" % (attempt + 1), duel.has_axe())
		duel._phase_time = duel.summon_sec
		await _until(func() -> bool: return _chapters.player_wounded, 30.0)
		bell.knock_wedge_out()
		await _until(func() -> bool: return duel.phase == phases["CHASE"], 30.0)
		_caught = false
		var time := await _until(func() -> bool: return _caught, duel.chase_sec + 0.5)
		_check("Попытка %d: погоня после ранения смертельна" % (attempt + 1), _caught, "%.1f с" % time)
		await _wait(0.5)
		_check("Попытка %d: игрока поймали, схватка его больше не трогает" % (attempt + 1), _bellringer._caught_emitted)
		_chapters.respawn()
		_caught = false
		await _wait(0.5)
		_check("Попытка %d: игрок у входа на звонницу" % (attempt + 1), _player.global_position.distance_to(_belfry_spot()) < 0.5, str(_player.global_position))
		_check("Попытка %d: раны, крови и алого нет" % (attempt + 1), not _chapters.player_wounded and _chapters.red_accent_intensity == 0.0 and duel._blood.get_child_count() == 0 and not duel._vignette_layer.visible and not duel._hook_blood.visible and not _act._wounded._layer.visible and _player.viewmodel_material.get_shader_parameter(&"blood") in [null, 0.0])
		_check("Попытка %d: топор и клин на месте, Звонаря нет" % (attempt + 1), not duel.has_axe() and duel._axe._model.visible and not bell.is_wedge_out and bell._wedge.transform.is_equal_approx(bell._wedge_rest) and duel.phase == phases["WAITING"] and not _bellringer.visible)
		_check("Попытка %d: трап лежит, ярусы 1–2 заново не проходить" % (attempt + 1), _clockwork.is_lowered() and _act._navigation.navigation_mesh == _act.lowered_navmesh)
		await _wait(_act.respawn_grace_sec + 2.0)
		_check("Попытка %d: без топора Звонарь не приходит" % (attempt + 1), not _bellringer.visible)
	# Настоящая сцена смерти на последних мгновениях погони: схватка замирает и не сбивает ему удар
	var visual: Node3D = _bellringer.visual
	await _stand(AXE_SPOT, duel._axe.global_position)
	await _hold(1.0)
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	_check("Дверь: с топором другая мысль", door.is_axe_tried)
	duel._phase_time = duel.summon_sec
	await _until(func() -> bool: return duel.phase == phases["TO_ROPE"], 40.0)
	await _wait(0.5)
	_check("К верёвке он идёт шагом, а не застыв в ударе", _anim(visual) == &"move", _anim(visual))
	_player.set_physics_process(false)
	_player.global_position = Vector3(0.0, 40.0, 0.0)
	await _until(func() -> bool: return duel.phase == phases["RINGING"], 30.0)
	var foreign: Array[StringName] = []
	await _frames(30)
	var ringer: Skeleton3D = visual.find_children("*", "Skeleton3D", true, false)[0]
	var hand := ringer.find_bone("LeftHand")
	var hand_low := INF
	var hand_high := -INF
	var toll_hands: Array[float] = []
	var darkest := 0.0
	var pulses := 0
	while duel.phase == phases["RINGING"]:
		var clip := _anim(visual)
		await physics_frame
		var hand_height := ringer.to_global(ringer.get_bone_global_pose(hand).origin).y
		hand_low = minf(hand_low, hand_height)
		hand_high = maxf(hand_high, hand_height)
		if duel._seal.dread >= duel._seal.toll_peak - 0.01 and darkest < duel._seal.toll_peak - 0.01:
			pulses += 1
		darkest = duel._seal.dread
		if duel._tolls > toll_hands.size():
			toll_hands.append(hand_height)
		if clip != &"ring_bell" and not clip in foreign:
			foreign.append(clip)
	_check("Каждый удар колокола — рывок верёвки, поза одна: ring_bell", duel._pulls == duel._tolls and duel._tolls == 3 and foreign.is_empty(), "рывков %d, ударов %d %s" % [duel._pulls, duel._tolls, foreign])
	_check("Каждый удар сгущает тьму", pulses == 3, "%d" % pulses)
	_check("Верёвку он тянет с размахом", hand_high - hand_low > 0.5, "%.2f м" % (hand_high - hand_low))
	_check("Колокол бьёт, когда рука внизу", toll_hands.size() == 3 and toll_hands.all(func(height: float) -> bool: return height - hand_low < 0.06), "руки выше нижней точки на %s м" % str(toll_hands.map(func(height: float) -> float: return snappedf(height - hand_low, 0.01))))
	await _until(func() -> bool: return duel.phase == phases["CHASE"], 5.0)
	for handler: Callable in [_act._on_player_caught, duel._on_player_caught]:
		_bellringer.player_caught.connect(handler)
	_player.set_physics_process(true)
	_player.global_position = duel._deck_entry.global_position + Vector3(0.0, 0.05, -0.9)
	await _until(func() -> bool: return _shell.state != 1, 6.0)
	duel._phase_time = duel.chase_sec - 0.2
	await _wait(0.8)
	_check("Сцена смерти: погоня не кончается посреди удара", _shell.state != 1 and duel.phase == phases["CHASE"] and visual.state == 4 and _anim(visual) == &"kill_strike", "фаза %d, %s" % [duel.phase, _anim(visual)])
	await _wait(3.0)
	_check("Сцена смерти: колокол за ней молчит", duel.phase == phases["CHASE"] and not bell.is_ringing)
	_shell._on_retry_requested()
	await _wait(1.0)
	for handler: Callable in [_act._on_player_caught, duel._on_player_caught]:
		_bellringer.player_caught.disconnect(handler)
	_check("«Повторить»: схватка снова с начала, у двери прежняя мысль", duel.phase == phases["WAITING"] and duel.is_physics_processing() and not door.is_axe_tried and _player.global_position.distance_to(_belfry_spot()) < 0.5)
	# Гибель посреди каждой фазы не ломает следующую попытку
	for phase: String in ["SUMMONED", "LUNGE", "STAGGER", "MOUNTING", "RINGING", "DISMOUNTING"]:
		await _stand(AXE_SPOT, duel._axe.global_position)
		await _hold(1.0)
		if phase != "SUMMONED":
			duel._phase_time = duel.summon_sec
		await _until(func() -> bool: return duel.phase == phases[phase], 40.0)
		var reached: bool = duel.phase == phases[phase]
		_chapters.respawn()
		await _wait(1.5)
		_check("Сброс из фазы %s" % phase, reached and duel.phase == phases["WAITING"] and not _bellringer.visible and _chapters.red_accent_intensity == 0.0 and not _chapters.player_wounded and not bell.is_ringing and not duel.has_axe())


## Замедление обрывается вместе со сценой: пауза, возрождение, выход в меню — время всегда обычное.
func _check_slow_motion() -> void:
	await _open_belfry()
	for title: String in ["пауза", "возрождение", "выход в меню"]:
		var slow: Node = _act._duel._slow_motion
		slow.play()
		await _wait(0.12)
		var was := Engine.time_scale
		match title:
			"пауза":
				paused = true
			"возрождение":
				_act._duel.reset()
			"выход в меню":
				_chapters.return_to_title()
		await process_frame
		await process_frame
		_check("Замедление и %s: время обычное" % title, was < 0.5 and Engine.time_scale == 1.0, "было %.2f, стало %.2f" % [was, Engine.time_scale])
		paused = false
	await create_timer(1.5).timeout
	_check("В меню время так и идёт обычно", Engine.time_scale == 1.0)


## Ливень слышен и виден только там, где открыто небо.
func _check_rain() -> void:
	await _open_quiet_act()
	_player.set_physics_process(false)
	_act._miracle.set_physics_process(false)
	_act._novice_light.set_physics_process(false)
	var rain: AudioStreamPlayer = _act._rain_sound
	var filter: AudioEffectLowPassFilter = rain._filter
	var rain_bus := AudioServer.get_bus_index(&"Rain")
	_check("Ливень идёт своей шиной прямо в Master: сайдчейна и приглушения от фонаря на ней нет", rain.playing and rain.bus == &"Rain" and AudioServer.get_bus_send(rain_bus) == &"Master" and range(AudioServer.get_bus_effect_count(rain_bus)).all(func(i: int) -> bool: return AudioServer.get_bus_effect(rain_bus, i) is AudioEffectLowPassFilter))
	_check("Ливень — бесшовная петля", (rain.stream.get_stream(0) if rain.stream is AudioStreamRandomizer else rain.stream).loop)
	# Место, громкость от и до, срез от и до
	var places: Dictionary[String, Array] = {
		"ярус 1": [Vector3(-2.8, 0.05, -3.4), -80.0, -28.0, 100.0, 600.0],
		"ярус 2": [Vector3(-2.8, 7.05, -4.3), -80.0, -28.0, 100.0, 600.0],
		"ярус 3": [Vector3(-2.8, 14.05, -4.3), -18.0, -9.0, 800.0, 1000.0],
		"звонница": [Vector3(3.6, 21.05, -3.0), -3.5, -1.5, 5000.0, 12000.0],
		"крыша": [Vector3(4.55, 21.05, -12.0), -0.2, 0.0, 20000.0, 20600.0],
		"башенка наверху": [Vector3(16.2, 21.05, -40.2), -16.0, -10.0, 600.0, 1200.0],
		"башенка у нижней двери": [_get_turret_path()[-1], -9.0, -4.0, 1500.0, 5000.0],
	}
	var last := INF
	for title: String in places:
		var place := places[title]
		_player.global_position = place[0]
		await _wait(0.4)
		var is_heard: bool = rain.volume_db >= place[1] and rain.volume_db <= place[2] and filter.cutoff_hz >= place[3] and filter.cutoff_hz <= place[4]
		_check("Ливень, %s" % title, is_heard, "%.1f дБ, срез %.0f Гц" % [rain.volume_db, filter.cutoff_hz])
	# Из двери на крышу звук открывается плавно, без скачка
	_player.global_position = Vector3(4.3, 21.05, -4.6)
	await _wait(1.0)
	var jump := 0.0
	last = rain.volume_db
	for i: int in 180:
		_player.global_position.z -= 0.045
		await physics_frame
		jump = maxf(jump, absf(rain.volume_db - last))
		last = rain.volume_db
	await _wait(1.5)
	_check("Выход на крышу: ливень открывается плавно", jump < 0.3 and rain.volume_db > -0.3, "шаг до %.2f дБ" % jump)
	# Фонарь ливню не указ: сравнивается настоящий уровень шины, а не только числа
	var tone := AudioStreamPlayer.new()
	tone.stream = _make_tone()
	tone.bus = &"Rain"
	rain.volume_db = -80.0
	rain.set_process(false)
	root.add_child(tone)
	tone.play()
	await _real_wait(0.5)
	var open_db := await _measure_bus(rain_bus)
	_player.set_lantern_open(false)
	await _real_wait(1.0)
	var closed_db := await _measure_bus(rain_bus)
	_check("Фонарь закрыт: ливень на крыше звучит так же", absf(open_db - closed_db) <= 0.1 and open_db > -40.0, "открыт %.2f дБ, закрыт %.2f дБ" % [open_db, closed_db])
	_player.set_lantern_open(true)
	tone.queue_free()
	rain.set_process(true)
	await _wait(1.5)
	# Петля длиной 52 с: с 50-й секунды звук проходит через стык
	rain.play(50.0)
	await _real_wait(4.0)
	_check("Ливень не обрывается на стыке петли (52 с)", rain.playing and rain.get_playback_position() < 10.0, "%.1f с" % rain.get_playback_position())
	var loud := AudioServer.get_bus_volume_db(rain_bus)
	_shell._pause()
	await create_timer(1.0).timeout
	_check("Пауза: ливень глохнет, но не обрывается", rain.playing and AudioServer.get_bus_volume_db(rain_bus) < loud - 3.0 and _is_bus_muffled(rain_bus))
	_shell._resume()
	await _wait(1.0)
	_check("После паузы ливень прежний", is_equal_approx(AudioServer.get_bus_volume_db(rain_bus), loud) and not _is_bus_muffled(rain_bus) and rain.volume_db > -0.3)
	# Капли: в закрытых ярусах их нет
	var volume: Node3D = _act.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is RainVolume)[0]
	_player.global_position = Vector3(-2.8, 14.05, -4.3)
	await _frames(4)
	var is_dry := not volume.visible
	_player.global_position = Vector3(3.6, 21.05, -3.0)
	await _frames(4)
	_check("Капли начинаются со звонницы, на ярусе 3 их нет", volume.min_height >= 21.0 and is_dry and volume.visible)


## Ровный тон 440 Гц, петля в целое число периодов: уровень шины от него не плавает.
func _make_tone() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(44100 * 2)
	for i: int in 44100:
		data.encode_s16(i * 2, roundi(9000.0 * sin(TAU * 440.0 * i / 44100.0)))
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 44100
	tone.data = data
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 44100
	return tone


## Настоящие секунды: под --fixed-fps игра идёт быстрее звука.
func _real_wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


## Пик шины за полсекунды, дБ.
func _measure_bus(bus: int) -> float:
	var peak := -200.0
	for i: int in 10:
		await _real_wait(0.05)
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(bus, 0))
	return peak


func _is_bus_muffled(bus: int) -> bool:
	for i: int in AudioServer.get_bus_effect_count(bus):
		var filter := AudioServer.get_bus_effect(bus, i) as AudioEffectLowPassFilter
		if filter != null and AudioServer.is_bus_effect_enabled(bus, i) and filter.cutoff_hz < 5000.0:
			return true
	return false


## Кладка, перила, противовесы и дверь: дыр, врезок и касаний нет.
func _check_build() -> void:
	for title: String in RAIL_MODELS:
		if not ResourceLoader.exists("res://assets/models/%s.glb" % title):
			_check(title + ": модель на месте", false)
			continue
		var model := (load("res://assets/models/%s.glb" % title) as PackedScene).instantiate()
		var faces := PackedVector3Array()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			faces.append_array(mesh.mesh.get_faces())
		var count := _count_holes(faces)
		_check("%s: торцы закрыты, насквозь не видно" % title, count.x <= count.y / 2000 and count.y > 100, "лучей %d, дыр %d" % [count.y, count.x])
		model.free()
	for item: Array in CLOSED_MODELS:
		var model := (load("res://assets/models/%s.glb" % item[0]) as PackedScene).instantiate()
		var open_edges := _count_open_edges((model.find_child(item[1], true, false) as MeshInstance3D).mesh.get_faces())
		_check("%s, %s: меш замкнут" % item, open_edges == 0, "открытых рёбер %d" % open_edges)
		model.free()
	await _open_quiet_act()
	await _lower_trap()
	# Просвет над маршами: балка не режет лестницу
	for flight: Array in [[TO_TIER_2[3], TO_TIER_2[4]], [TO_TIER_2[4], TO_TIER_2[5]], [TO_TIER_3[1], TO_TIER_3[2]], [TO_TIER_3[2], TO_TIER_3[3]], [TO_BELFRY[4], TO_BELFRY[5]], [TO_BELFRY[5], TO_BELFRY[6]]]:
		var blocked: Array[Vector3] = []
		for i: int in range(1, 20):
			var foot := (flight[0] as Vector3).lerp(flight[1], i / 20.0)
			var step := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 1.3, foot + Vector3.DOWN, 1))
			foot = step.position if not step.is_empty() else foot
			if not _is_clear(foot + Vector3.UP * 0.35, foot + Vector3.UP * 2.0, "Tower"):
				blocked.append(foot)
		_check("Марш %.1f → %.1f м: над ступенями чисто" % [flight[0].y, flight[1].y], blocked.is_empty(), str(blocked.slice(0, 3)))
	# Противовесы на крайнем размахе
	var rails: Array[AABB] = []
	for mesh: MeshInstance3D in _act.get_node("Tower").find_children("*", "MeshInstance3D", true, false):
		if _is_part_of_rail(mesh):
			rails.append(mesh.global_transform * mesh.get_aabb())
	for name: String in ["WeightEast", "WeightWest"]:
		var weight: Node3D = _act._duel.bell.get_node(name)
		weight.set_process(false)
		var gap := INF
		for turn: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			weight.rotation = Vector3(deg_to_rad(weight.sway_deg.x) * turn.x, 0.0, deg_to_rad(weight.sway_deg.y) * turn.y)
			for mesh: MeshInstance3D in weight.find_children("*", "MeshInstance3D", true, false):
				var box := mesh.global_transform * mesh.get_aabb()
				for rail: AABB in rails:
					var away := (box.get_center() - rail.get_center()).abs() - (box.size + rail.size) * 0.5
					gap = minf(gap, maxf(away.x, maxf(away.y, away.z)))
		_check("%s: до ограды колодца не меньше 0.25 м" % name, rails.size() >= 8 and gap >= 0.25, "%.2f м, оград %d" % [gap, rails.size()])
	# Открытая створка не режет камень
	_player.global_position = Vector3(3.0, 21.05, -3.6)
	var door: Node3D = _act.get_node("Interactables/RoofDoor")
	door.stand_open()
	await _frames(20)
	var cuts := 0
	for mesh: MeshInstance3D in door._leaf.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.get_aabb()
		var axis := 0 if box.size.x > box.size.z else 2
		for i: int in 12:
			var a := box.get_center()
			a.y = box.position.y + box.size.y * (i + 0.5) / 14.0
			var b := a
			a[axis] = box.position[axis] + 0.05
			b[axis] = box.end[axis] - 0.02
			for part: String in ["Tower", "Roof"]:
				cuts += int(not _is_clear(mesh.global_transform * a, mesh.global_transform * b, part))
	_check("Открытая дверь на крышу: камня не касается", cuts == 0, "%d" % cuts)
	var mark: MeshInstance3D = _act.get_node("Roof/MasonMark")
	var texture: Texture2D = (mark.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"mask_tex")
	_check("Клеймо каменщика: на крыше, без тени и подсказки, маска без сжатия", mark.cast_shadow == 0 and texture.resource_path.ends_with("mason_mark_scratches.png") and texture.get_image().get_format() in [Image.FORMAT_L8, Image.FORMAT_RGB8, Image.FORMAT_RGBA8])


## Игрок прижимается к перилам и к стене на каждом марше, вверх и вниз, шагом и бегом: ход ровный, без рывков по высоте и без зависаний.
func _check_slide() -> void:
	await _open_quiet_act()
	await _lower_trap()
	_player.stamina_duration = 60.0
	for tier: int in 3:
		for side: String in SLIDES:
			var ends: Array = SLIDES[side].duplicate()
			# Трап короче каменного марша, а сразу за ним стоят козлы вала
			if tier == 1 and side == "A":
				ends[0] = Vector3(3.2, 0.0, 4.6)
			for is_down: bool in [false, true]:
				for is_at_rail: bool in [true, false]:
					for is_running: bool in [false, true]:
						await _slide(tier, side, ends, is_down, is_at_rail, is_running)


func _slide(tier: int, side: String, ends: Array, is_down: bool, is_at_rail: bool, is_running: bool) -> void:
	var lift := Vector3.UP * FLOORS[tier]
	var from := (ends[1] if is_down else ends[0]) as Vector3 + lift
	var to := (ends[0] if is_down else ends[1]) as Vector3 + lift
	var along := (to - from) * Vector3(1.0, 0.0, 1.0)
	var length := along.length()
	along /= length
	var press := (ends[2] as Vector3) * (1.0 if is_at_rail else -1.0)
	_player.global_position = from + along * SLIDE_INSET + Vector3.UP * (0.1 if is_down else 0.1 + 0.5 * SLIDE_INSET)
	_player.velocity = Vector3.ZERO
	await _frames(20)
	var direction := along + press * tan(deg_to_rad(SLIDE_ANGLE))
	_player.rotation.y = atan2(-direction.x, -direction.z)
	Input.action_press("move_forward")
	if is_running:
		Input.action_press("sprint")
	var last := _player.global_position
	var last_rise := 0.0
	var jerk := 0.0
	var hung := 0
	var longest := 0
	var spot := Vector3.ZERO
	var time := 0.0
	# Разгон в счёт не идёт
	var skip := 15
	while (_player.global_position - from).dot(along) < length and time < 9.0:
		await physics_frame
		time += FRAME
		var step := _player.global_position - last
		last = _player.global_position
		if skip > 0:
			skip -= 1
			last_rise = step.y
			continue
		if absf(step.y - last_rise) > jerk:
			jerk = absf(step.y - last_rise)
			spot = last
		last_rise = step.y
		hung = hung + 1 if step.dot(along) < 0.4 * FRAME * _player.walk_speed else 0
		longest = maxi(longest, hung)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check("Скольжение: ярус %d, марш %s %s, вдоль %s, %s" % [tier + 1, side, "вниз" if is_down else "вверх", "перил" if is_at_rail else "стены", "бегом" if is_running else "шагом"], time < 9.0 and jerk < SLIDE_JERK and longest <= 2, "%.1f с, рывок %.3f м у %s, заминка %d кадров" % [time, jerk, spot.snappedf(0.01), longest])


func _is_part_of_rail(node: Node) -> bool:
	while node != _act:
		if String(node.name).begins_with("Rail") or String(node.name).begins_with("ShaftRail"):
			return true
		node = node.get_parent()
	return false


## Лучи вдоль X и Z через всю модель с обеих сторон: первой должна встретиться лицевая грань. x — попаданий в изнанку, y — всего попаданий.
func _count_holes(faces: PackedVector3Array) -> Vector2i:
	var triangles := TriangleMesh.new()
	triangles.create_from_faces(faces)
	var box := AABB(faces[0], Vector3.ZERO)
	for point: Vector3 in faces:
		box = box.expand(point)
	box = box.grow(0.1)
	var count := Vector2i.ZERO
	for axis: int in [0, 2]:
		var across := 2 - axis
		var steps := Vector2i(mini(ceili(box.size[across] / 0.0213), 160), mini(ceili(box.size.y / 0.0217), 160))
		for i: int in steps.x:
			for j: int in steps.y:
				var a := box.position
				a[across] += box.size[across] * (i + 0.37) / steps.x
				a.y += box.size.y * (j + 0.41) / steps.y
				var b := a
				b[axis] = box.end[axis]
				for ray: Array in [[a, b], [b, a]]:
					var hit := triangles.intersect_segment(ray[0], ray[1])
					if hit.is_empty():
						continue
					var face: int = hit.face_index * 3
					var normal := Plane(faces[face], faces[face + 1], faces[face + 2]).normal
					count.y += 1
					count.x += int(normal.dot(ray[1] - ray[0]) > 0.0)
	return count


## Рёбра, у которых нет встречного: сквозь них видно изнанку.
func _count_open_edges(faces: PackedVector3Array) -> int:
	var edges: Dictionary[String, int] = {}
	for i: int in range(0, faces.size(), 3):
		for k: int in 3:
			var a := Vector3i((faces[i + k] * 5000.0).round())
			var b := Vector3i((faces[i + (k + 1) % 3] * 5000.0).round())
			if a == b:
				continue
			var is_forward := a < b
			var key := "%s%s" % ([a, b] if is_forward else [b, a])
			edges[key] = edges.get(key, 0) + (1 if is_forward else -1)
	return edges.values().filter(func(count: int) -> bool: return count != 0).size()


## Ход по винтовой лестнице башенки: от верхней площадки до двери во двор.
func _get_turret_path() -> Array[Vector3]:
	var path: Array[Vector3] = [Vector3(16.85, 21.0, -39.6)]
	for angle: int in range(20, 485, 15):
		var turn := deg_to_rad(angle)
		var depth := 4.18 * clampf((angle - 34.0) / 429.0, 0.0, 1.0)
		path.append(Vector3(16.85 + 1.07 * sin(turn), 21.0 - depth, -40.986 + 1.07 * cos(turn)))
	return path


## Строгий фильтр цвета. До ранения в кадре ни одного цветного пикселя, после — только серые и глубокий алый: R > G, R > B, |G - B| <= 3.
func _check_palette() -> void:
	var print: Image = (load("res://assets/textures/flash_04_wound_crimson.png") as Texture2D).get_image()
	var count := _count_colours(print, 1)
	_check("Гравюра ранения: только серые и алые точки", count.y == 0 and count.x > 1000 and print.get_format() in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8], "алых %d, чужих %d" % [count.x, count.y])
	if DisplayServer.get_name() == "headless":
		print("ПРОПУСК  Цвет кадра: headless не рисует, нужен запуск с окном")
		return
	await _open_belfry()
	var duel: Node3D = _act._duel
	var bell: Node3D = duel.bell
	for view: Array in PALETTE_VIEWS:
		for is_flash: bool in [false, true]:
			count = await _count_frame(view[0], view[1], is_flash)
			_check("До ранения, %s, %s" % [view[2], "вспышка" if is_flash else "фонарь"], count == Vector2i.ZERO, "цветных точек %d" % (count.x + count.y))
	# Кровь лежит, но алый канал ещё закрыт: она чёрная
	_player.global_position = Vector3(3.6, 21.05, -3.6)
	duel._blood_left = 4
	duel._spill(Vector3(3.6, 21.05, -3.6), 1.7)
	duel._blood_left = 0
	count = await _count_frame(Vector3(2.4, 21.05, -4.4), Vector3(3.6, 21.0, -3.6), true)
	_check("Кровь без алого канала — тушь", count == Vector2i.ZERO, "цветных точек %d" % (count.x + count.y))
	# Вспышка с первого, негативного кадра, рост канала и виньетка
	_bellringer.set_player(_player)
	duel._wound_player()
	var worst := 0
	var reds := 0
	for i: int in 40:
		await process_frame
		await RenderingServer.frame_post_draw
		count = _count_colours(root.get_texture().get_image(), 4)
		reds = maxi(reds, count.x)
		worst = maxi(worst, count.y)
	_check("Ранение кадр за кадром: негатив, рост алого, виньетка", worst == 0 and reds > 1000, "алых до %d, чужих %d" % [reds, worst])
	await _wait(3.5)
	_check("Канал открыт", _chapters.red_accent_intensity == 1.0)
	for view: Array in PALETTE_VIEWS:
		for is_flash: bool in [false, true]:
			count = await _count_frame(view[0], view[1], is_flash)
			_check("После ранения, %s, %s" % [view[2], "вспышка" if is_flash else "фонарь"], count.y == 0, "алых %d, чужих %d" % [count.x, count.y])
	count = await _count_frame(Vector3(2.4, 21.05, -4.4), Vector3(3.6, 21.0, -3.6), false)
	# Дальше проверяется цвет самих предметов: алые края кадра и кровь на фонаре убраны
	_act._wounded.set_process(false)
	_act._wounded._layer.hide()
	_player.set_lantern_bloody(false)
	var miracle: Node3D = _act._miracle
	miracle._shaft.show()
	miracle._set_amount(1.0)
	var worst_roof := 0
	for spot: Vector3 in [Vector3(4.55, 21.05, -9.5), Vector3(4.55, 21.05, -14.0), Vector3(4.55, 21.05, -19.0)]:
		miracle.sky.set_rent(1.0, spot.direction_to(miracle._top.global_position))
		worst_roof = maxi(worst_roof, (await _count_frame(spot, Vector3(10.7, 26.0, -27.9), false)).y)
	miracle._shaft.hide()
	miracle._set_amount(0.0)
	var sky: StormSky = miracle.sky
	var eyes := Vector3(10.7, 23.8, -20.0)
	_check("Чёрное Затмение: цвета нет", (await _count_frame(eyes, eyes + Vector3.UP * 1.6 + sky.get_eclipse_direction() * 40.0, false)) == Vector2i.ZERO)
	var bolt_dots := await _count_frame(eyes, Vector3(12.0, 33.0, -50.0), true)
	_check("Ветвистая молния: чужих цветов нет", bolt_dots.y == 0, "алых %d, чужих %d" % [bolt_dots.x, bolt_dots.y])
	_check("Столб света: чужих цветов нет", worst_roof == 0, "%d" % worst_roof)
	var novice: Node3D = _act._novice_light
	novice.set_physics_process(false)
	novice.phase = 1
	novice._phase_time = 3.0
	novice._way = 7.0
	novice._novice.pose(&"limp_walk")
	novice._walk(0.8, 0.02)
	novice.show()
	novice.lookout.set_physics_process(false)
	_player.set_zoom(1.0, novice.lookout.zoomed_fov)
	_act.get_node("Atmosphere").hide()
	var light := await _count_frame(Vector3(16.95, 21.05, -32.9), novice.global_position, false)
	var lit_dots := _count_light(root.get_texture().get_image())
	novice.hide()
	await _count_frame(Vector3(16.95, 21.05, -32.9), novice.global_position, false)
	var dark_dots := _count_light(root.get_texture().get_image())
	_player.set_zoom(0.0, novice.lookout.zoomed_fov)
	_check("Послушник с фонарём: только белый и серый", light == Vector2i.ZERO, "%s" % light)
	_check("Огонёк виден в темноте двора", lit_dots > 6 and dark_dots == 0, "светлых точек %d, без него %d" % [lit_dots, dark_dots])
	_check("Кровь на полу алая", count.x > 300 and count.y == 0, "алых %d, чужих %d" % [count.x, count.y])
	# Обрушение при открытом алом канале: кровь героя убрана — ни у Звонаря, ни у досок и пыли алого нет
	_act.get_node("Atmosphere").show()
	duel.set_physics_process(false)
	duel._blood.hide()
	duel._hook_blood.hide()
	_bellringer.emerge_at(duel._deck_stand.global_transform)
	_bellringer.set_physics_process(false)
	await _stand(PIN_SPOT, Vector3(0.0, 19.6, 0.0))
	bell.collapse()
	var fall_colours := Vector2i.ZERO
	for i: int in 110:
		await process_frame
		if i % 3 == 0:
			await RenderingServer.frame_post_draw
			fall_colours += _count_colours(root.get_texture().get_image(), 2)
	_check("Обрушение: Звонарь, доски и пыль — ни одной цветной точки", fall_colours == Vector2i.ZERO, "%s" % fall_colours)


func _count_frame(spot: Vector3, target: Vector3, is_flash: bool) -> Vector2i:
	await _stand(spot, target)
	for i: int in 4:
		_shell.lightning.intensity_changed.emit(1.0 if is_flash else 0.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var count := _count_colours(root.get_texture().get_image(), 1)
	_shell.lightning.intensity_changed.emit(0.0)
	return count


## Светлые точки в середине кадра, 40 × 40.
func _count_light(image: Image) -> int:
	var count := 0
	for x: int in 40:
		for y: int in 40:
			count += int(image.get_pixel(image.get_width() / 2 - 20 + x, image.get_height() / 2 - 20 + y).r > 0.8)
	return count


## x — алых точек, y — точек любого другого цвета.
func _count_colours(image: Image, step: int) -> Vector2i:
	var rgb := image.duplicate() as Image
	rgb.convert(Image.FORMAT_RGB8)
	var data := rgb.get_data()
	var count := Vector2i.ZERO
	for i: int in range(0, data.size(), 3 * step):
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


## Невидимых стен нет: там, где игрока останавливает коллизия, в полуметре за ней есть и видимая деталь.
func _report_walls(title: String, start: Vector3) -> void:
	const STEP: float = 0.5
	var space := root.world_3d.direct_space_state
	var meshes: Array[Array] = []
	for mesh: MeshInstance3D in _act.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh != null and mesh.global_position.y > 5.0 - 30.0:
			meshes.append([mesh, mesh.global_transform * mesh.get_aabb(), null])
	# Цепь в проёме перил — MultiMesh, лучом её не поймать: сверяемся с её кривой
	var chains: Array[Node] = _act.get_node("Tower/Belfry").find_children("Chain", "Path3D", true, false)
	var seen: Dictionary[Vector3i, bool] = {}
	var open: Array[Vector3] = [start]
	var ghosts: Array[Vector3] = []
	var walls := 0
	var index := 0
	while index < open.size() and index < 4000:
		var from := open[index]
		index += 1
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var to := from + side * STEP
			var eye := from + Vector3.UP * 0.9
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + side * (STEP + 0.6), 17, [_player.get_rid()]))
			if not wall.is_empty():
				walls += 1
				var is_chain := chains.any(func(chain: Path3D) -> bool:
					var at := chain.to_local(wall.position)
					return at.distance_to(chain.curve.get_closest_point(at)) < 0.6)
				if not is_chain and not _is_wall_seen(meshes, from, side, eye.distance_to(wall.position) + 0.5):
					ghosts.append(wall.position)
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.8, to + Vector3.DOWN * 0.8, 17, [_player.get_rid()]))
			if hit.is_empty():
				continue
			to.y = hit.position.y
			var key := Vector3i(roundi(to.x / STEP), roundi(to.y / 0.8), roundi(to.z / STEP))
			if to.y < _act.belfry_height:
				continue
			if not seen.has(key):
				seen[key] = true
				open.append(to)
	_check(title + ": невидимых стен нет", ghosts.is_empty() and walls > 40, "проверено %d, без видимой преграды %d %s" % [walls, ghosts.size(), str(ghosts.slice(0, 6))])


func _is_wall_seen(meshes: Array[Array], from: Vector3, side: Vector3, distance: float) -> bool:
	# Между балясинами и прутьями решётки луч проскакивает: смотрим и чуть левее, и чуть правее
	var across := side.cross(Vector3.UP)
	# Порог проёма над колодцем низкий: 0.4 м
	var shifts: Array[Vector3] = [Vector3.UP * -0.4, Vector3.UP * 0.4, Vector3.UP * -0.6]
	for i: int in range(-4, 5):
		shifts.append(across * 0.05 * i)
		# Прут в проломе парапета провис: только там преграда ниже остальных
		if from.distance_to(_act._novice_light.lookout.global_position) < 3.0:
			shifts.append(across * 0.05 * i + Vector3.UP * -0.4)
	for shift: Vector3 in shifts:
		var a := from + Vector3.UP * 0.9 + shift
		var b := a + side * distance
		for entry: Array in meshes:
			if (entry[1] as AABB).intersects_segment(a, b) == null:
				continue
			var mesh := entry[0] as MeshInstance3D
			if entry[2] == null:
				entry[2] = mesh.mesh.generate_triangle_mesh()
			var inverse := mesh.global_transform.affine_inverse()
			if not (entry[2] as TriangleMesh).intersect_segment(inverse * a, inverse * b).is_empty():
				return true
	return false


## Открытая дверь на крышу, рана, судьба Послушника, без самопроизвольных молний.
func _open_roof(fate: int) -> void:
	_chapters.launch_debug(4, fate, 2)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	await _wait(3.6)
	_shell.lightning.set_process(false)
	_hud.clear()


## Акт IV сразу у входа на звонницу, без молний.
func _open_belfry() -> void:
	_chapters.launch_debug(4, 1, 1)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	await _wait(3.6)
	_shell.lightning.set_process(false)
	_hud.clear()


func _anim(visual: Node3D) -> StringName:
	return visual.animation_tree["parameters/playback"].get_current_node()


func _belfry_spot() -> Vector3:
	return (_act.get_node("SpawnPoints/CheckpointBelfry") as Node3D).global_position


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


func _is_grey(color: Color) -> bool:
	return is_equal_approx(color.r, color.g) and is_equal_approx(color.g, color.b)


func _path_miss(map: RID, from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	return path[-1].distance_to(to) if not path.is_empty() else INF


func _chain_end(chain: Path3D) -> Vector3:
	return chain.to_global(chain.curve.get_point_position(chain.curve.point_count - 1))


## Акт IV без молний и без Звонаря.
func _open_quiet_act() -> void:
	await _open_act(4)
	_shell.lightning.set_process(false)
	_hold_emergence()
	await _wait(3.6)
	_bellringer.set_active(true)
	_bellringer.set_physics_process(false)
	_place_bellringer(Vector3(0.0, 0.0, -9.0), 0.0)
	_hud.clear()


## Звонарь сам не придёт: ни по высоте игрока, ни по времени.
func _hold_emergence() -> void:
	_act._is_respawned = true
	_act._emerge_left = INF


func _lower_trap() -> void:
	_clockwork._knock_wedge_out()
	await _wait(0.3)
	_clockwork._release_pawl()
	await _wait(2.4)


## Удержание E столько секунд.
func _hold(seconds: float) -> void:
	Input.action_press("interact")
	_tap("interact")
	await _wait(seconds)
	Input.action_release("interact")
	await _frames(2)


## Игрок идёт обычным шагом через точки. Ложь, если застрял.
func _walk(points: Array, limit: float) -> bool:
	var left := limit
	Input.action_press("move_forward")
	for point: Vector3 in points:
		while _flat(_player.global_position, point) > 0.25 and left > 0.0:
			var to := point - _player.global_position
			_player.rotation.y = atan2(-to.x, -to.z)
			await physics_frame
			left -= FRAME
	Input.action_release("move_forward")
	await _frames(12)
	return left > 0.0 and absf(_player.global_position.y - (points.back() as Vector3).y) < 0.35


func _push(direction: Vector3, seconds: float) -> void:
	_player.rotation.y = atan2(-direction.x, -direction.z)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(seconds)
	Input.action_release("sprint")
	Input.action_release("move_forward")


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
	_clockwork = _act.get_node("Tower/TowerClockwork")
	_gate = _act.get_node("Interactables/TowerGate")


func _press_f9() -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F9
		event.keycode = KEY_F9
		event.pressed = is_pressed
		Input.parse_input_event(event)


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
	# Створки врат пропускают его, пока открыты
	query.exclude = [_bellringer.get_rid(), _player.get_rid(), _gate.get_rid()]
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


func _place_bellringer(spot: Vector3, yaw: float) -> void:
	_caught = false
	_bellringer._caught_emitted = false
	_bellringer.global_position = spot
	_bellringer.rotation = Vector3(0.0, yaw, 0.0)
	_bellringer.velocity = Vector3.ZERO
	_bellringer._head_pivot.rotation = Vector3.ZERO
	_perception.reset()


func _on_navmesh(map: RID, point: Vector3) -> Vector3:
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return Vector3(snapped.x, point.y, snapped.z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Новая игра сразу с нужного акта.
func _open_act(act: int) -> void:
	_chapters.launch_standalone(act)
	await _frames(4)
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get("state") == 1)
	_find()
	while not _bellringer._is_navigation_ready():
		await physics_frame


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
