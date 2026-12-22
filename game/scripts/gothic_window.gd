extends Node3D
## Окно вспыхивает белым во время молнии.

## Вспышка слабее этого порога не зажигает стекло.
const LIT_THRESHOLD: float = 0.18

@export var flash_material: Material

var _is_lit: bool = false

@onready var _panes: Array[MeshInstance3D] = [$WindowPaneMain, $WindowPaneArch]
@onready var _dark_material: Material = _panes[0].material_override


func set_lightning_intensity(intensity: float) -> void:
	var lit := intensity > LIT_THRESHOLD
	if lit == _is_lit:
		return
	_is_lit = lit
	for pane: MeshInstance3D in _panes:
		pane.material_override = flash_material if lit else _dark_material
