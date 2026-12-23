class_name SwingingBell
extends Node3D
## Большой колокол под сводом: колокол и язык — два затухающих маятника вокруг оси X.
## Язык подвешен к колоколу и отстаёт от него по фазе. Когда он отклоняется от колокола на contact_angle_deg,
## шар бьёт о юбку изнутри, и в этот же кадр звучит событие FuneralBell.
## Углы и скорости в коде — в радианах. Узлы BellPivot и ClapperPivot стоят в сцене на осях качания.

## Язык ударил о юбку. Сила от 0 до 1, тихие удары без звука не сообщаются.
signal struck(strength: float)

@export_group("Колокол")
## Период малых качаний колокола, с.
@export var bell_period: float = 2.6
## Затухание качаний колокола, 1/с.
@export var bell_damping: float = 0.15
## Скорость, с которой срыв печати раскачивает колокол, град/с.
@export var ring_impulse_deg: float = 90.0
@export_group("Язык")
## Период качаний языка, с. Длиннее, чем у колокола: язык отстаёт и догоняет юбку.
@export var clapper_period: float = 3.0
@export var clapper_damping: float = 0.35
## Насколько качание колокола тянет язык: расстояние между осями, делённое на длину языка.
@export var clapper_coupling: float = 0.28
## Угол между языком и колоколом, при котором шар касается юбки. Печатает tools/build_bell.py.
@export var contact_angle_deg: float = 29.7
## Какую долю скорости язык сохраняет, отскакивая от юбки.
@export_range(0.0, 1.0) var clapper_bounce: float = 0.35
## Какую долю скорости колокол теряет при ударе.
@export_range(0.0, 1.0) var strike_damping: float = 0.12
@export_group("Звук удара")
## Удар медленнее этого, град/с, колокол не будит: язык только глухо касается юбки.
@export var min_strike_speed_deg: float = 50.0
## С этой скорости удара звук звучит на полную громкость.
@export var full_strike_speed_deg: float = 85.0
## Добавка к громкости события FuneralBell от самого слабого звучащего удара до полного.
@export var strike_volume_range_db: Vector2 = Vector2(-10.0, 0.0)
@export_group("Ветер")
## Размах покачивания в покое, град. Намного меньше contact_angle_deg: от ветра колокол не звонит.
@export var wind_sway_deg: float = 0.6
## Период порывов, с. Второй порыв идёт с несоизмеримым периодом, чтобы покачивание не было механическим.
@export var wind_period: float = 7.0

var bell_angle: float = 0.0
var clapper_angle: float = 0.0

var _bell_velocity: float = 0.0
var _clapper_velocity: float = 0.0
var _time: float = 0.0

@onready var _bell_pivot: Node3D = $BellPivot
@onready var _clapper_pivot: Node3D = $BellPivot/ClapperPivot


## Раскачать колокол, например при срыве печати. Толчок идёт по ходу качания, чтобы колокол не останавливался.
func ring(strength: float = 1.0) -> void:
	var direction := -1.0 if _bell_velocity < 0.0 else 1.0
	var kick := deg_to_rad(ring_impulse_deg) * strength * direction
	_bell_velocity += kick
	# Ось языка дёргается вместе с юбкой, а сам язык по инерции остаётся на месте
	_clapper_velocity -= clapper_coupling * kick


func _physics_process(delta: float) -> void:
	_time += delta
	var bell_omega := TAU / bell_period
	var clapper_omega := TAU / clapper_period
	var gust := sin(TAU * _time / wind_period) + 0.4 * sin(TAU * _time / (wind_period * 1.618))
	var wind := bell_omega * bell_omega * deg_to_rad(wind_sway_deg) * gust / 1.4

	var bell_accel := -bell_omega * bell_omega * sin(bell_angle) - bell_damping * _bell_velocity + wind
	var clapper_accel := (
		-clapper_omega * clapper_omega * sin(clapper_angle) - clapper_damping * _clapper_velocity
		- clapper_coupling * bell_accel * cos(clapper_angle - bell_angle)
	)
	_bell_velocity += bell_accel * delta
	bell_angle += _bell_velocity * delta
	_clapper_velocity += clapper_accel * delta
	clapper_angle += _clapper_velocity * delta
	_resolve_contact()

	_bell_pivot.rotation.x = bell_angle
	_clapper_pivot.rotation.x = clapper_angle - bell_angle


## Язык не проходит сквозь юбку: на границе отскакивает, а быстрый удар звучит.
func _resolve_contact() -> void:
	var relative := clapper_angle - bell_angle
	var relative_velocity := _clapper_velocity - _bell_velocity
	var contact := deg_to_rad(contact_angle_deg)
	if absf(relative) < contact or relative * relative_velocity <= 0.0:
		return
	clapper_angle = bell_angle + signf(relative) * contact
	_clapper_velocity = _bell_velocity - clapper_bounce * relative_velocity
	_bell_velocity *= 1.0 - strike_damping
	var speed := rad_to_deg(absf(relative_velocity))
	if speed < min_strike_speed_deg:
		return
	var strength := clampf(inverse_lerp(min_strike_speed_deg, full_strike_speed_deg, speed), 0.0, 1.0)
	AudioManager.play(&"FuneralBell", lerpf(strike_volume_range_db.x, strike_volume_range_db.y, strength))
	struck.emit(strength)
