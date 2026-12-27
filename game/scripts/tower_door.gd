class_name TowerDoor
extends StaticBody3D
## Портал «В БАШНЮ». Засов висит на цепях через вал, на другом конце — груз. Каждый опущенный рычаг капелл
## чуть отпускает груз, верная тройка отпускает совсем: брус уходит вверх по пазам, и створки можно открыть.

## Игрок осмотрел запертый засов.
signal touched(line: String)
signal opening

@export var prompt_locked: String = "{interact} — осмотреть засов"
@export var line_locked: String = "Путь к Колокольне заперт засовом капелл."
@export var prompt_open: String = "{interact} — открыть врата колокольни"
@export_group("Засов")
## На сколько метров брус поднимает один рычаг и на сколько — верная тройка.
@export var step_lift: float = 0.25
@export var full_lift: float = 1.95
## Удар доходит до механизма не сразу: цепь тянется через весь рукав.
@export var step_delay: float = 0.4
@export var step_duration: float = 0.35
@export var release_duration: float = 2.6
@export var drop_duration: float = 0.5
@export_group("Створки")
@export var open_angle_deg: float = 34.0
@export var open_duration: float = 1.8
## На сколько громче буря, когда створки приоткрыты.
@export var wind_boost_db: float = 9.0

var is_unlocked: bool = false

var _is_opening: bool = false
var _lift: float = 0.0
var _bolt_tween: Tween
var _leaf_tween: Tween
## Цепь → её нижний конец и длина, когда засов лежит на месте.
var _chain_ends: Dictionary[ChainRun, Vector3] = {}
var _chain_lengths: Dictionary[ChainRun, float] = {}

@onready var _bolt: Node3D = $Model/Bolt
@onready var _counterweight: Node3D = $Model/Counterweight
@onready var _bolt_body: CollisionShape3D = $ColBolt
@onready var _bolt_body_rest: Vector3 = _bolt_body.position
@onready var _bolt_chains: Array[ChainRun] = [$BoltChainL, $BoltChainR]
@onready var _weight_chain: ChainRun = $WeightChain
@onready var _hinge_left: Marker3D = $HingeLeft
@onready var _hinge_right: Marker3D = $HingeRight
@onready var _shift_sfx: AudioStreamPlayer3D = $ShiftSfx
@onready var _release_sfx: AudioStreamPlayer3D = $ReleaseSfx
@onready var _wind_sfx: AudioStreamPlayer3D = $WindSfx


func _ready() -> void:
	for chain: ChainRun in [_bolt_chains[0], _bolt_chains[1], _weight_chain]:
		_chain_ends[chain] = chain.curve.get_point_position(1)
		_chain_lengths[chain] = chain.curve.get_baked_length()


func get_interact_prompt() -> String:
	if _is_opening:
		return ""
	return prompt_open if is_unlocked else prompt_locked


func interact() -> void:
	if _is_opening:
		return
	if not is_unlocked:
		touched.emit(line_locked)
		return
	_is_opening = true
	# Скрип — общее событие: он длиннее затемнения
	AudioManager.play(&"StairDoorOpen")
	_leaf_tween = create_tween().set_parallel()
	_leaf_tween.tween_method(_set_angle, 0.0, open_angle_deg, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_leaf_tween.tween_property(_wind_sfx, "volume_db", _wind_sfx.volume_db + wind_boost_db, open_duration)
	opening.emit()


## Акт IV не загрузился: створки снова закрыты, врата можно открыть ещё раз.
func close() -> void:
	if _leaf_tween != null:
		_leaf_tween.kill()
	_set_angle(0.0)
	_wind_sfx.volume_db -= wind_boost_db
	_is_opening = false
	AudioManager.play(&"StairDoorClose")


## Опущено count рычагов, тройка ещё не полная.
func show_progress(count: int) -> void:
	_restart_bolt_tween()
	_bolt_tween.tween_interval(step_delay)
	_bolt_tween.tween_callback(_shift_sfx.play)
	_bolt_tween.tween_method(_set_lift, _lift, step_lift * count, step_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Цепи сорвались: брус падает обратно в скобы.
func drop_bolt() -> void:
	_restart_bolt_tween()
	_bolt_tween.tween_method(_set_lift, _lift, 0.0, drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_shift_sfx.play()


func release_bolt() -> void:
	is_unlocked = true
	_restart_bolt_tween()
	_release_sfx.play()
	_wind_sfx.play()
	_bolt_tween.tween_method(_set_lift, _lift, full_lift, release_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Возрождение игрока: снятый засов остаётся наверху.
func reset_door() -> void:
	if is_unlocked:
		return
	_restart_bolt_tween()
	_bolt_tween.kill()
	_set_lift(0.0)


func _restart_bolt_tween() -> void:
	if _bolt_tween != null:
		_bolt_tween.kill()
	_bolt_tween = create_tween()


## Брус вверх — груз на столько же вниз, цепи перебегают через вал.
func _set_lift(value: float) -> void:
	_lift = value
	_bolt.position.y = value
	_bolt_body.position = _bolt_body_rest + Vector3.UP * value
	_counterweight.position.y = -value
	for chain: ChainRun in _bolt_chains:
		_stretch(chain, value)
	_stretch(_weight_chain, -value)


func _stretch(chain: ChainRun, rise: float) -> void:
	chain.curve.set_point_position(1, _chain_ends[chain] + Vector3.UP * rise)
	chain.travel = chain.curve.get_baked_length() - _chain_lengths[chain]


## Створки уходят внутрь башни (-X) на своих петлях.
func _set_angle(degrees: float) -> void:
	_swing([$Model/LeafLeft, $Model/IronLeft], _hinge_left.position, deg_to_rad(degrees))
	_swing([$Model/LeafRight, $Model/IronRight], _hinge_right.position, -deg_to_rad(degrees))


func _swing(parts: Array[Node3D], hinge: Vector3, angle: float) -> void:
	var turn := Basis(Vector3.UP, angle)
	for part: Node3D in parts:
		part.transform = Transform3D(turn, hinge - turn * hinge)
