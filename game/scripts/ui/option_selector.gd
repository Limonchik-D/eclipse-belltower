class_name OptionSelector
extends Button
## Настройка с выбором из списка: «‹ Оконный ›». Влево и вправо листают клавиши, стик и крестовина, мышь — щелчком по своей половине кнопки.
## Enter и A берут следующее значение. Список идёт по кругу.

signal option_selected(index: int)

## Ключи перевода или готовый текст.
## Начальное значение — именно PackedStringArray(): с литералом [] экспорт Godot 4.8 выбрасывает из .pck всё, что задано на экземплярах, и список в .exe пуст.
@export var options: PackedStringArray = PackedStringArray():
	set(value):
		options = value
		_show_option()

var selected: int = 0:
	set(value):
		selected = value
		_show_option()


func _ready() -> void:
	mouse_entered.connect(grab_focus)


func _gui_input(event: InputEvent) -> void:
	var step := 0
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			step = -1 if click.position.x < size.x * 0.5 else 1
	elif _is_pushed(event, &"ui_left"):
		step = -1
	elif _is_pushed(event, &"ui_right") or _is_pushed(event, &"ui_accept"):
		step = 1
	if step != 0:
		accept_event()
		selected = posmod(selected + step, options.size())
		option_selected.emit(selected)


## Стик шлёт событие на каждое движение, а считается только сам толчок.
func _is_pushed(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return event.is_action(action) and Input.is_action_just_pressed(action)
	return event.is_action_pressed(action)


func _show_option() -> void:
	text = options[selected] if selected < options.size() else ""
