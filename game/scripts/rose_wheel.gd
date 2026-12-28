class_name RoseWheel
extends Node3D
## Штурвал Окна-Розы. E поворачивает колесо к следующему знаку по часовой стрелке, а вал за стеной — своё кольцо заслонки.

## Колесо встало на новый знак.
signal turned
## Скрежет, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)

## Ключи названий знаков по кругу от 12 часов по часовой стрелке. Тот же порядок вырезан на циферблате: ROSE_SIGNS в tools/sigils.py.
const SIGN_NAMES: Array[String] = ["SIGN_ECLIPSE", "SIGN_BELL", "SIGN_SHACKLES", "SIGN_EYE", "SIGN_PALM", "SIGN_STEP"]
const STEP: float = TAU / 6.0

## Номер кольца: столько засечек на стойке.
@export_range(1, 3) var number: int = 1
@export var prompt_turn: String = "ROSE_TURN_GUARD"
@export var prompt_locked: String = "ROSE_LOCKED_GUARD"
@export_enum("Затмение", "Колокол", "Оковы", "Глаз", "Ладонь", "Шаг") var start_sign: int = 0
@export_enum("Затмение", "Колокол", "Оковы", "Глаз", "Ладонь", "Шаг") var target_sign: int = 0
@export var turn_duration: float = 0.35
@export var wheel_turn_noise_radius: float = 17.5
@export_group("Привод заслонки")
@export var ring: Node3D
@export var rod: Node3D
## Сколько оборотов делает вал, пока колесо проходит один знак.
@export var rod_turns_per_step: float = 1.5

var current_sign: int = 0
var is_locked: bool = false

var _tween: Tween
var _steps: int = 0

@onready var _wheel: Node3D = $Model/Wheel
@onready var _stand_point: Marker3D = $StandPoint
@onready var _turn_sfx: AudioStreamPlayer3D = $TurnSfx
@onready var _lock_sfx: AudioStreamPlayer3D = $LockSfx
@onready var _rod_rest: Basis = rod.basis


func _ready() -> void:
	for mark: int in [1, 2, 3]:
		get_node("Model/Mark%d" % mark).visible = mark == number
	current_sign = start_sign
	_steps = start_sign
	_set_progress(_steps)


func get_interact_prompt() -> String:
	return tr(prompt_locked if is_locked else prompt_turn) % tr(SIGN_NAMES[current_sign])


func interact() -> void:
	if is_locked or (_tween != null and _tween.is_running()):
		return
	var from := _steps
	_steps += 1
	current_sign = _steps % SIGN_NAMES.size()
	_turn_sfx.play()
	noise_made.emit(_stand_point.global_position, wheel_turn_noise_radius)
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_progress, float(from), float(_steps), turn_duration)
	_tween.tween_callback(turned.emit)


func is_aligned() -> bool:
	return current_sign == target_sign


func lock() -> void:
	is_locked = true
	_lock_sfx.play()


## Колесо, кольцо и вал двигаются вместе: progress — сколько знаков пройдено от «Затмения».
func _set_progress(progress: float) -> void:
	_wheel.rotation.z = -progress * STEP
	ring.rotation.z = -progress * STEP
	rod.basis = _rod_rest * Basis(Vector3.UP, progress * rod_turns_per_step * TAU)
