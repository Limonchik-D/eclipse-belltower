extends SceneTree
## Автопроверка звука Фаз 2А и 2А.1. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/check_audio.gd
## Проходит игру от Акта II до смерти, возрождения и новой игры. Код выхода 1, если есть провал.

const EVENTS_DIR: String = "res://assets/audio/events/"
const LOOPED: Array[String] = ["NaveWind", "CryptAmbience", "PlayerBreath", "Heartbeat", "StairDoorWind", "NoviceBreath", "StormRain", "SlabDrag", "DawnWind", "CalmBreath", "CreditsTheme"]
## Звуки ElevenLabs из коммерческой папки. Нарезает их tools/cut_audio.py.
const CUT_COMMERCIALLY: Array[String] = ["bellringer_bell_1", "bellringer_bell_2", "bellringer_bell_3", "bellringer_bell_alert", "chapel_levers_reset", "gate_lock_jam", "gate_lock_open", "kill_bell_strike", "novice_breath", "novice_call_out", "novice_chain_break", "novice_death_cry", "novice_gasp_1", "novice_gasp_2", "novice_grille_break", "novice_plea_chains", "portcullis_raise", "prybar_take", "rose_wheel_lock", "rose_wheel_turn_1", "rose_wheel_turn_2", "seal_chain_strain", "tower_bolt_release", "tower_bolt_shift", "winch_slip", "crypt_ambience", "lever_pull", "menu_chain_1", "menu_chain_2", "menu_chain_3", "lantern_open", "lantern_close"]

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
	_check_commercial_cut()
	_check_player_volumes()
	_check_scripts("res://scripts")
	await _check_game()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _check_buses() -> void:
	var expected: Array[String] = ["Master", "Ambience", "Footsteps", "SFX", "Bellringer", "BellringerSteps", "UI", "Rain"]
	var names: Array[String] = []
	for i: int in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	_check("Шины", names == expected, str(names))
	var compressor := AudioServer.get_bus_effect(1, 1) as AudioEffectCompressor
	_check("Сайдчейн Ambience от Bellringer", compressor != null and compressor.sidechain == &"Bellringer")
	_check("BellringerSteps идёт в Bellringer", AudioServer.get_bus_send(5) == &"Bellringer")
	_check("Rain идёт прямо в Master", AudioServer.get_bus_send(7) == &"Master")
	_check("Лимитер на Master", AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)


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


## Ни одного звука со старой бесплатной лицензии: рецепты нарезки берут ElevenLabs только из коммерческой папки, снятых файлов нет.
func _check_commercial_cut() -> void:
	var missing := CUT_COMMERCIALLY.filter(func(file: String) -> bool: return not ResourceLoader.exists("res://assets/audio/ogg/%s.ogg" % file))
	_check("ElevenLabs Starter: 32 файла на месте", CUT_COMMERCIALLY.size() == 32 and missing.is_empty(), str(missing))
	_check("Снятых bellringer_bell_soft.ogg и crypt_ambience.mp3 нет", not ResourceLoader.exists("res://assets/audio/ogg/bellringer_bell_soft.ogg") and not ResourceLoader.exists("res://assets/audio/crypt_ambience.mp3"))
	var recipe := FileAccess.get_file_as_string("res://tools/cut_audio.py")
	var old_sources := RegEx.create_from_string("\"(elevenlabs/|ElevenLabs_)[^\"]*\"").search_all(recipe).map(func(found: RegExMatch) -> String: return found.get_string())
	_check("Рецепты нарезки: ElevenLabs только из elevenlabs_commercial", recipe.contains("elevenlabs_commercial/") and old_sources.is_empty(), str(old_sources))


