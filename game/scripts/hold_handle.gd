class_name HoldHandle
extends Area3D
## Место, за которое игрок берётся удержанием E: клин, стопор, спуск с крыши. Сам ничего не двигает:
## сообщает, что происходит, а деталь ведёт хозяин.

signal gripped
## Пока E удерживают, каждый физический кадр. 0 — только взялся, 1 — дело сделано.
signal strained(ratio: float)
## E отпустили раньше времени.
signal released
signal finished

@export var prompt: String = "{interact} — "
## Подсказка, пока браться нельзя. Пустая строка — подсказки нет.
@export var prompt_blocked: String = ""
@export var hold_duration: float = 1.0

## Дело сделано: подсказки больше нет.
var is_done: bool = false
## Сейчас мешает что-то ещё. Меняет хозяин.
var is_blocked: bool = false

var _hold_time: float = 0.0


func _ready() -> void:
	set_physics_process(false)


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_hold_time += delta
	strained.emit(clampf(_hold_time / hold_duration, 0.0, 1.0))


func get_interact_prompt() -> String:
	if is_done:
		return ""
	return prompt_blocked if is_blocked else prompt


func can_hold() -> bool:
	return not is_done and not is_blocked


func begin_hold() -> void:
	_hold_time = 0.0
	set_physics_process(true)
	gripped.emit()


func cancel_hold() -> void:
	set_physics_process(false)
	released.emit()


## Удержание доведено до конца.
func interact() -> void:
	set_physics_process(false)
	if can_hold():
		finished.emit()
