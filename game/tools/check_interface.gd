extends SceneTree
## Автопроверка интерфейса: меню, настройки, пауза, чистый HUD, подсказки, гравюра, мысли, дверь между актами и удержание E.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_interface.gd
## Настройки игрока в user://settings.cfg проверка сохраняет и возвращает. Код выхода 1, если есть провал.

const HOLD_PART: float = 1.0

var _failed: int = 0
var _shell: Node
var _hud: Node
var _player: CharacterBody3D
var _chapters: Node
var _audio: Node
var _settings: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_audio = root.get_node("AudioManager")
	_settings = root.get_node("GameSettings")
	await _open_game()
	await _check_menu()
	_check_settings()
	await _check_act1()
	await _check_engraving()
	await _check_lines()
	await _check_pause()
	await _check_door(true, 0.0)
	await _check_seals()
	await _open_game()
	await _check_door(false, 6.0)
	await _check_pause_exits()
	await _check_journal()
	_check_old_name()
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
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	_check("Меню: видно, 3D под ним не рисуется, HUD скрыт", menu.visible and root.disable_3d and not _hud.hud_root.visible)
	_check("Меню: 12 кадров, старых TitleOverlay и TitleCamera нет", menu.frames.get_frame_count(menu.animation) == 12
		and root.find_child("TitleOverlay", true, false) == null and root.find_child("TitleCamera", true, false) == null)
	for step: Array in [[0.0, 0], [1.0, 11]]:
		_move_mouse(step[0])
		await _frames(2)
		var first: int = menu.frame_index
		await _wait(2.0)
		_check("Меню: курсор X=%.0f%%, плавно до кадра %d" % [step[0] * 100.0, step[1] + 1], menu.frame_index == step[1] and first != step[1])
	for step: Array in [[-1.0, 0], [0.0, 6], [1.0, 11]]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = step[0]
		root.push_input(stick)
		await _wait(2.0)
		_check("Меню: стик %.0f" % step[0], absi(menu.frame_index - step[1]) <= 1, "кадр %d" % (menu.frame_index + 1))
	menu.get_node("%SettingsButton").pressed.emit()
	var panel: Control = menu.get_node("SettingsPanel")
	_check("Меню: настройки открываются поверх", panel.visible and not menu.get_node("Menu").visible)


## Запись на диск и чтение новым экземпляром, как после перезапуска игры.
func _check_settings() -> void:
	var path: String = _settings.PATH
	var had_file := FileAccess.file_exists(path)
	var backup := FileAccess.get_file_as_bytes(path) if had_file else PackedByteArray()
	var old := [_settings.mouse_look, _settings.stick_look, _settings.master_volume, _settings.render_scale]

	var panel: Control = _shell.get_node("MenuLayer/InteractiveMenu/SettingsPanel")
	panel.get_node("%MouseSlider").value = 1.5
	panel.get_node("%StickSlider").value = 0.7
	panel.get_node("%VolumeSlider").value = 0.4
	panel.get_node("%RenderSlider").value = 0.8
	_check("Настройки: громкость слышна сразу", is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.4))
	_check("Настройки: масштаб рендера 3D действует сразу", is_equal_approx(root.scaling_3d_scale, 0.8) and panel.get_node("%RenderValue").text == "80 %", panel.get_node("%RenderValue").text)
	panel.close()
	var fresh: Node = _settings.get_script().new()
	fresh.load_settings()
	_check("Настройки: читаются из user://settings.cfg", is_equal_approx(fresh.mouse_look, 1.5) and is_equal_approx(fresh.stick_look, 0.7) and is_equal_approx(fresh.master_volume, 0.4)
		and is_equal_approx(fresh.render_scale, 0.8), "мышь %.1f, стик %.1f, громкость %.1f, рендер %.2f" % [fresh.mouse_look, fresh.stick_look, fresh.master_volume, fresh.render_scale])
	fresh.free()

	_settings.mouse_look = old[0]
	_settings.stick_look = old[1]
	_settings.master_volume = old[2]
	_settings.render_scale = old[3]
	if had_file:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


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
	_check("Гравюра: подпись не длиннее 20 слов", card.caption.split(" ").size() <= 20, "%d" % card.caption.split(" ").size())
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
	_check("Мысль: ромбы и выдох", _hud.line_label.text == "◇  Проверка  ◇" and accent.playing, _hud.line_label.text)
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
	_check("Чужая речь: без ромбов, длинная держится дольше", _hud.line_label.text == long_line and is_equal_approx(_hud.line_panel.modulate.a, 1.0), "%.1f с" % _hud.get_line_time(long_line))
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
	var file_before := FileAccess.file_exists(_settings.PATH)
	panel.get_node("%BackButton").pressed.emit()
	await _frames(2)
	_check("Назад из настроек: меню паузы снова на экране", paused and words.is_visible_in_tree() and not panel.visible)
	pause.get_node("%SettingsButton").pressed.emit()
	await _frames(2)
	await _key(KEY_ESCAPE)
	_check("Esc из настроек: назад в паузу, а не в игру", paused and pause.visible and not pause.get_node("SettingsPanel").visible)
	if not file_before:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings.PATH))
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
		names.append(item.text)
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
			_check("%s: сначала «Уйти?», активно «Остаться»" % exit_button.text, confirm.visible and confirm.get_node("Title").text == "Уйти?" and confirm.get_node("Warning").text.contains("пропадёт")
				and pause.get_node("%LeaveButton").text == exit_button.text and pause.get_node("%StayButton").has_focus() and current_scene == old_shell and paused and exits.quit == 0)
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
	_check(title + "реплика на площадке", _hud.line_panel.visible and _hud.line_label.text.contains("оглох"), _hud.line_label.text)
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
	_check("Счётчик появился", _hud.seal_counter.visible and _hud.seal_counter_label.text == "Печати: 1 / 3", _hud.seal_counter_label.text)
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
	_check("Три печати без кода: Врата держит засов", not gates.is_open and _hud.line_label.text.contains(act.thought_bolt_holds), _hud.line_label.text)


