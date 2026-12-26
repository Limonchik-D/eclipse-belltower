class_name StormSky
extends WorldEnvironment
## Грозовое небо Акта IV: во вспышку тучи светлеют, а шпиль и аркбутаны остаются на них чёрным силуэтом.

@onready var _material: ShaderMaterial = environment.sky.sky_material as ShaderMaterial


func set_lightning_intensity(intensity: float) -> void:
	_material.set_shader_parameter(&"lightning_flash", intensity)


## Разрыв туч: 0 — его нет, 1 — раскрыт. direction — от камеры к верху столба света.
func set_rent(amount: float, direction: Vector3) -> void:
	_material.set_shader_parameter(&"rent", amount)
	_material.set_shader_parameter(&"rent_direction", direction)
