class_name StormSky
extends WorldEnvironment
## Грозовое небо Акта IV: во вспышку тучи светлеют, а шпиль и аркбутаны остаются на них чёрным силуэтом.

@onready var _material: ShaderMaterial = environment.sky.sky_material as ShaderMaterial


func set_lightning_intensity(intensity: float) -> void:
	_material.set_shader_parameter(&"lightning_flash", intensity)
