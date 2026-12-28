class_name JournalOverlay
extends CanvasLayer
## «Записи паломника»: слева улики, которые игрок уже прочитал, справа его заметки углём. Мир за книжкой не останавливается.
## Записи и заметки живут, пока идёт акт: смерть их не стирает, новый акт начинает с чистых листов.

signal closed

const LINE_BREAK: int = 10

@export var entry_scene: PackedScene
## Больше знаков на страницу заметок не ложится.
@export var notes_max_length: int = 1000
@export var open_duration: float = 0.18
## Скорость прокрутки записей на W/S и левом стике, пикселей в секунду.
@export var scroll_speed: float = 480.0
## Звонарь захлопнул книжку посреди слова: столько секунд недопечатанные «а» и «у» не откроют фонарь и ничего не нажмут.
@export var typing_guard_sec: float = 0.5
## Из чьих знаков складываются заметки: кириллица и латиница, китайский, японский. Вместо остального система подставила бы цветные эмодзи.
@export var notes_fonts: Array[FontFile] = []
@export var rustle_sound: StringName = &"JournalRustle"

var is_open: bool = false

## Заголовок и текст каждой записи, в порядке нахождения.
var _records: Dictionary[String, String] = {}
## Запись, которой игрок в книжке ещё не видел: с неё откроется страница.
var _new_entry: Control
var _notes_text: String = ""
var _tween: Tween
var _guard_tween: Tween

@onready var _root: Control = $Root
@onready var _scroll: ScrollContainer = %Scroll
@onready var _entries: VBoxContainer = %Entries
@onready var _empty_label: Label = %EmptyLabel
@onready var _notes: TextEdit = %Notes
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	hide()
	set_process(false)
	_close_button.pressed.connect(close)
	_notes.text_changed.connect(_on_notes_changed)


## Раньше оболочки и поля заметок: Esc не ставит паузу, Tab ничего не делает (Shift+Tab — оверлей Steam), а буквы поле получает само.
func _input(event: InputEvent) -> void:
	if not is_open:
		if _is_guarding() and (event.is_action("toggle_lantern") or event.is_action("interact") or _is_click(event, MOUSE_BUTTON_LEFT)):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause_game") or _is_click(event, MOUSE_BUTTON_RIGHT) or (event.is_action_pressed("journal") and not _is_typed(event)):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_action_pressed("ui_text_newline") and not _notes.has_focus():
		get_viewport().set_input_as_handled()
		_notes.grab_focus()


func _process(delta: float) -> void:
	if not _notes.has_focus():
		_scroll.scroll_vertical += roundi(Input.get_axis("move_forward", "move_back") * scroll_speed * delta)


## Вписать улику. Повторное чтение ничего не добавляет.
func record(title: String, text: String) -> void:
	if _records.has(title):
		return
	_records[title] = text
	var entry := entry_scene.instantiate() as JournalEntry
	_entries.add_child(entry)
	entry.fill(title, text)
	_empty_label.hide()
	if _new_entry == null:
		_new_entry = entry


## Есть улика, которой игрок в книжке ещё не видел.
func has_new_entry() -> bool:
	return _new_entry != null


## Чистые листы для нового акта.
func clear() -> void:
	close()
	_records.clear()
	for entry: Node in _entries.get_children():
		entry.queue_free()
	_new_entry = null
	_empty_label.show()
	_notes_text = ""
	_notes.text = ""
	# Иначе Ctrl+Z вернул бы заметки прошлого акта
	_notes.clear_undo_history()


func open() -> void:
	if is_open:
		return
	is_open = true
	show()
	set_process(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play(rustle_sound)
	_root.modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, open_duration)
	_scroll_to_new_entry()


## Мгновенно: книжку закрывают и потому, что Звонарь рядом. Заметки остаются в поле.
func close() -> void:
	if not is_open:
		return
	is_open = false
	hide()
	set_process(false)
	_notes.release_focus()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	AudioManager.play(rustle_sound)
	closed.emit()


## Книжку захлопнул Звонарь. Если игрок печатал, его пальцы ещё на буквах.
func close_by_threat() -> void:
	var was_typing := is_open and _notes.has_focus()
	close()
	if was_typing:
		_guard_tween = create_tween()
		_guard_tween.tween_interval(typing_guard_sec)


func _is_guarding() -> bool:
	return _guard_tween != null and _guard_tween.is_running()


## Новая запись видна сразу, без неё страница остаётся там, где её оставили.
func _scroll_to_new_entry() -> void:
	if _new_entry == null:
		return
	var entry := _new_entry
	_new_entry = null
	# Контейнер раскладывает записи к следующему кадру
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(entry):
		_scroll.scroll_vertical = int(entry.position.y)


## Лишнее просто не ложится на страницу.
func _on_notes_changed() -> void:
	var is_clean := _notes.text.length() <= notes_max_length
	for i: int in mini(_notes.text.length(), notes_max_length):
		var code := _notes.text.unicode_at(i)
		is_clean = is_clean and (code == LINE_BREAK or notes_fonts.any(func(font: FontFile) -> bool: return font.has_char(code)))
	if is_clean:
		_notes_text = _notes.text
		return
	var line := _notes.get_caret_line()
	var column := _notes.get_caret_column() - (_notes.text.length() - _notes_text.length())
	_notes.text = _notes_text
	_notes.clear_undo_history()
	_notes.set_caret_line(line)
	_notes.set_caret_column(maxi(column, 0))


## Буква J в заметках — это буква.
func _is_typed(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and _notes.has_focus()


func _is_click(event: InputEvent, button: MouseButton) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == button
