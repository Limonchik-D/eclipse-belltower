class_name LightningRig
extends Node3D
## Прожекторы молнии в сцене акта. Яркость на пике задаётся в light_energy самих ламп.
## В редакторе лампы скрыты: чтобы увидеть вспышку, достаточно включить их глазиком.

var _peak_energy: Dictionary[Light3D, float] = {}


func _ready() -> void:
	for child: Node in get_children():
		var light := child as Light3D
		if light != null:
			_peak_energy[light] = light.light_energy
	set_lightning_intensity(0.0)


func set_lightning_intensity(intensity: float) -> void:
	for light: Light3D in _peak_energy:
		light.visible = intensity > 0.001
		light.light_energy = _peak_energy[light] * intensity
