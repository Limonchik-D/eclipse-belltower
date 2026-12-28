class_name DawnFinale
extends Node3D
## Конец пути. За оградой просвет в тучах зовёт на запад. Зона Trigger лежит поперёк всей дороги: в ней гроза смолкает, а герой дальше идёт сам. Веки у него смыкаются на ходу,
## и дорогу до пригорка он не помнит: глаза открываются уже у вершины. Он оборачивается к собору, тучи расходятся, и у горизонта проступает единственная полоса рассвета.
## Собор и земля остаются тушью: янтарь лежит только в небе.

## Герой вошёл в зону финала: управление забирает акт.
signal began
## Герой открыл глаза у пригорка: сцена перенесла его по дороге.
signal carried
## Панорама показана, пора гасить кадр.
signal finished

@export_group("Подход")
## Молнии прекращаются сразу, дождь стихает за столько секунд.
@export var rain_fade_sec: float = 4.5
@export var wind_event: StringName = &"DawnWind"
## За столько секунд в тучах раскрывается просвет.
@export var beacon_sec: float = 3.0
@export_group("Последние шаги")
## Взгляд уходит от того, куда смотрел игрок, к верху пригорка, с.
@export var lead_look_sec: float = 1.6
## Дольше этого герой к пригорку не идёт: даже если он за что-то зацепился, разворот начнётся.
@export var walk_limit_sec: float = 5.0
## Веки: через сколько секунд после начала смыкаются, как быстро, сколько стоит темнота и как быстро открываются.
@export var blink_delay: float = 1.6
@export var blink_close_sec: float = 0.65
@export var blink_hold_sec: float = 0.35
@export var blink_open_sec: float = 0.9
@export var blink_event: StringName = &"TiredGasp"
@export_group("Разворот")
## За столько метров до пригорка герой начинает оборачиваться.
@export var reach_distance: float = 2.6
## Мягкий поворот к собору и последние шаги на пригорок, с.
@export var turn_sec: float = 2.0
@export var lantern_drop: float = 0.95
@export var soothe_sec: float = 4.0
@export var breath_event: StringName = &"CalmBreath"
@export var breath_fade_sec: float = 3.0
## Угол обзора на панораме, град.: собор целиком и янтарная полоса по обе стороны от него.
@export var panorama_fov: float = 62.0
@export_group("Рассвет")
@export var dawn_delay: float = 1.0
@export var dawn_sec: float = 6.5
## Бледный утренний свет на соборе и дороге.
@export var dawn_light_energy: float = 0.62
@export_group("Панорама")
## Чистый кадр без текста после того, как рассвет раскрылся, с.
@export var panorama_sec: float = 5.5

var is_begun: bool = false

var _player: PlayerController
var _wounded: WoundedState
var _lightning: LightningController
var _rain: RainVolume
var _rain_sound: AudioStreamPlayer
var _walk_time: float = 0.0

@export_group("Узлы")
@export var sky: StormSky
@export var glow: DirectionalLight3D
@export var spot: Marker3D
## Здесь герой приходит в себя и делает последние шаги к spot.
@export var wake_spot: Marker3D
@onready var _look_spot: Marker3D = $CathedralSpot
@onready var _trigger: Area3D = $Trigger
@onready var _from_breach: CollisionShape3D = $Trigger/FromBreach
@onready var _from_arch: CollisionShape3D = $Trigger/FromArch
@onready var _blink: CanvasLayer = $Blink
@onready var _eyelids: ShaderMaterial = ($Blink/Eyelids as ColorRect).material


func _ready() -> void:
	set_physics_process(false)


func setup(player: PlayerController, wounded: WoundedState, lightning: LightningController, rain: RainVolume, rain_sound: AudioStreamPlayer) -> void:
	_player = player
	_wounded = wounded
	_lightning = lightning
	_rain = rain
	_rain_sound = rain_sound
	set_physics_process(true)


## От арки до пригорка вдвое дальше, чем от бреши, поэтому и зона финала там ближе. Границы обеих — узлы Trigger.
func set_way(is_from_arch: bool) -> void:
	_from_arch.disabled = not is_from_arch
	_from_breach.disabled = is_from_arch


