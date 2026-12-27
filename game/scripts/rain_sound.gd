class_name RainSound
extends AudioStreamPlayer
## Шум ливня по месту игрока: внизу башни его почти нет, на ярусе 3 он глухо нарастает, в проёмах звонницы громкий, на крыше открыт полностью.
## Место определяют высота глаз в башне, узел RainShelter (кровля над головой) и две метки в лестничной башенке.
## Уровни — Vector2: x — громкость в дБ (0 — полная), y — частота среза фильтра в Гц.

const FILTER_BUS: StringName = &"Rain"

@export var shelter: GPUParticlesCollisionBox3D
## Во время ложного чуда ливень уходит вместе с ветром.
@export var miracle: FalseMiracle
@export_group("Башня")
## Ярус 1, ярус 2, ярус 3, звонница.
@export var tier_levels: Array[Vector2] = [Vector2(-34.0, 350.0), Vector2(-29.0, 500.0), Vector2(-14.0, 900.0), Vector2(-2.5, 9000.0)]
## Между какими высотами глаз один ярус переходит в следующий.
@export var tier_blends: Array[Vector2] = [Vector2(5.5, 8.6), Vector2(12.5, 15.6), Vector2(18.5, 22.0)]
@export_group("Крыша")
@export var roof_level: Vector2 = Vector2(0.0, 20500.0)
## За столько метров от стены звонницы шум открывается полностью.
@export var doorway_depth: float = 0.55
@export_group("Лестничная башенка")
@export var turret_top: Marker3D
@export var turret_bottom: Marker3D
@export var turret_radius: float = 2.0
## У верхней двери камень глушит ливень, к двери во двор шум нарастает.
@export var turret_levels: Array[Vector2] = [Vector2(-13.0, 800.0), Vector2(-5.0, 3500.0)]
@export_group("Плавность")
## Чем больше, тем быстрее звук догоняет игрока.
@export var response: float = 9.0
## Прыжок дальше этого за кадр — возрождение: звук меняется сразу.
@export var jump_distance: float = 3.0
## Затишье ложного чуда: насколько тише ливень и до какой частоты он глохнет. Струи видны и тогда, поэтому совсем он не пропадает.
@export var hush_db: float = -17.0
@export var hush_cutoff_hz: float = 900.0
@export_group("Конец акта")
@export var leave_sec: float = 1.6

var _level: Vector2
var _last_eyes: Vector3 = Vector3.INF
var _is_leaving: bool = false
var _closed_yard_level: Vector2

@onready var _filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(FILTER_BUS), 0)


func _process(delta: float) -> void:
	if get_tree().paused or _is_leaving:
		return
	var eyes := get_viewport().get_camera_3d().global_position
	var target := get_level(eyes)
	var weight := 1.0 if eyes.distance_to(_last_eyes) > jump_distance else 1.0 - exp(-response * delta)
	_last_eyes = eyes
	_level = _blend(_level, target, weight) if weight < 1.0 else target
	volume_db = _level.x + hush_db * miracle.hush
	_filter.cutoff_hz = _level.y * pow(minf(hush_cutoff_hz / _level.y, 1.0), miracle.hush)


## Громкость и срез для такого места глаз.
func get_level(eyes: Vector3) -> Vector2:
	var depth := _get_turret_depth(eyes)
	if depth >= 0.0:
		return _blend(turret_levels[0], turret_levels[1], depth)
	var level := tier_levels[0]
	for i: int in tier_blends.size():
		level = _blend(level, tier_levels[i + 1], clampf(inverse_lerp(tier_blends[i].x, tier_blends[i].y, eyes.y), 0.0, 1.0))
	var offset := (eyes - shelter.global_position).abs() - shelter.size * 0.5
	return _blend(level, roof_level, clampf(maxf(offset.x, offset.z) / doorway_depth, 0.0, 1.0))


## Дверь во двор пошла: ливень слышно так же, как на крыше.
func open_yard() -> void:
	_closed_yard_level = turret_levels[-1]
	turret_levels[-1] = roof_level


## Двор не загрузился, дверь снова закрыта.
func close_yard() -> void:
	turret_levels[-1] = _closed_yard_level
	_is_leaving = false


## Экран гаснет: ливень уходит вместе с ним.
func fade_out() -> void:
	_is_leaving = true
	var tween := create_tween()
	tween.tween_property(self, "volume_db", AudioManager.SILENT_DB, leave_sec)
	tween.tween_callback(stop)


func _exit_tree() -> void:
	_filter.cutoff_hz = AudioManager.OPEN_CUTOFF_HZ


## 0 у верхней двери башенки, 1 у нижней, меньше нуля — игрок не в башенке.
func _get_turret_depth(eyes: Vector3) -> float:
	var offset := eyes - turret_top.global_position
	if Vector2(offset.x, offset.z).length() > turret_radius or offset.y > turret_radius:
		return -1.0
	return clampf(offset.y / (turret_bottom.global_position.y - turret_top.global_position.y), 0.0, 1.0)


## Частота смешивается в логарифмической шкале: так слух воспринимает её равномерно.
func _blend(from: Vector2, to: Vector2, weight: float) -> Vector2:
	return Vector2(lerpf(from.x, to.x, weight), from.y * pow(to.y / from.y, weight))
