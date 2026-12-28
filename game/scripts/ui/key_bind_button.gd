class_name KeyBindButton
extends Button
## Клавиша одного действия в настройках. Нажали — ждёт новую, её ловит SettingsPanel.

@export var action: StringName
@export var text_waiting: String = "SETTINGS_KEY_PRESS"

var is_waiting: bool = false:
	set(value):
		is_waiting = value
		refresh()


func _ready() -> void:
	GameSettings.keys_changed.connect(refresh)
	mouse_entered.connect(grab_focus)
	refresh()


func refresh() -> void:
	text = text_waiting if is_waiting else GameSettings.get_key_name(GameSettings.get_key(action))
