class_name CreditsContent
extends Resource
## Все тексты после финала Акта V: ключи из translations.csv, а лицензии и подпись — как есть, на всех языках одни.
## Правятся в инспекторе: assets/ui/credits_content.tres.

@export_group("Финальный текст")
## Ключ. В переводе абзацы разделяет пустая строка.
@export_multiline var final_text: String = ""
@export_group("Титры")
@export var title: String = ""
@export var subtitle: String = ""
@export var sections: Array[CreditsSection] = []
@export_group("Заметка автора")
@export var note_heading: String = ""
@export_multiline var note: String = ""
@export var signature: String = ""
@export_group("После титров")
@export var last_word: String = ""
