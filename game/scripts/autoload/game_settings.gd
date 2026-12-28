extends Node
## Настройки игрока. Хранятся в user://settings.cfg и переживают перезапуск игры.

## Клавиши или язык сменились: подсказки на экране пишут новые названия.
signal keys_changed
## Язык сменился. Обычные подписи движок переводит сам, сигнал нужен текстурам с надписями и собранным строкам.
signal language_changed
## Размер субтитров сменился.
signal subtitles_changed

enum WindowMode { FULLSCREEN, BORDERLESS, WINDOWED }

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
const KEYS_SECTION: String = "keys"
## Языки игры: колонки assets/localization/translations.csv. Русский — язык исходных текстур, остальные лежат рядом с суффиксом.
const LANGUAGES: Array[String] = ["ru", "en", "zh_CN", "ja"]
const SOURCE_LANGUAGE: String = "ru"
## Шрифты игры. Два последних запасных у каждого — китайский и японский: у общих иероглифов в них разный рисунок.
const FONTS: Array[FontVariation] = [preload("res://assets/fonts/default_font.tres"), preload("res://assets/fonts/gothic_regular.tres"), preload("res://assets/fonts/gothic_bold.tres")]
## Действия, клавишу которых игрок выбирает сам, и ключи их названий. Геймпад, стрелки и левая кнопка мыши остаются как есть.
const REBINDABLE: Dictionary[StringName, String] = {
	&"move_forward": "ACTION_FORWARD", &"move_back": "ACTION_BACK", &"move_left": "ACTION_LEFT", &"move_right": "ACTION_RIGHT",
	&"sprint": "ACTION_SPRINT_SHORT", &"toggle_lantern": "LANTERN", &"interact": "ACTION_INTERACT", &"journal": "JOURNAL",
}
## Пауза, панель отладки и клавиши системы и Steam: Shift+Tab открывает его оверлей, F12 снимает экран.
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_TAB, KEY_F9, KEY_F12, KEY_PRINT, KEY_META, KEY_MENU]
const KEY_NAMES: Dictionary[Key, String] = {KEY_SPACE: "KEY_SPACE", KEY_ENTER: "Enter", KEY_KP_ENTER: "Num Enter", KEY_BACKSPACE: "Backspace", KEY_CAPSLOCK: "Caps Lock", KEY_UP: "KEY_UP", KEY_DOWN: "KEY_DOWN", KEY_LEFT: "KEY_LEFT", KEY_RIGHT: "KEY_RIGHT"}

## Курсоры на всю игру: форма курсора движка → картинка и её рабочая точка. MOVE и DRAG заняты фонарём главного меню.
const CURSORS: Dictionary[Input.CursorShape, Texture2D] = {
	Input.CURSOR_ARROW: preload("res://assets/ui/cursors/cursor_default.svg"),
	Input.CURSOR_MOVE: preload("res://assets/ui/cursors/cursor_pendulum.svg"),
	Input.CURSOR_DRAG: preload("res://assets/ui/cursors/cursor_pendulum_grab.svg"),
}
const CURSOR_HOTSPOTS: Dictionary[Input.CursorShape, Vector2] = {Input.CURSOR_ARROW: Vector2(1, 1), Input.CURSOR_MOVE: Vector2(16, 16), Input.CURSOR_DRAG: Vector2(16, 16)}

## Разрешения на выбор. Родное разрешение монитора стоит в списке отдельно и записано нулём.
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
## Во сколько раз крупные субтитры больше обычных.
const LARGE_SUBTITLE_SCALE: float = 1.3

## Множители к чувствительности, заданной в Player.tscn.
var mouse_look: float = 1.0
var stick_look: float = 1.0
## Мышь и правый стик: вверх — смотреть вниз.
var invert_y: bool = false
## Меньше качать головой на ходу и при хромоте.
var is_sway_reduced: bool = false
## Общая громкость от 0 до 1.
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_linear(0, master_volume)
## Шаги, механизмы, Звонарь, удары и меню. Отдельно — ветер и ливень.
var sfx_volume: float = 1.0:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
		AudioManager.update_player_volumes()
var ambience_volume: float = 1.0:
	set(value):
		ambience_volume = clampf(value, 0.0, 1.0)
		AudioManager.update_player_volumes()
## Режим окна, разрешение и V-Sync вступают в силу после apply_window(). При отладке игра открывается в окне.
var window_mode: WindowMode = WindowMode.WINDOWED if OS.is_debug_build() else WindowMode.FULLSCREEN
var resolution: Vector2i = RESOLUTIONS[0] if OS.is_debug_build() else Vector2i.ZERO
var is_vsync_on: bool = true
## Масштаб рендера 3D от 0.75 до 1: меньше пикселей — выше FPS на слабой видеокарте. Интерфейс остаётся чётким.
var render_scale: float = 1.0:
	set(value):
		render_scale = clampf(value, 0.75, 1.0)
		_apply_render_scale()
