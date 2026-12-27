class_name MangaPostProcess
extends MeshInstance3D
## Полноэкранная манга-постобработка. Цветом кадра управляет только ChapterManager.
## Настройки туши, контуров и бумаги — в материале mat_manga_post.tres.

## Алый канал крови. Акты I–III и начало Акта IV — строго 0.0.
var red_accent_intensity: float = 0.0:
	set(value):
		red_accent_intensity = clampf(value, 0.0, 1.0)
		_push(&"red_accent_intensity", red_accent_intensity)

## Оттенок рассвета. Только финал Акта V.
var dawn_tint_intensity: float = 0.0:
	set(value):
		dawn_tint_intensity = clampf(value, 0.0, 1.0)
		_push(&"dawn_tint_intensity", dawn_tint_intensity)

## Бледный янтарь рассвета: красит только небо, и только там, где его полосу нарисовал storm_sky.
var dawn_amber_intensity: float = 0.0:
	set(value):
		dawn_amber_intensity = clampf(value, 0.0, 1.0)
		_push(&"dawn_amber_intensity", dawn_amber_intensity)

## Яркость текущей вспышки молнии.
var lightning_flash: float = 0.0:
	set(value):
		lightning_flash = clampf(value, 0.0, 1.0)
		_push(&"lightning_flash", lightning_flash)

## Тьма Затмения, от -1 до 1: удар Погребального колокола сгущает её к краям кадра, выбитый клин ослабляет.
var dread: float = 0.0:
	set(value):
		dread = clampf(value, -1.0, 1.0)
		_push(&"dread", dread)


func _ready() -> void:
	# Материал общий и переживает перезагрузку сцены, поэтому сбрасываем его явно.
	ChapterManager.accents_changed.connect(_on_accents_changed)
	_on_accents_changed(ChapterManager.red_accent_intensity, ChapterManager.dawn_tint_intensity, ChapterManager.dawn_amber_intensity)
	set_lightning_flash(0.0)
	dread = 0.0


func set_lightning_flash(intensity: float) -> void:
	lightning_flash = intensity


func _on_accents_changed(red_accent: float, dawn_tint: float, dawn_amber: float) -> void:
	red_accent_intensity = red_accent
	dawn_tint_intensity = dawn_tint
	dawn_amber_intensity = dawn_amber


func _push(parameter: StringName, value: float) -> void:
	var shader_material := material_override as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter(parameter, value)
