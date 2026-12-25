class_name IntermittentSfx
extends AudioStreamPlayer
## Звук, который повторяется через случайные промежутки: капли воды, далёкий колокол. Отсчёт останавливают set_process(false) и пауза, начатый звук на паузе доигрывает.

@export var min_interval: float = 3.5
@export var max_interval: float = 8.2
@export var min_volume_db: float = -18.0
@export var max_volume_db: float = -11.0
@export var min_pitch: float = 0.82
@export var max_pitch: float = 1.24

var _time_left: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_time_left = min_interval


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	_time_left = _rng.randf_range(min_interval, max_interval)
	pitch_scale = _rng.randf_range(min_pitch, max_pitch)
	volume_db = _rng.randf_range(min_volume_db, max_volume_db)
	play()


## Следующий раз — не раньше чем через столько секунд.
func postpone(seconds: float) -> void:
	_time_left = maxf(_time_left, seconds)
