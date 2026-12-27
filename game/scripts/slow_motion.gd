class_name SlowMotion
extends Node
## Замедление на пике сцены: время проваливается и плавно возвращается. Длительности — в настоящих секундах.
## Скорость времени общая для всей игры, поэтому на паузе, при выгрузке акта и при отмене она сразу становится обычной.

@export_range(0.05, 1.0) var slowest: float = 0.35
@export var ease_in_sec: float = 0.1
@export var hold_sec: float = 0.6
@export var ease_out_sec: float = 0.25

var _tween: Tween


func play() -> void:
	cancel()
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_property(Engine, "time_scale", slowest, ease_in_sec).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(hold_sec)
	_tween.tween_property(Engine, "time_scale", 1.0, ease_out_sec).set_trans(Tween.TRANS_SINE)


func cancel() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
		Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		cancel()
