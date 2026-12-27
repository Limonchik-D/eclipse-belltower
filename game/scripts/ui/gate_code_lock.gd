class_name GateCodeLock
extends CanvasLayer
## Окно кодового засова: три диска со знаками плит нефа. Мир за окном не останавливается.
## Клавиши шага: влево и вправо — выбрать диск, вперёд и назад — повернуть. Действие — повернуть засов, Esc или правая кнопка мыши — отойти. Всё то же мышью и левым стиком.

signal closed
## Диск dial (0–2) повернули на один знак: direction 1 — к следующему, -1 — к предыдущему.
signal dial_turned(dial: int, direction: int)
## Игрок повернул засов. Знаки слева направо, от 1 до 6.
signal code_tried(code: Array[int])

@export var text_idle: String = "Три диска. Три знака."
@export var text_jammed: String = "Засов заклинило."
@export var text_accepted: String = "Засов отошёл."
@export var open_duration: float = 0.18
## Сколько секунд окно держится после верного кода.
@export var accepted_duration: float = 0.7
## На сколько пикселей вздрагивает рамка, когда засов заклинило.
@export var jam_shake: float = 9.0

var is_open: bool = false

var _selected: int = 0
var _is_accepted: bool = false
var _tween: Tween
var _shake_tween: Tween

@onready var _root: Control = $Root
@onready var _panel: Control = %Panel
@onready var _panel_left: float = _panel.offset_left
@onready var _panel_right: float = _panel.offset_right
@onready var _status: Label = %Status
@onready var _turn_button: Button = %TurnButton
@onready var _keys: Label = $Root/Panel/Keys
## Текст с местами для клавиш, как он записан в сцене.
@onready var _keys_text: String = _keys.text
@onready var _dials: Array[GateDial] = [%Dial1, %Dial2, %Dial3]


func _ready() -> void:
	hide()
	set_process_input(false)
	_turn_button.pressed.connect(_try_code)
	for i: int in _dials.size():
		_dials[i].turned.connect(_on_dial_turned.bind(i))


## Раньше оболочки и игрока: Esc закрывает окно, а не ставит паузу, клавиши шага крутят диски.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game") or _is_right_click(event):
		close()
	elif event is InputEventMouse:
		return
	elif event.is_action_pressed("interact"):
		_try_code()
	# Стик шлёт событие на каждое своё движение: один наклон — один шаг
	elif Input.is_action_just_pressed_by_event("move_left", event):
		_select(_selected - 1)
	elif Input.is_action_just_pressed_by_event("move_right", event):
		_select(_selected + 1)
	elif Input.is_action_just_pressed_by_event("move_forward", event):
		_dials[_selected].turn(1)
	elif Input.is_action_just_pressed_by_event("move_back", event):
		_dials[_selected].turn(-1)
	get_viewport().set_input_as_handled()


func open() -> void:
	if is_open:
		return
	is_open = true
	_is_accepted = false
	_status.text = text_idle
	_keys.text = GameSettings.fill_keys(_keys_text)
	_select(_selected)
	show()
	set_process_input(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_root.modulate.a = 0.0
	_restart_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, open_duration)


## Мгновенно: окно закрывают и потому, что Звонарь рядом.
func close() -> void:
	if not is_open:
		return
	is_open = false
	if _tween != null:
		_tween.kill()
	hide()
	set_process_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	closed.emit()


func get_code() -> Array[int]:
	var code: Array[int] = []
	for dial: GateDial in _dials:
		code.append(dial.value + 1)
	return code


func show_jammed() -> void:
	_status.text = text_jammed
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	var from := 0.0
	for to: float in [1.0, -0.8, 0.5, -0.25, 0.0]:
		_shake_tween.tween_method(_shift_panel, from * jam_shake, to * jam_shake, 0.045)
		from = to


## Отступы от якорей, а не position: размер окна игры мог измениться.
func _shift_panel(shift: float) -> void:
	_panel.offset_left = _panel_left + shift
	_panel.offset_right = _panel_right + shift


func show_accepted() -> void:
	_is_accepted = true
	for dial: GateDial in _dials:
		dial.is_locked = true
	_status.text = text_accepted
	_restart_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, 0.05)
	_tween.tween_interval(accepted_duration)
	_tween.tween_callback(close)


func _try_code() -> void:
	if not _is_accepted:
		code_tried.emit(get_code())


func _select(index: int) -> void:
	_selected = posmod(index, _dials.size())
	for i: int in _dials.size():
		_dials[i].is_selected = i == _selected


func _on_dial_turned(direction: int, index: int) -> void:
	_select(index)
	_status.text = text_idle
	dial_turned.emit(index, direction)


func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()


func _is_right_click(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT
