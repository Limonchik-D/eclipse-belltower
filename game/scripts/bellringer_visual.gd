class_name BellringerVisual
extends Node3D
## Внешность Звонаря: слот под модель. ИИ командует отсюда позами и ничего не знает о костях, клипах и колоколе.

## Ступня коснулась пола: ИИ играет звук шага. Сигнал посылает метка в клипе ходьбы.
signal footstep

enum State { IDLE, PATROL, CHASE, SEARCH, KILL_STRIKE }

## Имена узлов в машине состояний AnimationTree. Стойка, патруль и погоня — одно состояние: их смешивает настоящая скорость.
const STATE_NAMES: Dictionary[State, StringName] = {
	State.IDLE: &"move",
	State.PATROL: &"move",
	State.CHASE: &"move",
	State.SEARCH: &"search",
	State.KILL_STRIKE: &"kill_strike",
}

## Корень дерева — AnimationNodeStateMachine с состояниями из STATE_NAMES.
@export var animation_tree: AnimationTree
## Точка в правой ладони, за которую держится колокол. Лежит в BoneAttachment3D.
@export var bell_socket: Marker3D
## Ручной колокол: начало координат — на оси качания.
@export var bell: Node3D
@export_group("Темп шага")
## Сколько метров проходит Звонарь за один цикл клипа (два шага). Измерено по стопам: с этими числами они не скользят.
@export var walk_stride: float = 3.06
@export var run_stride: float = 3.58
## Скорость, с которой стойка полностью переходит в шаг.
@export var walk_speed: float = 1.9
## Между этими скоростями шаг переходит в бег: точки investigate и chase в BlendSpace1D.
@export var run_blend: Vector2 = Vector2(2.5, 3.6)
## Циклов стойки в секунду, когда Звонарь стоит.
@export var idle_pace: float = 0.12
## Чаще шаги не звучат: при смешивании двух клипов метки обоих срабатывают почти разом.
@export var footstep_min_interval: float = 0.25
@export_group("Качание колокола")
@export var bell_sway_rate: float = 3.0
@export var bell_sway_rate_moving: float = 3.8
@export var bell_sway_amplitude: float = 0.14
@export var bell_sway_amplitude_moving: float = 0.24
## Сколько секунд колокол дёргается после тревожного удара.
@export var bell_shake_duration: float = 0.7
@export var bell_shake_amplitude: float = 0.42

var state: State = State.IDLE
## Поворот головы относительно корпуса, рад. Задаёт ИИ: взгляд главнее анимации.
var head_yaw: float = 0.0
## Наклон капюшона вниз сверх анимации, рад.
var head_pitch: float = 0.0

var _bell_phase: float = 0.0
var _bell_shake: float = 0.0
var _since_footstep: float = 0.0


func set_state(new_state: State) -> void:
	state = new_state
	if animation_tree != null:
		(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).travel(STATE_NAMES[state])


## Вызывает ИИ каждый физический кадр. speed — настоящая скорость по полу, м/с, speed_ratio — доля от скорости погони.
func animate(delta: float, speed: float, speed_ratio: float) -> void:
	_since_footstep += delta
	_sway_bell(delta, speed_ratio)
	if animation_tree != null:
		animation_tree["parameters/move/speed/blend_position"] = speed
		animation_tree["parameters/move/pace/scale"] = get_pace(speed)


## Сколько циклов шага в секунду нужно на этой скорости, чтобы стопы стояли на полу.
func get_pace(speed: float) -> float:
	if speed < walk_speed:
		return lerpf(idle_pace, walk_speed / walk_stride, speed / walk_speed)
	return speed / lerpf(walk_stride, run_stride, clampf(inverse_lerp(run_blend.x, run_blend.y, speed), 0.0, 1.0))


## Вызывают метки в клипах patrol и chase.
func on_foot_down() -> void:
	if _since_footstep < footstep_min_interval:
		return
	_since_footstep = 0.0
	footstep.emit()


## Тревожный удар: колокол дёргается в руке.
func shake_bell() -> void:
	_bell_shake = 1.0


## Захват за горло, замах колоколом и удар. Удар приходится на 1.02 с: под это время смонтирована KillSequence.
func play_kill_strike() -> void:
	set_state(State.KILL_STRIKE)


## Рывок верёвки: тот же клип с самого начала, даже если он только что отыграл.
func pull_rope() -> void:
	state = State.KILL_STRIKE
	(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).start(STATE_NAMES[state])


## Вернуть модель в исходную позу после сцены смерти.
func reset_pose() -> void:
	head_yaw = 0.0
	head_pitch = 0.0
	bell.rotation = Vector3.ZERO
	set_state(State.IDLE)


func _sway_bell(delta: float, speed_ratio: float) -> void:
	_bell_shake = maxf(0.0, _bell_shake - delta / bell_shake_duration)
	_bell_phase += delta * (bell_sway_rate + speed_ratio * bell_sway_rate_moving + _bell_shake * 9.0)
	var amplitude := bell_sway_amplitude + speed_ratio * bell_sway_amplitude_moving + _bell_shake * bell_shake_amplitude
	bell.rotation.z = sin(_bell_phase) * amplitude
	bell.rotation.x = cos(_bell_phase * 0.7) * amplitude * 0.55
