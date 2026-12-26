extends SceneTree
## Автопроверка Акта IV: переход и сохранение, панель отладки, приход Звонаря, часовой привод трапа, проход пешком от врат до звонницы и по крыше, обход и погоня по ярусам, карманы, записка, свет и цвет.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act4.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- save, -- dev, -- arrival, -- trap, -- walk, -- roof, -- patrol, -- chase, -- pockets, -- look в конце команды.
## Аргумент запуска проверяется отдельно: -- arg --act=4

const FRAME: float = 1.0 / 60.0
const LOAD_LIMIT_MS: int = 40000
## Через все четыре яруса около 125 м.
const CHASE_LIMIT: float = 60.0
const PATROL_LIMIT: float = 150.0
const FLOORS: Array[float] = [0.0, 7.0, 14.0, 21.0]
## Доля обхода, когда вспышка выдала бы игрока, %: в нише и за работой у механизма.
const NICHE_EXPOSURE: float = 6.5
const WORK_EXPOSURE: float = 21.0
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
	_check("Алый канал в Фазе 5А не включён", _chapters.red_accent_intensity == 0.0 and _chapters.dawn_tint_intensity == 0.0)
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
	_check(title + ": кнопка меню", button.visible and button.text == "Продолжить (Акт IV)", button.text)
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
	_check("Панель F9: кнопка «Акт IV (Колокольня)»", panel.visible and button.text == "Акт IV (Колокольня)" and button.is_visible_in_tree(), button.text)
	(panel._fate_buttons[2] as Button).button_pressed = true
	var old := current_scene.get_instance_id()
	button.pressed.emit()
	await _until_loaded(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old and current_scene.get("state") == 1)
	await _wait(1.2)
	_find()
	_check("Из панели: Акт IV, судьба, записи паломника, отладочная пометка", _chapters.current_act == 4 and _chapters.novice_fate == 2 and _chapters.has_journal and _chapters.is_debug_launch)
	_check("Из панели: сохранение не тронуто", FileAccess.get_file_as_bytes(_chapters._save_path) == save)
	_check("В отладочном запуске дверь на крышу отперта", _act.get_node("Interactables/RoofDoor").is_unlocked)
	_press_f9()
	await _frames(2)
	_check("F9 в Акте IV: выбрана его кнопка", root.gui_get_focus_owner() == current_scene.get_node("DevPanel")._act_buttons[3])
	_press_f9()
	await _frames(2)
	_chapters.return_to_title()
	await _wait(0.5)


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
	_check("Вход: титр", _hud.act_title.visible and _act.act_title == TITLE, _act.act_title)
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
	_check("Мысль о поднятой лестнице", _hud.thought_label.text == _act.trap_thought if "thought_label" in _hud else _act._is_trap_seen)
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
	_check("Записка: без света не читается", _prompt() == note.prompt_dark, _prompt())
	_player.set_lantern_open(true)
	await _wait(0.4)
	_tap("interact")
	await _wait(0.4)
	var entries: Node = _shell.get_node("JournalOverlay").get_node("%Entries")
	_check("Записка: карточка, не длиннее 20 слов, сразу в записях", note.card.is_open and note.card.caption == NOTE and NOTE.split(" ", false).size() <= 20 and entries.get_child_count() == 1 and entries.get_child(0).get_node("Text").text == NOTE, "%d слов" % NOTE.split(" ", false).size())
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
	_check("Дверь на крышу заперта", _prompt() == door.prompt_locked, _prompt())
	_tap("interact")
	await _frames(4)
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


## Отладочный запуск: дверь открыта, крыша, горгулья, парапет, спуск и экран конца акта.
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
	await _stand(_player.global_position, door.global_position + Vector3.UP * 1.5)
	_check("Дверь: «E — выйти на крышу»", _prompt() == "E — выйти на крышу" and _act._roof.visible, _prompt())
	_tap("interact")
	await _wait(door.open_duration + 0.3)
	_check("Крыша пешком: желоб, конёк у горгульи, южный желоб", await _walk(ROOF, 45.0), str(_player.global_position))
	await _stand(_player.global_position, _act.get_node("Interactables/Descent").global_position)
	_check("Спуск: подсказка", _prompt() == "E — спуститься", _prompt())
	# С крыши не упасть
	var fell: Array[Vector3] = []
	for spot: Vector3 in [Vector3(4.55, 21.05, -20.0), Vector3(16.85, 21.05, -20.0), Vector3(10.7, 24.0, -10.0), Vector3(10.7, 24.1, -40.0), Vector3(4.55, 21.05, -41.5), Vector3(16.85, 21.05, -8.5)]:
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
	await _stand(Vector3(16.85, 21.05, -38.9), _act.get_node("Interactables/Descent").global_position)
	await _hold(0.8)
	var screen: Control = _shell.get_node("MenuLayer/ActEndScreen")
	await _until(func() -> bool: return screen.visible, 6.0)
	await _wait(1.2)
	var words: String = " ".join(screen.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
	_check("Экран «Конец Акта IV — в разработке»", screen.visible and words.begins_with("Конец Акта IV — в разработке"), words)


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
		return not light.editor_only and (not light is SpotLight3D and light.name != "KillSequenceLight" or light.shadow_enabled or not _is_grey(light.light_color) or (light is SpotLight3D and light.spot_angle > MAX_CONE)))
	_check("Лампы: конусы не шире 60°, без теней, белые", bad_lights.is_empty(), str(bad_lights))
	var masks: Dictionary[int, int] = {}
	for light: Node in _act.get_node("Lighting").get_children():
		masks[light.light_cull_mask] = masks.get(light.light_cull_mask, 0) + 1
	_check("Лампы разнесены по слоям: ярусы, звонница, крыша, горгулья", masks.keys().size() == 4 and masks.values().max() <= 2, str(masks))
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
	return _hud.prompt_label.text if _hud.prompt_panel.is_visible_in_tree() else ""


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
