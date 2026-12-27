class_name RoofDoor
extends StaticBody3D
## Дверь со звонницы на свинцовую крышу. Держит её брус в кованых скобах: его срывает обломок рамы, когда рушится колокол.

signal touched(line: String)
## Створка пошла на игрока: где её петля и докуда она достаёт. Кто стоит ближе, отступает.
signal opening(hinge: Vector3, reach: float)

@export var prompt_locked: String = "{interact} — толкнуть дверь"
@export var line_locked: String = "Брус закован в скобы. За дверью воет крыша."
## То же, когда у героя уже есть топор.
@export var line_locked_axe: String = "Топор отскакивает от скоб. Не взять."
@export var prompt_open: String = "{interact} — выйти на крышу"
## Полотно уходит внутрь звонницы и ложится вдоль глухой стены.
@export var open_angle_deg: float = 90.0
@export var open_duration: float = 1.4
## Ширина створки и место для игрока перед ней, м.
@export var sweep_reach: float = 2.0
## Засов сорван: створка сама отходит на щель.
@export var ajar_angle_deg: float = 16.0
@export var ajar_duration: float = 1.6
@export var bar_drop_duration: float = 0.5

var is_unlocked: bool = false
var is_open: bool = false
## У героя в руках топор: он пробует засов им.
var is_axe_tried: bool = false

var _ajar_tween: Tween

@onready var _leaf: Node3D = $Leaf
@onready var _closed_yaw: float = _leaf.rotation.y
@onready var _shape: CollisionShape3D = $Col
@onready var _open_sfx: AudioStreamPlayer3D = $OpenSfx
@onready var _jam_sfx: AudioStreamPlayer3D = $JamSfx
@onready var _break_sfx: AudioStreamPlayer3D = $BreakSfx
@onready var _bar_left: Node3D = $Bar/BarLeft
@onready var _bar_right: Node3D = $Bar/BarRight
@onready var _bar_iron: Node3D = $Bar/Iron
@onready var _bar_left_floor: Marker3D = $BarLeftFloor
@onready var _bar_right_floor: Marker3D = $BarRightFloor
@onready var _bar_iron_floor: Marker3D = $BarIronFloor


func get_interact_prompt() -> String:
	if is_open:
		return ""
	return prompt_open if is_unlocked else prompt_locked


func interact() -> void:
	if is_open:
		return
	if not is_unlocked:
		_jam_sfx.play()
		touched.emit(line_locked_axe if is_axe_tried else line_locked)
		return
	is_open = true
	if _ajar_tween != null:
		_ajar_tween.kill()
	_open_sfx.play()
	opening.emit(_leaf.global_position, sweep_reach)
	var tween := create_tween()
	tween.tween_property(_leaf, "rotation:y", _closed_yaw + deg_to_rad(open_angle_deg), open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_callback(_shape.set_disabled.bind(true)).set_delay(open_duration * 0.8)


## Панель отладки: засов уже лежит на полу, дверь распахнута.
func stand_open() -> void:
	is_unlocked = true
	is_open = true
	_leaf.rotation.y = _closed_yaw + deg_to_rad(open_angle_deg)
	_shape.set_deferred(&"disabled", true)
	for part: Array in _get_bar_parts():
		(part[0] as Node3D).global_transform = (part[1] as Marker3D).global_transform


## Части засова и места, куда они падают.
func _get_bar_parts() -> Array[Array]:
	return [[_bar_left, _bar_left_floor], [_bar_right, _bar_right_floor], [_bar_iron, _bar_iron_floor]]


## Обломок рамы сорвал засов: брус переломился, створка со скрипом отошла. Дальше её толкает игрок.
func burst_open() -> void:
	is_unlocked = true
	_break_sfx.play()
	for part: Array in _get_bar_parts():
		var fall := create_tween().set_parallel()
		fall.tween_property(part[0], "global_position", (part[1] as Marker3D).global_position, bar_drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		fall.tween_property(part[0], "global_rotation", (part[1] as Marker3D).global_rotation, bar_drop_duration)
	_ajar_tween = create_tween()
	_ajar_tween.tween_interval(bar_drop_duration)
	_ajar_tween.tween_callback(_open_sfx.play)
	_ajar_tween.tween_property(_leaf, "rotation:y", _closed_yaw + deg_to_rad(ajar_angle_deg), ajar_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
