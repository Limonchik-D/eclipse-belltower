extends StaticBody3D

signal seal_broken(seal_index: int)

@export var seal_index: int = 0
@export var prompt_intact: String = "E — сорвать печать"

@onready var pedestal_root: Node3D = $PedestalVisuals
@onready var chains_root: Node3D = $ChainsVisuals
@onready var rune_root: Node3D = $RuneVisuals
@onready var rune_light: OmniLight3D = $RuneLight
@onready var snap_sfx: AudioStreamPlayer3D = $SnapSfx
@onready var shatter_particles: GPUParticles3D = $ShatterParticles

var is_broken: bool = false
var _mat_basalt: Material
var _mat_iron: Material
var _mat_emissive: Material
var _pulse_time: float = 0.0
var _base_light_energy: float = 0.30
var _chains_base_pos: Vector3 = Vector3.ZERO
var _chains_base_scale: Vector3 = Vector3.ONE
var _light_tween: Tween = null
var _chains_tween: Tween = null


func _ready() -> void:
	_mat_basalt = load("res://assets/shaders/mat_dark_basalt.tres")
	_mat_iron = load("res://assets/shaders/mat_iron.tres")
	_mat_emissive = load("res://assets/shaders/mat_emissive_white.tres")
	MangaStyle.apply_material_recursive(pedestal_root, _mat_basalt)
	MangaStyle.apply_material_recursive(chains_root, _mat_iron)
	MangaStyle.apply_material_recursive(rune_root, _mat_emissive)
	if chains_root != null:
		_chains_base_pos = chains_root.position
		_chains_base_scale = chains_root.scale
	if rune_light != null:
		_base_light_energy = rune_light.light_energy


func _process(delta: float) -> void:
	if is_broken:
		return
	_pulse_time += delta
	if rune_light != null:
		rune_light.light_energy = _base_light_energy + sin(_pulse_time * 2.4 + float(seal_index) * 1.7) * 0.08


func get_interact_prompt() -> String:
	return "" if is_broken else prompt_intact


func interact() -> void:
	if is_broken:
		return
	is_broken = true

	if snap_sfx != null and is_inside_tree():
		snap_sfx.pitch_scale = randf_range(0.94, 1.06)
		snap_sfx.play()

	if shatter_particles != null:
		shatter_particles.emitting = true

	# Extinguish the glowing white rune into dark lifeless iron
	MangaStyle.apply_material_recursive(rune_root, _mat_iron)
	if rune_light != null:
		if _light_tween != null and _light_tween.is_valid():
			_light_tween.kill()
		_light_tween = create_tween()
		_light_tween.tween_property(rune_light, "light_energy", 0.0, 0.25)
		_light_tween.tween_callback(func():
			if is_instance_valid(rune_light):
				rune_light.visible = false
		)

	# Snap and drop the heavy iron chains onto the floor
	if chains_root != null:
		if _chains_tween != null and _chains_tween.is_valid():
			_chains_tween.kill()
		_chains_tween = create_tween()
		_chains_tween.set_parallel(true)
		_chains_tween.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_chains_tween.tween_property(chains_root, "position:y", -1.05, 0.55)
		_chains_tween.tween_property(chains_root, "scale", Vector3(1.18, 0.22, 1.18), 0.45)

	emit_signal("seal_broken", seal_index)


func reset_seal() -> void:
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	if _chains_tween != null and _chains_tween.is_valid():
		_chains_tween.kill()
	is_broken = false
	if rune_root != null and _mat_emissive != null:
		MangaStyle.apply_material_recursive(rune_root, _mat_emissive)
	if rune_light != null:
		rune_light.visible = true
		rune_light.light_energy = _base_light_energy
	if chains_root != null:
		chains_root.position = _chains_base_pos
		chains_root.scale = _chains_base_scale
	if shatter_particles != null:
		shatter_particles.emitting = false
