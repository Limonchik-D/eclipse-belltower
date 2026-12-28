extends SceneTree
## Автопроверка интерфейса: меню, настройки, пауза, чистый HUD, подсказки, гравюра, мысли, дверь между актами и удержание E.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_interface.gd
## Настройки игрока в user://settings.cfg автотест не трогает: у него свой файл. Части можно гонять порознь и одновременно: -- menu, -- play, -- exits, -- journal, -- demo, -- ink в конце команды. Часть ink нужна ещё раз с окном, без --headless; часть window — только с окном, она меняет режим экрана. Код выхода 1, если есть провал.

const HOLD_PART: float = 1.0

var _failed: int = 0
var _shell: Node
var _hud: Node
var _player: CharacterBody3D
var _chapters: Node
var _audio: Node
var _settings: Node
var _mouse_point: Vector2


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_audio = root.get_node("AudioManager")
	_settings = root.get_node("GameSettings")
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "menu" in parts:
		await _open_game()
		await _check_menu()
		_check_settings()
		await _check_tabs()
		await _check_keys()
	if parts.is_empty() or "play" in parts:
		await _open_game()
		await _check_act1()
		await _check_engraving()
		await _check_lines()
		await _check_camera_settings()
		await _check_pause()
		await _check_door(true, 0.0)
		await _check_seals()
	if parts.is_empty() or "exits" in parts:
		await _open_game()
		await _check_door(false, 6.0)
		await _check_pause_exits()
	if parts.is_empty() or "journal" in parts:
		await _check_journal()
		_check_old_name()
	if parts.is_empty() or "demo" in parts:
		await _open_game()
		await _check_demo()
	if "window" in parts:
		await _check_window()
	if parts.is_empty() or "ink" in parts:
		await _check_ink()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _open_game() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _wait(0.5)
	_shell = current_scene
	_hud = _shell.hud
	_player = _shell.player


