class_name DawnFinale
extends Node3D
## Конец пути. На подходе к пригорку гроза смолкает; на самом пригорке герой оборачивается к собору, тучи расходятся, и у горизонта проступает единственная полоса рассвета.
## Собор и земля остаются тушью: янтарь лежит только в небе.

## Герой обернулся: управление забирает акт.
signal began
## Панорама показана, пора гасить кадр.
signal finished

@export_group("Подход")
## За столько метров до пригорка молнии прекращаются и дождь начинает стихать.
@export var hush_distance: float = 13.0
@export var rain_fade_sec: float = 4.5
@export var wind_event: StringName = &"DawnWind"
@export_group("Разворот")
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

var is_hushed: bool = false
var is_begun: bool = false

var _player: PlayerController
var _wounded: WoundedState
var _lightning: LightningController
var _rain: RainVolume
var _rain_sound: AudioStreamPlayer

@export_group("Узлы")
@export var sky: StormSky
@export var glow: DirectionalLight3D
@export var spot: Marker3D
@onready var _look_spot: Marker3D = $CathedralSpot


func _ready() -> void:
	set_physics_process(false)


func setup(player: PlayerController, wounded: WoundedState, lightning: LightningController, rain: RainVolume, rain_sound: AudioStreamPlayer) -> void:
	_player = player
	_wounded = wounded
	_lightning = lightning
	_rain = rain
	_rain_sound = rain_sound
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	var way := spot.global_position - _player.global_position
	var distance := Vector2(way.x, way.z).length()
	if not is_hushed and distance <= hush_distance:
		_hush_storm()
	if distance <= reach_distance and _player.controls_enabled and not _player.is_reading:
		_begin()


## Прошлый рассвет не должен остаться в следующей игре.
func _exit_tree() -> void:
	_set_dawn(0.0)
	if is_begun and is_instance_valid(_player):
		_player.set_zoom(0.0, panorama_fov)


func _hush_storm() -> void:
	is_hushed = true
	_lightning.hold(self)
	AudioManager.play_ambience(wind_event)
	var tween := create_tween().set_parallel()
	tween.tween_property(_rain_sound, "volume_db", AudioManager.SILENT_DB, rain_fade_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_rain, "thinning", 1.0, rain_fade_sec)


func _begin() -> void:
	is_begun = true
	set_physics_process(false)
	if not is_hushed:
		_hush_storm()
	began.emit()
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
