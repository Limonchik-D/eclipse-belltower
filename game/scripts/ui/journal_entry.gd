class_name JournalEntry
extends VBoxContainer
## Одна улика в «Записях паломника»: заголовок и её точный текст.

@onready var _title: Label = $Title
@onready var _text: Label = $Text


func fill(title: String, text: String) -> void:
	_title.text = title
	_text.text = text
