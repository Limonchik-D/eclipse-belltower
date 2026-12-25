class_name PauseMenu
extends Control
## Пауза. Выход в главное меню переспрашивает: сохраняется только вход в акт, сделанное внутри него пропадёт.

signal resume_requested
signal main_menu_requested
signal quit_requested

@onready var _panel: Control = $CenterBox
@onready var _items: Control = $CenterBox/Panel/Margin/VBox
@onready var _confirm: Control = $CenterBox/Panel/Margin/Confirm
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _stay_button: Button = %StayButton
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: SettingsPanel = $SettingsPanel


func _ready() -> void:
	_resume_button.pressed.connect(resume_requested.emit)
	_settings_button.pressed.connect(_open_settings)
	_main_menu_button.pressed.connect(_ask_to_leave)
	_stay_button.pressed.connect(_stay)
	(%LeaveButton as Button).pressed.connect(main_menu_requested.emit)
	(%QuitButton as Button).pressed.connect(quit_requested.emit)
	_settings.closed.connect(_on_settings_closed)


func _input(event: InputEvent) -> void:
	if visible and not _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm.visible:
			_stay()
		else:
			resume_requested.emit()


func open() -> void:
	show()
	_panel.show()
	_confirm.hide()
	_items.show()
	_resume_button.grab_focus()


func close() -> void:
	if _settings.visible:
		_settings.close()
	hide()


func _open_settings() -> void:
	_panel.hide()
	_settings.open()


func _on_settings_closed() -> void:
	_panel.show()
	_settings_button.grab_focus()


func _ask_to_leave() -> void:
	_items.hide()
	_confirm.show()
	_stay_button.grab_focus()


func _stay() -> void:
	_confirm.hide()
	_items.show()
	_main_menu_button.grab_focus()
