extends Node
## Настройки игрока. Хранятся в user://settings.cfg и переживают перезапуск игры.

## Клавиши сменились: подсказки на экране пишут новые.
signal keys_changed

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
const KEYS_SECTION: String = "keys"
## Действия, клавишу которых игрок выбирает сам, и как они называются. Геймпад, стрелки и левая кнопка мыши остаются как есть.
const REBINDABLE: Dictionary[StringName, String] = {
	&"move_forward": "Вперёд", &"move_back": "Назад", &"move_left": "Влево", &"move_right": "Вправо",
	&"sprint": "Спринт", &"toggle_lantern": "Фонарь", &"interact": "Взаимодействие", &"journal": "Записи паломника",
}
## Пауза, панель отладки и клавиши системы и Steam: Shift+Tab открывает его оверлей, F12 снимает экран.
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_TAB, KEY_F9, KEY_F12, KEY_PRINT, KEY_META, KEY_MENU]
const KEY_NAMES: Dictionary[Key, String] = {KEY_SPACE: "Пробел", KEY_ENTER: "Enter", KEY_KP_ENTER: "Num Enter", KEY_BACKSPACE: "Backspace", KEY_CAPSLOCK: "Caps Lock", KEY_UP: "стрелка вверх", KEY_DOWN: "стрелка вниз", KEY_LEFT: "стрелка влево", KEY_RIGHT: "стрелка вправо"}

## Множители к чувствительности, заданной в Player.tscn.
var mouse_look: float = 1.0
var stick_look: float = 1.0
## Общая громкость от 0 до 1.
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_linear(0, master_volume)
## Масштаб рендера 3D от 0.75 до 1: меньше пикселей — выше FPS на слабой видеокарте. Интерфейс остаётся чётким.
var render_scale: float = 1.0:
	set(value):
		render_scale = clampf(value, 0.75, 1.0)
		(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = render_scale
## Плотность штриховки, зерна бумаги и чернильных точек от 0.5 до 1.25. Единица — рисунок, как он задуман.
var ink_density: float = 1.0:
	set(value):
		ink_density = clampf(value, 0.5, 1.25)
		RenderingServer.global_shader_parameter_set(&"ink_density", ink_density)

var _path: String = PATH
var _is_test_run: bool = false
var _default_keys: Dictionary[StringName, Key] = {}
## Для подсказок: «{interact}» → «E».
var _key_labels: Dictionary[String, String] = {}


func _ready() -> void:
	# Автотесты запускают через «-s скрипт»: настройки игрока они не читают и не меняют
	_is_test_run = get_tree().get_script() != null
	if _is_test_run:
		_path = "user://settings_test_%d.cfg" % OS.get_process_id()
	for action: StringName in REBINDABLE:
		_default_keys[action] = get_key(action)
	_update_key_labels()
	load_settings()


func _exit_tree() -> void:
	if _is_test_run and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func load_settings() -> void:
	var file := ConfigFile.new()
	# Файла нет при первом запуске: остаются значения по умолчанию
	if file.load(_path) != OK:
		return
	mouse_look = _read_number(file, "mouse_look", mouse_look)
	stick_look = _read_number(file, "stick_look", stick_look)
	master_volume = _read_number(file, "master_volume", master_volume)
	render_scale = _read_number(file, "render_scale", render_scale)
	ink_density = _read_number(file, "ink_density", ink_density)
	_load_keys(file)


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "mouse_look", mouse_look)
	file.set_value(SECTION, "stick_look", stick_look)
	file.set_value(SECTION, "master_volume", master_volume)
	file.set_value(SECTION, "render_scale", render_scale)
	file.set_value(SECTION, "ink_density", ink_density)
	for action: StringName in REBINDABLE:
		file.set_value(KEYS_SECTION, action, int(get_key(action)))
	var error := file.save(_path)
	if error != OK:
		push_error("GameSettings: не удалось сохранить %s: %s" % [_path, error_string(error)])


## Главная клавиша действия: первая в карте ввода. Место на клавиатуре, а не буква раскладки.
func get_key(action: StringName) -> Key:
	return _get_key_event(action).physical_keycode


## Подпись клавиши для экрана: буква той раскладки, что стоит у игрока.
func get_key_name(key: Key) -> String:
	if KEY_NAMES.has(key):
		return KEY_NAMES[key]
	var label := key
	# Без окна раскладки нет, остаётся американская
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_keycode_from_physical(key)
	# У знаков вроде «,» движок знает только имя: Comma
	return String.chr(label) if label > KEY_SPACE and label < KEY_ASCIITILDE else OS.get_keycode_string(label).replace("Kp ", "Num ")


## Почему клавишу нельзя дать этому действию. Пусто — можно.
func get_key_refusal(action: StringName, key: Key) -> String:
	if key in RESERVED_KEYS or OS.get_keycode_string(key).is_empty():
		return "Клавиша «%s» занята системой" % get_key_name(key)
	for other: StringName in REBINDABLE:
		for event: InputEvent in InputMap.action_get_events(other):
			var key_event := event as InputEventKey
			if key_event != null and key_event.physical_keycode == key and (other != action or key != get_key(action)):
				return "Клавиша «%s» уже занята: %s" % [get_key_name(key), REBINDABLE[other]]
	return ""


## Новая клавиша действия. Можно ли её дать, проверяет get_key_refusal.
func set_key(action: StringName, key: Key) -> void:
	_put_key(action, key)
	_update_key_labels()


func reset_keys() -> void:
	for action: StringName in REBINDABLE:
		_put_key(action, _default_keys[action])
	_update_key_labels()


## Подставляет в текст клавиши игрока: «{interact} — открыть дверь» → «E — открыть дверь». {move} — все четыре клавиши шага.
func fill_keys(text: String) -> String:
	return text.format(_key_labels)


func _put_key(action: StringName, key: Key) -> void:
	Input.action_release(action)
	_get_key_event(action).physical_keycode = key


func _get_key_event(action: StringName) -> InputEventKey:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event
	return null


func _update_key_labels() -> void:
	for action: StringName in REBINDABLE:
		_key_labels[action] = get_key_name(get_key(action))
	var steps: Array[String] = [_key_labels["move_forward"], _key_labels["move_left"], _key_labels["move_back"], _key_labels["move_right"]]
	var is_short := steps.all(func(step: String) -> bool: return step.length() == 1)
	_key_labels["move"] = ("" if is_short else " / ").join(steps)
	keys_changed.emit()


## Испорченная запись, запретная клавиша или повтор — вся раскладка возвращается к исходной: половина чужой хуже.
func _load_keys(file: ConfigFile) -> void:
	if not file.has_section(KEYS_SECTION):
		return
	var keys: Array[int] = []
	for action: StringName in REBINDABLE:
		var key: Variant = file.get_value(KEYS_SECTION, action, int(_default_keys[action]))
		if not key is int or key in keys or key in RESERVED_KEYS or key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] or OS.get_keycode_string(key).is_empty():
			push_warning("GameSettings: клавиши в %s не читаются, взяты исходные" % _path)
			reset_keys()
			return
		keys.append(key)
	for action: StringName in REBINDABLE:
		_put_key(action, keys.pop_front() as Key)
	_update_key_labels()


func _read_number(file: ConfigFile, key: String, fallback: float) -> float:
	var value: Variant = file.get_value(SECTION, key, fallback)
	return value if value is float or value is int else fallback