func _check_menu() -> void:
	# Без окна кадр квадратный, а композиция меню рассчитана на 16:9
	root.size = Vector2i(1280, 720)
	await _frames(2)
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	var backdrop: Node3D = menu.backdrop
	var lantern: Node3D = backdrop.lantern
	_check("Меню: видно, за ним живая 3D-сцена, HUD скрыт", menu.visible and backdrop.visible and not root.disable_3d and root.get_camera_3d() == backdrop.camera and not _hud.hud_root.visible)
	var autoloads := ProjectSettings.get_property_list().map(func(item: Dictionary) -> String: return item.name).filter(func(name: String) -> bool: return name.begins_with("autoload/"))
	_check("Автозагрузка: только четыре своих узла, Pillowfort нет", autoloads.size() == 4 and not autoloads.any(func(name: String) -> bool: return name.containsn("pillowfort")) and not DirAccess.dir_exists_absolute("res://pillowfort"), str(autoloads))
	_check("Меню: кадров Veo нет", not DirAccess.dir_exists_absolute("res://assets/ui/menu") and not ResourceLoader.exists("res://assets/shaders/menu_rain.gdshader"))
	var lights := backdrop.find_children("*", "Light3D", true, false)
	var shadows := lantern.find_children("*", "GeometryInstance3D", true, false).filter(func(mesh: GeometryInstance3D) -> bool: return mesh.visible and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_check("Меню: две лампы, фонарь и цепь тени не бросают", lights.size() == 2 and shadows.is_empty(), "%d ламп, теней %s" % [lights.size(), shadows])
	for step: Array in [[0.0, -1.0], [1.0, 1.0], [0.5, 0.0]]:
		_move_mouse(step[0])
		var start: Vector2 = backdrop.gaze
		await _wait(backdrop.gaze_delay_sec - 0.05)
		var waited: Vector2 = backdrop.gaze
		await _wait(0.25)
		var moved: Vector2 = backdrop.gaze
		await _wait(2.4)
		var turned := rad_to_deg(backdrop.gaze.x)
		_check("Меню: курсор X=%.0f%%, взгляд ждёт %.2f с и плавно приходит" % [step[0] * 100.0, backdrop.gaze_delay_sec], waited.is_equal_approx(start) and not moved.is_equal_approx(start) and absf(turned - step[1] * backdrop.max_gaze_deg.x) < 0.6, "%.1f°" % turned)
	_check("Меню: пределы взгляда 22–28° и 6–8°", backdrop.max_gaze_deg.x >= 22.0 and backdrop.max_gaze_deg.x <= 28.0 and backdrop.max_gaze_deg.y >= 6.0 and backdrop.max_gaze_deg.y <= 8.0)
	await _check_gaze(backdrop)
	for value: float in [-1.0, 0.0, 1.0]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = value
		root.push_input(stick)
		await _wait(2.6)
		_check("Меню: стик %.0f" % value, absf(rad_to_deg(backdrop.gaze.x) - value * backdrop.max_gaze_deg.x) < 0.6)
	await _check_lantern(menu)
	menu.get_node("%SettingsButton").pressed.emit()
	var panel: Control = menu.get_node("SettingsPanel")
	_check("Меню: настройки открываются поверх", panel.visible and not menu.get_node("Menu").visible)


## Мышь дёргают от края к краю каждые три кадра — голова идёт не быстрее предела, без рывков и не за пределы.
func _check_gaze(backdrop: Node3D) -> void:
	var fastest := 0.0
	var sharpest := 0.0
	var farthest := 0.0
	var last_speed := 0.0
	var place := rad_to_deg(backdrop.gaze.x)
	for i: int in 240:
		if i % 3 == 0:
			_move_mouse(1.0 if i % 60 < 40 else 0.0)
		await process_frame
		var now := rad_to_deg(backdrop.gaze.x)
		var speed := (now - place) * 60.0
		place = now
		fastest = maxf(fastest, absf(speed))
		sharpest = maxf(sharpest, absf(speed - last_speed))
		farthest = maxf(farthest, absf(now))
		last_speed = speed
	_check("Меню: рывки мыши не ускоряют голову", fastest > 5.0 and fastest <= backdrop.max_turn_speed_deg + 0.5, "%.0f°/с" % fastest)
	_check("Меню: скорость головы меняется плавно", sharpest <= backdrop.max_turn_speed_deg * 0.3, "не больше %.1f°/с за кадр" % sharpest)
	_check("Меню: дальше предела голова не идёт", farthest <= backdrop.max_gaze_deg.x + 0.1, "%.1f°" % farthest)


## Фонарь-маятник: наведение, щелчок, удержание, взмах, предел, затухание, скрип и курсоры.
func _check_lantern(menu: Control) -> void:
	var backdrop: Node3D = menu.backdrop
	var lantern: Node3D = backdrop.lantern
	var calm := func() -> void:
		lantern.angle = 0.0
		lantern.angular_velocity = 0.0
	var on_screen := func() -> Vector2: return backdrop.camera.unproject_position(lantern.get_node("GrabZone/Shape").global_position)
	calm.call()
	_check("Курсор: стрелка, раскачка и захват заданы, рабочая точка внутри", _settings.CURSORS.size() == 3 and _settings.CURSORS.keys().all(func(shape: int) -> bool: return _settings.CURSORS[shape].get_size() == Vector2(32, 32) and Rect2(0, 0, 32, 32).has_point(_settings.CURSOR_HOTSPOTS[shape])))
	await _mouse(Vector2(900, 100))
	_check("Курсор: вне фонаря обычный", menu.mouse_default_cursor_shape == Control.CURSOR_ARROW)
	var at: Vector2 = on_screen.call()
	await _mouse(at)
	_check("Курсор: на фонаре — раскачка", menu.mouse_default_cursor_shape == Control.CURSOR_MOVE, str(at))
	# Щелчок левее и правее середины толкает в разные стороны
	for side: float in [-1.0, 1.0]:
		calm.call()
		await _frames(1)
		at = on_screen.call() + Vector2(side * 14.0, 0.0)
		await _mouse(at)
		await _mouse_button(at, true)
		await _mouse_button(at, false)
		var peak := 0.0
		for i: int in 60:
			await process_frame
			peak = maxf(peak, lantern.angle * -side)
		_check("Фонарь: щелчок %s толкает %s" % [["слева", "справа"][int(side > 0.0)], ["вправо", "влево"][int(side > 0.0)]], rad_to_deg(peak) > 10.0, "%.0f°" % rad_to_deg(peak))
	# Удержание: фонарь мягко идёт за курсором, за предел не выходит, после отпускания качается сам
	calm.call()
	await _frames(1)
	at = on_screen.call()
	await _mouse(at)
	await _mouse_button(at, true)
	_check("Курсор: фонарь зажат — захват", lantern.is_held and menu.mouse_default_cursor_shape == Control.CURSOR_DRAG)
	var jump := 0.0
	var before: float = lantern.angle
	for i: int in 60:
		await _mouse(at + Vector2(minf(i * 14.0, 700.0), 0.0), true)
		jump = maxf(jump, absf(lantern.angle - before))
		before = lantern.angle
	_check("Фонарь: идёт за курсором без скачков, предел %.0f°" % lantern.max_angle_deg, rad_to_deg(lantern.angle) > 20.0 and rad_to_deg(lantern.angle) <= lantern.max_angle_deg + 0.01 and rad_to_deg(jump) < 5.0, "%.1f°, за кадр не больше %.1f°" % [rad_to_deg(lantern.angle), rad_to_deg(jump)])
	await _mouse_button(at + Vector2(700, 0), false)
	var far_left := 0.0
	for i: int in 120:
		await process_frame
		far_left = minf(far_left, lantern.angle)
	_check("Фонарь: отпустили — качнулся в другую сторону", not lantern.is_held and rad_to_deg(far_left) < -8.0, "%.0f°" % rad_to_deg(far_left))
	_check("Фонарь: предел 35–42°", lantern.max_angle_deg >= 35.0 and lantern.max_angle_deg <= 42.0)
	# Самый сильный толчок: за предел и за кадр фонарь не уходит, скрипит не чаще паузы, потом затихает
	var creaks := {"count": 0}
	var count_creak := func(_strength: float) -> void: creaks.count += 1
	lantern.creaked.connect(count_creak)
	var widest := 0.0
	var screen := Rect2(Vector2.ZERO, menu.size)
	var is_in_frame := true
	for i: int in 300:
		if i % 20 == 0 and i < 200:
			lantern.push(9.0 if i % 40 == 0 else -9.0)
		await process_frame
		widest = maxf(widest, absf(lantern.angle))
		is_in_frame = is_in_frame and screen.has_point(on_screen.call())
	lantern.creaked.disconnect(count_creak)
	_check("Фонарь: толчки изо всех сил — в пределах и в кадре", rad_to_deg(widest) <= lantern.max_angle_deg + 0.01 and is_in_frame, "%.1f°" % rad_to_deg(widest))
	_check("Фонарь: скрип с паузами", creaks.count >= 2 and creaks.count <= 5, "%d за 5 с" % creaks.count)
	_check("Фонарь: скрип идёт в шину SFX", (_audio._events[&"MenuChain"] as AudioStreamPlayer).bus == &"SFX")
	await _wait(12.0)
	var rest := 0.0
	for i: int in 120:
		await process_frame
		rest = maxf(rest, absf(lantern.angle))
	_check("Фонарь: сам затихает, остаётся сквозняк", rad_to_deg(rest) < 5.0, "%.1f°" % rad_to_deg(rest))
	# Взмах с зажатой кнопкой через фонарь
	calm.call()
	at = on_screen.call()
	for i: int in 8:
		await _mouse(at + Vector2(-140.0 + i * 40.0, 0.0), true)
	_check("Фонарь: взмах слева направо толкает вправо", lantern.angular_velocity > 0.5 or lantern.angle > 0.1, "%.2f рад/с" % lantern.angular_velocity)
	# Пункт меню фонарь не перехватывает
	calm.call()
	var button: Button = menu.get_node("%SettingsButton")
	var middle := button.get_global_rect().get_center()
	await _mouse(middle)
	await _mouse_button(middle, true)
	_check("Меню: щелчок по пункту до фонаря не доходит", not lantern.is_held)
	await _mouse_button(middle, false)
	_check("Меню: пункт под курсором срабатывает", (menu.get_node("SettingsPanel") as Control).visible)
	(menu.get_node("SettingsPanel") as Control).close()
	await _frames(2)


## Демо: акт за дверью закрыт, сохранение готово для полной версии, прощальный экран ведёт в меню, «Продолжить» — в Акт II.
func _check_demo() -> void:
	_check("Демо: без тега demo игра полная", not _chapters.is_demo and _chapters.is_act_open(Acts.Id.COURTYARD))
	_chapters.is_demo = true
	_check("Демо: открыты только Акты I и II", [1, 2, 3, 4, 5].map(func(act: int) -> bool: return _chapters.is_act_open(act)) == [true, true, false, false, false])
	_chapters.launch_standalone(Acts.Id.NAVE)
	await scene_changed
	_shell = current_scene
	await _wait(1.0)
	_chapters.novice_fate = _chapters.NoviceFate.SAVED
	_chapters.has_journal = true
	_chapters.preload_act(Acts.Id.TRANSEPT)
	_chapters.change_act(Acts.Id.TRANSEPT)
	var farewell: Control = _shell.get_node("MenuLayer/DemoEndScreen")
	# Сначала затемнение и шаги в темноте, как на любом переходе
	for i: int in 900:
		if farewell.visible:
			break
		await process_frame
	# Экран ещё проявляется, а игрок уже нажимает: щелчок не теряется
	await _frames(5)
	_check("Демо: вместо Акта III прощальный экран", farewell.visible and _shell.act_level == null and _chapters.current_act == Acts.Id.NAVE and farewell.get_node("%WishlistButton").has_focus() and not _shell.hud.hud_root.visible)
	_check("Демо: адрес Steam пока пустой, кнопка ничего не открывает", farewell.steam_store_url.is_empty())
	farewell.get_node("%WishlistButton").pressed.emit()
	await _key(KEY_ESCAPE)
	_check("Демо: Esc паузу здесь не открывает", farewell.visible and not paused)
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	_check("Демо: сохранение с пройденным Актом II, судьбой Послушника и записями", file.get_value("progress", "completed_act") == 2 and file.get_value("progress", "current_act") == 2 and file.get_value("progress", "novice_fate") == _chapters.NoviceFate.SAVED and file.get_value("progress", "has_journal") == true)
	farewell.get_node("%MainMenuButton").pressed.emit()
	farewell.get_node("%MainMenuButton").pressed.emit()
	await scene_changed
	await _wait(0.5)
	_shell = current_scene
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	_chapters._read_save()
	_check("Демо: снова меню, под заголовком DEMO", menu.visible and menu.get_node("%DemoLabel").is_visible_in_tree() and menu.get_node("%DemoLabel").text == "MENU_DEMO")
	_check("Демо: «Продолжить» ведёт в Акт II", _chapters.saved_act == Acts.Id.NAVE and tr(menu.get_node("%ContinueButton").text).contains("Акт II)"), menu.get_node("%ContinueButton").text)
	_chapters.continue_game()
	await scene_changed
	await _wait(0.5)
	_check("Демо: Акт II начат заново, судьба Послушника не решена", _chapters.current_act == Acts.Id.NAVE and _chapters.novice_fate == _chapters.NoviceFate.UNDECIDED)
	# То же сохранение открывает полная версия
	_chapters.is_demo = false
	_chapters._read_save()
	_check("Полная версия: сохранение из демо продолжает с Акта III", _chapters.saved_act == Acts.Id.TRANSEPT and _chapters._saved_fate == _chapters.NoviceFate.SAVED and _chapters._saved_has_journal)
	# А демо не портит сохранение, которое ушло дальше
	file.set_value("progress", "current_act", Acts.Id.BELLTOWER)
	file.set_value("progress", "completed_act", Acts.Id.TRANSEPT)
	file.save(_chapters._save_path)
	var bytes := FileAccess.get_file_as_bytes(_chapters._save_path)
	_chapters.is_demo = true
	_chapters._read_save()
	_chapters._write_save(Acts.Id.CRYPT)
	_check("Демо: сохранение полной версии из Акта IV не перезаписано", _chapters.saved_act == Acts.Id.NAVE and FileAccess.get_file_as_bytes(_chapters._save_path) == bytes)
	_chapters.is_demo = false
	_check_demo_files()


## Из сборки демо выброшены файлы поздних актов. Ни один из них не нужен оболочке и Актам I–II.
func _check_demo_files() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	_check("Экспорт: пресет Windows Steam Demo с тегом demo", presets.get_value("preset.1", "name") == "Windows Steam Demo" and presets.get_value("preset.1", "custom_features") == "demo" and presets.get_value("preset.0", "custom_features") == "")
	_check("Экспорт: tools/, tests/, docs/ и marketing/ не попадают ни в один пресет", ["preset.0", "preset.1"].all(func(section: String) -> bool: return ["tools/*", "tests/*", "docs/*", "marketing/*"].all(func(mask: String) -> bool: return mask in str(presets.get_value(section, "exclude_filter")))))
	# С литералом [] у Packed-массива экспорт Godot 4.8 теряет значения, заданные на экземплярах сцены
	var literal := RegEx.create_from_string("@export var \\w+: Packed\\w+Array = \\[")
	var risky: Array[String] = []
	_find_scripts("res://scripts", func(path: String) -> void:
		if literal.search(FileAccess.get_file_as_string(path)) != null:
			risky.append(path)
	)
	_check("Экспорт: у Packed-массивов нет начального значения []", risky.is_empty(), str(risky))
	_check("Экспорт: иконка в обоих пресетах", ["preset.0.options", "preset.1.options"].all(func(section: String) -> bool: return presets.get_value(section, "application/icon") == "res://assets/ui/app_icon.ico"))
	var masks: PackedStringArray = str(presets.get_value("preset.1", "exclude_filter")).split(",")
	var needed: Dictionary[String, bool] = {}
	var queue: Array[String] = ["res://scenes/Game.tscn", "res://scenes/AudioManager.tscn", "res://scripts/autoload/game_settings.gd", "res://scripts/autoload/chapter_manager.gd", Acts.SCENES[Acts.Id.CRYPT], Acts.SCENES[Acts.Id.NAVE]]
	while not queue.is_empty():
		var path: String = queue.pop_back()
		if needed.has(path):
			continue
		needed[path] = true
		for line: String in ResourceLoader.get_dependencies(path):
			queue.append(line.get_slice("::", 2) if line.contains("::") else line)
	var lost := needed.keys().filter(func(path: String) -> bool: return Array(masks).any(func(mask: String) -> bool: return path.trim_prefix("res://").match(mask.strip_edges())))
	_check("Экспорт: демо не теряет ни одного нужного файла", needed.size() > 300 and lost.is_empty(), "нужно %d, потеряно %s" % [needed.size(), lost])


func _find_scripts(folder: String, visit: Callable) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			visit.call(folder.path_join(file))
	for subfolder: String in DirAccess.get_directories_at(folder):
		_find_scripts(folder.path_join(subfolder), visit)


## Запись на диск и чтение, как после перезапуска игры. Файл игрока при этом цел.
func _check_settings() -> void:
	_check("Настройки: автотест пишет в свой файл", _settings._path != _settings.PATH and _settings._path.contains("test"))
	var player_file := FileAccess.get_file_as_bytes(_settings.PATH)
	var panel: Control = _shell.get_node("MenuLayer/InteractiveMenu/SettingsPanel")
	var names: Array[String] = ["mouse_look", "stick_look", "master_volume", "render_scale", "ink_density", "brightness", "sfx_volume", "ambience_volume"]
	var values: Array[float] = [1.5, 0.7, 0.4, 0.8, 1.25, 0.85, 0.5, 0.0]
	for i: int in names.size():
		panel.get_node("%" + ["MouseSlider", "StickSlider", "VolumeSlider", "RenderSlider", "InkSlider", "BrightnessSlider", "SfxSlider", "AmbienceSlider"][i]).value = values[i]
	_check("Настройки: громкость слышна сразу", is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.4))
	_check("Настройки: масштаб рендера 3D действует сразу", is_equal_approx(root.scaling_3d_scale, 0.8) and tr(panel.get_node("%RenderValue").text) == "80 %", tr(panel.get_node("%RenderValue").text))
	var ink: HSlider = panel.get_node("%InkSlider")
	_check("Штриховка: ползунок 50–125 %, подпись меняется", ink.min_value == 0.5 and ink.max_value == 1.25 and tr(panel.get_node("%InkValue").text) == "125 %", tr(panel.get_node("%InkValue").text))
	var bright: HSlider = panel.get_node("%BrightnessSlider")
	_check("Яркость: ползунок 85–125 %, исходно 100 %", bright.min_value == 0.85 and bright.max_value == 1.25)
	_check("Громкость: SFX — шаги, механизмы, Звонарь, интерфейс", [&"Footsteps", &"SFX", &"Bellringer", &"UI"].all(func(bus: StringName) -> bool: return is_equal_approx(_get_bus_db(bus) - _audio._bus_volumes[bus], linear_to_db(0.5))))
	_check("Громкость: окружение и ливень на нуле молчат", _get_bus_db(&"Ambience") <= -80.0 and _get_bus_db(&"Rain") <= -80.0)
	# Списки: щелчок по правой половине, по левой, клавиши вправо и влево, круг
	for option_name: String in ["%WindowOption", "%ResolutionOption", "%VsyncOption", "%InvertOption", "%SwayOption", "%SubtitleOption"]:
		var option: OptionSelector = panel.get_node(option_name)
		var first := option.selected
		var seen: Array[int] = []
		for way: Array in [[true, 0.8], [true, 0.2], [false, KEY_RIGHT], [false, KEY_LEFT]]:
			option._gui_input(_make_click(option, way[1]) if way[0] else _make_key(way[1]))
			seen.append(option.selected)
		var next := (first + 1) % option.options.size()
		_check("Список %s: мышь и клавиши, по кругу" % option.name, seen == [next, first, next, first], str(seen))
		for i: int in option.options.size() - 1:
			option._gui_input(_make_key(KEY_RIGHT))
	var chosen: Array = _get_choices()
	panel.close()
	for value_name: String in names:
		_settings.set(value_name, 1.0)
	_set_choices([0, Vector2i(1600, 900), true, false, false, false])
	_settings.load_settings()
	_check("Настройки: окно, V-Sync, инверсия, покачивание, субтитры читаются с диска", _get_choices() == chosen and chosen.slice(3) == [true, true, true], str(chosen))
	_check("Настройки: читаются с диска", range(names.size()).all(func(i: int) -> bool: return is_equal_approx(_settings.get(names[i]), values[i])), str(names.map(func(value_name: String) -> float: return _settings.get(value_name))))
	var broken := ConfigFile.new()
	broken.set_value("settings", "mouse_look", "много")
	broken.set_value("settings", "ink_density", 9.0)
	broken.set_value("settings", "brightness", 0.0)
	broken.set_value("settings", "window_mode", 77)
	broken.set_value("settings", "resolution", Vector2i(3, 3))
	broken.set_value("settings", "invert_y", "да")
	broken.save(_settings._path)
	_settings.load_settings()
	_check("Настройки: испорченное число не читается, лишнее ограничено", is_equal_approx(_settings.mouse_look, 1.5) and is_equal_approx(_settings.ink_density, 1.25) and is_equal_approx(_settings.brightness, 0.85) and _get_choices().slice(0, 4) == [2, chosen[1], chosen[2], chosen[3]], str(_get_choices()))
	_set_choices([2, Vector2i(1280, 720), true, false, false, false])
	for value_name: String in names:
		_settings.set(value_name, 1.0)
	_settings.save_settings()
	_check("Настройки: файл игрока не изменился", FileAccess.get_file_as_bytes(_settings.PATH) == player_file)


