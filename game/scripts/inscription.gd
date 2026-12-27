class_name Inscription
extends Node3D
## Надпись на камне. Видна в луче фонаря, E повторяет её строкой на экране. Что ответить в темноте, решает акт.

signal touched(line: String)

@export var prompt: String = "{interact} — прочесть надпись"
@export_multiline var line: String = ""
## Заголовок улики в «Записях паломника».
@export var journal_title: String = ""


func get_interact_prompt() -> String:
	return prompt


func interact() -> void:
	touched.emit(line)
