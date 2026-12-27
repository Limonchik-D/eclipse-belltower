class_name Engraving
extends Node3D
## Гравюра на стене: по E показывает свою карточку. Картинка и подпись — на узле Card.

## Игрок начал или закончил рассматривать: на это время акт останавливает его шаг.
signal reading_changed(is_reading: bool)

@export var prompt: String = "{interact} — осмотреть гравюру"
## Мелкий текст: с закрытым фонарём его не прочесть. Открыт ли фонарь, сообщает акт через is_lit.
@export var needs_light: bool = false
@export var prompt_dark: String = "Открой фонарь, чтобы прочесть"

## Заголовок улики в «Записях паломника», если на самой карточке заголовка нет.
@export var journal_title: String = ""

var is_lit: bool = true

@onready var card: EngravingCard = $Card


func _ready() -> void:
	card.closed.connect(reading_changed.emit.bind(false))


func get_interact_prompt() -> String:
	return prompt if _is_readable() else prompt_dark


func interact() -> void:
	if not _is_readable():
		return
	reading_changed.emit(true)
	card.open()


func _is_readable() -> bool:
	return is_lit or not needs_light
