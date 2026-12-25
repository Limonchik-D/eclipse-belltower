class_name PanicFlashOverlay
extends CanvasLayer
## Кадр-вспышка паники: чёрно-белая гравюра на весь экран поверх игры. Врывается и обрывается без затухания.
## Игру не останавливает. На паузе прячется и ждёт, выход в главное меню обрывает её вместе со сценой.

signal finished

## Сколько секунд кадр на экране. Паника — 0.25–0.4, дольше только кадры памяти в пробуждении.
@export_range(0.25, 1.5, 0.01) var duration: float = 0.35
## Какую часть этого времени гравюра показана негативом.
@export_range(0.0, 1.0) var negative_part: float = 0.2
## До какого масштаба кадр успевает надвинуться.
@export_range(1.0, 1.3) var end_scale: float = 1.05
## Удар под кадром: имя события в AudioManager.tscn.
@export var accent: StringName = &"FlashPulse"

var is_flashing: bool = false

var _tween: Tween

@onready var _frame: TextureRect = $Frame
@onready var _material: ShaderMaterial = _frame.material


func _ready() -> void:
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()
	elif what == NOTIFICATION_UNPAUSED:
		visible = is_flashing


## Показать кадр. Новая вспышка сменяет прежнюю.
func flash(texture: Texture2D, event: StringName = accent) -> void:
	cancel()
	is_flashing = true
	_frame.texture = texture
	_frame.pivot_offset = _frame.size * 0.5
	_frame.scale = Vector2.ONE
	_material.set_shader_parameter(&"negative", 1.0)
	show()
	AudioManager.play(event)
	_tween = create_tween()
	_tween.tween_property(_frame, "scale", Vector2.ONE * end_scale, duration)
	_tween.parallel().tween_callback(_material.set_shader_parameter.bind(&"negative", 0.0)).set_delay(duration * negative_part)
	_tween.tween_callback(_finish)


## Убрать кадр сразу, без сигнала.
func cancel() -> void:
	if _tween != null:
		_tween.kill()
	is_flashing = false
	hide()


func _finish() -> void:
	cancel()
	finished.emit()
