class_name EngravingCard
extends CanvasLayer
## Карточка-гравюра: вертикальная ч/б иллюстрация в готической рамке и подпись. Одна сцена для всех записок и фресок игры.
## Картинку и подпись задаёт предмет, рядом с которым карточка стоит в сцене. Закрывается на E, Esc или левую кнопку мыши.

signal closed

@export var texture: Texture2D:
	set(value):
		texture = value
		if is_node_ready():
			_show_picture()
## Одна-две строки, не больше 20–25 слов.
@export_multiline var caption: String = "":
	set(value):
		caption = value
		if is_node_ready():
			_caption_label.text = value
## Готический заголовок на нижнем крае картинки. Пустой — плашки нет.
@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_show_title()
## Кегль заголовка и ширина, в которую он обязан уместиться. Длинный заголовок уменьшается сам, но не мельче title_font_size_min.
@export var title_font_size: int = 24
@export var title_font_size_min: int = 16
@export var title_max_width: float = 360.0
@export var open_duration: float = 0.45
@export var close_duration: float = 0.25
## С какого масштаба карточка вырастает при открытии.
@export_range(0.5, 1.0) var open_scale: float = 0.94

var is_open: bool = false

var _tween: Tween

@onready var _root: Control = $Root
@onready var _card: Control = %Card
@onready var _picture: TextureRect = %Picture
@onready var _caption_label: Label = %Caption
@onready var _title_plate: Control = %TitlePlate
@onready var _title_label: Label = %Title


func _ready() -> void:
	GameSettings.language_changed.connect(_on_language_changed)
	_show_picture()
	_caption_label.text = caption
	_show_title()
	hide()
	set_process_input(false)


## Раньше оболочки: Esc закрывает карточку, а не ставит паузу, левая кнопка не щёлкает фонарём.
func _input(event: InputEvent) -> void:
	var is_click := event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if is_click or event.is_action_pressed("interact") or event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	if is_open:
		return
	is_open = true
	show()
	set_process_input(true)
	_card.pivot_offset = _card.size * 0.5
	_animate(1.0, 1.0, open_duration)


func close() -> void:
	if not is_open:
		return
	is_open = false
	set_process_input(false)
	_animate(0.0, open_scale, close_duration)
	_tween.tween_callback(hide)
	closed.emit()


## Подпись движок переводит сам, а картинку с надписью и кегль заголовка подбираем заново.
func _on_language_changed() -> void:
	_show_picture()
	_show_title()


func _show_picture() -> void:
	_picture.texture = GameSettings.get_localized_texture(texture)


func _show_title() -> void:
	_title_label.text = title
	_title_plate.visible = not title.is_empty()
	var font := _title_label.get_theme_font(&"font")
	var font_size := title_font_size
	while font_size > title_font_size_min and font.get_string_size(tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > title_max_width:
		font_size -= 1
	_title_label.add_theme_font_size_override(&"font_size", font_size)


func _animate(alpha: float, card_scale: float, duration: float) -> void:
	if _tween != null:
		_tween.kill()
	elif alpha > 0.0:
		_root.modulate.a = 0.0
		_card.scale = Vector2.ONE * open_scale
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_root, "modulate:a", alpha, duration)
	_tween.parallel().tween_property(_card, "scale", Vector2.ONE * card_scale, duration)
