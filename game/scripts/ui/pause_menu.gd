class_name PauseMenu
extends Control
## Пауза. Оба выхода, в главное меню и из игры, переспрашивают: сохраняется только вход в акт, сделанное внутри него пропадёт.

signal resume_requested
signal main_menu_requested
signal quit_requested

## Пункт, который открыл вопрос «Уйти?». От него зависят подпись кнопки, сам выход и куда вернётся фокус.
var _asked_by: Button

@onready var _panel: Control = $CenterBox
@onready var _items: Control = $CenterBox/Panel/Margin/VBox
@onready var _confirm: Control = $CenterBox/Panel/Margin/Confirm
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _quit_button: Button = %QuitButton
@onready var _leave_button: Button = %LeaveButton
@onready var _stay_button: Button = %StayButton
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: SettingsPanel = $SettingsPanel


func _ready() -> void:
	_resume_button.pressed.connect(resume_requested.emit)
	_settings_button.pressed.connect(_settings.open)
	_main_menu_button.pressed.connect(_ask_to_leave.bind(_main_menu_button))
	_quit_button.pressed.connect(_ask_to_leave.bind(_quit_button))
	_stay_button.pressed.connect(_stay)
	_leave_button.pressed.connect(_leave)
	_settings.closed.connect(_settings_button.grab_focus)
	# Под настройками самой паузы не видно, как бы их ни открыли
	_settings.visibility_changed.connect(_on_settings_visibility_changed)


func _input(event: InputEvent) -> void:
	if visible and not _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm.visible:
			_stay()
		else:
			resume_requested.emit()


func open() -> void:
	show()
	_confirm.hide()
	_items.show()
	_resume_button.grab_focus()


func close() -> void:
	if _settings.visible:
		_settings.close()
	hide()


func _on_settings_visibility_changed() -> void:
	_panel.visible = not _settings.visible


func _ask_to_leave(asked_by: Button) -> void:
	_asked_by = asked_by
	_leave_button.text = asked_by.text
	_items.hide()
	_confirm.show()
	_stay_button.grab_focus()


func _stay() -> void:
	_confirm.hide()
	_items.show()
	_asked_by.grab_focus()


func _leave() -> void:
	if _asked_by == _quit_button:
		quit_requested.emit()
	else:
		main_menu_requested.emit()
