class_name BellringerVisual
extends Node3D
## Внешность Звонаря: слот под модель. ИИ командует отсюда позами и ничего не знает о костях, клипах и колоколе.
## Скелетной модели хватает этого скрипта и AnimationTree. Заглушка без скелета — в bellringer_placeholder.gd.

## Ступня коснулась пола: ИИ играет звук шага. У скелетной модели сигнал посылает метка в клипе ходьбы.
signal footstep

enum State { IDLE, PATROL, CHASE, SEARCH, KILL_STRIKE }

## Имена узлов в машине состояний AnimationTree.
const STATE_NAMES: Dictionary[State, StringName] = {
	State.IDLE: &"idle",
	State.PATROL: &"patrol",
	State.CHASE: &"chase",
	State.SEARCH: &"search",
	State.KILL_STRIKE: &"kill_strike",
}

## Корень дерева — AnimationNodeStateMachine с состояниями из STATE_NAMES. У заглушки пусто.
@export var animation_tree: AnimationTree
## Точка в правой ладони, за которую подвешен колокол. У скелетной модели лежит в BoneAttachment3D правой кисти.
@export var bell_socket: Marker3D
## Подвес ручного колокола: начало координат — на оси качания.
@export var bell: Node3D
@export_group("Качание колокола")
@export var bell_sway_rate: float = 3.0
@export var bell_sway_rate_moving: float = 3.8
@export var bell_sway_amplitude: float = 0.14
@export var bell_sway_amplitude_moving: float = 0.24
## Сколько секунд колокол дёргается после тревожного удара.
@export var bell_shake_duration: float = 0.7

var state: State = State.IDLE
## Поворот головы относительно корпуса, рад. Задаёт ИИ: взгляд главнее анимации.
var head_yaw: float = 0.0

var _bell_phase: float = 0.0
var _bell_shake: float = 0.0


func set_state(new_state: State) -> void:
	state = new_state
	if animation_tree != null:
		(animation_tree["parameters/playback"] as AnimationNodeStateMachinePlayback).travel(STATE_NAMES[state])


## Вызывает ИИ каждый физический кадр. speed — настоящая скорость по полу, м/с, speed_ratio — доля от скорости погони.
func animate(delta: float, _speed: float, speed_ratio: float) -> void:
	_sway_bell(delta, speed_ratio)


## Тревожный удар: колокол дёргается в руке.
func shake_bell() -> void:
	_bell_shake = 1.0


## Захват за горло, замах колоколом и удар. Удар приходится на 1.02 с: под это время смонтирована KillSequence.
func play_kill_strike() -> void:
	set_state(State.KILL_STRIKE)


## Вернуть модель в исходную позу после сцены смерти.
func reset_pose() -> void:
	head_yaw = 0.0
	bell.rotation = Vector3.ZERO
	set_state(State.IDLE)


func _sway_bell(delta: float, speed_ratio: float) -> void:
	_bell_shake = maxf(0.0, _bell_shake - delta / bell_shake_duration)
	_bell_phase += delta * (bell_sway_rate + speed_ratio * bell_sway_rate_moving + _bell_shake * 9.0)
	var amplitude := bell_sway_amplitude + speed_ratio * bell_sway_amplitude_moving + _bell_shake * 0.42
	bell.rotation.z = sin(_bell_phase) * amplitude
	bell.rotation.x = cos(_bell_phase * 0.7) * amplitude * 0.55
