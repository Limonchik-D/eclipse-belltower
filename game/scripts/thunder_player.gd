class_name ThunderPlayer
extends AudioStreamPlayer
## Раскат грома с задержкой после вспышки.

@export var min_delay: float = 0.35
@export var max_delay: float = 1.1

var _tween: Tween


func play_after_flash() -> void:
	cancel()
	# Начатый раскат на паузе доигрывает, а новый её пережидает
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_tween.tween_interval(randf_range(min_delay, max_delay))
	_tween.tween_callback(play)


## Отменить ещё не прозвучавший раскат.
func cancel() -> void:
	if _tween != null:
		_tween.kill()