func _get_bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _get_choices() -> Array:
	return [_settings.window_mode, _settings.resolution, _settings.is_vsync_on, _settings.invert_y, _settings.is_sway_reduced, _settings.large_subtitles]


func _set_choices(values: Array) -> void:
	for i: int in 6:
		_settings.set(["window_mode", "resolution", "is_vsync_on", "invert_y", "is_sway_reduced", "large_subtitles"][i], values[i])


func _make_click(option: Control, ratio: float) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = option.size * Vector2(ratio, 0.5)
	return click


func _make_key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	return event


## Вкладки: мышь, Page Up и Page Down, LB и RB. Панель при этом не меняет размер и целиком на экране.
func _check_tabs() -> void:
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	menu.get_node("%SettingsButton").pressed.emit()
	await _frames(2)
	var panel: Control = menu.get_node("SettingsPanel")
	var pages: Array[Node] = panel.get_node("%Pages").get_children()
	var tabs: Array[Node] = panel.get_node("%Tabs").get_children()
	var get_shown := func() -> int: return pages.find_custom(func(page: Control) -> bool: return page.visible) if pages.filter(func(page: Control) -> bool: return page.visible).size() == 1 else -1
	_check("Вкладки: открыта первая, фокус на ней", tabs.size() == 3 and get_shown.call() == 0 and tabs[0].has_focus() and tabs[0].is_active)
	var sizes: Array[Vector2] = []
	for i: int in [1, 2, 0]:
		tabs[i].pressed.emit()
		await _wait(0.2)
		sizes.append((panel.get_node("CenterBox/Panel") as Control).size)
		_check("Вкладки: «%s» — указатели только у неё" % tr(tabs[i].text), get_shown.call() == i and tabs.map(func(tab: Control) -> bool: return tab.get_node("Pointers").modulate.a > 0.99) == [i == 0, i == 1, i == 2])
	_check("Панель настроек целиком на экране 1280×720 и не прыгает", sizes[0] == sizes[1] and sizes[1] == sizes[2] and sizes[0].y <= 716.0 and sizes[0].x <= 1276.0, str(sizes))
	await _key(KEY_PAGEDOWN)
	var by_key: int = get_shown.call()
	await _key(KEY_PAGEUP)
	await _key(KEY_PAGEUP)
	_check("Вкладки: Page Down и Page Up, по кругу", by_key == 1 and get_shown.call() == 2)
	for case: Array in [[JOY_BUTTON_RIGHT_SHOULDER, 0], [JOY_BUTTON_LEFT_SHOULDER, 2]]:
		for pressed: bool in [true, false]:
			var button := InputEventJoypadButton.new()
			button.button_index = case[0]
			button.pressed = pressed
			Input.parse_input_event(button)
			await _frames(2)
		_check("Вкладки: %s" % ("RB" if case[0] == JOY_BUTTON_RIGHT_SHOULDER else "LB"), get_shown.call() == case[1])
	# С вкладки вниз — к её настройкам, а не мимо
	for i: int in 3:
		panel.show_tab(i)
		await _frames(2)
		await _key(KEY_DOWN)
		_check("Вкладки: вниз с «%s» — к её настройкам" % tr(tabs[i].text), pages[i].is_ancestor_of(root.gui_get_focus_owner()), str(root.gui_get_focus_owner()))
	panel.close()


## Инверсия оси Y и сниженное покачивание — на живом герое.
func _check_camera_settings() -> void:
	await _stand(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.5, -8.0))
	var turns: Array[float] = []
	for is_inverted: bool in [false, true]:
		_settings.invert_y = is_inverted
		_player._pitch = 0.0
		for value: float in [0.8, 0.0]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_RIGHT_Y
			stick.axis_value = value
			Input.parse_input_event(stick)
			await _frames(12)
		turns.append(_player._pitch)
		turns.append(_player._get_pitch_sign())
	_settings.invert_y = false
	_check("Инверсия оси Y: стик вниз смотрит вверх, мышь переворачивает тот же знак", turns[0] < -0.02 and is_equal_approx(turns[0], -turns[2]) and turns[1] == 1.0 and turns[3] == -1.0, str(turns))
	var sways: Array[float] = []
	for is_reduced: bool in [false, true]:
		_settings.is_sway_reduced = is_reduced
		await _stand(Vector3(0.0, 0.05, 4.0), Vector3(0.0, 1.5, -8.0))
		_player._bob_phase = 0.0
		_player.camera.position = Vector3.ZERO
		Input.action_press("move_forward")
		var sway := 0.0
		for i: int in 90:
			await physics_frame
			sway = maxf(sway, absf(_player.camera.position.y))
		Input.action_release("move_forward")
		sways.append(sway)
	_settings.is_sway_reduced = false
	_check("Покачивание камеры: сниженное в 2.5 раза меньше", sways[0] > 0.02 and absf(sways[0] / sways[1] - 2.5) < 0.1, "%.4f и %.4f м" % [sways[0], sways[1]])


