class_name ChapelPuzzle
extends Node3D
## «Венец Капелл»: три достойные капеллы, рычаги в порядке лет. Верная тройка снимает засов Башни, неверная срывает цепи.
## Рычаги стоят в капеллах, здесь только порядок.

signal lever_gripped
## Рычаг встал. count — сколько их уже опущено.
signal lever_pulled(count: int)
signal series_failed
signal solved
signal noise_made(world_position: Vector3, radius: float)

@export var levers: Array[ChapelLever] = []
## Номера капелл: IV — 1365 год, III — 1374, II — 1378.
@export var correct_order: Array[int] = [4, 3, 2]
@export_group("Время, с")
## Тишина между третьим рычагом и ответом механизма.
@export var resolve_delay: float = 0.8
## За сколько сорванные рычаги взлетают вверх.
@export var spring_back_duration: float = 0.4
## Сколько после срыва цепи ещё ходят и рычаги не поддаются.
@export var rearm_delay: float = 2.5
@export_group("Шум для врагов")
## Срыв трёх цепей. Слышен от последнего рычага: там стоит игрок.
@export var lever_reset_noise_radius: float = 28.0

## Решение переживает смерть игрока, незаконченная тройка — нет.
var chapels_solved: bool = false

var _series: Array[ChapelLever] = []
var _tween: Tween


func _ready() -> void:
	for lever: ChapelLever in levers:
		lever.gripped.connect(lever_gripped.emit)
		lever.pulled.connect(_on_lever_pulled)
		lever.noise_made.connect(noise_made.emit)


## Возрождение игрока.
func reset_unfinished() -> void:
	if chapels_solved:
		return
	if _tween != null:
		_tween.kill()
	_series.clear()
	for lever: ChapelLever in levers:
		lever.reset_lever()
	_set_blocked(false)


func _on_lever_pulled(lever: ChapelLever) -> void:
	_series.append(lever)
	lever_pulled.emit(_series.size())
	if _series.size() < correct_order.size():
		return
	_set_blocked(true)
	var order: Array[int] = []
	for pulled: ChapelLever in _series:
		order.append(pulled.chapel)
	chapels_solved = order == correct_order
	_tween = create_tween()
	_tween.tween_interval(resolve_delay)
	if chapels_solved:
		_tween.tween_callback(solved.emit)
		return
	_tween.tween_callback(_fail)
	_tween.tween_interval(rearm_delay)
	_tween.tween_callback(_set_blocked.bind(false))


func _fail() -> void:
	var noise_point := _series[-1].get_noise_point()
	for lever: ChapelLever in _series:
		lever.spring_back(spring_back_duration)
	_series.clear()
	AudioManager.play(&"ChapelLeversReset")
	noise_made.emit(noise_point, lever_reset_noise_radius)
	series_failed.emit()


func _set_blocked(is_blocked: bool) -> void:
	for lever: ChapelLever in levers:
		lever.is_blocked = is_blocked
