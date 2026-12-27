@tool
class_name StormSky
extends WorldEnvironment
## Грозовое небо Актов IV и V: Чёрное Затмение над крышей, рваные тучи и ветвистая молния. Во вспышку светлеют только кромки туч вокруг разряда,
## а шпиль и аркбутаны остаются на них чёрным силуэтом. Света в сцену небо не даёт.

@export_group("Затмение")
## Высота диска над горизонтом и поворот от оси нефа (восток, -Z) к югу, град. При этих числах диск с крыши не закрывают ни щипец, ни башенка, ни шпиль.
@export_range(0.0, 90.0) var eclipse_elevation_deg: float = 43.0:
	set(value):
		eclipse_elevation_deg = value
		_place_eclipse()
@export_range(-180.0, 180.0) var eclipse_azimuth_deg: float = 36.0:
	set(value):
		eclipse_azimuth_deg = value
		_place_eclipse()
@export_group("Тучи")
## Рассвет Акта V: 0 — сплошная гроза, 1 — тучи разошлись. Меняется плавно, твином.
@export_range(0.0, 1.0) var cloud_clearing: float = 0.0:
	set(value):
		cloud_clearing = value
		_paint_clouds()
## Бледная дождевая дымка над горизонтом: на ней стоят чёрные силуэты холмов и деревьев.
@export_range(0.0, 1.0) var horizon_haze: float = 0.0:
	set(value):
		horizon_haze = value
		_paint_clouds()
## Полоса рассвета у горизонта за собором. Цвет кадру даёт манга-постобработка, и только в небе.
@export_range(0.0, 1.0) var dawn_amber_intensity: float = 0.0:
	set(value):
		dawn_amber_intensity = value
		_paint_clouds()
## Куда смотрит середина полосы: поворот от востока (-Z) к югу, град.
@export_range(-180.0, 180.0) var dawn_azimuth_deg: float = 0.0:
	set(value):
		dawn_azimuth_deg = value
		_paint_clouds()
## Светлый просвет в тучах над западным поворотом дороги: зовёт героя к пригорку. Только ч/б. 0 — его нет.
@export_range(0.0, 1.0) var beacon: float = 0.0:
	set(value):
		beacon = value
		_paint_clouds()
## Где просвет: поворот от востока (-Z) к югу, град.
@export_range(-180.0, 180.0) var beacon_azimuth_deg: float = 180.0:
	set(value):
		beacon_azimuth_deg = value
		_paint_clouds()
@export_group("Молния")
## Разряд бьёт в случайную сторону, но не дальше этого угла от взгляда: иначе половину молний никто бы не увидел.
@export var bolt_spread_deg: float = 45.0
## С какой яркости вспышки виден канал и с какой он горит в полную силу: в отсвете после удара канала уже нет, только тучи.
@export var bolt_range: Vector2 = Vector2(0.55, 0.85)
## Яркость канала, пока лидер ползёт вниз.
@export var leader_bolt: float = 0.4
@export var leader_flash: float = 0.35

## Куда и с каким рисунком ударит ближайшая молния. Пусто — случайно.
var _next_bolt: Vector2 = Vector2.ZERO
var _next_seed: float = 0.0
var _is_leader: bool = false
var _flash: float = 0.0
var _rng := RandomNumberGenerator.new()

@onready var _material: ShaderMaterial = environment.sky.sky_material as ShaderMaterial


func _ready() -> void:
	_rng.randomize()
	_place_eclipse()
	_paint_clouds()


func get_eclipse_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(eclipse_elevation_deg)).rotated(Vector3.UP, -deg_to_rad(eclipse_azimuth_deg))


## Вспышка начинается с нуля: каждый раз новый разряд. Сначала ползёт тонкий лидер, потом канал вспыхивает целиком, с ветвями.
func set_lightning_intensity(intensity: float) -> void:
	if intensity > 0.0 and _flash <= 0.0:
		_aim_bolt()
		_is_leader = true
	if intensity > leader_flash:
		_is_leader = false
	_flash = intensity
	_material.set_shader_parameter(&"lightning_flash", intensity)
	_material.set_shader_parameter(&"bolt", leader_bolt * minf(intensity / leader_flash, 1.0) if _is_leader else smoothstep(bolt_range.x, bolt_range.y, intensity))
	_material.set_shader_parameter(&"bolt_reach", clampf(intensity / leader_flash, 0.0, 0.98) if _is_leader else 1.0)


## Разрыв туч: 0 — его нет, 1 — раскрыт. direction — от камеры к верху столба света.
func set_rent(amount: float, direction: Vector3) -> void:
	_material.set_shader_parameter(&"rent", amount)
	_material.set_shader_parameter(&"rent_direction", direction)


## Больше нуля — тьма сгущается, меньше — печать Затмения поддалась: луна сползает с диска, тучи бледнеют.
func set_dread(amount: float) -> void:
	_material.set_shader_parameter(&"dread", amount)


## Ближайший разряд ударит точно туда, с заданным рисунком ветвей.
func aim_next(direction: Vector3, bolt_seed: float) -> void:
	_next_bolt = Vector2(direction.x, direction.z).normalized()
	_next_seed = bolt_seed


func _aim_bolt() -> void:
	if _next_bolt != Vector2.ZERO:
		_material.set_shader_parameter(&"bolt_heading", _next_bolt)
		_material.set_shader_parameter(&"bolt_seed", _next_seed)
		_next_bolt = Vector2.ZERO
		return
	var camera := get_viewport().get_camera_3d()
	var ahead := -camera.global_basis.z if camera != null else Vector3.FORWARD
	var heading := Vector2(ahead.x, ahead.z).rotated(deg_to_rad(_rng.randf_range(-bolt_spread_deg, bolt_spread_deg))).normalized()
	_material.set_shader_parameter(&"bolt_heading", heading)
	_material.set_shader_parameter(&"bolt_seed", _rng.randf_range(1.0, 60.0))


func _place_eclipse() -> void:
	if environment != null:
		(environment.sky.sky_material as ShaderMaterial).set_shader_parameter(&"eclipse_direction", get_eclipse_direction())


func _paint_clouds() -> void:
	if environment != null:
		var sky_material := environment.sky.sky_material as ShaderMaterial
		sky_material.set_shader_parameter(&"clearing", cloud_clearing)
		sky_material.set_shader_parameter(&"horizon_haze", horizon_haze)
		sky_material.set_shader_parameter(&"dawn_amber", dawn_amber_intensity)
		var azimuth := deg_to_rad(dawn_azimuth_deg)
		sky_material.set_shader_parameter(&"dawn_heading", Vector2(sin(azimuth), -cos(azimuth)))
		var west := deg_to_rad(beacon_azimuth_deg)
		sky_material.set_shader_parameter(&"beacon", beacon)
		sky_material.set_shader_parameter(&"beacon_heading", Vector2(sin(west), -cos(west)))
