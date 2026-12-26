class_name RainVolume
extends Node3D
## Косой ливень: ближние капли частицами и две завесы за ними. Идёт вокруг камеры, под кровлю звонницы не попадает (узел RainShelter).
## Ниже min_height башня закрыта камнем: дождя там нет.

@export var min_height: float = 19.0
## На сколько выше глаз рождаются ближние капли.
@export var height_above: float = 7.0
@export_group("Порывы ветра")
## Наклон завес в затишье и на пике порыва: метров вбок на метр падения.
@export var slant_range: Vector2 = Vector2(0.16, 0.34)
## Средний период порывов, с.
@export var gust_period: float = 6.5
## Доля ближних капель в затишье.
@export_range(0.0, 1.0) var calm_ratio: float = 0.55

## Сухо от кровли звонницы на столько метров вниз.
@export var dry_depth: float = 12.0

var _time: float = 0.0

@onready var _drops: GPUParticles3D = $Drops
@onready var _sheets: Array[MeshInstance3D] = [$SheetNear, $SheetFar]
@onready var _shelter: GPUParticlesCollisionBox3D = $"../RainShelter"


func _ready() -> void:
	var half := _shelter.size * 0.5
	for layer: GeometryInstance3D in [_drops, _sheets[0], _sheets[1]]:
		# Сухо от пола звонницы до кровли, а не только в самой кровле
		layer.set_instance_shader_parameter(&"shelter_min", _shelter.global_position - Vector3(half.x, dry_depth, half.z))
		layer.set_instance_shader_parameter(&"shelter_max", _shelter.global_position + half)


func _process(delta: float) -> void:
	var eyes := get_viewport().get_camera_3d().global_position
	var is_outside := eyes.y >= min_height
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
	_drops.amount_ratio = lerpf(calm_ratio, 1.0, gust)
	for sheet: MeshInstance3D in _sheets:
		sheet.set_instance_shader_parameter(&"gust", gust)
		sheet.set_instance_shader_parameter(&"slant", lerpf(slant_range.x, slant_range.y, gust))
