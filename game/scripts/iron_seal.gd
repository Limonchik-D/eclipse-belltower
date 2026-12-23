class_name IronSeal
extends StaticBody3D
## Железная печать. Срывается удержанием E: отсчёт ведёт игрок, печать отвечает звуком цепей и срывом.
## Сама не светится: её видно в свете фонаря, при вспышке молнии или контуром вблизи.

signal seal_broken(seal_index: int)

@export var seal_index: int = 0
@export var prompt_intact: String = "E — сорвать печать"
## Сколько секунд держать E.
@export var hold_duration: float = 2.2
## За сколько секунд смолкают цепи, если E отпустили.
@export var strain_fade: float = 0.08
@export var intact_rune_material: Material
@export var broken_rune_material: Material

var is_broken: bool = false

var _chains_tween: Tween
var _strain_tween: Tween

@onready var _chains: Node3D = $ChainsVisuals
@onready var _runes: Node3D = $RuneVisuals
@onready var _snap_sfx: AudioStreamPlayer3D = $SnapSfx
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _shatter_particles: GPUParticles3D = $ShatterParticles
@onready var _strain_volume_db: float = _strain_sfx.volume_db
@onready var _chains_transform: Transform3D = _chains.transform


func get_interact_prompt() -> String:
	return "" if is_broken else prompt_intact


func can_hold() -> bool:
	return not is_broken


func begin_hold() -> void:
	if _strain_tween != null:
		_strain_tween.kill()
	_strain_sfx.volume_db = _strain_volume_db
	_strain_sfx.play()


func cancel_hold() -> void:
	_strain_tween = create_tween()
	_strain_tween.tween_property(_strain_sfx, "volume_db", -60.0, strain_fade)
	_strain_tween.tween_callback(_strain_sfx.stop)


## Удержание доведено до конца.
func interact() -> void:
	if is_broken:
		return
	is_broken = true
	_strain_sfx.stop()
	_snap_sfx.play()
	_shatter_particles.emitting = true
	MangaStyle.apply_material_recursive(_runes, broken_rune_material)

	# Цепи лопаются и падают на пол
	_chains_tween = create_tween().set_parallel()
	_chains_tween.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_chains_tween.tween_property(_chains, "position:y", -1.05, 0.55)
	_chains_tween.tween_property(_chains, "scale", Vector3(1.18, 0.22, 1.18), 0.45)
	seal_broken.emit(seal_index)


func reset_seal() -> void:
	if _chains_tween != null:
		_chains_tween.kill()
	is_broken = false
	_strain_sfx.stop()
	MangaStyle.apply_material_recursive(_runes, intact_rune_material)
	_chains.transform = _chains_transform
	_shatter_particles.emitting = false
