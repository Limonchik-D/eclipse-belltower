class_name MenuBackdrop
extends Node3D
## Живой фон главного меню: Звонарь в проходе колокольни, фонарь на цепи, гроза за аркой. Голова поворачивается за курсором.
## Стоит высоко над актом, который ждёт под меню. Штрихует его та же манга-постобработка, что и игру: она висит под камерой игрока.

@export_group("Взгляд")
## Наибольший поворот головы: X — в стороны, Y — вниз и вверх, град.
@export var max_gaze_deg: Vector2 = Vector2(26.0, 7.0)
## Столько секунд Звонарь не замечает, что курсор ушёл: голова тяжёлая и трогается не сразу.
@export var gaze_delay_sec: float = 0.18
## За сколько секунд голова почти догоняет курсор. Разгон и торможение плавные.
@export var turn_smooth_sec: float = 0.38
## Быстрее голова не идёт, как ни дёргай мышь, град/с.
@export var max_turn_speed_deg: float = 60.0
## Сдвиг курсора меньше этого стоящую голову не трогает, град.
@export var gaze_slack_deg: float = 0.4
@export_group("Гроза")
## Дальняя молния: доля от вспышки, которую видно в тучах и на камне.
@export_range(0.0, 1.0) var sky_flash: float = 0.22
@export_range(0.0, 1.0) var stone_flash: float = 0.5
@export_group("Огонь фонаря")
@export var flicker: float = 0.07
@export var flicker_rate: float = 7.0

## Поворот головы сейчас: X — вправо от зрителя, Y — вниз, рад.
var gaze: Vector2 = Vector2.ZERO
var gaze_velocity: Vector2 = Vector2.ZERO

## Куда смотрит курсор: от -1 до 1 по обеим осям.
var _look: Vector2 = Vector2.ZERO
var _gaze_wait: float = 0.0
var _is_turning: bool = false
var _time: float = 0.0

@onready var camera: Camera3D = $Camera3D
@onready var lantern: LanternPendulum = $LanternPivot
@onready var _bellringer: BellringerVisual = $BellringerModel
@onready var _lantern_light: OmniLight3D = $LanternPivot/Light
@onready var _lantern_energy: float = _lantern_light.light_energy
@onready var _storm_light: SpotLight3D = $StormLight
@onready var _storm_energy: float = _storm_light.light_energy
@onready var _sky: ShaderMaterial = camera.environment.sky.sky_material


func _ready() -> void:
	set_active(false)


func _process(delta: float) -> void:
	_time += delta
	_turn_head(delta)
	_bellringer.animate(delta, 0.0, 0.0)
	var flame := sin(_time * flicker_rate) * 0.5 + sin(_time * flicker_rate * 2.3 + 1.0) * 0.3 + sin(_time * flicker_rate * 0.37) * 0.2
	_lantern_light.light_energy = _lantern_energy * (1.0 + flicker * flame)


## Пока идёт игра, фона нет: ни света, ни дождя, ни анимации.
func set_active(is_active: bool) -> void:
	visible = is_active
	process_mode = Node.PROCESS_MODE_INHERIT if is_active else Node.PROCESS_MODE_DISABLED
	if is_active:
		set_lightning_intensity(0.0)
		camera.make_current()


## Место, за которым следит Звонарь: от -1 до 1 от середины экрана.
func look_at_screen(look: Vector2) -> void:
	_look = look.clampf(-1.0, 1.0)


## Отсвет далёкой молнии: светлеют тучи и рёбра камня. Самого разряда не видно.
func set_lightning_intensity(intensity: float) -> void:
	if not visible:
		return
	_sky.set_shader_parameter(&"lightning_flash", intensity * sky_flash)
	_storm_light.light_energy = _storm_energy * (1.0 + intensity * stone_flash)


func _turn_head(delta: float) -> void:
	var target := Vector2(deg_to_rad(max_gaze_deg.x) * _look.x, deg_to_rad(max_gaze_deg.y) * _look.y)
	if not _is_turning:
		_gaze_wait = _gaze_wait + delta if gaze.distance_to(target) > deg_to_rad(gaze_slack_deg) else 0.0
		_is_turning = _gaze_wait >= gaze_delay_sec
	if _is_turning:
		_follow(target, delta)
	_bellringer.head_yaw = gaze.x
	_bellringer.head_pitch = gaze.y


## Критически затухающая пружина: голова не проскакивает цель и не дёргается, когда та сменилась на ходу.
func _follow(target: Vector2, delta: float) -> void:
	var stiffness := 2.0 / turn_smooth_sec
	var decay := exp(-stiffness * delta)
	# Далёкая цель подтягивается ближе: отсюда предел скорости
	var way := (gaze - target).limit_length(deg_to_rad(max_turn_speed_deg) * turn_smooth_sec)
	var goal := gaze - way
	var pull := (gaze_velocity + way * stiffness) * delta
	gaze_velocity = (gaze_velocity - pull * stiffness) * decay
	gaze = goal + (way + pull) * decay
	if gaze.distance_to(target) < 0.001 and gaze_velocity.length() < 0.01:
		_is_turning = false
		_gaze_wait = 0.0
