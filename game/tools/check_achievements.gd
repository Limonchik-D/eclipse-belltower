extends SceneTree
## Автопроверка достижений: десять имён, условия по всей кампании, счёт смертей, демо и отладка. Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_achievements.gd
## Файлы игрока в user:// автотест не трогает: у него свои. Код выхода 1, если есть провал.

const EXPECTED: Array[String] = ["ACH_ACT1_CRYPT", "ACH_ACT2_NAVE", "ACH_ACT3_CHAPELS", "ACH_ACT4_BELL", "ACH_ACT5_DAWN", "ACH_MERCY", "ACH_ALONE", "ACH_MASON_MARK", "ACH_WELL_WATCH", "ACH_UNTOUCHED"]
const PLAYER_FILES: Array[String] = ["user://achievements.cfg", "user://savegame.cfg", "user://settings.cfg"]

var _failed: int = 0
var _chapters: Node
var _achievements: Node
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_achievements = root.get_node("AchievementManager")
	var player_files := PLAYER_FILES.map(FileAccess.get_file_as_bytes)
	_check_file()
	_check_limits()
	await _check_campaign()
	await _check_other_ending()
	await _check_deaths()
	_check("Файлы игрока не тронуты", PLAYER_FILES.map(FileAccess.get_file_as_bytes) == player_files)
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _check_file() -> void:
	_check("Автотест пишет в свой файл", _achievements._path != _achievements.PATH and _achievements._path.contains("test"))
	var names: Array = _achievements.Id.values().map(_achievements.get_api_name)
	_check("Десять достижений, имена для Steam те же", names == Array(EXPECTED), str(names))
	_clear()
	var heard: Array[int] = []
	var listen := func(id: int) -> void: heard.append(id)
	_achievements.unlocked.connect(listen)
	_achievements.unlock(_achievements.Id.MERCY)
	_achievements.unlock(_achievements.Id.MERCY)
	_achievements.unlocked.disconnect(listen)
	_check("Открывается один раз", heard == [_achievements.Id.MERCY], str(heard))
	_achievements._read()
	_check("После перезапуска игры на месте", _get_names() == ["ACH_MERCY"], str(_get_names()))
	var file := ConfigFile.new()
	file.set_value("achievements", "ACH_ALONE", "да")
	file.set_value("achievements", "ACH_NO_SUCH", true)
	file.save(_achievements._path)
	_achievements._read()
	_check("Чужие ключи и значения в файле не мешают", _get_names().is_empty(), str(_get_names()))
	_clear()


func _check_limits() -> void:
	_chapters.is_debug_launch = true
	_unlock_all()
	_check("Запуск из панели отладки ничего не открывает", _get_names().is_empty())
	_chapters.is_debug_launch = false
	_chapters.is_demo = true
	_unlock_all()
	_check("Демо: только Акты I и II", _get_names() == ["ACH_ACT1_CRYPT", "ACH_ACT2_NAVE", "ACH_MERCY"], str(_get_names()))
	_chapters.is_demo = false
	_clear()


## Новая игра от титула до рассвета без единой смерти, Послушник спасён.
func _check_campaign() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _find_shell()
	_check("Новая игра: смертей ноль", _chapters.deaths == 0 and _get_names().is_empty())
	_shell.start_play()
	await _go(2)
	_check("Акт I: выход из Крипты", _get_names() == ["ACH_ACT1_CRYPT"], str(_get_names()))
	_act._novice._on_lock_broken()
	_check("Акт II: замок Послушника сбит", _has("ACH_MERCY"))
	_act._crossing_gates.gates_opening.emit()
	_check("Акт II: Врата Средокрестия открыты", _has("ACH_ACT2_NAVE"))
	await _go(3)
	_act._puzzle.solved.emit()
	_check("Акт III: «Венец Капелл» решён, засов башни отошёл", _has("ACH_ACT3_CHAPELS"))
	await _go(4)
	await _check_mason_mark()
	_check("Акт IV: до падения колокола достижения нет", not _has("ACH_ACT4_BELL"))
	_act._duel.bellringer_fallen.emit()
	_check("Акт IV: колокол упал", _has("ACH_ACT4_BELL"))
	await _go(5)
	_check("Акт V: до колодца и сторожки достижения нет", not _has("ACH_WELL_WATCH"))
	_act._well_handle.struck.emit()
	_check("Акт V: колодец осмотрен", _has("ACH_WELL_WATCH"))
	_check("До рассвета финальных достижений нет", not _has("ACH_ACT5_DAWN") and not _has("ACH_UNTOUCHED"))
	_check("Сохранение помнит ноль смертей", _read_deaths() == 0, str(_read_deaths()))
	_chapters.complete_act()
	_check("Финал: рассвет и чистая кампания, а «Один» — только без Послушника", _has("ACH_ACT5_DAWN") and _has("ACH_UNTOUCHED") and not _has("ACH_ALONE"), str(_get_names()))
	_check("За одно прохождение открываются девять из десяти", _get_names().size() == 9)
	while _chapters.is_changing_act and not _shell.get_node("MenuLayer").find_child("Credits*", true, false).visible:
		await process_frame


