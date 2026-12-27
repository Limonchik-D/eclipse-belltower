class_name ThunderPlayer
extends AudioStreamPlayer
## Раскат грома с задержкой после вспышки. В затишье ложного чуда начатый раскат уходит вместе с бурей.

@export var min_delay: float = 0.35
@export var max_delay: float = 1.1
## Насколько тише гром, когда буря стихла совсем.
@export var hush_db: float = -24.0

## Задержка только для ближайшей вспышки. Меньше нуля — случайная.
var next_delay: float = -1.0

var _tween: Tween

@onready var _base_db: float = volume_db


func play_after_flash() -> void:
	cancel()
	# Начатый раскат на паузе доигрывает, а новый её пережидает
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_tween.tween_interval(next_delay if next_delay >= 0.0 else randf_range(min_delay, max_delay))
	next_delay = -1.0
	_tween.tween_callback(play)


func set_hush(amount: float) -> void:
	volume_db = _base_db + hush_db * amount


## Отменить ещё не прозвучавший раскат.
func cancel() -> void:
	if _tween != null:
		_tween.kill()
