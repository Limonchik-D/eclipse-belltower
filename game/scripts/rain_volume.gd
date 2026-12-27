class_name RainVolume
extends Node3D
## Косой ливень: ближние капли частицами и две завесы за ними. Идёт вокруг камеры. Под кровлей звонницы и в лестничной башенке сухо: эти места задают узлы tower и turret.
## Ниже min_height башня закрыта камнем: дождя там нет. Рассвет Акта V разрежает дождь через thinning. Все слои падают по одному вектору ветра.

@export var min_height: float = 21.0
## На сколько выше глаз рождаются ближние капли.
@export var height_above: float = 7.0
@export_group("Порывы ветра")
## Общий ветер: метров вбок (по X и Z мира) на метр падения.
@export var wind: Vector2 = Vector2(0.23, 0.11)
## Во сколько раз ветер слабее в затишье и сильнее на пике порыва.
@export var gust_range: Vector2 = Vector2(0.8, 1.2)
## Средний период порывов, с.
@export var gust_period: float = 6.5
## Доля ближних капель в затишье.
@export_range(0.0, 1.0) var calm_ratio: float = 0.55

@export_group("Сухие места")
@export var tower: GPUParticlesCollisionBox3D
@export var turret: GPUParticlesCollisionBox3D

## Дождь уходит: 0 — идёт, 1 — кончился.
var thinning: float = 0.0:
	set(value):
		thinning = clampf(value, 0.0, 1.0)
		for layer: GeometryInstance3D in [_drops, _sheets[0], _sheets[1]]:
			layer.transparency = thinning

var _time: float = 0.0

@onready var _drops: GPUParticles3D = $Drops
@onready var _fall: ParticleProcessMaterial = _drops.process_material
@onready var _sheets: Array[MeshInstance3D] = [$SheetNear, $SheetFar]


func _ready() -> void:
	for layer: GeometryInstance3D in [_drops, _sheets[0], _sheets[1]]:
		layer.set_instance_shader_parameter(&"tower_min", tower.global_position - tower.size * 0.5)
		layer.set_instance_shader_parameter(&"tower_max", tower.global_position + tower.size * 0.5)
		layer.set_instance_shader_parameter(&"turret_min", turret.global_position - turret.size * 0.5)
		layer.set_instance_shader_parameter(&"turret_max", turret.global_position + turret.size * 0.5)


func _process(delta: float) -> void:
	var eyes := get_viewport().get_camera_3d().global_position
	var is_outside := eyes.y >= min_height and thinning < 1.0
	visible = is_outside
	_drops.emitting = is_outside
	if not is_outside:
		return
	_time += delta
	global_position = eyes
	_drops.position.y = height_above
	# Два несозвучных периода: порывы не повторяются на слух и на глаз
	var turn := TAU * _time / gust_period
	var gust := 0.5 + 0.3 * sin(turn) + 0.2 * sin(turn * 2.63 + 1.1)
	_drops.amount_ratio = lerpf(calm_ratio, 1.0, gust) * (1.0 - thinning)
	var blow := wind * lerpf(gust_range.x, gust_range.y, gust)
	_fall.direction = Vector3(blow.x, -1.0, blow.y)
	for sheet: MeshInstance3D in _sheets:
		sheet.set_instance_shader_parameter(&"gust", gust)
		sheet.set_instance_shader_parameter(&"wind", blow)