## Только с окном: режимы окна по-настоящему. Слишком большое окно ужимается, а не вылезает за экран.
func _check_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var screen := DisplayServer.screen_get_size(root.current_screen)
	_settings.is_window_managed = true
	for case: Array in [[2, Vector2i(1280, 720)], [2, Vector2i(2560, 1440)], [1, Vector2i(1280, 720)], [0, Vector2i.ZERO], [0, Vector2i(1280, 720)], [2, Vector2i(1280, 720)]]:
		_settings.window_mode = case[0]
		_settings.resolution = case[1]
		_settings.apply_window()
		await create_timer(0.7).timeout
		var free := DisplayServer.screen_get_usable_rect(root.current_screen)
		var window := Rect2i(root.position, root.size)
		var scale := root.scaling_3d_scale
		var details := "окно %s, экран %s, 3D %.2f" % [window, screen, scale]
		if case[0] == 2:
			var is_whole: bool = window.size == case[1] or (case[1].y > free.size.y and absf(window.size.aspect() - 16.0 / 9.0) < 0.01)
			_check("Окно %s: целиком на экране, рамка видна" % case[1], root.mode == Window.MODE_WINDOWED and free.encloses(window) and root.get_position_with_decorations().y >= free.position.y and is_whole and scale == 1.0, details)
		else:
			var wanted := 1.0 if case[1] == Vector2i.ZERO else minf(1.0, float(case[1].y) / screen.y)
			_check("%s, %s: во весь экран, 3D в выбранном разрешении" % [["Полноэкранный", "Без рамок"][case[0]], case[1]], root.mode == [Window.MODE_EXCLUSIVE_FULLSCREEN, Window.MODE_FULLSCREEN][case[0]] and absi(window.size.y - screen.y) <= 2 and is_equal_approx(scale, wanted), details)
	for is_on: bool in [false, true]:
		_settings.is_vsync_on = is_on
		_settings.apply_vsync()
		_check("V-Sync: %s" % is_on, (DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED) == is_on)
	_settings.is_window_managed = false


## Переназначение клавиш из панели: ввод, Esc, повтор, запрет, запись, испорченный файл, сброс.
func _check_keys() -> void:
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	menu.get_node("%SettingsButton").pressed.emit()
	await _frames(2)
	var panel: Control = menu.get_node("SettingsPanel")
	var buttons: Dictionary[StringName, Button] = {}
	for button: Button in panel.get_node("%Controls").find_children("*", "KeyBindButton", true, false):
		buttons[button.action] = button
	_check("Клавиши: восемь действий, исходные W S A D Shift F E J", buttons.size() == 8 and ["move_forward", "move_back", "move_left", "move_right", "sprint", "toggle_lantern", "interact", "journal"].map(func(action: String) -> String: return tr(buttons[action].text)) == ["W", "S", "A", "D", "Shift", "F", "E", "J"], str(buttons.values().map(func(button: Button) -> String: return tr(button.text))))
	var message: Label = panel.get_node("%KeysMessage")
	var use := buttons[&"interact"]
	use.pressed.emit()
	_check("Клавиши: кнопка ждёт", tr(use.text) == tr(use.text_waiting) and tr(message.text).contains("Esc"), tr(message.text))
	await _key(KEY_ESCAPE)
	_check("Клавиши: Esc отменяет ввод, панель открыта", panel.visible and tr(use.text) == "E" and _settings.get_key(&"interact") == KEY_E)
	use.pressed.emit()
	await _key(KEY_F)
	_check("Клавиши: занятая отклонена и названа", use.is_waiting and _settings.get_key(&"interact") == KEY_E and tr(message.text).contains("Фонарь"), tr(message.text))
	for key: Key in [KEY_TAB, KEY_F12]:
		await _key(key)
		_check("Клавиши: %s не принимается" % OS.get_keycode_string(key), use.is_waiting and _settings.get_key(&"interact") == KEY_E and tr(message.text).contains("систем"), tr(message.text))
	_check("Клавиши: Esc и F9 не отдаются", not _settings.get_key_refusal(&"interact", KEY_ESCAPE).is_empty() and not _settings.get_key_refusal(&"interact", KEY_F9).is_empty())
	await _key(KEY_UP)
	_check("Клавиши: стрелка занята шагом", use.is_waiting and tr(message.text).contains("Вперёд"), tr(message.text))
	await _key(KEY_G)
	_check("Клавиши: G принята", not use.is_waiting and tr(use.text) == "G" and _settings.get_key(&"interact") == KEY_G)
	for pair: Array in [[&"journal", KEY_K], [&"toggle_lantern", KEY_SPACE], [&"move_forward", KEY_I]]:
		buttons[pair[0]].pressed.emit()
		await _key(pair[1])
	_check("Клавиши: пробел подписан по-русски", tr(buttons[&"toggle_lantern"].text) == "Пробел", tr(buttons[&"toggle_lantern"].text))
	var press := InputEventKey.new()
	press.pressed = true
	press.physical_keycode = KEY_G
	var old_press := press.duplicate() as InputEventKey
	old_press.physical_keycode = KEY_E
	_check("Клавиши: действие слушается G, а не E", press.is_action_pressed(&"interact") and not old_press.is_action_pressed(&"interact"))
	_check("Клавиши: геймпад и стрелки на месте", InputMap.action_get_events(&"move_forward").size() == 3 and InputMap.action_get_events(&"interact").size() == 2)
	_check("Подсказки: новые клавиши", _settings.fill_keys("{interact} — открыть, {journal}, {toggle_lantern}, {move}") == "G — открыть, K, Пробел, IASD" and tr(_hud.new_clue_label.text) == "[K] Новая запись", _settings.fill_keys("{interact} {journal} {toggle_lantern} {move}"))
	_hud.show_item("Записи паломника [{journal}]", null)
	_check("Подсказки: плашка предмета", tr(_hud.item_label.text) == "Записи паломника [K]", tr(_hud.item_label.text))
	_hud.show_hint("{toggle_lantern} — закрыть фонарь")
	_check("Подсказки: обучающая", tr(_hud.prompt_label.text) == "Пробел — закрыть фонарь", tr(_hud.prompt_label.text))
	panel.close()
	_settings.reset_keys()
	_check("Подсказка на экране меняется вместе с клавишей", tr(_hud.prompt_label.text) == "F — закрыть фонарь", tr(_hud.prompt_label.text))
	_hud.clear()
	_settings.load_settings()
	_check("Клавиши: после перезапуска те же", _settings.get_key(&"interact") == KEY_G and _settings.get_key(&"journal") == KEY_K and _settings.get_key(&"toggle_lantern") == KEY_SPACE and _settings.get_key(&"move_forward") == KEY_I)
	for case: Array in [["повтор", KEY_G], ["запретная", KEY_ESCAPE], ["не число", "G"]]:
		var file := ConfigFile.new()
		file.load(_settings._path)
		file.set_value("keys", "journal", case[1])
		file.save(_settings._path)
		_settings.load_settings()
		_check("Клавиши: в файле %s — исходная раскладка" % case[0], _settings.get_key(&"interact") == KEY_E and _settings.get_key(&"journal") == KEY_J)
		_settings.set_key(&"interact", KEY_G)
	panel.open()
	panel.get_node("%ResetButton").pressed.emit()
	_check("«Сбросить по умолчанию»: все восемь", tr(panel.get_node("%ResetButton").text) == "Сбросить по умолчанию" and tr(use.text) == "E" and _settings.REBINDABLE.keys().all(func(action: StringName) -> bool: return _settings.get_key(action) == _settings._default_keys[action]))
	panel.close()
	var journal_keys := InputMap.action_get_events(&"journal").filter(func(event: InputEvent) -> bool: return event is InputEventKey)
	_check("Журнал: единственная клавиша — J", journal_keys.size() == 1 and journal_keys[0].physical_keycode == KEY_J)


