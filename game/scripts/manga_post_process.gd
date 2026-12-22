class_name MangaPostProcess
extends MeshInstance3D
## Полноэкранная манга-постобработка. Единственная точка управления цветом кадра.
## Настройки туши, контуров и бумаги — в материале mat_manga_post.tres.

## Алый канал крови. Акты I–III и начало Акта IV — строго 0.0.
@export_range(0.0, 1.0) var red_accent_intensity: float = 0.0:
	set(value):
		red_accent_intensity = clampf(value, 0.0, 1.0)
		_push(&"red_accent_intensity", red_accent_intensity)

## Оттенок рассвета. Только финал Акта V.
@export_range(0.0, 1.0) var dawn_tint_intensity: float = 0.0:
	set(value):
		dawn_tint_intensity = clampf(value, 0.0, 1.0)
		_push(&"dawn_tint_intensity", dawn_tint_intensity)

## Яркость текущей вспышки молнии.
var lightning_flash: float = 0.0:
	set(value):
		lightning_flash = clampf(value, 0.0, 1.0)
		_push(&"lightning_flash", lightning_flash)


func _ready() -> void:
	# Материал общий и переживает перезагрузку сцены, поэтому сбрасываем его явно.
	_push(&"red_accent_intensity", red_accent_intensity)
	_push(&"dawn_tint_intensity", dawn_tint_intensity)
	_push(&"lightning_flash", lightning_flash)


func _push(parameter: StringName, value: float) -> void:
	var shader_material := material_override as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter(parameter, value)
