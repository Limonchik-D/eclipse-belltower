extends SceneTree
## Автопроверка звука Фазы 2А. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/check_audio.gd
## Проходит игру от Акта II до смерти, возрождения и новой игры. Код выхода 1, если есть провал.

const EVENTS_DIR: String = "res://assets/audio/events/"
const LOOPED: Array[String] = ["NaveWind", "CryptAmbience", "PlayerBreath", "Heartbeat"]

var _failed: int = 0
var _audio: Node
var _chapters: Node
var _filter: AudioEffectLowPassFilter
var _steps_filter: AudioEffectLowPassFilter


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_audio = root.get_node("AudioManager")
	_chapters = root.get_node("ChapterManager")
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Ambience"), 0)
	_steps_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"BellringerSteps"), 0)
	_check_buses()
	_check_slots()
	_check_scripts("res://scripts")
	await _check_game()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _check_buses() -> void:
	var expected: Array[String] = ["Master", "Ambience", "Footsteps", "SFX", "Bellringer", "BellringerSteps", "UI"]
	var names: Array[String] = []
	for i: int in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	_check("Шины", names == expected, str(names))
	var compressor := AudioServer.get_bus_effect(1, 1) as AudioEffectCompressor
	_check("Сайдчейн Ambience от Bellringer", compressor != null and compressor.sidechain == &"Bellringer")
	_check("BellringerSteps идёт в Bellringer", AudioServer.get_bus_send(5) == &"Bellringer")


func _check_slots() -> void:
	for file: String in DirAccess.get_files_at(EVENTS_DIR):
		var slot := load(EVENTS_DIR + file.trim_suffix(".remap")) as AudioStreamRandomizer
		var ok := slot != null and slot.streams_count > 0
		for i: int in slot.streams_count if ok else 0:
			var stream := slot.get_stream(i)
			ok = ok and stream != null and stream.get_length() > 0.0
			if ok and file.get_basename() in LOOPED:
				ok = stream.get("loop") == true or stream.get("loop_mode") == AudioStreamWAV.LOOP_FORWARD
		_check("Слот " + file.get_basename(), ok, "%d вариант(ов)" % (slot.streams_count if slot != null else 0))


func _check_scripts(dir: String) -> void:
	var pattern := RegEx.create_from_string("load\\([^)]*\\.(wav|ogg|mp3)|load\\([^)]*audio|add_bus\\(")
	var bad: Array[String] = []
	var dirs: Array[String] = [dir]
	while not dirs.is_empty():
		var current: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(current):
			dirs.append(current.path_join(sub))
		for file: String in DirAccess.get_files_at(current):
			if file.ends_with(".gd") and pattern.search(FileAccess.get_file_as_string(current.path_join(file))) != null:
				bad.append(file)
	_check("Нет load() звука и создания шин в скриптах", bad.is_empty(), str(bad))