func _check_act1() -> void:
	_shell.get_node("MenuLayer/InteractiveMenu/%StartButton").pressed.emit()
	await _wait(_shell.fade_out_duration + 0.2)
	_check("Старт: меню закрыто, 3D включено", not _shell.get_node("MenuLayer/InteractiveMenu").visible and not root.disable_3d)
	await _wait(1.0)
	_check("Акт I: пока герой приходит в себя, экран пуст", _hud_items().is_empty(), str(_hud_items()))
	var act: Node3D = _shell.act_level
	act._awakening.skip()
	await _wait(1.8)
	_check("Подсказка движения: раньше 2 с её нет", not _hud.prompt_panel.visible)
	await _wait(0.4)
	_check("Подсказка движения: через 2 с без движения", _prompt() == "WASD — идти", _prompt())
	await _press("move_back", 0.2)
	_check("Подсказка движения: пропала с первым шагом", _prompt() == "", _prompt())
	act._floor_lantern.interact()
	await _stand(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.5, -8.0))
	await _wait(0.3)
	_check("Акт I: отошёл с фонарём — на экране только титр", _hud_items() == ["ActTitle"], str(_hud_items()))
	await _wait(5.5)
	_check("Акт I: экран пуст", _hud_items().is_empty(), str(_hud_items()))

	# Поиск клина и Звонаря над решёткой проверяет check_prologue.gd
	var lever: Node3D = act.get_node("Interactables/WinchLever")
	lever.has_pin = true
	await _stand(Vector3(1.9, 0.05, -6.6), lever.global_position + Vector3.UP)
	_check("Рычаг: подсказка и прицел", _prompt() == "E — вставить клин и поднять решётку" and _hud.reticle_dot.visible, _prompt())
	_tap("interact")
	await _wait(1.0)
	_look_at(Vector3(0.0, 1.5, 5.0))
	await _frames(3)
	_check("Решётка поднимается: подсказка фонаря", _prompt() == "F — закрыть фонарь", _prompt())
	_tap("toggle_lantern")
	await _frames(3)
	_check("Фонарь закрыт: подсказка пропала", _prompt() == "" and not _player.lantern_open, _prompt())
	_tap("toggle_lantern")
	await _wait(3.8)
	_check_winch(act)
	await _stand(Vector3(0.0, 0.05, -11.8), Vector3(0.0, 1.5, -20.0))
	_check("За решёткой: подсказка бега", _prompt() == "Shift — бежать (шумно)", _prompt())
	Input.action_press("sprint")
	await _press("move_back", 0.3)
	_check("Побежал: подсказка пропала, стамина видна", _prompt() == "" and _hud.stamina_line.visible, _prompt())
	Input.action_release("sprint")
	await _wait(3.0)
	_check("Запас полон: линии стамины нет", not _hud.stamina_line.visible)


## Гравюра: открывается на E, держит игрока на месте, закрывается на E, Esc и левую кнопку и ничего при этом не задевает.
func _check_engraving() -> void:
	var engraving: Node3D = _shell.act_level.get_node("Interactables/CryptEngraving")
	var card: CanvasLayer = engraving.card
	var image: Image = card.texture.get_image()
	_check("Гравюра: честный серый PNG", image.get_format() == Image.FORMAT_L8, "%d × %d" % [image.get_width(), image.get_height()])
	_check("Гравюра: подпись не длиннее 20 слов", tr(card.caption).split(" ").size() <= 20, "%d" % tr(card.caption).split(" ").size())
	var spot := engraving.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(1.7, 0.05, 0.0)
	await _stand(spot, engraving.global_position)
	_check("Гравюра: подсказка", _prompt() == "E — осмотреть гравюру", _prompt())
	for way: String in ["E", "Esc", "левая кнопка"]:
		_player.set_lantern_open(true)
		await _stand(spot, engraving.global_position)
		_tap("interact")
		await _wait(card.open_duration + 0.1)
		var root_control: Control = card.get_node("Root")
		_check("Гравюра, %s: открыта, подсказка убрана" % way, card.visible and is_equal_approx(root_control.modulate.a, 1.0) and _prompt() == "", _prompt())
		var start := _player.global_position
		await _press("move_back", 0.4)
		_check("Гравюра, %s: игрок стоит, но не выключен" % way, _player.global_position.distance_to(start) < 0.05 and _player.controls_enabled)
		match way:
			"E":
				await _key(KEY_E)
			"Esc":
				await _key(KEY_ESCAPE)
			_:
				for pressed: bool in [true, false]:
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = pressed
					Input.parse_input_event(click)
					await _frames(2)
		await _wait(card.close_duration + 0.1)
		_check("Гравюра, %s: закрыта, паузы нет, фонарь не тронут" % way, not card.visible and not paused and _shell.state == 1 and _player.lantern_open)
		await _press("move_back", 0.4)
		_check("Гравюра, %s: игрок снова идёт" % way, _player.global_position.distance_to(start) > 0.4, "%.2f м" % _player.global_position.distance_to(start))


## Мысль: ромбы, выдох, всплывает и гаснет. Чужая речь — без ромбов и выдоха, длинная держится дольше.
func _check_lines() -> void:
	var accent := _audio.find_child("ThoughtAccent", true, false) as AudioStreamPlayer
	var content: Control = _hud.line_panel.get_node("Content")
	_hud.show_thought("Проверка")
	await _frames(2)
	var rise := content.position.y
	_check("Мысль: ромбы и выдох", tr(_hud.line_label.text) == "◇  Проверка  ◇" and accent.playing, tr(_hud.line_label.text))
	await _wait(_hud.line_fade_in + 0.1)
	_check("Мысль: всплыла и проявилась", rise > 5.0 and is_zero_approx(content.position.y) and is_equal_approx(_hud.line_panel.modulate.a, 1.0), "с %.1f px" % rise)
	await _wait(_hud.line_duration + _hud.line_fade_out + 0.1)
	_check("Мысль: погасла", not _hud.line_panel.visible)
	accent.stop()
	var long_line := "слово ".repeat(25)
	_hud.show_speech(long_line)
	await _frames(2)
	_check("Чужая речь: без выдоха", not accent.playing)
	await _wait(_hud.line_duration + _hud.line_fade_in + 0.5)
	_check("Чужая речь: без ромбов, длинная держится дольше", tr(_hud.line_label.text) == long_line and is_equal_approx(_hud.line_panel.modulate.a, 1.0), "%.1f с" % _hud.get_line_time(long_line))
	paused = true
	await create_timer(_hud.get_line_time(long_line), true).timeout
	paused = false
	await _frames(2)
	_check("Чужая речь: пережидает паузу", is_equal_approx(_hud.line_panel.modulate.a, 1.0))
	_hud.clear()


## Решётка, цепь, барабан и шкивы прошли один и тот же путь.
func _check_winch(act: Node3D) -> void:
	var rigging: Node3D = act.get_node("Interactables/WinchRigging")
	var lift: float = rigging.gate.position.y - rigging.gate._start_y
	var drum: float = angle_difference(rigging.winch._drum.rotation.x, lift / rigging.drum_radius)
	var wheel: float = rigging.pulleys[1].get_node("Wheel").quaternion.get_angle()
	_check("Решётка поднята: цепь и барабан прошли тот же путь", is_equal_approx(lift, rigging.gate.open_height) and is_equal_approx(rigging.chain.travel, -lift)
		and absf(drum) < 0.01 and wheel > 0.0, "%.2f м" % lift)
	_check("Цепь не мешает пройти: коллайдеров у неё нет", rigging.find_children("*", "CollisionObject3D", true, false).is_empty())


func _check_pause() -> void:
	var pause: Control = _shell.get_node("MenuLayer/PauseMenu")
	await _key(KEY_ESCAPE)
	_check("Esc: пауза, HUD под меню скрыт", paused and pause.visible and not _hud.visible)
	await _check_pause_navigation(pause)
	pause.get_node("%SettingsButton").pressed.emit()
	await _frames(2)
	var words: Control = pause.get_node("CenterBox")
	var panel: Control = pause.get_node("SettingsPanel")
	_check("Настройки из паузы: «Пауза / Продолжить» под ними не видно", panel.is_visible_in_tree() and not words.visible)
	panel.get_node("%BackButton").pressed.emit()
	await _frames(2)
	_check("Назад из настроек: меню паузы снова на экране", paused and words.is_visible_in_tree() and not panel.visible)
	pause.get_node("%SettingsButton").pressed.emit()
	await _frames(2)
	await _key(KEY_ESCAPE)
	_check("Esc из настроек: назад в паузу, а не в игру", paused and pause.visible and not pause.get_node("SettingsPanel").visible)
	await _key(KEY_ESCAPE)
	_check("Esc из паузы: игра идёт", not paused and not pause.visible and _hud.visible and _player.controls_enabled)


## Указатели всегда ровно у одного пункта, чем бы его ни выбрали: клавиатурой, крестовиной, стиком или мышью.
func _check_pause_navigation(pause: Control) -> void:
	await _wait(0.3)
	_check("Пауза: активен первый пункт", _active_items(pause) == ["ResumeButton"], str(_active_items(pause)))
	var settings: Button = pause.get_node("%SettingsButton")
	var pointer: Control = settings.get_node("PointerRight")
	var start_x := pointer.position.x
	await _key(KEY_DOWN)
	var middle: float = settings.reveal
	await _wait(settings.reveal_duration + 0.05)
	_check("Пауза, клавиатура: указатели плавно разошлись", middle < 1.0 and _active_items(pause) == ["SettingsButton"] and is_equal_approx(pointer.position.x - start_x, settings.slide_distance),
		"%.0f px, в начале %.2f" % [pointer.position.x - start_x, middle])
	for pressed: bool in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_DPAD_DOWN
		button.pressed = pressed
		Input.parse_input_event(button)
		await _frames(2)
	await _wait(0.2)
	_check("Пауза, крестовина: следующий пункт", _active_items(pause) == ["MainMenuButton"], str(_active_items(pause)))
	for value: float in [1.0, 0.0]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_Y
		stick.axis_value = value
		Input.parse_input_event(stick)
		await _frames(2)
	await _wait(0.2)
	_check("Пауза, стик: следующий пункт", _active_items(pause) == ["QuitButton"], str(_active_items(pause)))
	pause.get_node("%SettingsButton").grab_focus()
	await _wait(0.2)
	var quit_button: Button = pause.get_node("%QuitButton")
	var motion := InputEventMouseMotion.new()
	motion.position = quit_button.get_global_transform_with_canvas() * (quit_button.size * 0.5)
	motion.global_position = motion.position
	root.push_input(motion, true)
	await _wait(0.2)
	_check("Пауза, мышь: наведение забирает фокус", _active_items(pause) == ["QuitButton"] and quit_button.has_focus(), str(_active_items(pause)))


