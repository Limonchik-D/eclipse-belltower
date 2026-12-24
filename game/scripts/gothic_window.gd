extends Node3D
## Окно вспыхивает белым во время молнии. Масверк на это время чернеет: против света виден его силуэт.

## Вспышка слабее этого порога не зажигает стекло.
const LIT_THRESHOLD: float = 0.18

@export var flash_material: Material
@export var panes: Array[MeshInstance3D] = []
@export_group("Масверк против света")
@export var silhouette_material: Material
@export var tracery: Array[MeshInstance3D] = []

var _is_lit: bool = false
var _dark_materials: Dictionary[MeshInstance3D, Material] = {}


func _ready() -> void:
	for mesh: MeshInstance3D in panes + tracery:
		_dark_materials[mesh] = mesh.material_override


func set_lightning_intensity(intensity: float) -> void:
	var lit := intensity > LIT_THRESHOLD
	if lit == _is_lit:
		return
	_is_lit = lit
	for pane: MeshInstance3D in panes:
		pane.material_override = flash_material if lit else _dark_materials[pane]
	for bars: MeshInstance3D in tracery:
		bars.material_override = silhouette_material if lit else _dark_materials[bars]