func _check_game() -> void:
	# Крипта, затем обычный переход в неф
	change_scene_to_file("res://scenes/Game.tscn")
	await _wait(0.5)
	_check("Акт I: звучит эмбиент крипты", _playing("CryptAmbience") and not _playing("NaveWind"))
	current_scene.start_play()
	await _chapters.change_act(2)
	await _wait(_audio.ambience_fade_duration + 0.2)
	_check("Акт II: ветер вместо крипты", _playing("NaveWind") and not _playing("CryptAmbience"))

	var shell: Node = current_scene
	var player: CharacterBody3D = shell.player
	var bellringer: CharacterBody3D = shell.act_level.get_node("FacelessBellringer")
	shell.lightning.set_process(false)
	var reverb := AudioServer.get_bus_effect(2, 0) as AudioEffectReverb
	_check("Реверб шагов задан актом", is_equal_approx(reverb.wet, shell.act_level.footstep_reverb_wet))

	# Акцент 1: закрытый фонарь
	bellringer.set_physics_process(false)
	_audio.clear_threat()
	player.toggle_lantern()
	await _wait(_audio.muffle_duration * 0.5)
	_check("Фонарь закрывается: фильтр на полпути", _filter.cutoff_hz < 20000.0 and _filter.cutoff_hz > _audio.muffle_cutoff_hz * 1.1, "%.0f Гц" % _filter.cutoff_hz)
	await _wait(_audio.muffle_duration * 0.5 + 0.1)
	_check("Фонарь закрыт: окружение глухое", is_equal_approx(_filter.cutoff_hz, _audio.muffle_cutoff_hz) and is_equal_approx(_bus_db(&"Ambience"), _audio.muffle_volume_db), "%.0f Гц, %.1f дБ" % [_filter.cutoff_hz, _bus_db(&"Ambience")])
	_check("Шина Bellringer не тронута", _bus_db(&"Bellringer") == 0.0)

	# Акцент 4: дыхание, фонарь закрыт
	for step: Array in [[20.0, false, "далеко — тихо"], [7.0, true, "рядом — дышит"], [3.6, true, "3.6 м — ещё дышит"], [3.4, false, "3.4 м — замер"], [4.0, false, "4.0 м — ещё не выдохнул"], [4.6, true, "4.6 м — снова дышит"]]:
		_audio.set_threat(step[0], 0.5)
		await _wait(0.15)
		_check("Дыхание: " + step[2], _audio.is_breathing == step[1] and _playing("PlayerBreath") == step[1])
	player.toggle_lantern()
	await _wait(_audio.breath_fade_out + 0.2)
	_check("Фонарь открыт: дыхания нет, фильтр снят", not _playing("PlayerBreath") and is_equal_approx(_filter.cutoff_hz, 20500.0) and is_zero_approx(_bus_db(&"Ambience")))

	# Акцент 2: шаги за колонной. Колонна NavePillarL2 стоит в (-4.8, -37)
	bellringer.global_position = Vector3(-4.8, 2.6, -32.0)
	player.global_position = Vector3(-4.8, 2.6, -40.0)
	await _wait(0.1)
	bellringer._play_footstep()
	_check("Звонарь за колонной: шаг глухой", is_equal_approx(_steps_filter.cutoff_hz, _audio.steps_behind_stone_cutoff_hz))
	player.global_position = Vector3(0.0, 2.6, -32.0)
	await _wait(0.1)
	bellringer._play_footstep()
	_check("Линия открыта: шаг чёткий", is_equal_approx(_steps_filter.cutoff_hz, 20500.0))

	# Сайдчейн: колокольчик рядом приглушает ветер. Шаги и остальное молчат
	await _wait(1.2)
	var quiet := await _ambience_level(1.0)
	bellringer._play_chime()
	await _wait(0.1)
	var ducked := await _ambience_level(0.5)
	_check("Колокольчик приглушает ветер, но не выключает", ducked < quiet - 2.0 and ducked > quiet - 18.0, "%.1f → %.1f дБ" % [quiet, ducked])

	# Смерть с закрытым фонарём
	player.toggle_lantern()
	bellringer._play_footstep()
	_audio.set_bellringer_behind_stone(true)
	_audio.set_threat(5.0, 0.9)
	await _wait(0.6)
	_check("Перед смертью: пульс и дыхание звучат", _playing("Heartbeat") and _playing("PlayerBreath"))
	bellringer.global_position = player.global_position + Vector3(1.0, 0.0, 0.0)
	bellringer.set_physics_process(true)
	await _wait(0.3)
	_check("Смерть: пульс и дыхание смолкли, фильтры открыты", shell.state == 4 and _is_clean())
	await _wait(2.0)
	_check("Смерть: ветер продолжается", _playing("NaveWind"))
	shell._on_retry_requested()
	await _wait(0.8)
	_check("Возрождение: фильтры открыты, дыхания нет", player.lantern_open and is_equal_approx(_filter.cutoff_hz, 20500.0) and not _playing("PlayerBreath"))

	# «Начать заново» с закрытым фонарём, из паузы
	player.toggle_lantern()
	await _wait(0.5)
	shell._pause()
	_chapters.start_new_game()
	await _wait(0.6)
	_check("Новая игра: всё сброшено", _is_clean() and current_scene != shell)
	_check("Новая игра: крипта вместо ветра", _playing("CryptAmbience") and not _playing("NaveWind"))


func _is_clean() -> bool:
	return (
		not _playing("Heartbeat") and not _playing("PlayerBreath") and not _audio.is_breathing
		and is_equal_approx(_filter.cutoff_hz, 20500.0) and is_zero_approx(_bus_db(&"Ambience"))
		and is_equal_approx(_steps_filter.cutoff_hz, 20500.0)
	)


func _playing(event: String) -> bool:
	return (_audio.find_child(event, true, false) as AudioStreamPlayer).playing


func _bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


## Средний уровень шины Ambience за время, дБ.
func _ambience_level(duration: float) -> float:
	var sum := 0.0
	var count := 0
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		sum += AudioServer.get_bus_peak_volume_left_db(1, 0)
		count += 1
	return sum / count


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