func _active_items(pause: Control) -> Array[String]:
	var active: Array[String] = []
	for item: Node in pause.find_children("*", "GothicMenuButton", true, false):
		if item.reveal > 0.0:
			active.append(item.name)
	return active


## В паузе ровно четыре пункта, перезапуска среди них нет. Оба выхода переспрашивают, Esc и «Остаться» возвращают в паузу к тому же пункту.
func _check_pause_exits() -> void:
	var old_shell := _shell
	var pause: Control = _shell.get_node("MenuLayer/PauseMenu")
	await _key(KEY_ESCAPE)
	var names: Array[String] = []
	for item: Button in pause.get_node("CenterBox/Panel/Margin/VBox").find_children("*", "GothicMenuButton", true, false):
		names.append(tr(item.text))
	_check("Пауза: четыре пункта, «Начать заново» нет", names == ["Продолжить", "Настройки", "В главное меню", "Покинуть собор"], str(names))
	var confirm: Control = pause.get_node("CenterBox/Panel/Margin/Confirm")
	# Настоящий выход закрыл бы проверку: вместо него считаем запросы
	_check("Покинуть собор: запрос выхода закрывает игру", pause.quit_requested.is_connected(quit))
	pause.quit_requested.disconnect(quit)
	var exits := {"quit": 0}
	pause.quit_requested.connect(func() -> void: exits.quit += 1)
	for exit_name: String in ["%MainMenuButton", "%QuitButton"]:
		var exit_button: Button = pause.get_node(exit_name)
		for way: String in ["кнопка", "Esc"]:
			exit_button.pressed.emit()
			await _frames(2)
			_check("%s: сначала «Уйти?», активно «Остаться»" % tr(exit_button.text), confirm.visible and tr(confirm.get_node("Title").text) == "Уйти?" and tr(confirm.get_node("Warning").text).contains("пропадёт")
				and tr(pause.get_node("%LeaveButton").text) == tr(exit_button.text) and pause.get_node("%StayButton").has_focus() and current_scene == old_shell and paused and exits.quit == 0)
			if way == "Esc":
				await _key(KEY_ESCAPE)
			else:
				pause.get_node("%StayButton").pressed.emit()
				await _frames(2)
			_check("Остаться (%s): снова пауза, игра та же" % way, paused and pause.visible and not confirm.visible and exit_button.has_focus() and current_scene == old_shell and exits.quit == 0)
	pause.get_node("%QuitButton").pressed.emit()
	pause.get_node("%LeaveButton").pressed.emit()
	await _frames(2)
	_check("Покинуть собор: подтверждение закрывает игру, а не ведёт в меню", exits.quit == 1 and current_scene == old_shell)
	pause.get_node("%StayButton").pressed.emit()
	pause.get_node("%MainMenuButton").pressed.emit()
	pause.get_node("%LeaveButton").pressed.emit()
	await _wait(0.5)
	_check("В главное меню: игра не закрывается", exits.quit == 1)
	_shell = current_scene
	_check("В главное меню: титул", _shell != old_shell and not paused and _shell.state == 0 and _shell.get_node("MenuLayer/InteractiveMenu").visible)


