class_name CarvedSign
extends Node3D
## Резной знак, который можно только узнать: под прицелом видно его имя. Имена — те же, что на штурвалах Розы.

@export var prompt: String = "SIGN_NAMED_ECLIPSE"
## Заголовок улики в «Записях паломника». Пустой — знак туда не попадает.
@export var journal_title: String = ""


func get_interact_prompt() -> String:
	return prompt


func interact() -> void:
	pass