## Ползунки игрока: каждая группа меняет свои шины. Ливень слушается «Окружения», но не заслонки фонаря.
func _check_player_volumes() -> void:
	var settings: Node = root.get_node("GameSettings")
	settings.sfx_volume = 0.5
	var sfx := [&"Footsteps", &"SFX", &"Bellringer", &"UI"].all(func(bus: StringName) -> bool: return absf(_bus_db(bus) - _audio._bus_volumes[bus] + 6.02) < 0.01)
	_check("Ползунок SFX: шаги, механизмы, Звонарь, интерфейс −6 дБ, ветер и ливень прежние", sfx and is_zero_approx(_bus_db(&"Ambience")) and is_zero_approx(_bus_db(&"Rain")))
	settings.sfx_volume = 1.0
	settings.ambience_volume = 0.5
	_audio._apply_muffle(1.0)
	_check("Ползунок окружения: заслонка глушит ветер, но не ливень", absf(_bus_db(&"Rain") + 6.02) < 0.01 and absf(_bus_db(&"Ambience") + 6.02 - _audio.muffle_volume_db) < 0.01, "Rain %.1f, Ambience %.1f дБ" % [_bus_db(&"Rain"), _bus_db(&"Ambience")])
	_audio._apply_muffle(0.0)
	settings.ambience_volume = 0.0
	_check("Ползунок окружения на нуле: тишина", _bus_db(&"Ambience") <= -80.0 and _bus_db(&"Rain") <= -80.0)
	settings.ambience_volume = 1.0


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
	var drip := current_scene.act_level.find_child("WaterDrip", true, false) as AudioStreamPlayer
	_check("Акт I: капли в сцене крипты", drip != null and drip.bus == &"Ambience")
	current_scene.start_play()
	current_scene.act_level._awakening.skip()
	current_scene.act_level._floor_lantern.interact()
	await _chapters.change_act(2)
	await _wait(_audio.ambience_fade_duration + 0.2)
	_check("Акт II: ветер вместо крипты", _playing("NaveWind") and not _playing("CryptAmbience"))
	_check("Акт II: капель нет", root.find_child("WaterDrip", true, false) == null)

	var shell: Node = current_scene
	var player: CharacterBody3D = shell.player
	var bellringer: CharacterBody3D = shell.act_level.get_node("FacelessBellringer")
	shell.lightning.set_process(false)
	var reverb := AudioServer.get_bus_effect(2, 0) as AudioEffectReverb
	_check("Реверб шагов задан актом", is_equal_approx(reverb.wet, shell.act_level.footstep_reverb_wet))

	# Звонарь замирает: иначе срыв печати в проверке колокола приведёт его к игроку
	bellringer.set_physics_process(false)
	await _check_bell(shell.act_level)

	await _check_pause_muffle(shell, player)

	# Акцент 1: закрытый фонарь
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

	# Сайдчейн: колокольчик рядом приглушает окружение. Вместо ветра ровный тон: ветер сам гуляет по громкости.
	var wind := _audio.find_child("NaveWind", true, false) as AudioStreamPlayer
	wind.stop()
	var tone := _play_tone(&"Ambience")
	await _wait(1.2)
	var quiet := AudioServer.get_bus_peak_volume_left_db(1, 0)
	for i: int in 3:
		bellringer.chime_3d.stream = (load(EVENTS_DIR + "BellringerChime.tres") as AudioStreamRandomizer).get_stream(i)
		bellringer._play_chime()
		var ducked := await _lowest_ambience(0.5)
		_check("Колокольчик %d приглушает окружение, но не выключает" % (i + 1), ducked < quiet - 3.0 and ducked > quiet - 18.0, "на %.1f дБ" % (quiet - ducked))
		bellringer.chime_3d.stop()
		await _wait(1.2)
	tone.queue_free()
	wind.play()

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

	# Новая игра с закрытым фонарём: пауза, главное меню, «Начать путь»
	player.toggle_lantern()
	await _wait(0.5)
	shell._pause()
	await _wait(_audio.pause_duration + 0.1)
	_check("Перед выходом в меню: игра приглушена", _is_pause_muffled(1.0, 1.0))
	_chapters.return_to_title()
	await _wait(0.5)
	_check("Главное меню: приглушение паузы снято", _is_pause_muffled(0.0, 0.0))
	_check("Главное меню: пульс и дыхание смолкли", not _playing("Heartbeat") and not _playing("PlayerBreath"))
	current_scene._on_start_requested()
	await _wait(1.5)
	# В начале Крипты у героя нет фонаря, поэтому окружение глухое, как при закрытом
	_check("Новая игра: всё сброшено, окружение глухое без фонаря", current_scene != shell and not _playing("Heartbeat") and not _playing("PlayerBreath") and not _audio.is_breathing
		and is_equal_approx(_filter.cutoff_hz, _audio.muffle_cutoff_hz) and is_equal_approx(_steps_filter.cutoff_hz, 20500.0))
	_check("Новая игра: крипта вместо ветра", _playing("CryptAmbience") and not _playing("NaveWind"))


