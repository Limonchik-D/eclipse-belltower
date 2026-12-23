class_name GothicMenuButton
extends Button
## Пункт меню. У активного пункта по бокам проявляются и раздвигаются орнаменты-указатели.
## Активный пункт всегда один: мышь при наведении забирает фокус у клавиатуры и геймпада.

@export var reveal_duration: float = 0.12
## Просвет между текстом и указателями, пока они прижаты к тексту.
@export var pointer_gap: float = 10.0
## На сколько пикселей указатели расходятся от текста.
@export_range(0.0, 20.0) var slide_distance: float = 6.0

## 0 — указателей нет, 1 — видны и раздвинуты.
var reveal: float = 0.0

var _tween: Tween

@onready var _pointer_left: Control = $PointerLeft
@onready var _pointer_right: Control = $PointerRight
@onready var _underline: Control = $Underline


func _ready() -> void:
	focus_entered.connect(_reveal_to.bind(1.0))
	focus_exited.connect(_reveal_to.bind(0.0))
	mouse_entered.connect(grab_focus)
	resized.connect(_update_pointers)
	_update_pointers()


func _reveal_to(target: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_reveal, reveal, target, reveal_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_reveal(value: float) -> void:
	reveal = value
	_update_pointers()


func _update_pointers() -> void:
	# Без custom_minimum_size наименьшая ширина кнопки — это ширина текста вместе с полями стиля
	var offset := get_minimum_size().x * 0.5 + pointer_gap + slide_distance * reveal
	_pointer_left.position.x = size.x * 0.5 - offset - _pointer_left.size.x
	_pointer_right.position.x = size.x * 0.5 + offset
	for ornament: Control in [_pointer_left, _pointer_right, _underline]:
		ornament.modulate.a = reveal
