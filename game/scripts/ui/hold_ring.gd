@tool
class_name HoldRing
extends Control
## Тонкое кольцо вокруг прицела: сколько ещё держать E.

@export var radius: float = 17.0
@export var line_width: float = 3.0
@export_range(0.0, 1.0) var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	# Чёрная подложка: белая дуга должна читаться и на белых цепях
	draw_arc(center, radius, 0.0, TAU, 48, Color.BLACK, line_width + 6.0, true)
	if progress > 0.0:
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color.WHITE, line_width, true)