## Меню паузы: шины игры плавно уходят вниз под фильтр, UI чист, при выходе всё возвращается. Скорость времени на это не влияет.
func _check_pause_muffle(shell: Node, player: Node) -> void:
	_check("До паузы: фильтры паузы выключены", _is_pause_muffled(0.0, 0.0), _pause_state())
	var steps := _audio.find_child("PlayerFootsteps", true, false) as AudioStreamPlayer
	var chime: AudioStreamPlayer3D = shell.act_level.get_node("FacelessBellringer").chime_3d
	_audio.thunder.stop()
	steps.play()
	chime.play()
	_audio.thunder.play_after_flash()
	shell._pause()
	await _wait(_audio.pause_duration * 0.4)
	var halfway := _bus_db(&"SFX")
	_check("Пауза: шаг и колокольчик доигрывают, а не обрываются", not steps.stream_paused and steps.can_process() and chime.can_process() and chime.playing, "колокольчик %.2f с" % chime.get_playback_position())
	_check("Пауза: звук уходит плавно", halfway < -0.5 and halfway > _audio.pause_volume_db + 0.5, "%.1f дБ на полпути" % halfway)
	await _wait(_audio.pause_duration)
	_check("Пауза: шины игры тише на 12–14 дБ и под фильтром около 600 Гц", _is_pause_muffled(1.0, 0.0) and _audio.pause_volume_db <= -12.0 and _audio.pause_volume_db >= -14.0
		and is_equal_approx(_audio.pause_cutoff_hz, 600.0), _pause_state())
	_check("Пауза: окружение не оборвалось", _playing("NaveWind"))
	await _wait(_audio.thunder.max_delay)
	_check("Пауза: новый гром в меню не начинается", not _audio.thunder.playing)
	var ui := AudioServer.get_bus_index(&"UI")
	_check("Пауза: UI и Master чистые", is_zero_approx(_bus_db(&"UI")) and AudioServer.get_bus_effect_count(ui) == 0 and AudioServer.get_bus_send(ui) == &"Master"
		and AudioServer.get_bus_effect_count(0) == 1)
	shell._resume()
	await _wait(_audio.thunder.max_delay + 0.1)
	_check("После паузы: отложенный гром прозвучал", _audio.thunder.playing)
	_check("После паузы: громкость и фильтры прежние", _is_pause_muffled(0.0, 0.0), _pause_state())

	# Закрытый фонарь и пауза складываются и не портят друг друга
	player.toggle_lantern()
	await _wait(_audio.muffle_duration * 0.5)
	shell._pause()
	await _wait(_audio.muffle_duration + 0.1)
	_check("Пауза с закрытым фонарём: приглушения складываются", _is_pause_muffled(1.0, 1.0), _pause_state())
	# Дёрганый Esc посреди перехода и остановленное время
	Engine.time_scale = 0.05
	shell._resume()
	await create_timer(0.08, true, false, true).timeout
	shell._pause()
	await create_timer(0.08, true, false, true).timeout
	shell._resume()
	await create_timer(_audio.pause_duration + 0.1, true, false, true).timeout
	_check("Частый Esc при замедленном времени: пауза снята, фонарь по-прежнему глушит", _is_pause_muffled(0.0, 1.0), _pause_state())
	Engine.time_scale = 1.0
	player.toggle_lantern()
	await _wait(_audio.muffle_duration + 0.1)


## Доли приглушения от 0 до 1: от паузы и от закрытого фонаря.
func _is_pause_muffled(pause: float, lantern: float) -> bool:
	var nominal: Dictionary[StringName, float] = {&"Ambience": _audio.muffle_volume_db * lantern, &"Footsteps": -1.7170057, &"SFX": 0.0, &"Bellringer": 0.0, &"Rain": 0.0}
	for bus: StringName in nominal:
		var index := AudioServer.get_bus_index(bus)
		var last := AudioServer.get_bus_effect_count(index) - 1
		var filter := AudioServer.get_bus_effect(index, last) as AudioEffectLowPassFilter
		var cutoff: float = _audio.pause_cutoff_hz if pause > 0.0 else 20500.0
		if filter == null or absf(filter.cutoff_hz - cutoff) > 1.0 or AudioServer.is_bus_effect_enabled(index, last) != (pause > 0.0):
			return false
		if absf(_bus_db(bus) - nominal[bus] - _audio.pause_volume_db * pause) > 0.05:
			return false
	return true


