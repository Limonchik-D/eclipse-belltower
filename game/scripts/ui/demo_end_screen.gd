class_name DemoEndScreen
extends Control
## Прощальный экран Steam Demo: что ждёт в полной версии, страница игры в Steam и выход в главное меню.

signal menu_requested

## Страница игры в Steam. Пока пусто — страницы ещё нет, и кнопка никуда не ведёт.
@export var steam_store_url: String = ""

@onready var _wishlist_button: Button = %WishlistButton


func _ready() -> void:
	hide()
	_wishlist_button.pressed.connect(_open_store)
	(%MainMenuButton as Button).pressed.connect(_leave)


func open() -> void:
	show()
	_wishlist_button.grab_focus()


func _open_store() -> void:
	if steam_store_url.is_empty():
		push_warning("DemoEndScreen: адрес страницы в Steam не задан")
		return
	OS.shell_open(steam_store_url)


## Второй щелчок во время затемнения ничего не сделает: экран уже уходит.
func _leave() -> void:
	menu_requested.emit()
