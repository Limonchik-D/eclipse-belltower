class_name BloodTrail
extends Node3D
## След раненого: редкие капли за спиной игрока. Пул кольцевой: самая старая капля переезжает вперёд.

@export var splash_scene: PackedScene
## Капля падает раз в столько метров пути: от x до y.
@export var spacing: Vector2 = Vector2(1.4, 1.8)
## Больше капель на земле не бывает.
@export_range(1, 120) var pool_size: int = 110
@export var drop_size: Vector2 = Vector2(0.50, 0.85)
## Мостовая: рядом с камнем капля попадает на него. На белом камне её видно издалека, а под ним она бы пропала.
@export var cobbles: MultiMeshInstance3D
@export var cobble_reach: float = 0.26
@export var cobble_drop_size: float = 0.55
## Капли ложатся со стороны раны: на столько метров вбок от середины следа и с таким разбросом.
@export var side: float = 0.10
@export var scatter: float = 0.12
## Края пятна не должны расходиться с землёй больше чем на столько метров.
@export var height_tolerance: float = 0.035
## Не легло — капля падает чуть дальше, через столько метров.
@export var retry_distance: float = 0.15
## Каждая следующая капля чуть выше прежней, чтобы они не мерцали. Слои идут по кругу.
@export var layer_count: int = 8
@export_flags_3d_physics var floor_mask: int = 1

## Сколько капель упало за всё время.
var laid_count: int = 0

var _player: PlayerController
var _ground: VisibleGround
var _ground_model: Node3D
var _pool: Array[BloodSplash] = []
var _last_spot: Vector3
var _next_step: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


func setup(player: PlayerController, ground: VisibleGround, ground_model: Node3D) -> void:
	_player = player
	_ground = ground
	_ground_model = ground_model
	restart()
	set_physics_process(true)


## След начинается отсюда заново: игрока перенесла сцена.
func restart() -> void:
	_last_spot = _player.global_position
	_next_step = _rng.randf_range(spacing.x, spacing.y)


## Капля в указанном месте, на ближайшем камне или на земле рядом.
func spill_at(spot: Vector3) -> void:
	_spill(spot, drop_size.y)


func _physics_process(_delta: float) -> void:
	if not _player.is_on_floor():
		return
	var spot := _player.global_position
	if Vector2(spot.x - _last_spot.x, spot.z - _last_spot.z).length() < _next_step:
		return
	var aside := _player.global_basis.x * (side + _rng.randf_range(-scatter, scatter))
	if _spill(spot + aside, _rng.randf_range(drop_size.x, drop_size.y)):
		_last_spot = spot
		_next_step = _rng.randf_range(spacing.x, spacing.y)
	else:
		_next_step += retry_distance


## Ложь — земля здесь слишком неровная или лужа: капля висела бы.
func _spill(spot: Vector3, size: float) -> bool:
	var stone := _find_cobble(spot)
	if stone != Transform3D():
		_lay(stone, cobble_drop_size)
		return true
	while size >= drop_size.x * 0.36:
		var place := _find_place(spot, size)
		if place != Transform3D():
			_lay(place, size)
			return true
		size *= 0.75
	return false


func _lay(place: Transform3D, size: float) -> void:
	_take_splash().lay(place.origin, place.basis.y, size, _rng.randf_range(0.0, 100.0), laid_count % layer_count)
	laid_count += 1


## Верх ближайшего камня мостовой. Пустой Transform3D — рядом нет ни одного.
func _find_cobble(spot: Vector3) -> Transform3D:
	var nearest := cobble_reach
	var found := Transform3D()
	for i: int in cobbles.multimesh.instance_count:
		var stone := cobbles.multimesh.get_instance_transform(i)
		var distance := Vector2(stone.origin.x - spot.x, stone.origin.z - spot.z).length()
		if distance < nearest:
			nearest = distance
			var top := stone * Vector3(0.0, cobbles.multimesh.mesh.get_aabb().end.y, 0.0)
			found = Transform3D(Basis(Quaternion(Vector3.UP, stone.basis.y.normalized())), top)
	return found


## Точка и наклон земли под пятном: плоскость через восемь точек края. Пустой Transform3D — не лечь.
func _find_place(spot: Vector3, size: float) -> Transform3D:
	if _ground.is_water(spot):
		return Transform3D()
	var edge: Array[Vector3] = []
	var center := Vector3.ZERO
	for turn: int in 8:
		var point := spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 8.0) * size * 0.5
		point.y = _get_height(point)
		if is_nan(point.y):
			return Transform3D()
		edge.append(point)
		center += point / 8.0
	var normal := (edge[2] - edge[6]).cross(edge[0] - edge[4]).normalized()
	if normal.y < 0.0:
		normal = -normal
	var plane := Plane(normal, center)
	for point: Vector3 in edge:
		if absf(plane.distance_to(point)) > height_tolerance:
			return Transform3D()
	# Внутри тоже: гребень колеи проходит между точками края
	for turn: int in 9:
		var point := spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 8.0) * size * (0.3 if turn < 8 else 0.0)
		point.y = _get_height(point)
		if is_nan(point.y) or absf(plane.distance_to(point)) > height_tolerance:
			return Transform3D()
	return Transform3D(Basis(Quaternion(Vector3.UP, normal)), center)


## На земле верна картинка, на ступенях и камне под аркой — коллизия.
func _get_height(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.6, floor_mask, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return NAN
	return _ground.get_height(at) if _ground_model.is_ancestor_of(hit.collider as Node) else (hit.position as Vector3).y


func _take_splash() -> BloodSplash:
	if _pool.size() < pool_size:
		var splash := splash_scene.instantiate() as BloodSplash
		add_child(splash)
		_pool.append(splash)
		return splash
	return _pool[laid_count % pool_size]