func _pause_state() -> String:
	var parts: Array[String] = []
	for bus: StringName in [&"Ambience", &"Footsteps", &"SFX", &"Bellringer", &"UI"]:
		parts.append("%s %.1f дБ" % [bus, _bus_db(bus)])
	return ", ".join(parts)


## Колокол под сводом: в покое качается от ветра без звона, срыв печати раскачивает его,
## и FuneralBell звучит в те кадры, когда язык бьёт о юбку.
func _check_bell(act: Node) -> void:
	var bell: Node3D = act.get_node("CathedralNave/EclipseBell")
	var funeral := _audio.find_child("FuneralBell", true, false) as AudioStreamPlayer
	_check("FuneralBell без 3D-затухания, не на глушимой шине", funeral is AudioStreamPlayer and funeral.bus == &"SFX")
	var strikes: Array[Dictionary] = []
	var on_struck := func(strength: float) -> void:
		strikes.append({
			"frame": Engine.get_physics_frames(), "strength": strength, "playing": funeral.playing,
			"gap": absf(bell.clapper_angle - bell.bell_angle),
		})
	bell.struck.connect(on_struck)

	var calm_peak := 0.0
	for i: int in 240:
		await physics_frame
		calm_peak = maxf(calm_peak, absf(bell.bell_angle))
	_check("Колокол в покое: еле качается, не звонит", strikes.is_empty() and calm_peak > deg_to_rad(0.1) and calm_peak < deg_to_rad(1.5), "%.2f°" % rad_to_deg(calm_peak))

	var ring_frame := Engine.get_physics_frames()
	act._on_seal_broken(0)
	var swing_peak := 0.0
	var peak_gap := 0.0
	for i: int in 300:
		await physics_frame
		swing_peak = maxf(swing_peak, absf(bell.bell_angle))
	var first_delay: float = (strikes[0].frame - ring_frame) / float(Engine.physics_ticks_per_second) if not strikes.is_empty() else -1.0
	_check("Печать: колокол раскачался", swing_peak > deg_to_rad(20.0), "%.1f°" % rad_to_deg(swing_peak))
	_check("Первый удар языка через 0.2–0.6 с", first_delay > 0.2 and first_delay < 0.6, "%.2f с" % first_delay)
	var synced := not strikes.is_empty()
	for strike: Dictionary in strikes:
		synced = synced and strike.playing and absf(strike.gap - deg_to_rad(bell.contact_angle_deg)) < 0.001
		peak_gap = maxf(peak_gap, strike.gap)
	_check("Звук в кадре удара, язык у юбки", synced, "%d удар(а), угол %.1f°" % [strikes.size(), rad_to_deg(peak_gap)])
	_check("Удары затухают: 2–4 звучащих", strikes.size() >= 2 and strikes.size() <= 4 and strikes[-1].strength < 1.0)
	var late := strikes.size()
	var late_peak := 0.0
	for i: int in 180:
		await physics_frame
		late_peak = maxf(late_peak, absf(bell.bell_angle))
	_check("Качание затухает, новых звонов нет", strikes.size() == late and late_peak < swing_peak * 0.85, "%.1f° → %.1f°" % [rad_to_deg(swing_peak), rad_to_deg(late_peak)])
	bell.struck.disconnect(on_struck)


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


## Самый тихий уровень шины Ambience за время, дБ.
func _lowest_ambience(duration: float) -> float:
	var lowest := 0.0
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		lowest = minf(lowest, AudioServer.get_bus_peak_volume_left_db(1, 0))
	return lowest


## Ровный тон 200 Гц на шине.
func _play_tone(bus: StringName) -> AudioStreamPlayer:
	var data := PackedByteArray()
	data.resize(44100 * 2)
	for i: int in 44100:
		data.encode_s16(i * 2, roundi(sin(TAU * 200.0 * i / 44100.0) * 3000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 44100
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 44100
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	root.add_child(player)
	player.play()
	return player


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