## Отвернулся, стоит далеко — клеймо не найдено. Подошёл и смотрит — найдено.
func _check_mason_mark() -> void:
	var mark: Node3D = _act.get_node("Roof/MasonMark")
	var facing := mark.global_basis.z
	var floor_spot := mark.global_position + facing * 1.6
	floor_spot.y = 21.1
	await _stand(floor_spot, mark.global_position + facing * 8.0)
	_check("Клеймо: спиной к нему не засчитано", not _has("ACH_MASON_MARK"))
	await _stand(floor_spot + facing * 4.0, mark.global_position)
	_check("Клеймо: издали не засчитано", not _has("ACH_MASON_MARK"))
	await _stand(floor_spot, mark.global_position)
	_check("Клеймо: подошёл и посмотрел", _has("ACH_MASON_MARK") and _player.is_on_floor(), "глаза %s, клеймо %s, стоит %s, крыша видна %s, угол %.0f°" % [_player.camera.global_position, mark.global_position, _player.is_on_floor(), mark.is_visible_in_tree(), rad_to_deg((mark.global_position - _player.camera.global_position).angle_to(-_player.camera.global_basis.z))])


## Сторожка вместо колодца, Послушник брошен, в прохождении была смерть.
func _check_other_ending() -> void:
	_clear()
	_chapters.launch_standalone(5)
	await _find_shell()
	_check("Отдельный запуск акта: число смертей неизвестно", _chapters.deaths == -1)
	_chapters.novice_fate = _chapters.NoviceFate.ABANDONED
	_act._lodge.crowbar_taken.emit(_act._lodge.crowbar)
	_check("Акт V: вещь в сторожке осмотрена", _has("ACH_WELL_WATCH"))
	_chapters.complete_act()
	_check("Финал без Послушника: «Один» есть, чистой кампании нет", _get_names() == ["ACH_ACT5_DAWN", "ACH_ALONE", "ACH_WELL_WATCH"], str(_get_names()))


func _check_deaths() -> void:
	_chapters.is_changing_act = false
	_chapters.return_to_title()
	await _find_shell()
	_shell.start_play()
	_check("Новая игра обнуляет счёт", _chapters.deaths == 0)
	await _go(2)
	_shell._on_player_caught(_act.get_node("FacelessBellringer"))
	_check("Звонарь поймал: смерть сразу в сохранении", _chapters.deaths == 1 and _read_deaths() == 1, "%d, в файле %d" % [_chapters.deaths, _read_deaths()])
	_chapters._read_save()
	_check("«Продолжить» её помнит", _chapters._saved_deaths == 1 and _chapters.saved_act == 2)
	_clear()
	_chapters._unlock_ending()
	_check("С одной смертью чистой кампании нет", _has("ACH_ACT5_DAWN") and not _has("ACH_UNTOUCHED"))
	# Сохранение, сделанное до появления счётчика
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	file.erase_section_key("progress", "deaths")
	file.save(_chapters._save_path)
	_chapters._read_save()
	_check("Старое сохранение: читается, смертей «неизвестно»", _chapters.saved_act == 2 and _chapters._saved_deaths == -1)
	_clear()


func _clear() -> void:
	_achievements._unlocked.clear()
	_achievements._write()


func _unlock_all() -> void:
	for id: int in _achievements.Id.values():
		_achievements.unlock(id)


func _has(api_name: String) -> bool:
	return api_name in _get_names()


## Открытые достижения в порядке списка.
func _get_names() -> Array:
	return _achievements.Id.values().filter(_achievements.is_unlocked).map(_achievements.get_api_name)


func _read_deaths() -> int:
	var file := ConfigFile.new()
	file.load(_chapters._save_path)
	return file.get_value("progress", "deaths", -100)


func _go(act: int) -> void:
	_chapters.change_act(act)
	while _chapters.is_changing_act:
		await process_frame
	_act = _shell.act_level


func _find_shell() -> void:
	await scene_changed
	for i: int in 30:
		await physics_frame
	_shell = current_scene
	_act = _shell.act_level
	_player = _shell.player


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	for i: int in 45:
		var to_target: Vector3 = target - _player.camera.global_position
		_player.rotation.y = atan2(-to_target.x, -to_target.z)
		_player._pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
		_player.head.rotation.x = _player._pitch
		await physics_frame
