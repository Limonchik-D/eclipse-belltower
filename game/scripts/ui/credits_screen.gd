class_name CreditsScreen
extends Control
## Всё, что идёт после рассвета: финальный текст, титры, тишина и последнее слово. Тексты — в CreditsContent.

signal finished

enum Phase { NONE, FINAL_TEXT, ROLL, LAST_WORD }

@export var content: CreditsContent
@export var entry_scene: PackedScene
@export_group("Финальный текст")
@export var text_delay: float = 1.2
@export var paragraph_fade_sec: float = 1.8
## От начала одного абзаца до начала следующего.
@export var paragraph_pause: float = 4.2
@export var text_hold_sec: float = 5.5
@export var text_out_sec: float = 2.2
## Дыхание с рассвета слышно ещё один-два выдоха, затем стихает: к титрам его уже нет.
@export var breath_event: StringName = &"CalmBreath"
@export var breath_text_sec: float = 7.0
@export var breath_out_sec: float = 1.5
@export_group("Титры")
@export var theme_event: StringName = &"CreditsTheme"
## Рассветный ветер переходит в тему титров за столько секунд.
@export var theme_in_sec: float = 4.0
## Пикселей в секунду при высоте экрана 720.
@export var roll_speed: float = 58.0
@export var hurry_factor: float = 3.0
## Заметка автора останавливается посреди экрана и ждёт, с.
@export var note_hold_sec: float = 9.0
@export var roll_out_sec: float = 1.6
@export var skip_out_sec: float = 0.5
@export var hint_delay: float = 3.0
@export var hint_fade_sec: float = 0.8
@export_group("Последнее слово")
@export var silence_fade_sec: float = 1.2
## Полная тишина на чёрном экране.
@export var silence_sec: float = 1.8
@export var word_in_sec: float = 0.9
@export var word_hold_sec: float = 3.5
@export var word_out_sec: float = 1.4

var phase: Phase = Phase.NONE

var _note_left: float = 0.0

@onready var _final_text: Control = $FinalText
@onready var _paragraphs: Array[Node] = $FinalText/Box.get_children()
@onready var _roll: Control = $Roll
@onready var _content: VBoxContainer = $Roll/Content
@onready var _sections: VBoxContainer = %Sections
@onready var _note: Control = %Note
@onready var _hint: Label = $Hint
@onready var _last_word: Label = $LastWord


func _ready() -> void:
	hide()
	set_process(false)
	GameSettings.language_changed.connect(_split_final_text)
	_split_final_text()
	%Title.text = content.title
	%Subtitle.text = content.subtitle
	for section: CreditsSection in content.sections:
		var entry := entry_scene.instantiate() as CreditsEntry
		_sections.add_child(entry)
		entry.fill(section)
	%NoteHeading.text = content.note_heading
	%NoteText.text = content.note
	%Signature.text = content.signature
	_last_word.text = content.last_word


func _input(event: InputEvent) -> void:
	if phase == Phase.ROLL and event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_end_roll(skip_out_sec)


## Прокрутка. Заметка автора доходит до середины экрана и остаётся, чтобы её успели прочесть.
func _process(delta: float) -> void:
	var step := delta * (hurry_factor if _is_hurried() else 1.0)
	var rest := size.y * 0.5 - _note.position.y - _note.size.y * 0.5
	if _content.position.y > rest:
		_content.position.y = maxf(rest, _content.position.y - roll_speed * step)
		return
	_note_left -= step
	if _note_left <= 0.0:
		_end_roll(roll_out_sec)


## Остальные подписи движок переводит сам, а этот текст поделён на три. Английское название не повторяется под английским же.
func _split_final_text() -> void:
	var texts := tr(content.final_text).split("\n\n")
	for i: int in _paragraphs.size():
		(_paragraphs[i] as Label).text = texts[i] if i < texts.size() else ""
	%Subtitle.visible = tr(content.title) != content.subtitle


func play() -> void:
	show()
	_roll.hide()
	_hint.modulate.a = 0.0
	_last_word.modulate.a = 0.0
	phase = Phase.FINAL_TEXT
	# Герой мог дойти с закрытым фонарём, а титры глушить нечему
	AudioManager.set_lantern_open(true)
	create_tween().tween_callback(AudioManager.fade_out.bind(breath_event, breath_out_sec)).set_delay(breath_text_sec)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i: int in _paragraphs.size():
		_paragraphs[i].modulate.a = 0.0
		tween.tween_property(_paragraphs[i], "modulate:a", 1.0, paragraph_fade_sec).set_delay(text_delay + paragraph_pause * i)
	tween.chain().tween_interval(text_hold_sec)
	tween.chain().tween_property(_final_text, "modulate:a", 0.0, text_out_sec)
	tween.chain().tween_callback(_start_roll)


func _start_roll() -> void:
	phase = Phase.ROLL
	_roll.show()
	_note_left = note_hold_sec
	_content.position.y = size.y
	AudioManager.play_ambience(theme_event, theme_in_sec)
	set_process(true)
	create_tween().tween_property(_hint, "modulate:a", 1.0, hint_fade_sec).set_delay(hint_delay)


func _is_hurried() -> bool:
	return Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


## Титры гаснут, звук уходит в полную тишину, и остаётся одно слово.
func _end_roll(seconds: float) -> void:
	phase = Phase.LAST_WORD
	set_process(false)
	_hint.hide()
	AudioManager.fall_silent(silence_fade_sec)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_roll, "modulate:a", 0.0, seconds)
	tween.tween_interval(maxf(silence_fade_sec - seconds, 0.0) + silence_sec)
	tween.tween_property(_last_word, "modulate:a", 1.0, word_in_sec)
	tween.tween_interval(word_hold_sec)
	tween.tween_property(_last_word, "modulate:a", 0.0, word_out_sec)
	tween.tween_callback(finished.emit)
