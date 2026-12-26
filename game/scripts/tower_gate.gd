class_name TowerGate
extends StaticBody3D
## Врата башни изнутри. За спиной игрока они захлопываются, потом через них входит Звонарь.
## Для игрока створки закрыты всегда: пропускают только Звонаря, пока открыты. +Z — внутрь башни.

## На сколько створки открыты, когда игрок только вошёл.
@export var entrance_angle_deg: float = 34.0
@export var open_angle_deg: float = 78.0
@export var close_duration: float = 1.1
@export var open_duration: float = 1.5
## Звонарь проходит, когда створки разошлись на такую долю.
@export_range(0.0, 1.0) var pass_ratio: float = 0.7
## Сколько секунд врата открыты, прежде чем закроются за ним.
@export var stay_open_sec: float = 3.5
## Открытые створки не заслоняют взгляд, закрытые — камень.
@export_flags_3d_physics var closed_layer: int = 5
@export_flags_3d_physics var open_layer: int = 16

var _tween: Tween

@onready var _leaf_left: Node3D = $LeafLeft
@onready var _leaf_right: Node3D = $LeafRight
@onready var _left_yaw: float = _leaf_left.rotation.y
@onready var _right_yaw: float = _leaf_right.rotation.y
@onready var _creak_sfx: AudioStreamPlayer3D = $CreakSfx
@onready var _slam_sfx: AudioStreamPlayer3D = $SlamSfx


func _ready() -> void:
	_set_angle(entrance_angle_deg)


## Захлопнуться за спиной игрока.
func close() -> void:
	_restart_tween()
	_tween.tween_method(_set_angle, entrance_angle_deg, 0.0, close_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_on_closed)


## Впустить: створки расходятся, пропускают его и закрываются.
func let_through(body: PhysicsBody3D) -> void:
	_restart_tween()
	_creak_sfx.play()
	_tween.tween_method(_set_angle, 0.0, open_angle_deg, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_callback(_on_opened.bind(body)).set_delay(open_duration * pass_ratio)
	_tween.tween_interval(stay_open_sec)
	_tween.tween_method(_set_angle, open_angle_deg, 0.0, close_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(remove_collision_exception_with.bind(body))
	_tween.tween_callback(_on_closed)


## Возрождение игрока: врата закрыты, без движения и звука.
func reset_gate(body: PhysicsBody3D) -> void:
	_restart_tween()
	_tween.kill()
	_creak_sfx.stop()
	remove_collision_exception_with(body)
	collision_layer = closed_layer
	_set_angle(0.0)


## Створки разошлись: теперь он проходит и видит сквозь проём.
func _on_opened(body: PhysicsBody3D) -> void:
	collision_layer = open_layer
	add_collision_exception_with(body)


func _on_closed() -> void:
	collision_layer = closed_layer
	_slam_sfx.play()


func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()


func _set_angle(degrees: float) -> void:
	_leaf_left.rotation.y = _left_yaw + deg_to_rad(degrees)
	_leaf_right.rotation.y = _right_yaw - deg_to_rad(degrees)
