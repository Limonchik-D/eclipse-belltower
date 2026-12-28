class_name GothicTab
extends Button
## Вкладка настроек. Открытую держат орнаменты-указатели по бокам, черта снизу показывает фокус клавиатуры, геймпада или мыши.

@export var reveal_duration: float = 0.12
## Просвет между текстом и указателями.
@export var pointer_gap: float = 14.0
@export var idle_color: Color = Color(0.68, 0.68, 0.68)

var is_active: bool = false:
	set(value):
		is_active = value
		add_theme_color_override(&"font_color", Color.WHITE if is_active else idle_color)
		_fade_to(_pointers, 1.0 if is_active else 0.0)

@onready var _pointers: Control = $Pointers
@onready var _pointer_left: Control = $Pointers/Left
@onready var _pointer_right: Control = $Pointers/Right
@onready var _underline: Control = $Underline


func _ready() -> void:
	focus_entered.connect(func() -> void: _fade_to(_underline, 1.0))
	focus_exited.connect(func() -> void: _fade_to(_underline, 0.0))
	mouse_entered.connect(grab_focus)
	draw.connect(_place_pointers)


## Ширина надписи своя в каждом языке, поэтому указатели встают заново при каждой перерисовке кнопки.
func _place_pointers() -> void:
	var text_width := get_theme_font(&"font").get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")).x
	var offset := text_width * 0.5 + pointer_gap
	_pointer_left.position.x = size.x * 0.5 - offset - _pointer_left.size.x
	_pointer_right.position.x = size.x * 0.5 + offset


func _fade_to(ornament: Control, alpha: float) -> void:
	create_tween().tween_property(ornament, "modulate:a", alpha, reveal_duration)
