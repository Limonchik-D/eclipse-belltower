class_name RustyLock
extends Node3D
## Ржавый замок на цепи. Сбивается удержанием E: отсчёт ведёт игрок, замок отвечает скрежетом, дрожью и падением.

signal broken
## Скрежет, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)
## Рывок цепи: по нему вздрагивает камера.
signal strained

@export var prompt: String = "E — сбить замок"
@export var hold_duration: float = 2.4
## За сколько секунд смолкает скрежет, если E отпустили.
@export var strain_fade: float = 0.08
## Замок дёргается в руке, градусы.
@export var rattle_angle_deg: float = 7.0
@export var fall_duration: float = 0.45
@export_group("Шум для врагов")
@export var strain_noise_radius: float = 7.5
@export var strain_noise_interval: float = 0.6

var is_broken: bool = false

var _strain_left: float = 0.0
var _time: float = 0.0
var _strain_tween: Tween

@onready var _model: Node3D = $Model
## Как замок лежит на полу.
@onready var _fallen_point: Marker3D = $FallenPoint
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _break_sfx: AudioStreamPlayer3D = $BreakSfx
@onready var _strain_volume_db: float = _strain_sfx.volume_db


func _ready() -> void:
	set_physics_process(false)


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_time += delta
	_model.rotation.z = sin(_time * 31.0) * deg_to_rad(rattle_angle_deg)
	_strain_left -= delta
	if _strain_left <= 0.0:
		_strain()


func get_interact_prompt() -> String:
	return "" if is_broken else prompt


func can_hold() -> bool:
	return not is_broken


func begin_hold() -> void:
	if _strain_tween != null:
		_strain_tween.kill()
	_strain_sfx.volume_db = _strain_volume_db
	_strain_sfx.play()
	_strain()
	set_physics_process(true)


func cancel_hold() -> void:
	set_physics_process(false)
	_model.rotation.z = 0.0
	_strain_tween = create_tween()
	_strain_tween.tween_property(_strain_sfx, "volume_db", -60.0, strain_fade)
	_strain_tween.tween_callback(_strain_sfx.stop)


## Удержание доведено до конца.
func interact() -> void:
	if is_broken:
		return
	_break_sfx.play()
	drop()
	broken.emit()


## Замок открыт и лежит на полу. Без звука: так его находят, если Послушника уже нет.
func drop() -> void:
	is_broken = true
	set_physics_process(false)
	_strain_sfx.stop()
	var tween := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "transform", _fallen_point.transform * Transform3D(Basis.from_scale(_model.scale)), fall_duration)


func _strain() -> void:
	_strain_left = strain_noise_interval
	strained.emit()
	noise_made.emit(global_position, strain_noise_radius)
