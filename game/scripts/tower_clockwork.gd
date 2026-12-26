class_name TowerClockwork
extends Node3D
## Часовой привод откидного трапа на ярусе 2. Одна цепочка: противовес — цепь — барабан — вал — цепь — трап.
## На том же валу храповик со стопором и цевки, они крутят большое колесо, вторую и третью шестерни и ветряк.
## Клин выбит — трап проседает и повисает на храповике. Стопор сорван — трап падает, противовес взлетает.
## Все углы идут от одного числа, угла трапа: детали не могут разойтись.

## Лязг, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)
## Стопор дёрнули, пока шестерню держит клин.
signal jammed(line: String)
signal wedge_removed
signal trap_released
signal trap_landed

enum State { WEDGED, LATCHED, FALLING, LOWERED }

@export var jammed_line: String = "Стопор не идёт. Шестерню держит клин."
@export_group("Трап")
## Насколько трап проседает, когда клин выбит: храповик ловит его на следующем зубе.
@export var jerk_angle_deg: float = 5.0
@export var jerk_duration: float = 0.18
## Низ трапа ложится на настил. Печатает tools/build_act4_mechanism.py.
@export var lowered_angle_deg: float = 28.301
@export var fall_duration: float = 1.2
## Трап ударился о настил и подскочил.
@export var bounce_angle_deg: float = 1.6
@export var bounce_duration: float = 0.3
@export_group("Привод")
## Радиусы барабанов и блоков, м. Как в tools/build_act4_mechanism.py.
@export var drum_radius: float = 0.30
@export var sheave_radius: float = 0.17
## Цевки: сколько оборотов вала на оборот большого колеса.
@export var pinion_ratio: float = 5.0
## Зубья большого, второго и третьего колёс.
@export var teeth: Vector3i = Vector3i(44, 20, 14)
## На сколько стопор отходит от храповика.
@export var pawl_open_deg: float = 24.0
## На сколько клин выходит из цевок, прежде чем упадёт.
@export var wedge_pull: float = 0.30
@export var wedge_drop_duration: float = 0.45
@export_group("Шум для врагов")
@export var wedge_noise_radius: float = 14.0
@export var jam_noise_radius: float = 7.0
@export var trap_noise_radius: float = 50.0

var state: State = State.WEDGED

var _angle: float = 0.0
var _tween: Tween
var _trap_chain_length: float = 0.0
var _weight_chain_length: float = 0.0
var _weight_rest: Vector3
var _wedge_rest: Vector3
var _wedge_iron_rest: Vector3

@onready var _trap: Node3D = $Trap
@onready var _trap_eye: Marker3D = $Trap/ChainEye
@onready var _drop_zone: Area3D = $DropZone
@onready var _drop_barrier: CollisionShape3D = $DropBarrier/Col
@onready var _trap_foot: Marker3D = $TrapFoot
@onready var _drum_shaft: Node3D = $Model/DrumShaft
@onready var _great_wheel: Node3D = $Model/GreatWheel
@onready var _second_wheel: Node3D = $Model/SecondWheel
@onready var _third_wheel: Node3D = $Model/ThirdWheel
@onready var _fly: Node3D = $Model/Fly
@onready var _pawl: Node3D = $Model/Pawl
@onready var _wedge: Node3D = $Model/Wedge
@onready var _wedge_iron: Node3D = $Model/WedgeIron
@onready var _wedge_floor: Marker3D = $WedgeFloor
@onready var _counterweight: Node3D = $Counterweight
@onready var _trap_chain: ChainRun = $TrapChain
@onready var _weight_chain: ChainRun = $WeightChain
@onready var _trap_sheave: Node3D = $TrapSheave/Wheel
@onready var _weight_sheaves: Array[Node3D] = [$WeightSheaveA/Wheel, $WeightSheaveB/Wheel]
@onready var _wedge_handle: HoldHandle = $WedgeHandle
@onready var _pawl_handle: HoldHandle = $PawlHandle
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _wedge_sfx: AudioStreamPlayer3D = $WedgeSfx
@onready var _jam_sfx: AudioStreamPlayer3D = $JamSfx
@onready var _run_sfx: AudioStreamPlayer3D = $RunSfx
@onready var _land_sfx: AudioStreamPlayer3D = $LandSfx
@onready var _dust: GPUParticles3D = $TrapFoot/Dust


func _ready() -> void:
	_trap_chain_length = _trap_chain.curve.get_baked_length()
	_weight_chain_length = _weight_chain.curve.get_baked_length()
	_weight_rest = _counterweight.position
	_wedge_rest = _wedge.position
	_wedge_iron_rest = _wedge_iron.position
	_wedge_handle.gripped.connect(_strain_sfx.play)
	_wedge_handle.strained.connect(_pull_wedge)
	_wedge_handle.released.connect(_let_go.bind(_pull_wedge))
	_wedge_handle.finished.connect(_knock_wedge_out)
	_pawl_handle.gripped.connect(_strain_sfx.play)
	_pawl_handle.strained.connect(_pull_pawl)
	_pawl_handle.released.connect(_let_go.bind(_pull_pawl))
	_pawl_handle.finished.connect(_release_pawl)