## Дверь на лестнице: реплика, скрип, затемнение, неф, захлопывание, вспышка и только потом титр.
func _check_door(lantern_open: bool, load_delay: float) -> void:
	var title := "Дверь, фонарь %s: " % ("открыт" if lantern_open else "закрыт")
	if _shell.state == 0:
		_shell.start_play()
		await _wait(0.3)
		_shell.act_level._awakening.skip()
		_shell.act_level._floor_lantern.interact()
		_shell.act_level._is_title_pending = false
		await _wait(1.0)
	var act: Node3D = _shell.act_level
	_player.set_lantern_open(lantern_open)
	var door: Node3D = act.get_node("NaveThreshold/StairDoor")
	_check(title + "ветер слышен ещё до двери", door.get_node("WindSfx").playing)
	await _stand(Vector3(0.0, 2.6, -20.6), door.global_position + Vector3.UP * 1.5)
	_check(title + "реплика на площадке", _hud.line_panel.visible and tr(_hud.line_label.text).contains("оглох"), tr(_hud.line_label.text))
	_check(title + "подсказка", _prompt() == "E — открыть дверь", _prompt())

	if not lantern_open:
		# Акт не загрузился: дверь захлопывается, и её можно открыть снова
		_tap("interact")
		await _wait(0.3)
		act._door_tween.kill()
		_chapters.act_change_failed.emit(2)
		await _wait(0.6)
		_check(title + "сбой загрузки: створки закрыты, можно ещё раз", is_zero_approx(door._leaf_left.rotation.y) and _prompt() == "E — открыть дверь", _prompt())

	# Случайная молния сбила бы отсчёт до вспышки, которую даёт сам акт
	_shell.lightning.set_process(false)
	_chapters.debug_load_delay = load_delay
	var creak := _audio.find_child("StairDoorOpen", true, false) as AudioStreamPlayer
	_tap("interact")
	await _frames(3)
	_check(title + "скрип", creak.playing)
	await _wait(act.door_fade_delay + _shell.fade_out_duration - 0.1)
	var angle := rad_to_deg(door._leaf_left.rotation.y)
	_check(title + "створки приоткрылись до темноты", angle > 8.0 and angle <= 15.0, "%.1f° к концу затемнения" % angle)
	if load_delay > 0.0:
		await _wait(1.0)
		creak.stop()
		await _wait(act.long_load_creak_interval - 2.0)
		_check(title + "долгая загрузка: темно, скрип повторился", creak.playing and is_equal_approx(_shell._fade_rect.modulate.a, 1.0))
	while _chapters.current_act != 2:
		await process_frame
	_chapters.debug_load_delay = 0.0
	act = _shell.act_level
	var bellringer: Node = act.get_node("FacelessBellringer")
	bellringer.set_physics_process(false)
	door = act.get_node("CathedralNave/StairDoor")
	var flash := {"time": -1.0, "title_before": false}
	while not _shell.state == 1:
		await process_frame
	# Молния, сверкнувшая ещё в темноте загрузки, не считается
	_shell.lightning.flashed.connect(func(_strength: float = 0.0) -> void: flash.time = 0.0, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(title + "в нефе створки захлопнулись за спиной", door.get_node("CloseSfx").playing and door.get_interact_prompt() == "")
	var time := 0.0
	while flash.time < 0.0 and time < 4.0:
		await process_frame
		time += 1.0 / 60.0
		flash.title_before = flash.title_before or _hud.act_title.visible
	_check(title + "вспышка раньше титра", not flash.title_before and time > 0.7 and time < 1.3, "через %.2f с" % time)
	await _wait(act.act_title_delay + 0.3)
	_check(title + "титр после вспышки", _hud.act_title.visible)
	_check(title + "фонарь не изменился", _player.lantern_open == lantern_open)
	await _wait(5.5)
	_check(title + "Акт II: экран пуст", _hud_items().is_empty(), str(_hud_items()))


func _check_seals() -> void:
	var act: Node3D = _shell.act_level
	# Здесь проверяется интерфейс. На срыв печати Звонарь идёт к игроку и мог бы поймать его посреди проверки
	act.get_node("FacelessBellringer").set_physics_process(false)
	var seal: Node3D = act.get_node("Interactables/IronSealAltar")
	var strain: AudioStreamPlayer3D = seal.get_node("StrainSfx")
	var target := seal.global_position + Vector3.UP * 1.3
	var spot := seal.global_position + Vector3(0.0, 0.05, 1.9)
	_check("Печать: источника света в ней нет", seal.find_children("*", "Light3D", true, false).is_empty())
	await _stand(spot, target)
	_check("Печать: подсказка", _prompt() == "E — сорвать печать", _prompt())

	await _hold()
	_check("Удержание: кольцо растёт, цепи натянуты", _hud.hold_ring.visible and absf(_hud.hold_ring.progress - HOLD_PART / seal.hold_duration) < 0.05 and strain.playing, "%.2f" % _hud.hold_ring.progress)
	_tap("interact", false)
	await _wait(0.2)
	_check("Отпустил: сброс", _is_hold_reset(seal))
	await _hold()
	_look_at(target + Vector3(6.0, 0.0, 0.0))
	await _wait(0.2)
	_check("Отвёл взгляд: сброс", _is_hold_reset(seal))
	_tap("interact", false)
	await _stand(spot, target)
	await _hold()
	await _press("move_back", 0.35)
	_check("Отошёл: сброс", _is_hold_reset(seal))
	_tap("interact", false)
	await _stand(spot + Vector3(0.0, 0.0, 0.4), target)
	Input.action_press("sprint")
	Input.action_press("move_left")
	await _frames(4)
	_tap("interact")
	await _wait(0.1)
	_check("На бегу: не начинается", _player.is_sprinting and _player._hold_target == null and _is_hold_reset(seal))
	for action: String in ["sprint", "move_left"]:
		Input.action_release(action)
	_tap("interact", false)

	await _stand(spot, target)
	_tap("interact")
	var time := 0.0
	while not seal.is_broken and time < 4.0:
		await physics_frame
		time += 1.0 / 60.0
	_tap("interact", false)
	_check("Удержание до конца: печать сорвана", seal.is_broken and absf(time - seal.hold_duration) < 0.1, "%.2f с" % time)
	await _wait(1.0)
	_check("Счётчик появился", _hud.seal_counter.visible and tr(_hud.seal_counter_label.text) == "Печати: 1 / 3", tr(_hud.seal_counter_label.text))
	await _wait(_hud.seal_counter_duration - 0.7)
	_check("Счётчик держится 3.5 с", _hud.seal_counter.visible and is_equal_approx(_hud.seal_counter.modulate.a, 1.0))
	await _wait(1.2)
	_check("Счётчик погас", not _hud.seal_counter.visible)

	var gates: Node3D = act.get_node("Interactables/CrossingGates")
	await _stand(gates.global_position + Vector3(0.6, 0.05, 2.2), gates.global_position + Vector3(0.6, 1.5, 0.0))
	await _wait(0.5)
	_check("Взгляд на Врата: счётчик и подсказка", _hud.seal_counter.visible and _prompt() == "E — осмотреть засов", _prompt())
	act.reset_to_checkpoint()
	_check("Возрождение: печать цела", not seal.is_broken and seal.can_hold())
	for index: int in 3:
		act.get_node("Interactables/" + ["IronSealLeft", "IronSealRight", "IronSealAltar"][index]).interact()
	await _wait(1.6)
	_check("Три печати без кода: Врата держит засов", not gates.is_open and tr(_hud.line_label.text).contains(tr(act.thought_bolt_holds)), tr(_hud.line_label.text))


## Записи паломника: клавиши печатают в заметках и не управляют игрой, книжка закрывается с одного нажатия, Звонарь захлопывает её без потери текста.
func _check_journal() -> void:
	_chapters.launch_standalone(2)
	await _wait(1.0)
	var deadline := Time.get_ticks_msec() + 40000
	while (current_scene == null or current_scene.get("state") != 1) and Time.get_ticks_msec() < deadline:
		await process_frame
	_shell = current_scene
	_hud = _shell.hud
	_player = _shell.player
	_shell.lightning.set_process(false)
	var act: Node3D = _shell.act_level
	var bellringer: CharacterBody3D = act.get_node("FacelessBellringer")
	var states: Dictionary = bellringer.get_script().get_script_constant_map()["AIState"]
	var far := Vector3(0.0, 2.6, -68.0)
	bellringer.set_physics_process(false)
	bellringer.global_position = far
	await _wait(5.0)
	var journal: CanvasLayer = _shell.get_node("JournalOverlay")
	var notes: TextEdit = journal.get_node("%Notes")
	await _key(KEY_J)
	_check("Записи паломника не взяты: J молчит", not journal.is_open)
	_chapters.has_journal = true
	await _key(KEY_TAB)
	_check("Tab книжку не открывает", not journal.is_open)
	await _key(KEY_J)
	_check("J открывает, мир идёт дальше", journal.is_open and _player.is_reading and not paused and _shell.state == 1 and not notes.has_focus())
	_check("Пустые страницы: «Листы пусты.» и «Записать углём…»", journal.get_node("%EmptyLabel").is_visible_in_tree() and tr(journal.get_node("%EmptyLabel").text) == "Листы пусты." and tr(notes.placeholder_text) == "Записать углём…")
	# Книжка на скамье ещё лежит: под прицелом у игрока есть что взять, но E не должна до неё дойти
	await _key(KEY_J)
	var pickup: Node3D = act.journal_pickup
	await _stand(pickup.global_position + Vector3(0.4, -0.45, 1.1), pickup.global_position + Vector3.UP * 0.05)
	var had_target: bool = _prompt() == _settings.fill_keys(tr(pickup.prompt))
	_hud.show_thought("Проверка")
	await _frames(5)
	await _key(KEY_J)
	await _wait(8.0)
	_check("Мысль ждёт, пока книжка открыта", journal.is_open and _hud.line_panel.visible)
	var spot := _player.global_position
	var view := _player.rotation.y
	var lantern: bool = _player.lantern_open
	await _hold_keys([KEY_W, KEY_D, KEY_F, KEY_E], 0.5)
	_check("Без курсора в поле: игрок стоит, фонарь и действие молчат, книжка открыта", journal.is_open and _is_still(spot, view) and _player.lantern_open == lantern and notes.text == "" and had_target and not pickup.is_taken)
	await _key(KEY_J)
	_check("J без курсора в поле закрывает", not journal.is_open and not _player.is_reading)
	await _wait(3.0)
	_check("Книжку закрыли: мысль договорена, страница свободна", _hud.line_panel.visible and is_equal_approx(_hud.line_panel.modulate.a, 1.0))
	await _wait(4.0)
	_check("Мысль погасла в свой срок", not _hud.line_panel.visible)
	var dev: CanvasLayer = _shell.get_node("DevPanel")
	dev.open()
	await _key(KEY_J)
	_check("Панель F9 открыта: J книжку не открывает", dev.visible and not journal.is_open)
	dev.close()
	await _key(KEY_J)
	await _key(KEY_ENTER)
	_check("Enter ставит курсор в поле и ничего не печатает", journal.is_open and notes.has_focus() and notes.text == "")
	spot = _player.global_position
	for letter: String in "wasdefj":
		await _type(OS.find_keycode_from_string(letter), letter)
	await _type(KEY_J, "о")
	await _hold_keys([KEY_W, KEY_A, KEY_S, KEY_D], 0.5)
	_check("Курсор в поле: W A S D E F J печатаются", notes.text == "wasdefjо" and journal.is_open, notes.text)
	_check("Курсор в поле: игрок стоит, фонарь и действие молчат", not pickup.is_taken and _is_still(spot, view) and _player.lantern_open == lantern and _player.velocity.length() < 0.05)
	await _key(KEY_ESCAPE)
	_check("Esc из поля: закрыто с одного нажатия, паузы нет", not journal.is_open and not journal.visible and not paused and _shell.state == 1 and not _player.is_reading)
	await _key(KEY_J)
	_check("Открыли снова: текст на месте", journal.is_open and notes.text == "wasdefjо")
	notes.grab_focus()
	await _key(KEY_TAB)
	_check("Tab из поля: книжка открыта, табуляции в тексте нет, курсор на месте", journal.is_open and notes.text == "wasdefjо" and notes.has_focus())
	await _key(KEY_ESCAPE)
	await _key(KEY_J)
	journal.get_node("%CloseButton").pressed.emit()
	await _frames(2)
	_check("«Закрыть»: закрыто", not journal.is_open and not _player.is_reading and tr(journal.get_node("%CloseButton").text) == "Закрыть")
	await _check_new_clue(act, journal)
	# Предел длины и знаки, которых нет в шрифте
	await _key(KEY_J)
	notes.grab_focus()
	notes.text = "а".repeat(journal.notes_max_length)
	journal._on_notes_changed()
	await _type(KEY_F, "б")
	_check("Заметки: больше предела не ложится", notes.text == "а".repeat(journal.notes_max_length), "%d" % notes.text.length())
	notes.text = "Лука 1374"
	journal._on_notes_changed()
	notes.set_caret_column(4)
	for letter: String in ["한", String.chr(0x1F600), String.chr(0x2764)]:
		notes.insert_text_at_caret(letter)
		await _frames(2)
	_check("Заметки: знак не из шрифтов игры и эмодзи не ложатся, курсор на месте, Ctrl+Z их не возвращает", notes.text == "Лука 1374" and notes.get_caret_column() == 4 and not notes.has_undo(), "%s, %d" % [notes.text, notes.get_caret_column()])
	await _key(KEY_ESCAPE)
	# Угроза. Звонарь смотрит на игрока: 6 м на виду, 3 м в любом случае, погоня откуда угодно
	for case: Array in [["ближе 6 м на виду", 5.5, 0.0, "PATROL", true], ["6,5 м на виду", 6.5, 0.0, "PATROL", false], ["5,5 м за стеной", 5.5, 1.0, "PATROL", false], ["2,5 м за стеной", 2.5, 1.0, "PATROL", true], ["погоня с 40 м", 40.0, 0.0, "CHASE", true]]:
		await _key(KEY_J)
		notes.grab_focus()
		var was_open: bool = journal.is_open
		var wall: StaticBody3D = null
		if case[2] > 0.0:
			wall = _build_wall(_player.global_position + Vector3(0.0, 0.0, -1.2))
			await _frames(2)
		bellringer.global_position = _player.global_position + Vector3(0.0, 0.0, -case[1])
		bellringer.rotation.y = PI
		bellringer.ai_state = states[case[3]]
		await _frames(4)
		_check("Записи паломника, Звонарь %s: %s" % [case[0], "захлопнут" if case[4] else "открыт"], was_open and journal.is_open != case[4] and _player.is_reading != case[4] and notes.text == "Лука 1374")
		if case[4]:
			lantern = _player.lantern_open
			await _type(KEY_F, "а")
			_check("Недопечатанная «а» фонарь не щёлкает", _player.lantern_open == lantern)
			await _key(KEY_J)
			_check("Пока он рядом, книжка не открывается", not journal.is_open and not _shell._can_open_journal())
		bellringer.global_position = far
		bellringer.ai_state = states["PATROL"]
		if wall != null:
			wall.free()
		if journal.is_open:
			await _key(KEY_ESCAPE)
		await _wait(0.7)
	lantern = _player.lantern_open
	await _type(KEY_F, "а")
	_check("Через полсекунды F снова слушается", _player.lantern_open != lantern)
	await _key(KEY_J)
	notes.grab_focus()
	act.clue_read.emit("УЛИКА 3", "Текст")
	bellringer.player_caught.emit()
	await _frames(3)
	_check("Индикатор: при гибели скрыт, хотя улика не просмотрена", journal.has_new_entry() and not _hud.new_clue_indicator.is_visible_in_tree())
	_check("Поимка закрывает записи паломника, текст цел", not journal.is_open and notes.text == "Лука 1374" and _shell.state == 4)
	_chapters.return_to_title()
	await _wait(0.5)
	_check("«Начать путь» — без записей паломника, листы чистые", not _chapters.has_journal and current_scene.get_node("JournalOverlay/%Notes").text == "")


## Индикатор новой улики: появляется с записью, пульсирует, гаснет, как только книжку открыли, и прячется под карточкой и паузой.
func _check_new_clue(act: Node3D, journal: CanvasLayer) -> void:
	var mark: Control = _hud.new_clue_indicator
	_check("Индикатор: книжка пуста — его нет", not mark.visible)
	_chapters.has_journal = false
	act.clue_read.emit("УЛИКА 1", "Текст")
	await _frames(3)
	_check("Индикатор: книжка ещё не взята — его нет", not mark.visible)
	_chapters.has_journal = true
	await _frames(3)
	_check("Индикатор: книжку взяли, прочитанное раньше ждёт в ней", mark.is_visible_in_tree() and tr(mark.get_node("Label").text) == "[J] Новая запись" and mark.get_node("Icon").texture.resource_path.ends_with("journal.svg"))
	var font := (mark.get_node("Label") as Label).get_theme_font(&"font") as FontVariation
	_check("Индикатор: шрифт Spectral", font.base_font.get_font_name().begins_with("Spectral"), font.base_font.get_font_name())
	var low := 1.0
	var high := 0.0
	var peaks: Array[int] = []
	var previous := mark.modulate.a
	var was_rising := false
	for frame: int in 240:
		await process_frame
		var alpha := mark.modulate.a
		low = minf(low, alpha)
		high = maxf(high, alpha)
		if was_rising and alpha < previous:
			peaks.append(frame)
		if alpha != previous:
			was_rising = alpha > previous
		previous = alpha
	var period := (peaks[1] - peaks[0]) / 60.0 if peaks.size() > 1 else 0.0
	_check("Индикатор: пульс 0,3–0,9 за 1,4 с", absf(low - 0.3) < 0.02 and absf(high - 0.9) < 0.02 and absf(period - 1.4) < 0.05, "%.2f–%.2f, %.2f с" % [low, high, period])
	var screen := root.get_visible_rect()
	var area := mark.get_global_rect()
	_hud.show_seal_counter(1, 3)
	_hud.show_item("Записи паломника [{journal}]", mark.get_node("Icon").texture)
	await _frames(3)
	_check("Индикатор: целиком на экране, счётчик и плашку предмета не закрывает", screen.encloses(area) and not area.intersects(_hud.seal_counter.get_global_rect()) and not area.intersects(_hud.item_notice.get_global_rect()), str(area))
	_hud.clear()
	_shell._pause()
	await _frames(2)
	_check("Индикатор: на паузе скрыт", not mark.is_visible_in_tree())
	_shell._resume()
	await _frames(2)
	_check("Индикатор: после паузы вернулся", mark.is_visible_in_tree())
	_player.set_reading(true)
	await _frames(2)
	_check("Индикатор: под карточкой улики скрыт", not mark.visible)
	_player.set_reading(false)
	for clue: String in ["УЛИКА 1", "УЛИКА 2"]:
		act.clue_read.emit(clue, "Текст")
		await _frames(2)
		var was_shown := mark.is_visible_in_tree()
		await _key(KEY_J)
		_check("Индикатор: J открывает книжку и гасит его", was_shown and journal.is_open and not mark.visible)
		await _key(KEY_ESCAPE)
		await _frames(2)
		_check("Индикатор: книжку закрыли — не вернулся", not journal.is_open and not mark.visible)
		act.clue_read.emit(clue, "Текст")
		await _frames(2)
		_check("Индикатор: повторное чтение его не зажигает", not mark.visible)
	# Остальные проверки книжки начинают с чистых листов
	journal.clear()


## Ползунок штриховки на настоящем кадре: рисунок меняется, а чужого цвета нет ни на одном значении.
func _check_ink() -> void:
	if DisplayServer.get_name() == "headless":
		print("ПРОПУСК  Плотность штриховки: headless не рисует, нужен запуск с окном")
		return
	for act: int in [2, 5]:
		_chapters.launch_standalone(act)
		await _wait(1.0)
		while current_scene == null or current_scene.get("state") != 1:
			await process_frame
		_shell = current_scene
		_shell.lightning.set_process(false)
		await _wait(3.0)
		_shell.hud.hide()
		_shell.player.set_physics_process(false)
		var strokes: Array[float] = []
		for density: float in [0.5, 0.75, 1.0, 1.25]:
			_settings.ink_density = density
			# Ровный свет вспышки: иначе в кадре почти нет полутонов, а штрихуются только они
			for i: int in 6:
				_shell.lightning.intensity_changed.emit(0.7)
				await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var data := image.get_data()
			var foreign := 0
			var ink := 0
			for i: int in range(0, data.size(), 3):
				# Алое Акту V положено: красный больше, зелёный и синий равны
				if absi(data[i + 1] - data[i + 2]) > 3 or data[i] < data[i + 1] or (act == 2 and data[i] != data[i + 1]):
					foreign += 1
				ink += int(data[i] < 90)
			strokes.append(ink / float(data.size() / 3) * 100.0)
			_check("Штриховка %d %%, Акт %d: чужого цвета нет" % [roundi(density * 100.0), act], foreign == 0, "%d" % foreign)
		_check("Акт %d: чем больше плотность, тем больше туши" % act, strokes[0] < strokes[1] and strokes[1] < strokes[2] and strokes[2] < strokes[3], str(strokes))
	_settings.ink_density = 1.0


## Прежнее название книжки не осталось ни в одной сцене, скрипте или ресурсе, который видит игрок.
func _check_old_name() -> void:
	var found: Array[String] = []
	var folders: Array[String] = ["res://scenes", "res://scripts", "res://assets/ui"]
	var count := 0
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for child: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(child))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in ["tscn", "gd", "tres"]:
				count += 1
				if FileAccess.get_file_as_string(folder.path_join(file)).to_lower().contains("помян"):
					found.append(file)
	_check("Старого названия «Помянник» в игре нет", found.is_empty() and count > 50, "файлов %d %s" % [count, found])