## Записи паломника: клавиши печатают в заметках и не управляют игрой, книжка закрывается с одного нажатия, Звонарь захлопывает её без потери текста.
func _check_journal() -> void:
	var controls := (load("res://scenes/ui/SettingsPanel.tscn") as PackedScene).instantiate()
	_check("Настройки: строка записей паломника", controls.find_child("JournalAction", true, false).text == "Записи паломника (дневник улик)" and controls.find_child("JournalKeys", true, false).text == "J / Tab")
	controls.free()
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
	await _key(KEY_TAB)
	_check("Записи паломника не взяты: Tab молчит", not journal.is_open)
	_chapters.has_journal = true
	await _key(KEY_TAB)
	_check("Tab открывает, мир идёт дальше", journal.is_open and _player.is_reading and not paused and _shell.state == 1 and not notes.has_focus())
	_check("Пустые страницы: «Листы пусты.» и «Записать углём…»", journal.get_node("%EmptyLabel").is_visible_in_tree() and journal.get_node("%EmptyLabel").text == "Листы пусты." and notes.placeholder_text == "Записать углём…")
	# Книжка на скамье ещё лежит: под прицелом у игрока есть что взять, но E не должна до неё дойти
	await _key(KEY_TAB)
	var pickup: Node3D = act.journal_pickup
	await _stand(pickup.global_position + Vector3(0.4, -0.45, 1.1), pickup.global_position + Vector3.UP * 0.05)
	var had_target: bool = _prompt() == pickup.prompt
	_hud.show_thought("Проверка")
	await _frames(5)
	await _key(KEY_TAB)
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
	await _key(KEY_TAB)
	_check("Панель F9 открыта: Tab книжку не открывает", dev.visible and not journal.is_open)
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
	_check("Tab из поля: закрыто, табуляции в тексте нет", not journal.is_open and notes.text == "wasdefjо")
	await _key(KEY_J)
	journal.get_node("%CloseButton").pressed.emit()
	await _frames(2)
	_check("«Закрыть»: закрыто", not journal.is_open and not _player.is_reading and journal.get_node("%CloseButton").text == "Закрыть")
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
	for letter: String in ["漢", String.chr(0x1F600), String.chr(0x2764)]:
		notes.insert_text_at_caret(letter)
		await _frames(2)
	_check("Заметки: иероглиф и эмодзи не ложатся, курсор на месте, Ctrl+Z их не возвращает", notes.text == "Лука 1374" and notes.get_caret_column() == 4 and not notes.has_undo(), "%s, %d" % [notes.text, notes.get_caret_column()])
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
	_check("Индикатор: книжку взяли, прочитанное раньше ждёт в ней", mark.is_visible_in_tree() and mark.get_node("Label").text == "[J] Новая запись" and mark.get_node("Icon").texture.resource_path.ends_with("journal.svg"))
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
	_hud.show_item("Записи паломника [J / Tab]", mark.get_node("Icon").texture)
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
	for key: Key in [KEY_J, KEY_TAB]:
		await _frames(2)
		var was_shown := mark.is_visible_in_tree()
		await _key(key)
		_check("Индикатор: %s открывает книжку и гасит его" % OS.get_keycode_string(key), was_shown and journal.is_open and not mark.visible)
		await _key(KEY_ESCAPE)
		await _frames(2)
		_check("Индикатор: книжку закрыли — не вернулся", not journal.is_open and not mark.visible)
		act.clue_read.emit("УЛИКА 1", "Текст")
		await _frames(2)
		_check("Индикатор: повторное чтение его не зажигает", not mark.visible)
		if key == KEY_J:
			act.clue_read.emit("УЛИКА 2", "Текст")
	# Остальные проверки книжки начинают с чистых листов
	journal.clear()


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
	return _hud.prompt_label.text if _hud.prompt_panel.is_visible_in_tree() else ""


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
