class_name SettingsPanel
extends Control
## Настройки: общая панель для паузы и главного меню. Действуют сразу, на диск пишутся при закрытии.

signal closed

## Строка под клавишами, пока сказать нечего.
@export var keys_note: String = "SETTINGS_KEYS_NOTE"
@export var keys_waiting: String = "SETTINGS_KEYS_WAITING"

## Кнопка, которая ждёт клавишу.
var _waiting: KeyBindButton

@onready var _mouse_slider: HSlider = %MouseSlider
@onready var _stick_slider: HSlider = %StickSlider
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _render_slider: HSlider = %RenderSlider
@onready var _ink_slider: HSlider = %InkSlider
@onready var _mouse_value: Label = %MouseValue
@onready var _stick_value: Label = %StickValue
@onready var _volume_value: Label = %VolumeValue
@onready var _render_value: Label = %RenderValue
@onready var _ink_value: Label = %InkValue
@onready var _keys_message: Label = %KeysMessage
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_mouse_slider.value_changed.connect(_on_mouse_changed)
	_stick_slider.value_changed.connect(_on_stick_changed)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_render_slider.value_changed.connect(_on_render_changed)
	_ink_slider.value_changed.connect(_on_ink_changed)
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


func _notification(what: int) -> void:
	# Игру закрыли крестиком, не выходя из настроек
	if what == NOTIFICATION_WM_CLOSE_REQUEST and visible:
		GameSettings.save_settings()


func open() -> void:
	_mouse_slider.set_value_no_signal(GameSettings.mouse_look)
	_stick_slider.set_value_no_signal(GameSettings.stick_look)
	_volume_slider.set_value_no_signal(GameSettings.master_volume)
	_render_slider.set_value_no_signal(GameSettings.render_scale)
	_ink_slider.set_value_no_signal(GameSettings.ink_density)
	_update_labels()
	_keys_message.text = keys_note
	show()
	_mouse_slider.grab_focus()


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


func _on_mouse_changed(value: float) -> void:
	GameSettings.mouse_look = value
	_update_labels()


func _on_stick_changed(value: float) -> void:
	GameSettings.stick_look = value
	_update_labels()


func _on_volume_changed(value: float) -> void:
	GameSettings.master_volume = value
	_update_labels()


func _on_render_changed(value: float) -> void:
	GameSettings.render_scale = value
	_update_labels()


func _on_ink_changed(value: float) -> void:
	GameSettings.ink_density = value
	_update_labels()


func _update_labels() -> void:
	_mouse_value.text = _percent(GameSettings.mouse_look)
	_stick_value.text = _percent(GameSettings.stick_look)
	_volume_value.text = _percent(GameSettings.master_volume)
	_render_value.text = _percent(GameSettings.render_scale)
	_ink_value.text = _percent(GameSettings.ink_density)


func _percent(value: float) -> String:
	return "%d %%" % roundi(value * 100.0)