## Плотность штриховки, зерна бумаги и чернильных точек от 0.5 до 1.25. Единица — рисунок, как он задуман.
var ink_density: float = 1.0:
	set(value):
		ink_density = clampf(value, 0.5, 1.25)
		RenderingServer.global_shader_parameter_set(&"ink_density", ink_density)
## Яркость от 0.85 до 1.25: средние тона туши и бумаги. Чёрное и белое остаются на месте, см. ink_calibration.gdshaderinc.
var brightness: float = 1.0:
	set(value):
		brightness = clampf(value, 0.85, 1.25)
		RenderingServer.global_shader_parameter_set(&"ink_brightness", brightness)
## Мысли, реплики и подписи карточек крупнее.
var large_subtitles: bool = false:
	set(value):
		large_subtitles = value
		subtitles_changed.emit()
## Язык всей игры, действует сразу.
var language: String = SOURCE_LANGUAGE:
	set(value):
		language = value if value in LANGUAGES else "en"
		TranslationServer.set_locale(language)
		_order_fonts()
		_update_key_labels()
		language_changed.emit()

## Окном распоряжаются настройки. Автотесты, headless и игра внутри редактора оставляют его как есть.
var is_window_managed: bool = false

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
	get_tree().root.title = "GAME_TITLE"
	for shape: Input.CursorShape in CURSORS:
		Input.set_custom_mouse_cursor(CURSORS[shape], shape, CURSOR_HOTSPOTS[shape])
	for action: StringName in REBINDABLE:
		_default_keys[action] = get_key(action)
	# Автотесты сверяют русские тексты, на каком бы языке ни работала система
	language = SOURCE_LANGUAGE if _is_test_run else pick_language(OS.get_locale())
	is_window_managed = not _is_test_run and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()
	load_settings()
	apply_window()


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
	brightness = _read_number(file, "brightness", brightness)
	sfx_volume = _read_number(file, "sfx_volume", sfx_volume)
	ambience_volume = _read_number(file, "ambience_volume", ambience_volume)
	invert_y = _read_flag(file, "invert_y", invert_y)
	is_sway_reduced = _read_flag(file, "reduced_sway", is_sway_reduced)
	large_subtitles = _read_flag(file, "large_subtitles", large_subtitles)
	is_vsync_on = _read_flag(file, "vsync", is_vsync_on)
	window_mode = clampi(int(_read_number(file, "window_mode", window_mode)), 0, WindowMode.size() - 1) as WindowMode
	var saved: Variant = file.get_value(SECTION, "resolution", resolution)
	resolution = saved if saved is Vector2i and (saved in RESOLUTIONS or saved == Vector2i.ZERO) else resolution
	language = str(file.get_value(SECTION, "language", language))
	_load_keys(file)


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "mouse_look", mouse_look)
	file.set_value(SECTION, "stick_look", stick_look)
	file.set_value(SECTION, "master_volume", master_volume)
	file.set_value(SECTION, "render_scale", render_scale)
	file.set_value(SECTION, "ink_density", ink_density)
	file.set_value(SECTION, "brightness", brightness)
	file.set_value(SECTION, "sfx_volume", sfx_volume)
	file.set_value(SECTION, "ambience_volume", ambience_volume)
	file.set_value(SECTION, "invert_y", invert_y)
	file.set_value(SECTION, "reduced_sway", is_sway_reduced)
	file.set_value(SECTION, "large_subtitles", large_subtitles)
	file.set_value(SECTION, "vsync", is_vsync_on)
	file.set_value(SECTION, "window_mode", int(window_mode))
	file.set_value(SECTION, "resolution", resolution)
	file.set_value(SECTION, "language", language)
	for action: StringName in REBINDABLE:
		file.set_value(KEYS_SECTION, action, int(get_key(action)))
	var error := file.save(_path)
	if error != OK:
		push_error("GameSettings: не удалось сохранить %s: %s" % [_path, error_string(error)])


## Поставить окно по настройкам. Окно всегда целиком на экране: слишком большое ужимается с сохранением пропорций.
func apply_window() -> void:
	_apply_render_scale()
	if not is_window_managed:
		return
	apply_vsync()
	var window := get_window()
	match window_mode:
		WindowMode.FULLSCREEN:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		WindowMode.BORDERLESS:
			window.mode = Window.MODE_FULLSCREEN
		WindowMode.WINDOWED:
			window.mode = Window.MODE_WINDOWED
			var free := DisplayServer.screen_get_usable_rect(window.current_screen)
			var border := window.get_size_with_decorations() - window.size
			var wanted := Vector2(get_native_resolution() if resolution == Vector2i.ZERO else resolution)
			var room := Vector2(free.size - border)
			window.size = Vector2i(wanted * minf(1.0, minf(room.x / wanted.x, room.y / wanted.y)))
			window.position = free.position + (free.size - window.size - border) / 2 + window.position - window.get_position_with_decorations()


