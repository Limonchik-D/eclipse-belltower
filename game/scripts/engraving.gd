class_name Engraving
extends Node3D
## Гравюра на стене: по E показывает свою карточку. Картинка и подпись — на узле Card.

## Игрок начал или закончил рассматривать: на это время акт останавливает его шаг.
signal reading_changed(is_reading: bool)

@export var prompt: String = "E — осмотреть гравюру"

@onready var card: EngravingCard = $Card


func _ready() -> void:
	card.closed.connect(reading_changed.emit.bind(false))


func get_interact_prompt() -> String:
	return prompt


func interact() -> void:
	reading_changed.emit(true)
	card.open()
