class_name FalseMiracle
extends Node3D
## Такт 1 на крыше, ложное чудо: тучи расходятся, за горгульей встаёт столб света, и чёрный силуэт кажется человеком с раскинутыми руками.
## Буря стихает. Вблизи свет гаснет, ветер возвращается: это камень. Один раз за акт. Узел стоит у подножия столба, за горгульей.
## До первой молнии над крышей (RoofStorm) чуда не бывает.

enum Phase { WAITING, SHINING, FADING, DARK, OVER }

@export var gargoyle: Node3D
@export var sky: StormSky
## Ветер в проёмах звонницы: он глохнет вместе с эмбиентом.
@export var wind: AudioStreamPlayer3D
## Изваяние с белым контуром: на время чуда контур снят. До распада камень остаётся чёрным силуэтом, морду фонарь показывает только после.
@export var sculpt: MeshInstance3D
## Полотнище стяга: в затишье повисает, с ветром хлещет.
@export var cloth: MeshInstance3D
@export_group("Начало")
## Ближе этого (по горизонтали) достаточно взгляда на горгулью, ещё ближе свет встаёт и без него.
@export var notice_distance: float = 22.0
@export var force_distance: float = 14.0
@export var look_angle_deg: float = 30.0
@export var look_sec: float = 0.3
@export var open_sec: float = 1.0
## Столько после первой молнии: её канал и гром должны отзвучать.
@export var after_bolt_sec: float = 1.0
@export_group("Распад")
## Ближе этого обман рассыпается, но не раньше чем через min_hold_sec от начала: чудо надо успеть разглядеть.
@export var fade_distance: float = 8.0
@export var min_hold_sec: float = 4.0
@export var fade_sec: float = 1.2
## Кто бежит, оказывается вплотную раньше: так близко камень виден и против света, и свет гаснет быстрее.
@export var rush_distance: float = 6.6
@export var rush_hold_sec: float = 2.5
@export var rush_fade_sec: float = 0.6
## Игрок не подходит: тучи закрываются сами.
@export var max_shine_sec: float = 9.0
## Через сколько после распада вспышка показывает камень. Если игрок отвернулся, она ждёт его взгляда, но не дольше flash_wait_sec.
@export var flash_delay_sec: float = 0.2
@export var flash_angle_deg: float = 45.0
@export var flash_wait_sec: float = 2.0
## Через сколько после вспышки приходит мысль. Дальше thought_distance от камня она ждёт.
@export var thought_delay_sec: float = 0.3
@export var thought_distance: float = 10.0
@export var thought: String = "Смотрит. Но рук не подаст."
@export_group("Затишье")
## Во сколько раз быстрее света стихает и возвращается ветер.
@export var hush_haste: float = 2.0
@export var wind_hush_db: float = -18.0
## Сколько ветра остаётся стягу.
@export_range(0.0, 1.0) var calm_wind: float = 0.25

var phase: Phase = Phase.WAITING
## Насколько раскрыт свет, 0–1.
var amount: float = 0.0
## Насколько стихла буря, 0–1.
var hush: float = 0.0

var _player: PlayerController
var _hud: GameHud
var _lightning: LightningController
var _phase_time: float = 0.0
var _look_time: float = 0.0
var _has_flashed: bool = false
## Сколько ещё ждать после первой молнии.
var _bolt_wait: float = INF
var _tween: Tween

@onready var _shaft: MeshInstance3D = $Shaft
@onready var _top: Marker3D = $ShaftTop
@onready var _wind_db: float = wind.volume_db


func _ready() -> void:
	_shaft.hide()
	sculpt.set_instance_shader_parameter(&"silhouette", 1.0)
	set_physics_process(false)


func setup(player: PlayerController, hud: GameHud, lightning: LightningController) -> void:
	_player = player
	_hud = hud
	_lightning = lightning
	set_physics_process(true)


## Первая молния ударила. С этого мига у горгульи нет белого контура: свет встанет уже за силуэтом.
func prepare() -> void:
	_bolt_wait = after_bolt_sec
	if phase == Phase.WAITING:
		sculpt.set_instance_shader_parameter(&"shown", 0.0)


func _physics_process(delta: float) -> void:
	_phase_time += delta
	if phase in [Phase.SHINING, Phase.FADING]:
		# Разрыв стоит над столбом, откуда ни смотри
		sky.set_rent(amount, _player.camera.global_position.direction_to(_top.global_position))
	var distance := _get_distance()
	match phase:
		Phase.WAITING:
			_bolt_wait -= delta
			_look_time = _look_time + delta if distance <= notice_distance and _is_in_sight(look_angle_deg) else 0.0
			if _bolt_wait <= 0.0 and (_look_time >= look_sec or distance <= force_distance):
				_open()
		Phase.SHINING:
			if distance <= fade_distance and _phase_time >= min_hold_sec or _phase_time >= max_shine_sec:
				_fade(fade_sec)
			elif distance <= rush_distance and _phase_time >= rush_hold_sec:
				_fade(rush_fade_sec)
		Phase.DARK:
			if not _has_flashed:
				if _phase_time >= flash_delay_sec and _is_in_sight(flash_angle_deg) or _phase_time >= flash_delay_sec + flash_wait_sec:
					_has_flashed = true
					_phase_time = 0.0
					_lightning.release(self)
					_lightning.strike()
			# Если свет погас сам, мысль ждёт, пока игрок подойдёт
			elif _phase_time >= thought_delay_sec and distance <= thought_distance:
				_hud.show_thought(thought)
				_set_phase(Phase.OVER)
				set_physics_process(false)


func _get_distance() -> float:
	var offset := gargoyle.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length()


func _is_in_sight(angle_deg: float) -> bool:
	var camera := _player.camera
	return not _player.is_reading and rad_to_deg((-camera.global_basis.z).angle_to(gargoyle.global_position - camera.global_position)) <= angle_deg


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0


## До самого распада молния молчит: вспышка осветила бы горгулью спереди и выдала камень.
func _open() -> void:
	_set_phase(Phase.SHINING)
	_lightning.hold(self)
	_shaft.show()
	_run_light(1.0, open_sec)


func _fade(duration: float) -> void:
	_set_phase(Phase.FADING)
	_run_light(0.0, duration)
	_tween.chain().tween_callback(func() -> void:
		_shaft.hide()
		sky.set_rent(0.0, Vector3.FORWARD)
		_set_phase(Phase.DARK)
	)


func _run_light(target: float, duration: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_method(_set_amount, amount, target, duration).set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_hush, hush, target, duration / hush_haste)


func _set_amount(value: float) -> void:
	amount = value
	_shaft.set_instance_shader_parameter(&"strength", value)
	if phase == Phase.FADING:
		sculpt.set_instance_shader_parameter(&"shown", 1.0 - value)
		sculpt.set_instance_shader_parameter(&"silhouette", value)


func _set_hush(value: float) -> void:
	hush = value
	AudioManager.set_storm_hush(value)
	wind.volume_db = _wind_db + wind_hush_db * value
	cloth.set_instance_shader_parameter(&"wind", lerpf(1.0, calm_wind, value))
