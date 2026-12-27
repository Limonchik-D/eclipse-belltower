class_name LowPassage
extends Node3D
## Низкий ход: взгляд опускается, пока игрок идёт насквозь, и поднимается на выходе. Начало — середина хода на полу, ход идёт вдоль локальной X.

## Высота глаз под сводом, м.
@export var eye_height: float = 1.12
## Половина длины и половина ширины хода, м.
@export var half_length: float = 0.55
@export var half_width: float = 0.95
## За сколько метров до свода игрок начинает пригибаться.
@export var approach: float = 0.9

var _player: PlayerController
var _standing_height: float = 0.0
var _is_bent: bool = false


func _ready() -> void:
	set_physics_process(false)


func setup(player: PlayerController) -> void:
	_player = player
	_standing_height = player.head.position.y
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	var offset := to_local(_player.global_position)
	var bend := 0.0
	if absf(offset.z) <= half_width:
		bend = 1.0 - smoothstep(half_length, half_length + approach, absf(offset.x))
	if bend > 0.0 or _is_bent:
		_player.head.position.y = lerpf(_standing_height, eye_height, bend)
	_is_bent = bend > 0.0
