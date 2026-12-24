class_name SettingsPanel
extends Control
## Настройки: общая панель для паузы и главного меню. Действуют сразу, на диск пишутся при закрытии.

signal closed

@onready var _mouse_slider: HSlider = %MouseSlider
@onready var _stick_slider: HSlider = %StickSlider
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _render_slider: HSlider = %RenderSlider
@onready var _mouse_value: Label = %MouseValue
@onready var _stick_value: Label = %StickValue
@onready var _volume_value: Label = %VolumeValue
@onready var _render_value: Label = %RenderValue
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_mouse_slider.value_changed.connect(_on_mouse_changed)
	_stick_slider.value_changed.connect(_on_stick_changed)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_render_slider.value_changed.connect(_on_render_changed)
	_back_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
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
	_update_labels()
	show()
	_mouse_slider.grab_focus()


func close() -> void:
	GameSettings.save_settings()
	hide()
	closed.emit()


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


func _update_labels() -> void:
	_mouse_value.text = _percent(GameSettings.mouse_look)
	_stick_value.text = _percent(GameSettings.stick_look)
	_volume_value.text = _percent(GameSettings.master_volume)
	_render_value.text = _percent(GameSettings.render_scale)


func _percent(value: float) -> String:
	return "%d %%" % roundi(value * 100.0)