func apply_vsync() -> void:
	if is_window_managed:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if is_vsync_on else DisplayServer.VSYNC_DISABLED)


## Разрешение монитора, на котором стоит окно. Без окна — ноль.
func get_native_resolution() -> Vector2i:
	return Vector2i.ZERO if DisplayServer.get_name() == "headless" else DisplayServer.screen_get_size(get_window().current_screen)


## Во сколько раз увеличить субтитры.
func get_subtitle_scale() -> float:
	return LARGE_SUBTITLE_SCALE if large_subtitles else 1.0


## Во весь экран картинка всегда выходит в родном разрешении монитора. Выбранное меньшее получает 3D, а текст остаётся резким.
func _apply_render_scale() -> void:
	var by_resolution := 1.0
	if is_window_managed and window_mode != WindowMode.WINDOWED and resolution != Vector2i.ZERO:
		by_resolution = minf(1.0, float(resolution.y) / get_native_resolution().y)
	(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = render_scale * by_resolution


## Язык первого запуска по языку системы: «zh_TW» и «zh_Hans_CN» — китайский, незнакомый — английский.
func pick_language(os_locale: String) -> String:
	for code: String in LANGUAGES:
		if os_locale.begins_with(code.left(2)):
			return code
	return "en"


## Знак берётся из первого шрифта, где он есть, поэтому для японского вперёд встаёт японский, для остальных — китайский.
func _order_fonts() -> void:
	for font: FontVariation in FONTS:
		var fallbacks := font.fallbacks
		if (fallbacks[-1].get_font_name() == "Noto Serif JP") == (language == "ja"):
			fallbacks.append(fallbacks.pop_at(-2))
			font.fallbacks = fallbacks


## Та же текстура с надписью на языке игры: рядом с «name.png» лежат «name_en.png», «name_zh_CN.png» и «name_ja.png».
## У картинки без слов таких файлов нет, она одна на всех.
func get_localized_texture(source: Texture2D) -> Texture2D:
	if source == null or language == SOURCE_LANGUAGE:
		return source
	var path := "%s_%s.%s" % [source.resource_path.get_basename(), language, source.resource_path.get_extension()]
	return load(path) as Texture2D if ResourceLoader.exists(path) else source


## Главная клавиша действия: первая в карте ввода. Место на клавиатуре, а не буква раскладки.
func get_key(action: StringName) -> Key:
	return _get_key_event(action).physical_keycode


## Подпись клавиши для экрана: буква той раскладки, что стоит у игрока.
func get_key_name(key: Key) -> String:
	if KEY_NAMES.has(key):
		return tr(KEY_NAMES[key])
	var label := key
	# Без окна раскладки нет, остаётся американская
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_keycode_from_physical(key)
	# У знаков вроде «,» движок знает только имя: Comma
	return String.chr(label) if label > KEY_SPACE and label < KEY_ASCIITILDE else OS.get_keycode_string(label).replace("Kp ", "Num ")


## Почему клавишу нельзя дать этому действию. Пусто — можно.
func get_key_refusal(action: StringName, key: Key) -> String:
	if key in RESERVED_KEYS or OS.get_keycode_string(key).is_empty():
		return tr("SETTINGS_KEY_RESERVED") % get_key_name(key)
	for other: StringName in REBINDABLE:
		for event: InputEvent in InputMap.action_get_events(other):
			var key_event := event as InputEventKey
			if key_event != null and key_event.physical_keycode == key and (other != action or key != get_key(action)):
				return tr("SETTINGS_KEY_TAKEN") % [get_key_name(key), tr(REBINDABLE[other])]
	return ""


## Новая клавиша действия. Можно ли её дать, проверяет get_key_refusal.
func set_key(action: StringName, key: Key) -> void:
	_put_key(action, key)
	_update_key_labels()


func reset_keys() -> void:
	for action: StringName in REBINDABLE:
		_put_key(action, _default_keys[action])
	_update_key_labels()


## Переводит строку и подставляет клавиши игрока: OPEN_DOOR → «{interact} — открыть дверь» → «E — открыть дверь».
## {move} — все четыре клавиши шага. Уже переведённый текст проходит без изменений.
func fill_keys(text: String) -> String:
	return tr(text).format(_key_labels)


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


func _read_flag(file: ConfigFile, key: String, fallback: bool) -> bool:
	var value: Variant = file.get_value(SECTION, key, fallback)
	return value if value is bool else fallback
