class_name IronSeal
extends StaticBody3D
## Железная печать. Срывается удержанием E: отсчёт ведёт игрок, печать отвечает звуком цепей и срывом.
## Сама не светится: её видно в свете фонаря, при вспышке молнии или контуром вблизи.

signal seal_broken(seal_index: int)
## Лязг натянутых цепей, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)

@export var seal_index: int = 0
@export var prompt_intact: String = "{interact} — сорвать печать"
## Сколько секунд держать E.
@export var hold_duration: float = 2.2
## За сколько секунд смолкают цепи, если E отпустили.
@export var strain_fade: float = 0.08
## Куда падают сорванные цепи: сдвиг вниз и сплющивание, чтобы груда легла на пол вокруг цоколя.
@export var fallen_chains_drop: float = -0.16
@export var fallen_chains_scale: Vector3 = Vector3(1.6, 0.2, 1.6)
@export_group("Шум для врагов")
## Как далеко слышно, как натягиваются цепи. Тише бега (14 м) и срыва печати (60 м).
@export var seal_strain_noise_radius: float = 7.5
## Раз в сколько секунд цепи лязгают, пока игрок держит E. Первый раз — сразу.
@export var seal_strain_noise_interval: float = 0.6
@export_group("")
@export var intact_rune_material: Material
@export var broken_rune_material: Material

var is_broken: bool = false
## «Тихий чекпоинт»: печать сорвана, и Звонарь успел успокоиться. Такая печать переживает смерть игрока.
var sealed_confirmed: bool = false
## Сколько секунд прошло спокойно после срыва. Отсчёт ведёт акт.
var calm_time: float = 0.0

var _chains_tween: Tween
var _strain_tween: Tween
var _strain_noise_left: float = 0.0

@onready var _chains: Node3D = $ChainsVisuals
@onready var _runes: Node3D = $ChainsVisuals/RuneVisuals
@onready var _snap_sfx: AudioStreamPlayer3D = $SnapSfx
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _shatter_particles: GPUParticles3D = $ShatterParticles
@onready var _strain_volume_db: float = _strain_sfx.volume_db
@onready var _chains_transform: Transform3D = _chains.transform


func _ready() -> void:
	set_physics_process(false)


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_strain_noise_left -= delta
	if _strain_noise_left <= 0.0:
		_make_strain_noise()


func get_interact_prompt() -> String:
	return "" if is_broken else prompt_intact


func can_hold() -> bool:
	return not is_broken


func begin_hold() -> void:
	if _strain_tween != null:
		_strain_tween.kill()
	_strain_sfx.volume_db = _strain_volume_db
	_strain_sfx.play()
	_make_strain_noise()
	set_physics_process(true)


func cancel_hold() -> void:
	set_physics_process(false)
	_strain_tween = create_tween()
	_strain_tween.tween_property(_strain_sfx, "volume_db", -60.0, strain_fade)
	_strain_tween.tween_callback(_strain_sfx.stop)


## Удержание доведено до конца.
func interact() -> void:
	if is_broken:
		return
	is_broken = true
	set_physics_process(false)
	_strain_sfx.stop()
	_snap_sfx.play()
	_shatter_particles.emitting = true
	MangaStyle.apply_material_recursive(_runes, broken_rune_material)

	# Цепи лопаются и вместе с диском печати падают на пол
	_chains_tween = create_tween().set_parallel()
	_chains_tween.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_chains_tween.tween_property(_chains, "position:y", fallen_chains_drop, 0.55)
	_chains_tween.tween_property(_chains, "scale", fallen_chains_scale, 0.45)
	seal_broken.emit(seal_index)


## Возрождение игрока: незакреплённая печать снова цела, закреплённая остаётся сорванной.
func reset_seal() -> void:
	calm_time = 0.0
	if sealed_confirmed:
		return
	if _chains_tween != null:
		_chains_tween.kill()
	is_broken = false
	set_physics_process(false)
	_strain_sfx.stop()
	MangaStyle.apply_material_recursive(_runes, intact_rune_material)
	_chains.transform = _chains_transform
	_shatter_particles.emitting = false


func _make_strain_noise() -> void:
	_strain_noise_left = seal_strain_noise_interval
	noise_made.emit(global_position, seal_strain_noise_radius)
