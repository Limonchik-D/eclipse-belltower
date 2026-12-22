class_name ThunderPlayer
extends AudioStreamPlayer
## Раскат грома с задержкой после вспышки.

@export var thunder_streams: Array[AudioStream] = []
@export var min_delay: float = 0.35
@export var max_delay: float = 1.1

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func play_after_flash() -> void:
	var tween := create_tween()
	tween.tween_interval(_rng.randf_range(min_delay, max_delay))
	tween.tween_callback(_play_random)


func _play_random() -> void:
	if thunder_streams.is_empty():
		return
	stream = thunder_streams[_rng.randi_range(0, thunder_streams.size() - 1)]
	pitch_scale = _rng.randf_range(0.88, 1.08)
	volume_db = _rng.randf_range(-7.5, -3.5)
	play()
