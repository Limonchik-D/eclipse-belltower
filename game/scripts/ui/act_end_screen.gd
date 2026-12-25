class_name ActEndScreen
extends Control
## Экран конца акта, за которым в игре пока ничего нет. Единственный выход — главное меню.

signal main_menu_requested

@onready var _main_menu_button: Button = %MainMenuButton


func _ready() -> void:
	_main_menu_button.pressed.connect(main_menu_requested.emit)


func open() -> void:
	show()
	_main_menu_button.grab_focus()
