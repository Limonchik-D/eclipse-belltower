class_name GateDial
extends Control
## Один диск засова: выбранный знак в середине, соседние видны сверху и снизу.

## Диск повернули на один знак: 1 — к следующему, -1 — к предыдущему.
signal turned(direction: int)

## Римская цифра над диском: какой луч он ждёт.
@export var numeral: String = "I"
@export var signs: Array[Texture2D] = []
@export var turn_duration: float = 0.14

## Номер знака от 0.
var value: int = 0
## Код принят: диск больше не крутится.
var is_locked: bool = false
var is_selected: bool = false:
	set(selected):
		is_selected = selected
		_window.theme_type_variation = &"DialSelected" if selected else &"Dial"
		_numeral.modulate = Color.WHITE if selected else Color(0.6, 0.6, 0.6)

var _tween: Tween

@onready var _numeral: Label = %Numeral
@onready var _window: Panel = %Window
@onready var _strip: Control = %Strip
@onready var _icons: Array[TextureRect] = [%Previous, %Current, %Next]
@onready var _strip_rest: float = _strip.position.y


func _ready() -> void:
	_numeral.text = numeral
	(%UpButton as BaseButton).pressed.connect(turn.bind(1))
	(%DownButton as BaseButton).pressed.connect(turn.bind(-1))
	_window.gui_input.connect(_on_window_input)
	_show_signs()


func turn(direction: int) -> void:
	if is_locked:
		return
	value = posmod(value + direction, signs.size())
	_show_signs()
	if _tween != null:
		_tween.kill()
	# Лента уже показывает новые знаки, поэтому въезжает с той стороны, откуда они пришли
	_strip.position.y = _strip_rest + direction * _icons[1].size.y
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_strip, "position:y", _strip_rest, turn_duration)
	turned.emit(direction)


func _show_signs() -> void:
	for i: int in 3:
		_icons[i].texture = signs[posmod(value + i - 1, signs.size())]


func _on_window_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_DOWN]:
		turn(1)
	elif click.button_index == MOUSE_BUTTON_WHEEL_UP:
		turn(-1)
