class_name SettingsPanel
extends Control
## Настройки: общая панель для паузы и главного меню. Действуют сразу, на диск пишутся при закрытии.

signal closed

## Строка под клавишами, пока сказать нечего.
@export var keys_note: String = "SETTINGS_KEYS_NOTE"
@export var keys_waiting: String = "SETTINGS_KEYS_WAITING"
## Мысль для примера субтитров.
@export var sample_thought: String = "CRYPT_THOUGHT_DARK"

## Кнопка, которая ждёт клавишу.
var _waiting: KeyBindButton
var _tab: int = 0
## Что стоит за строками списка «Разрешение». Ноль — родное.
var _resolutions: Array[Vector2i] = []

@onready var _tabs: Array[Node] = %Tabs.get_children()
@onready var _pages: Array[Node] = %Pages.get_children()
@onready var _window_option: OptionSelector = %WindowOption
@onready var _resolution_option: OptionSelector = %ResolutionOption
@onready var _vsync_option: OptionSelector = %VsyncOption
@onready var _invert_option: OptionSelector = %InvertOption
@onready var _sway_option: OptionSelector = %SwayOption
@onready var _subtitle_option: OptionSelector = %SubtitleOption
@onready var _subtitle_sample: Label = %SubtitleSample
@onready var _sample_font_size: int = _subtitle_sample.get_theme_font_size(&"font_size")
@onready var _keys_message: Label = %KeysMessage
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton
## Ползунки процентов: настройка из GameSettings → ползунок и подпись.
@onready var _sliders: Dictionary[StringName, HSlider] = {
	&"render_scale": %RenderSlider, &"ink_density": %InkSlider, &"brightness": %BrightnessSlider,
	&"master_volume": %VolumeSlider, &"sfx_volume": %SfxSlider, &"ambience_volume": %AmbienceSlider,
	&"mouse_look": %MouseSlider, &"stick_look": %StickSlider,
}
@onready var _values: Dictionary[StringName, Label] = {
	&"render_scale": %RenderValue, &"ink_density": %InkValue, &"brightness": %BrightnessValue,
	&"master_volume": %VolumeValue, &"sfx_volume": %SfxValue, &"ambience_volume": %AmbienceValue,
	&"mouse_look": %MouseValue, &"stick_look": %StickValue,
}


func _ready() -> void:
	for i: int in _tabs.size():
		(_tabs[i] as GothicTab).pressed.connect(show_tab.bind(i))
	for setting: StringName in _sliders:
		_sliders[setting].value_changed.connect(_on_slider_changed.bind(setting))
	_window_option.option_selected.connect(_on_window_selected)
	_resolution_option.option_selected.connect(_on_resolution_selected)
	_vsync_option.option_selected.connect(_on_vsync_selected)
	_invert_option.option_selected.connect(func(index: int) -> void: GameSettings.invert_y = index == 1)
	_sway_option.option_selected.connect(func(index: int) -> void: GameSettings.is_sway_reduced = index == 1)
	_subtitle_option.option_selected.connect(_on_subtitles_selected)
	for button: KeyBindButton in %Controls.find_children("*", "KeyBindButton"):
		button.pressed.connect(_wait_for_key.bind(button))
	for button: LanguageButton in %Languages.get_children():
		button.pressed.connect(_on_language_pressed)
	_reset_button.pressed.connect(_on_reset_pressed)
	_back_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _waiting != null:
		_catch_key(event)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	else:
		var side := _get_tab_side(event)
		if side != 0:
			get_viewport().set_input_as_handled()
			show_tab(posmod(_tab + side, _tabs.size()))


func _notification(what: int) -> void:
	# Игру закрыли крестиком, не выходя из настроек
	if what == NOTIFICATION_WM_CLOSE_REQUEST and visible:
		GameSettings.save_settings()


func open() -> void:
	for setting: StringName in _sliders:
		_sliders[setting].set_value_no_signal(GameSettings.get(setting))
		_update_value(setting)
	_window_option.selected = GameSettings.window_mode
	_vsync_option.selected = int(GameSettings.is_vsync_on)
	_invert_option.selected = int(GameSettings.invert_y)
	_sway_option.selected = int(GameSettings.is_sway_reduced)
	_subtitle_option.selected = int(GameSettings.large_subtitles)
	_list_resolutions()
	_update_sample()
	_keys_message.text = keys_note
	show()
	show_tab(0)


