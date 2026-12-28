extends Node
## Достижения. Копятся молча: ни подписи, ни звука в игре нет, показывать их будет оверлей Steam.
## Акты только сообщают unlock(id). Условия, для которых нужен весь путь, проверяет ChapterManager в конце игры.

signal unlocked(id: Id)

## Имя в Steamworks — «ACH_» и имя отсюда, поэтому после выхода страницы их не переименовывать.
enum Id { ACT1_CRYPT, ACT2_NAVE, ACT3_CHAPELS, ACT4_BELL, ACT5_DAWN, MERCY, ALONE, MASON_MARK, WELL_WATCH, UNTOUCHED }

const PATH: String = "user://achievements.cfg"
const SECTION: String = "achievements"
const API_PREFIX: String = "ACH_"
## В демо есть только Акты I и II.
const DEMO_IDS: Array[Id] = [Id.ACT1_CRYPT, Id.ACT2_NAVE, Id.MERCY]

var _path: String = PATH
var _is_test_run: bool = false
var _unlocked: Array[Id] = []


func _ready() -> void:
	# Как у сохранения: автотесты пишут в свой файл
	_is_test_run = get_tree().get_script() != null
	if _is_test_run:
		_path = "user://achievements_test_%d.cfg" % OS.get_process_id()
	_read()
	# Полученное без сети или до подключения Steam
	for id: Id in _unlocked:
		_push_to_steam(id)


func _exit_tree() -> void:
	if _is_test_run and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


## Повторный вызов безопасен. Запуск акта из панели отладки ничего не открывает.
func unlock(id: Id) -> void:
	if is_unlocked(id) or ChapterManager.is_debug_launch or (ChapterManager.is_demo and id not in DEMO_IDS):
		return
	_unlocked.append(id)
	_write()
	_push_to_steam(id)
	unlocked.emit(id)


func is_unlocked(id: Id) -> bool:
	return id in _unlocked


func get_api_name(id: Id) -> String:
	return API_PREFIX + str(Id.find_key(id))


## Место для GodotSteam (Фаза 7Д): Steam.setAchievement(get_api_name(id)) и Steam.storeStats().
func _push_to_steam(_id: Id) -> void:
	pass


func _read() -> void:
	_unlocked.clear()
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	for id: Id in Id.values():
		if file.get_value(SECTION, get_api_name(id), false) is bool and file.get_value(SECTION, get_api_name(id), false):
			_unlocked.append(id)


func _write() -> void:
	var file := ConfigFile.new()
	for id: Id in _unlocked:
		file.set_value(SECTION, get_api_name(id), true)
	var error := file.save(_path)
	if error != OK:
		push_error("AchievementManager: не удалось сохранить %s: %s" % [_path, error_string(error)])
