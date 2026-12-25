class_name RosePuzzle
extends Node3D
## «Свет Окна-Розы»: когда три штурвала стоят на верных знаках, каждая молния бьёт через Розу тремя лучами в три плиты нефа.
## Номера плит и порядок лучей — код засова на Вратах.

signal solved
## Скрежет любого из штурвалов.
signal noise_made(world_position: Vector3, radius: float)
## Лучи впервые показали все три плиты.
signal first_projection_finished

@export var wheels: Array[RoseWheel] = []
## Плиты по номерам знаков, от 1 до 6: Трилистник, Крест-решётка, Рассечённый круг, Двойной серп, Ромб-остриё, Звезда.
@export var slabs: Array[Node3D] = []
## Куда бьют лучи I, II и III. Это же — код засова.
@export var target_slabs: Array[int] = [3, 6, 1]
@export var beams: Array[MeshInstance3D] = []
## Откуда выходит каждый луч.
@export var beam_sources: Array[Marker3D] = []
@export_group("Время, с")
## Пауза между щелчком штурвалов и первой молнией.
@export var first_strike_delay: float = 3.0
## Лучи ждут, пока погаснет сама вспышка: на белом полу их не видно.
@export var beam_delay: float = 0.55
@export var beam_interval: float = 0.45
@export var beam_rise: float = 0.07
@export var beam_hold: float = 1.3
@export var beam_fade: float = 0.8
## Послесвечение плиты и сколько из него она гаснет.
@export var slab_glow_duration: float = 2.2
@export var slab_fade: float = 0.6

var is_solved: bool = false
var has_projected: bool = false

var _lightning: LightningController
var _tween: Tween

@onready var _resonance_sfx: AudioStreamPlayer3D = $ResonanceSfx


func _ready() -> void:
	for wheel: RoseWheel in wheels:
		wheel.turned.connect(_on_wheel_turned)
		wheel.noise_made.connect(noise_made.emit)
	for i: int in beams.size():
		_aim_beam(i)
		_set_beam(0.0, i)


func begin(lightning: LightningController) -> void:
	_lightning = lightning
	_lightning.flashed.connect(_on_lightning_flashed)


func _on_wheel_turned() -> void:
	if is_solved or not wheels.all(func(wheel: RoseWheel) -> bool: return wheel.is_aligned()):
		return
	is_solved = true
	for wheel: RoseWheel in wheels:
		wheel.lock()
	_resonance_sfx.play()
	solved.emit()
	var tween := create_tween()
	tween.tween_interval(first_strike_delay)
	tween.tween_callback(_strike_first)


## Обычная гроза могла успеть раньше: тогда лучи уже идут, и торопить молнию незачем.
func _strike_first() -> void:
	if _tween == null:
		_lightning.strike()


func _on_lightning_flashed() -> void:
	if is_solved:
		_project()


func _project() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	for i: int in beams.size():
		var slab := slabs[target_slabs[i] - 1]
		_set_beam(0.0, i)
		_set_glow(0.0, slab)
		var start := beam_delay + beam_interval * i
		_tween.tween_method(_set_beam.bind(i), 0.0, 1.0, beam_rise).set_delay(start)
		_tween.tween_callback(_set_glow.bind(1.0, slab)).set_delay(start)
		_tween.tween_method(_set_beam.bind(i), 1.0, 0.0, beam_fade).set_delay(start + beam_rise + beam_hold)
		_tween.tween_method(_set_glow.bind(slab), 1.0, 0.0, slab_fade).set_delay(start + slab_glow_duration - slab_fade)
	_tween.chain().tween_callback(_finish_projection)


func _finish_projection() -> void:
	if not has_projected:
		has_projected = true
		first_projection_finished.emit()


func _set_beam(strength: float, index: int) -> void:
	beams[index].visible = strength > 0.0
	beams[index].set_instance_shader_parameter(&"strength", strength)


func _set_glow(glow: float, slab: Node3D) -> void:
	for mesh: MeshInstance3D in slab.find_children("*", "MeshInstance3D", true, false):
		mesh.set_instance_shader_parameter(&"glow", glow)


## Луч — цилиндр высотой 1 м вдоль своей оси Y: растянуть его от окна до плиты.
func _aim_beam(index: int) -> void:
	var from := beam_sources[index].global_position
	var to := slabs[target_slabs[index] - 1].global_position
	var axis := from - to
	var side := axis.cross(Vector3.RIGHT).normalized()
	beams[index].global_transform = Transform3D(Basis(axis.normalized().cross(side), axis, side), (from + to) * 0.5)