## Открыть вкладку. Фокус остаётся на ней: вниз — к её настройкам.
func show_tab(index: int) -> void:
	_stop_waiting(keys_note)
	_tab = index
	for i: int in _tabs.size():
		(_tabs[i] as GothicTab).is_active = i == index
		(_pages[i] as Control).visible = i == index
	(_tabs[index] as GothicTab).grab_focus()


func close() -> void:
	_stop_waiting(keys_note)
	GameSettings.save_settings()
	hide()
	closed.emit()


func _wait_for_key(button: KeyBindButton) -> void:
	_waiting = button
	button.is_waiting = true
	_keys_message.text = tr(keys_waiting) % tr(GameSettings.REBINDABLE[button.action])


## Пока кнопка ждёт, до меню не доходит ничего, кроме движения мыши. Занятая клавиша не принимается, и ожидание продолжается.
func _catch_key(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.is_pressed()):
		_stop_waiting(keys_note)
	elif key != null and key.pressed and not key.echo:
		var refusal := GameSettings.get_key_refusal(_waiting.action, key.physical_keycode)
		if refusal.is_empty():
			GameSettings.set_key(_waiting.action, key.physical_keycode)
			_stop_waiting(keys_note)
		else:
			_keys_message.text = refusal


func _stop_waiting(message: String) -> void:
	_keys_message.text = message
	if _waiting != null:
		_waiting.is_waiting = false
		_waiting = null


func _on_reset_pressed() -> void:
	GameSettings.reset_keys()
	_keys_message.text = keys_note


## Язык ставит сама кнопка. Сообщение о занятой клавише собрано на прежнем языке, его убираем.
func _on_language_pressed() -> void:
	_stop_waiting(keys_note)
	_list_resolutions()
	_update_sample()


## LB и RB, Page Up и Page Down листают вкладки.
func _get_tab_side(event: InputEvent) -> int:
	var pad := event as InputEventJoypadButton
	var key := event as InputEventKey
	if pad != null and pad.pressed:
		return int(pad.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(pad.button_index == JOY_BUTTON_LEFT_SHOULDER)
	if key != null and key.pressed and not key.echo:
		return int(key.keycode == KEY_PAGEDOWN) - int(key.keycode == KEY_PAGEUP)
	return 0


## Родное разрешение монитора и те готовые, что меньше него.
func _list_resolutions() -> void:
	var native := GameSettings.get_native_resolution()
	_resolutions = GameSettings.RESOLUTIONS.filter(func(item: Vector2i) -> bool: return native == Vector2i.ZERO or (item != native and item.x <= native.x and item.y <= native.y))
	var names := PackedStringArray()
	for item: Vector2i in _resolutions:
		names.append(_name_resolution(item))
	_resolutions.append(Vector2i.ZERO)
	names.append(tr("SETTINGS_NATIVE") % _name_resolution(native))
	_resolution_option.options = names
	# Сохранено разрешение больше нынешнего монитора — остаётся родное
	var index := _resolutions.find(GameSettings.resolution)
	_resolution_option.selected = index if index >= 0 else _resolutions.size() - 1


func _name_resolution(item: Vector2i) -> String:
	return "%d × %d" % [item.x, item.y]


func _on_window_selected(index: int) -> void:
	GameSettings.window_mode = index as GameSettings.WindowMode
	GameSettings.apply_window()


func _on_resolution_selected(index: int) -> void:
	GameSettings.resolution = _resolutions[index]
	GameSettings.apply_window()


func _on_vsync_selected(index: int) -> void:
	GameSettings.is_vsync_on = index == 1
	GameSettings.apply_vsync()


func _on_subtitles_selected(index: int) -> void:
	GameSettings.large_subtitles = index == 1
	_update_sample()


func _on_slider_changed(value: float, setting: StringName) -> void:
	GameSettings.set(setting, value)
	_update_value(setting)


func _update_value(setting: StringName) -> void:
	_values[setting].text = "%d %%" % roundi(GameSettings.get(setting) * 100.0)


## Пример субтитра — настоящая мысль героя, как её покажет HUD.
func _update_sample() -> void:
	_subtitle_sample.text = "◇  %s  ◇" % tr(sample_thought)
	_subtitle_sample.add_theme_font_size_override(&"font_size", roundi(_sample_font_size * GameSettings.get_subtitle_scale()))
