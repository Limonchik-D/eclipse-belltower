class_name RainVolume
extends GPUParticles3D
## Косой дождь вокруг камеры: капли рождаются над ней и гаснут о настил под кровлей звонницы (узел RainShelter).
## Ниже min_height башня закрыта камнем: дождя там нет.

@export var min_height: float = 19.0
## На сколько выше глаз рождаются капли.
@export var height_above: float = 9.0


func _process(_delta: float) -> void:
	var eyes := get_viewport().get_camera_3d().global_position
	var is_outside := eyes.y >= min_height
	visible = is_outside
	emitting = is_outside
	if is_outside:
		global_position = eyes + Vector3.UP * height_above
