class_name LanguageButton
extends Button
## Один язык в настройках. Название написано на самом этом языке и не переводится. Нажали — игра сразу говорит на нём.

## Колонка из assets/localization/translations.csv.
@export var code: String = "ru"


func _ready() -> void:
	pressed.connect(_choose)
	mouse_entered.connect(grab_focus)
	GameSettings.language_changed.connect(_show_chosen)
	_show_chosen()


func _choose() -> void:
	GameSettings.language = code


func _show_chosen() -> void:
	set_pressed_no_signal(GameSettings.language == code)
