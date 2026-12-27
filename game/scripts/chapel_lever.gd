class_name ChapelLever
extends Node3D
## Рычаг-противовес капеллы. Опускается удержанием E: отсчёт ведёт игрок, рукоять, груз и цепь идут вместе.
## Опущенный рычаг держит храповик, пока ChapelPuzzle не сорвёт всю тройку.

## Игрок взялся за рукоять.
signal gripped
signal pulled(lever: ChapelLever)
## Скрежет и лязг, которые могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)

## Номер капеллы, от 1 до 5.
@export_range(1, 5) var chapel: int = 1
@export var prompt_raised: String = "{interact} — опустить рычаг (Капелла %s)"
@export var prompt_pulled: String = "Противовес опущен"
## Сколько секунд держать E. Сначала натягивается цепь, последние pull_duration секунд идёт рукоять.
@export var hold_duration: float = 1.2
@export var pull_duration: float = 0.8
## За сколько секунд рукоять возвращается, если E отпустили.
@export var release_duration: float = 0.25
@export_group("Механизм")
## На сколько рукоять отклонена от горизонтали вверх в покое и вниз после рывка. Как SWING в tools/build_act3_lever.py.
@export var swing_deg: float = 32.0
## Плечо, на котором висит груз, м. Как ARM в tools/build_act3_lever.py.
@export var weight_arm: float = 0.17
@export_group("Шум для врагов")
## Как далеко слышно, как натягивается цепь.
@export var lever_strain_noise_radius: float = 7.0
## Раз в сколько секунд цепь скрежещет, пока игрок держит E. Первый раз — сразу.
@export var lever_strain_noise_interval: float = 0.6
## Лязг храповика, когда рычаг встал.
@export var lever_pull_noise_radius: float = 23.5

var is_pulled: bool = false
## Цепи всей пятёрки ещё ходят: рычаг не поддаётся.
var is_blocked: bool = false

var _pull: float = 0.0
var _hold_time: float = 0.0
var _strain_noise_left: float = 0.0
var _tween: Tween

@onready var _lever: Node3D = $Model/Lever
@onready var _weight: Node3D = $Model/Weight
@onready var _chain: Node3D = $Model/Chain
@onready var _stand_point: Marker3D = $StandPoint
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx
@onready var _latch_sfx: AudioStreamPlayer3D = $LatchSfx


func _ready() -> void:
	set_physics_process(false)
	_set_pull(0.0)


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_hold_time += delta
	_set_pull(smoothstep(hold_duration - pull_duration, hold_duration, _hold_time))
	_strain_noise_left -= delta
	if _strain_noise_left <= 0.0:
		_make_strain_noise()


func get_interact_prompt() -> String:
	if is_pulled:
		return prompt_pulled
	return "" if is_blocked else prompt_raised % Acts.NUMERALS[chapel]


func can_hold() -> bool:
	return not is_pulled and not is_blocked


func begin_hold() -> void:
	_kill_tween()
	_hold_time = 0.0
	_strain_sfx.play()
	_make_strain_noise()
	set_physics_process(true)
	gripped.emit()


func cancel_hold() -> void:
	_stop_strain()
	_swing_back(release_duration, Tween.TRANS_QUAD)


## Удержание доведено до конца.
func interact() -> void:
	if not can_hold():
		return
	is_pulled = true
	_stop_strain()
	_set_pull(1.0)
	_latch_sfx.play()
	noise_made.emit(get_noise_point(), lever_pull_noise_radius)
	pulled.emit(self)


## Храповик сорван: груз падает, рукоять бьёт вверх.
func spring_back(duration: float) -> void:
	is_pulled = false
	_swing_back(duration, Tween.TRANS_BOUNCE)


## Рычаг сразу поднят, без движения и звука.
func reset_lever() -> void:
	_kill_tween()
	_stop_strain()
	is_pulled = false
	_set_pull(0.0)


## Место на полу у рычага: сюда придёт Звонарь.
func get_noise_point() -> Vector3:
	return _stand_point.global_position


func _swing_back(duration: float, transition: Tween.TransitionType) -> void:
	_kill_tween()
	_tween = create_tween().set_trans(transition).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_pull, _pull, 0.0, duration)


## 0 — рукоять поднята, груз внизу. 1 — рукоять опущена, груз вверху, цепь ушла в каменный зев.
func _set_pull(value: float) -> void:
	_pull = value
	var angle := deg_to_rad(lerpf(-swing_deg, swing_deg, value))
	_lever.rotation.x = angle
	_weight.position.y = weight_arm * sin(angle)
	_chain.position.y = _weight.position.y


func _stop_strain() -> void:
	set_physics_process(false)
	_strain_sfx.stop()


func _make_strain_noise() -> void:
	_strain_noise_left = lever_strain_noise_interval
	noise_made.emit(get_noise_point(), lever_strain_noise_radius)


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()
