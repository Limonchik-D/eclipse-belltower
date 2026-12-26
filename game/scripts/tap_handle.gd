class_name TapHandle
extends Area3D
## Место, по которому бьют одним нажатием E. Что будет и какая подсказка, решает хозяин.

signal struck

## Меняет хозяин. Пустая строка — подсказки нет, и E здесь не работает.
@export var prompt: String = ""


func get_interact_prompt() -> String:
	return prompt


func interact() -> void:
	if not prompt.is_empty():
		struck.emit()
