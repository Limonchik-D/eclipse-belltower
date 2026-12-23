class_name PauseMenu
extends Control

signal resume_requested
signal restart_requested
signal main_menu_requested
signal quit_requested

@onready var _panel: Control = $CenterBox
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: SettingsPanel = $SettingsPanel


func _ready() -> void:
	_resume_button.pressed.connect(resume_requested.emit)
	_settings_button.pressed.connect(_open_settings)
	(%RestartButton as Button).pressed.connect(restart_requested.emit)
	(%MainMenuButton as Button).pressed.connect(main_menu_requested.emit)
	(%QuitButton as Button).pressed.connect(quit_requested.emit)
	_settings.closed.connect(_on_settings_closed)


func _input(event: InputEvent) -> void:
	if visible and not _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func open() -> void:
	show()
	_panel.show()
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