func _physics_process(delta: float) -> void:
	var way := spot.global_position - _player.global_position
	way.y = 0.0
	if is_begun:
		_walk_time += delta
		_player.guided_way = way.normalized()
		if way.length() <= reach_distance or _walk_time >= walk_limit_sec:
			_turn_back()
		return
	# Опрос, а не сигнал входа: кто вошёл с открытой книжкой, начнёт финал, как только её закроет
	if _player.controls_enabled and not _player.is_reading and _trigger.overlaps_body(_player):
		_begin()


## Прошлый рассвет не должен остаться в следующей игре.
func _exit_tree() -> void:
	_set_dawn(0.0)
	if is_begun and is_instance_valid(_player):
		_player.guided_way = Vector3.ZERO
		_player.set_zoom(0.0, panorama_fov)


## Герой выбрался за ограду: над поворотом дороги светлеет.
func open_beacon() -> void:
	create_tween().tween_property(sky, "beacon", 1.0, beacon_sec).set_trans(Tween.TRANS_SINE)


func _hush_storm() -> void:
	_lightning.hold(self)
	AudioManager.play_ambience(wind_event)
	var tween := create_tween().set_parallel()
	tween.tween_property(_rain_sound, "volume_db", AudioManager.SILENT_DB, rain_fade_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_rain, "thinning", 1.0, rain_fade_sec)


## Управление у сцены, герой хромает к пригорку сам.
func _begin() -> void:
	is_begun = true
	_hush_storm()
	began.emit()
	_player.steer_look(spot.global_position, lead_look_sec)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(blink_delay)
	tween.tween_callback(AudioManager.play.bind(blink_event))
	tween.tween_callback(_blink.show)
	tween.tween_method(_set_eyes, 1.0, 0.0, blink_close_sec)
	tween.tween_callback(_carry)
	tween.tween_interval(blink_hold_sec)
	tween.tween_method(_set_eyes, 0.0, 1.0, blink_open_sec)
	tween.tween_callback(_blink.hide)


## В темноте: последние метры дороги герой прошёл, не помня как.
func _carry() -> void:
	_player.stop_steering()
	_player.place_at(wake_spot.global_transform)
	carried.emit()


func _set_eyes(openness: float) -> void:
	_eyelids.set_shader_parameter(&"openness", openness)


## Последние шаги: разворот к собору и рассвет.
func _turn_back() -> void:
	set_physics_process(false)
	_player.guided_way = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_wounded.soothe(soothe_sec)
	AudioManager.fade_in(breath_event, breath_fade_sec)
	# Взгляд рассчитан с места, где герой остановится: качание шага к тому времени уляжется, камера вернётся к голове
	var stand := _player.global_position
	stand.x = spot.global_position.x
	stand.z = spot.global_position.z
	stand.y = spot.global_position.y - _player.head.position.y
	_player.steer_look(_look_spot.global_position + _player.global_position - stand, turn_sec)
	var turn := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_property(_player, "global_position", stand, turn_sec)
	turn.tween_property(_player.camera, "position", Vector3.ZERO, turn_sec)
	turn.tween_property(_player.camera, "rotation", Vector3.ZERO, turn_sec)
	turn.tween_property(_player, "burden_lantern_drop", lantern_drop, turn_sec)
	turn.tween_method(_player.set_zoom.bind(panorama_fov), 0.0, 1.0, turn_sec + dawn_sec * 0.5)
	var dawn := create_tween()
	dawn.tween_interval(dawn_delay)
	dawn.tween_method(_set_dawn, 0.0, 1.0, dawn_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	dawn.parallel().tween_property(glow, "light_energy", dawn_light_energy, dawn_sec).set_trans(Tween.TRANS_SINE)
	dawn.tween_interval(panorama_sec)
	dawn.tween_callback(finished.emit)


func _set_dawn(amount: float) -> void:
	ChapterManager.dawn_amber_intensity = amount
	sky.cloud_clearing = amount
	sky.dawn_amber_intensity = ChapterManager.dawn_amber_intensity
