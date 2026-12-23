class_name TutorialHint
extends Node
## Одноразовая обучающая подсказка. Гаснет, когда игрок сделал то, о чём она говорит,
## и не появляется, если он сделал это раньше сам.

@export var text: String = ""
## Сколько секунд ждать, прежде чем подсказать.
@export var delay: float = 0.0
## Сколько секунд держать на экране. 0 — до действия.
@export var duration: float = 0.0

var is_finished: bool = false

var _hud: GameHud
var _tween: Tween


func begin(hud: GameHud) -> void:
	if is_finished or _hud != null:
		return
	_hud = hud
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_callback(_hud.show_hint.bind(text))
	if duration > 0.0:
		_tween.tween_interval(duration)
		_tween.tween_callback(finish)


func finish() -> void:
	if is_finished:
		return
	is_finished = true
	if _hud != null:
		_tween.kill()
		_hud.hide_hint(text)
