class_name LightningController
extends Node
## Единая гроза на всю игру. Сам ничего не освещает: свет, окна, шейдер и гром подписаны на сигналы.

## Удар молнии, один раз за вспышку. На него подписаны гром и враги.
signal flashed
## Яркость вспышки от 0 до 1, каждый кадр, пока она идёт.
signal intensity_changed(intensity: float)

@export var min_interval: float = 8.0
@export var max_interval: float = 15.0
@export_group("Вспышка")
## Слабый лидер ползёт вниз, свет на миг проседает, потом главный удар: он держится целиком и неровно гаснет в тучах.
@export var leader_sec: float = 0.05
@export_range(0.0, 1.0) var leader_level: float = 0.35
@export var dip_sec: float = 0.04
@export_range(0.0, 1.0) var dip_level: float = 0.1
@export var strike_sec: float = 0.14
@export var fade_sec: float = 0.35
## Отсвет после удара: до какой яркости он падает и до какой ещё раз поднимается.
@export var afterglow_levels: Vector2 = Vector2(0.3, 0.5)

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
		_set_intensity(0.0)
	_tween = create_tween()
	_tween.tween_method(_set_intensity, 0.0, leader_level, leader_sec)
	_tween.tween_method(_set_intensity, leader_level, dip_level, dip_sec)
	_tween.tween_callback(_set_intensity.bind(1.0))
	# Удар: здесь гремит гром и враг видит игрока, ровно на самом ярком кадре
	_tween.tween_callback(flashed.emit)
	_tween.tween_interval(strike_sec)
	_tween.tween_method(_set_intensity, 1.0, afterglow_levels.x, fade_sec * 0.3)
	_tween.tween_method(_set_intensity, afterglow_levels.x, afterglow_levels.y, fade_sec * 0.15)
	_tween.tween_method(_set_intensity, afterglow_levels.y, 0.0, fade_sec * 0.55)


func _schedule_next() -> void:
	_time_left = _rng.randf_range(min_interval, max_interval)


func _set_intensity(value: float) -> void:
	intensity_changed.emit(value)
