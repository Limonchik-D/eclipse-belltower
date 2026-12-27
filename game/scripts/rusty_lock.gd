class_name RustyLock
extends Node3D
## Ржавый замок на цепи. Голыми руками не поддаётся: нужен железный прут.
## Сбивается удержанием E: отсчёт ведёт игрок, замок отвечает скрежетом, дрожью и падением вместе с погнутым прутом.

signal broken
## Скрежет, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)
## Рывок цепи: по нему вздрагивает камера.
signal strained
## Игрок взялся за замок без прута.
signal tool_missing

@export var prompt: String = "{interact} — сбить замок"
@export var prompt_no_tool: String = "{interact} — осмотреть замок"
@export var hold_duration: float = 2.4
## Дальше этого по горизонтали рука до замка не дотянется: смотреть можно, сбивать нельзя.
@export var reach_distance: float = 1.6
## Запас к дальности, пока игрок уже держит E: камера дрожит и не должна срывать удержание.
@export var reach_slack: float = 0.15
## Слои, сквозь которые руку не просунуть. Решётка на слое 5 не мешает.
@export_flags_3d_physics var reach_blockers: int = 1
## За сколько секунд смолкает скрежет, если E отпустили.
@export var strain_fade: float = 0.08
## Замок дёргается в руке, градусы.
@export var rattle_angle_deg: float = 7.0
@export var fall_duration: float = 0.45
@export_group("Шум для врагов")
@export var strain_noise_radius: float = 7.5
@export var strain_noise_interval: float = 0.6

var is_broken: bool = false
## Прут у игрока. Смерть его не отнимает, сбитый замок — отнимает.
var has_prybar: bool = false

var _strain_left: float = 0.0
var _time: float = 0.0
var _strain_tween: Tween

@onready var _model: Node3D = $Model
## Середина проёма между разогнутыми прутьями.
@onready var _opening: CollisionShape3D = $InteractZone/Col
## Как замок лежит на полу.
@onready var _fallen_point: Marker3D = $FallenPoint
## Прут, заведённый в дужку. Виден, пока игрок держит E.
@onready var _prybar: Node3D = $Prybar
@onready var _prybar_straight: Node3D = $Prybar/Prybar
@onready var _prybar_bent: Node3D = $Prybar/PrybarBent
@onready var _prybar_fallen_point: Marker3D = $PrybarFallenPoint
@onready var _prybar_rest: Transform3D = _prybar.transform
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _break_sfx: AudioStreamPlayer3D = $BreakSfx
@onready var _strain_volume_db: float = _strain_sfx.volume_db


func _ready() -> void:
	set_physics_process(false)
	_prybar.hide()
	_prybar_bent.hide()


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_time += delta
	var rattle := sin(_time * 31.0) * deg_to_rad(rattle_angle_deg)
	_model.rotation.z = rattle
	_prybar.transform = _prybar_rest * Transform3D(Basis(Vector3.BACK, rattle))
	_strain_left -= delta
	if _strain_left <= 0.0:
		_strain()


func get_interact_prompt() -> String:
	if not _can_touch():
		return ""
	return prompt if has_prybar else prompt_no_tool


func can_hold() -> bool:
	return has_prybar and _can_touch()


## E без прута: замок не сбить, можно только понять, чего не хватает.
func inspect() -> void:
	if not has_prybar and _can_touch():
		tool_missing.emit()


func _can_touch() -> bool:
	if is_broken:
		return false
	if is_physics_processing():
		return _is_in_reach(reach_distance + reach_slack)
	return _is_in_reach(reach_distance) and _is_opening_in_sight()


func _is_in_reach(distance: float) -> bool:
	var offset := get_viewport().get_camera_3d().global_position - global_position
	return Vector2(offset.x, offset.z).length() <= distance


## Луч взгляда игрока стен не замечает, поэтому проём проверяется отдельно: сквозь откос замок не сбить.
func _is_opening_in_sight() -> bool:
	var eye := get_viewport().get_camera_3d().global_position
	var query := PhysicsRayQueryParameters3D.create(eye, _opening.global_position, reach_blockers)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func begin_hold() -> void:
	if _strain_tween != null:
		_strain_tween.kill()
	_strain_sfx.volume_db = _strain_volume_db
	_strain_sfx.play()
	_prybar.show()
	_strain()
	set_physics_process(true)


func cancel_hold() -> void:
	set_physics_process(false)
	_model.rotation.z = 0.0
	_prybar.hide()
	_strain_tween = create_tween()
	_strain_tween.tween_property(_strain_sfx, "volume_db", -60.0, strain_fade)
	_strain_tween.tween_callback(_strain_sfx.stop)


## Удержание доведено до конца.
func interact() -> void:
	if is_broken:
		return
	_break_sfx.play()
	drop()
	_drop_prybar()
	broken.emit()


## Замок открыт и лежит на полу. Без звука: так его находят, если Послушника уже нет.
func drop() -> void:
	is_broken = true
	set_physics_process(false)
	_strain_sfx.stop()
	var tween := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "transform", _fallen_point.transform * Transform3D(Basis.from_scale(_model.scale)), fall_duration)


## Прут погнулся о дужку и больше не нужен: падает рядом с цепью.
func _drop_prybar() -> void:
	has_prybar = false
	_prybar_straight.hide()
	_prybar_bent.show()
	_prybar.show()
	var tween := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_prybar, "transform", _prybar_fallen_point.transform, fall_duration)


func _strain() -> void:
	_strain_left = strain_noise_interval
	strained.emit()
	noise_made.emit(global_position, strain_noise_radius)