func _is_still(spot: Vector3, view: float) -> bool:
	return _player.global_position.distance_to(spot) < 0.01 and is_equal_approx(_player.rotation.y, view)


func _build_wall(point: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6.0, 6.0, 0.2)
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = point
	return wall


## Клавиша с буквой, как её шлёт система: и действие, и знак для поля ввода.
func _type(key: Key, letter: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.unicode = letter.unicode_at(0) if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


## Клавиши зажаты без знаков: так видно, что читает их только опрос ввода.
func _hold_keys(keys: Array[Key], seconds: float) -> void:
	for pressed: bool in [true, false]:
		for key: Key in keys:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			Input.parse_input_event(event)
		if pressed:
			await _wait(seconds)
	await _frames(2)


func _is_hold_reset(seal: Node3D) -> bool:
	return not seal.is_broken and not _hud.hold_ring.visible and not seal.get_node("StrainSfx").playing


func _hold() -> void:
	_tap("interact")
	await _wait(HOLD_PART)


## Что сейчас видно на экране, кроме прицела.
func _hud_items() -> Array[String]:
	var items: Array[String] = []
	for item: Control in [_hud.seal_counter, _hud.hold_ring, _hud.prompt_panel, _hud.stamina_line, _hud.new_clue_indicator, _hud.line_panel, _hud.act_title, _hud.caught_overlay]:
		if item.is_visible_in_tree():
			items.append(item.name)
	return items


func _prompt() -> String:
	return tr(_hud.prompt_label.text) if _hud.prompt_panel.is_visible_in_tree() else ""


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	await _frames(20)
	_look_at(target)
	await _frames(4)


func _look_at(target: Vector3) -> void:
	var to: Vector3 = target - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_player.head.rotation.x = _player._pitch


func _move_mouse(ratio: float) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(root.size.x * ratio, root.size.y * 0.5)
	motion.global_position = motion.position
	root.push_input(motion)


func _mouse(point: Vector2, is_pressed: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = point - _mouse_point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0 as MouseButtonMask
	_mouse_point = point
	root.push_input(motion, true)
	await process_frame
	await process_frame


func _mouse_button(point: Vector2, is_pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.position = point
	button.global_position = point
	button.button_index = MOUSE_BUTTON_LEFT
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0 as MouseButtonMask
	button.pressed = is_pressed
	root.push_input(button, true)
	await process_frame
	await process_frame


func _tap(action: String, pressed: bool = true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _press(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