## Под падающим трапом не должно быть никого.
func _physics_process(_delta: float) -> void:
	_pawl_handle.is_blocked = state == State.LATCHED and _drop_zone.has_overlapping_bodies()


func is_lowered() -> bool:
	return state == State.LOWERED


## Запуск сразу со звонницы: механизм уже отработал.
func lower_at_once() -> void:
	_wedge_handle.is_done = true
	_pawl_handle.is_done = true
	_drop_wedge(_wedge)
	_drop_wedge(_wedge_iron)
	_set_trap_angle(deg_to_rad(lowered_angle_deg))
	state = State.LOWERED
	trap_landed.emit()


## Возрождение игрока: сделанное остаётся. Если трап ещё падал, он уже лежит.
func settle() -> void:
	if state != State.FALLING:
		return
	_tween.kill()
	_set_trap_angle(deg_to_rad(lowered_angle_deg))
	_land()


func _pull_wedge(ratio: float) -> void:
	# Клин ходит в цевках рывками
	var travel := wedge_pull * (ratio + 0.06 * sin(ratio * 40.0) * (1.0 - ratio))
	_wedge.position = _wedge_rest + Vector3.LEFT * travel
	_wedge_iron.position = _wedge_iron_rest + Vector3.LEFT * travel


func _pull_pawl(ratio: float) -> void:
	# Пока стопор прижат клином, рукоять поддаётся чуть-чуть
	var give := 1.0 if state == State.LATCHED else 0.2
	_pawl.rotation.z = -deg_to_rad(pawl_open_deg) * ratio * give


func _let_go(part: Callable) -> void:
	_strain_sfx.stop()
	part.call(0.0)


func _knock_wedge_out() -> void:
	_strain_sfx.stop()
	_wedge_handle.is_done = true
	state = State.LATCHED
	_wedge_sfx.play()
	noise_made.emit(_wedge_floor.global_position, wedge_noise_radius)
	_drop_wedge(_wedge)
	_drop_wedge(_wedge_iron)
	_restart_tween()
	_tween.tween_method(_set_trap_angle, _angle, deg_to_rad(jerk_angle_deg), jerk_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	wedge_removed.emit()


## Клин выпал из цевок и лежит на настиле.
func _drop_wedge(part: Node3D) -> void:
	var fall := create_tween().set_parallel()
	fall.tween_property(part, "global_position", _wedge_floor.global_position, wedge_drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(part, "rotation", _wedge_floor.rotation, wedge_drop_duration)


func _release_pawl() -> void:
	_strain_sfx.stop()
	if state == State.WEDGED:
		_pull_pawl(0.0)
		_jam_sfx.play()
		noise_made.emit(_trap_foot.global_position, jam_noise_radius)
		jammed.emit(jammed_line)
		return
	_pawl_handle.is_done = true
	state = State.FALLING
	# Пока трап летит, под него никто не войдёт
	_drop_barrier.set_deferred("disabled", false)
	_run_sfx.play()
	_restart_tween()
	_tween.tween_method(_set_trap_angle, _angle, deg_to_rad(lowered_angle_deg), fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_land)
	_tween.tween_method(_bounce, 0.0, 1.0, bounce_duration)
	trap_released.emit()


func _bounce(ratio: float) -> void:
	_set_trap_angle(deg_to_rad(lowered_angle_deg - bounce_angle_deg * sin(PI * ratio)))


func _land() -> void:
	state = State.LOWERED
	_drop_barrier.set_deferred("disabled", true)
	_run_sfx.stop()
	_land_sfx.play()
	_dust.restart()
	noise_made.emit(_trap_foot.global_position, trap_noise_radius)
	trap_landed.emit()


func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()


func _set_trap_angle(angle: float) -> void:
	_angle = angle
	_trap.rotation.z = -angle
	_trap_chain.curve.set_point_position(_trap_chain.curve.point_count - 1, _trap_chain.to_local(_trap_eye.global_position))
	var paid_out := _trap_chain.curve.get_baked_length() - _trap_chain_length
	_trap_chain.travel = paid_out
	var turn := paid_out / drum_radius
	_drum_shaft.rotation.z = -turn
	_trap_sheave.rotation.z = paid_out / sheave_radius
	_turn_wheels(turn / pinion_ratio)
	# На второй барабан цепь наматывается столько же, сколько сходит с первого
	_counterweight.position = _weight_rest + Vector3.UP * paid_out
	_weight_chain.curve.set_point_position(_weight_chain.curve.point_count - 1, _weight_chain.to_local(_counterweight.global_position))
	_weight_chain.travel = _weight_chain.curve.get_baked_length() - _weight_chain_length
	for sheave: Node3D in _weight_sheaves:
		sheave.rotation.z = -paid_out / sheave_radius


## Соседние колёса крутятся навстречу, скорость обратна числу зубьев.
func _turn_wheels(great: float) -> void:
	_great_wheel.rotation.x = -great
	_second_wheel.rotation.x = great * teeth.x / teeth.y
	_third_wheel.rotation.x = -great * teeth.x / teeth.z
	_fly.rotation.x = _third_wheel.rotation.x
