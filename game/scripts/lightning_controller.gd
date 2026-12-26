class_name LightningController
extends Node
## Единая гроза на всю игру. Сам ничего не освещает: свет, окна, шейдер и гром подписаны на сигналы.

## Удар молнии, один раз за вспышку. На него подписаны гром и враги.
signal flashed
## Яркость вспышки от 0 до 1, каждый кадр, пока она идёт.
signal intensity_changed(intensity: float)

@export var min_interval: float = 8.0
@export var max_interval: float = 15.0

## Сцена просит темноты: сама молния не бьёт, отсчёт стоит. strike() работает и тогда.
var is_held: bool = false

var _time_left: float = 0.0
var _tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_schedule_next()


func _process(delta: float) -> void:
	if is_held:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		strike()


## Ударить сейчас. Отсчёт до следующей молнии начинается заново.
func strike() -> void:
	_schedule_next()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_intensity, 0.0, 1.0, 0.05)
	_tween.tween_callback(flashed.emit)
	_tween.tween_method(_set_intensity, 1.0, 0.25, 0.09)
	_tween.tween_method(_set_intensity, 0.25, 0.95, 0.06)
	_tween.tween_method(_set_intensity, 0.95, 0.0, 0.55)


func _schedule_next() -> void:
	_time_left = _rng.randf_range(min_interval, max_interval)


func _set_intensity(value: float) -> void:
	intensity_changed.emit(value)
