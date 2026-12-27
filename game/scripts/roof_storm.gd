class_name RoofStorm
extends Node3D
## Гроза над крышей. Через миг после выхода со звонницы бьёт первая ветвистая молния, всегда в одно место рядом со шпилем: она показывает крышу целиком.
## Только после неё может начаться ложное чудо. Пока игрок снаружи, гроза гуще, чем в соборе. Под кровлей башни она прежняя.

@export var miracle: FalseMiracle
@export var sky: StormSky
## Кровля звонницы: за её краем игрок уже на крыше.
@export var shelter: GPUParticlesCollisionBox3D
## Сюда, если смотреть от двери, бьёт первая молния.
@export var bolt_target: Marker3D
@export_group("Первая молния")
@export var bolt_delay_sec: float = 1.0
## Рисунок ветвей, выбран на глаз.
@export var bolt_seed: float = 7.0
## Если место удара дальше этого угла от взгляда, молния ждёт, но не дольше gaze_wait_sec. Потом бьёт сбоку от взгляда.
@export var bolt_view_deg: float = 35.0
@export var gaze_wait_sec: float = 0.8
@export var gaze_offset_deg: float = 15.0
@export var thunder_delay_sec: float = 0.35
@export_group("Гроза на крыше")
## От x до y секунд между ударами. Меньше 4 с — раскаты сливаются.
@export var roof_interval: Vector2 = Vector2(5.0, 8.0)

var has_struck: bool = false

var _player: PlayerController
var _lightning: LightningController
var _is_outside: bool = false
var _time: float = 0.0


func _ready() -> void:
	set_physics_process(false)


func setup(player: PlayerController, lightning: LightningController) -> void:
	_player = player
	_lightning = lightning
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var is_outside := _is_past_door()
	if is_outside != _is_outside:
		_is_outside = is_outside
		_time = 0.0
		_change_weather()
	if not _is_outside or has_struck:
		return
	_time += delta
	var way := _get_bolt_way()
	if _time >= bolt_delay_sec and way != Vector3.ZERO:
		_strike(way)


## До первой молнии случайные молчат: удар раньше неё забрал бы её на себя.
func _change_weather() -> void:
	if not _is_outside:
		_lightning.reset_pace()
		_lightning.release(self)
		return
	_lightning.set_pace(roof_interval)
	if not has_struck:
		_lightning.hold(self)


func _strike(way: Vector3) -> void:
	has_struck = true
	sky.aim_next(way, bolt_seed)
	AudioManager.thunder.next_delay = thunder_delay_sec
	_lightning.release(self)
	_lightning.flashed.connect(miracle.prepare, CONNECT_ONE_SHOT)
	_lightning.strike()


## Куда бить сейчас. Ноль — ещё подождать взгляда.
func _get_bolt_way() -> Vector3:
	var camera := _player.camera
	var way := camera.global_position.direction_to(bolt_target.global_position)
	var gaze := -camera.global_basis.z
	var angle := Vector2(gaze.x, gaze.z).angle_to(Vector2(way.x, way.z))
	if absf(angle) <= deg_to_rad(bolt_view_deg):
		return way
	if _time < bolt_delay_sec + gaze_wait_sec:
		return Vector3.ZERO
	return gaze.rotated(Vector3.UP, -signf(angle) * deg_to_rad(gaze_offset_deg))


func _is_past_door() -> bool:
	var offset := (_player.camera.global_position - shelter.global_position).abs() - shelter.size * 0.5
	return maxf(offset.x, offset.z) > 0.0 and _player.global_position.y > shelter.global_position.y
