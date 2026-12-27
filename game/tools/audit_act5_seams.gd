extends SceneTree
## Базовый аудит стыков Акта V: из мест, где может стоять игрок, лучи идут во все стороны по настоящим треугольникам, включая MultiMesh.
## Щель — луч, который первым встретил изнанку, а камня вплотную за ней нет, или ушёл в пустоту ниже линии холмов: там всегда должна быть земля, ограда или холм.
## Отдельно лучи густо метут стыки: порог башенки, углы ограды, арку, брешь, ворота, склеп, портал и сторожку изнутри.
## Запуск из корня репозитория:
## godot --headless --path game -s res://tools/audit_act5_seams.gd
## Код выхода 1, если щели есть. Состояния арки независимы: -- saved и -- locked можно запустить одновременно. Меши по отдельности проверяет tools/audit_glb.py.

const ACT: String = "res://scenes/acts/Act5_Courtyard_Dawn.tscn"
## Отсюда расходится обход: двор, дорога и комната сторожки.
const SEEDS: Array[Vector3] = [Vector3(28.6, 0.0, -36.0), Vector3(62.9, 0.0, -10.0), Vector3(52.2, 0.1, -50.0)]
const GRID: float = 0.5
const EYES: float = 1.58
const BODY: float = 0.5
## Шаг между местами, откуда смотрим, м, и лучей из каждого.
const SPHERE_STEP: float = 3.0
const SPHERE_RAYS: int = 700
const FAR: float = 330.0
## Изнанка, за которой камень не дальше этого, — утопленный в стену декор, м.
const BACKING: float = 0.9
const SKIN: float = 0.05
## Ниже этого угла над горизонтом, град., луч обязан что-нибудь встретить: холмы поднимаются выше.
const SKYLINE_DEG: float = 1.0
## Соседние лучи должны видеть ту же щель: иначе это погрешность счёта на общем ребре, м.
const CRACK: float = 0.002
## Издалека — шире: щель тоньше половины пикселя кадра 1600×900 глазу не видна. Доля расстояния.
const CRACK_FAR: float = 0.0004
## Стыки: название, середина, половина размера.
const JOINTS: Array[Array] = [
	["порог башенки", Vector3(25.4, 0.6, -39.9), Vector3(1.8, 1.4, 1.8)], ["дренажная арка", Vector3(56.5, 0.9, -41.0), Vector3(0.9, 1.1, 1.3)], ["глухая ограда и кованая", Vector3(56.5, 1.6, -23.6), Vector3(0.8, 1.8, 0.9)],
	["юго-западный угол ограды", Vector3(56.5, 1.6, 4.4), Vector3(0.9, 1.8, 0.9)], ["юго-восточный угол ограды", Vector3(56.2, 1.8, -62.2), Vector3(1.2, 2.0, 1.2)], ["угол ограды у западной дороги", Vector3(56.5, 1.6, 48.4), Vector3(0.9, 1.8, 0.9)], ["брешь", Vector3(56.5, 0.8, -5.6), Vector3(0.7, 0.9, 2.2)],
	["главные ворота", Vector3(37.2, 2.6, 3.6), Vector3(4.8, 2.8, 1.6)], ["ограда у башни собора", Vector3(28.6, 1.6, 4.4), Vector3(0.8, 1.8, 0.8)], ["ограда у нефа", Vector3(23.6, 1.8, -62.2), Vector3(0.8, 2.0, 0.8)], ["склеп", Vector3(47.6, 1.4, -31.6), Vector3(2.4, 1.6, 2.8)], ["неф и трансепт", Vector3(23.6, 4.0, -42.9), Vector3(0.6, 3.8, 0.5)], ["неф и башня", Vector3(23.6, 4.0, -7.0), Vector3(0.6, 3.8, 0.5)], ["сторожка", Vector3(52.4, 1.6, -49.6), Vector3(2.9, 1.9, 3.5)], ["комната сторожки", Vector3(52.4, 1.4, -49.6), Vector3(1.9, 1.4, 2.4)], ["портал трансепта", Vector3(24.2, 2.2, -49.0), Vector3(0.8, 2.3, 2.6)],
	["порог и ступени портала", Vector3(24.3, 0.12, -49.0), Vector3(0.8, 0.22, 2.2)], ["колодец", Vector3(46.4, 0.7, -48.8), Vector3(1.4, 0.8, 1.4)],
]
const JOINT_RAYS: int = 1500
const JOINT_REACH: float = 9.0
## Дождь и след крови прозрачны. Травинки и шипы — сдвоенные листы с зазором 1 мм, между ними луч и проходит. Кромка леса — плоские силуэты за пределами двора. Ткань знамени рисуется с двух сторон.
const SKIPPED: Array[String] = ["Atmosphere", "BloodTrail", "Blood", "ForestA", "ForestB", "Grass", "Brambles", "BreachBlock/Bramble", "GargoyleBanner/Cloth"]

var _space: PhysicsDirectSpaceState3D
var _shells: Dictionary[RID, Dictionary] = {}
var _found: Dictionary[String, Dictionary] = {}
var _rays: int = 0
var _decor: int = 0
## Места экземпляров MultiMesh по имени узла: без окна движок их не хранит, поэтому они читаются из текста сцены.
var _places: Dictionary[String, Array] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var parts := OS.get_cmdline_user_args()
	_read_places()
	for state: String in ["saved", "locked"]:
		if not parts.is_empty() and state not in parts:
			continue
		var act: Node3D = (load(ACT) as PackedScene).instantiate()
		# Скрипт акта поднял бы всю игру: нужна только геометрия
		act.set_script(null)
		act.process_mode = Node.PROCESS_MODE_DISABLED
		act.get_node("Atmosphere").free()
		act.get_node("Yard/DrainageArch/StateLocked").visible = state == "locked"
		act.get_node("Yard/DrainageArch/StateSaved").visible = state == "saved"
		(act.get_node("Road/BreachBlock") as Node3D).visible = state == "locked"
		(act.get_node("Road/BreachBlock/Body/Col") as CollisionShape3D).disabled = state == "saved"
		# Сторожка: содержимое ветки и дверь нараспашку, чтобы смотреть и изнутри
		var lodge: WatchLodge = act.get_node("Yard/Lodge")
		(lodge.get_node("StateSaved") as Node3D).visible = state == "saved"
		(lodge.get_node("StateUntouched") as Node3D).visible = state == "locked"
		(lodge.get_node("Door") as Node3D).rotation_degrees.y = lodge.door_open_deg
		for body: CollisionObject3D in act.find_children("*", "CollisionObject3D", true, false):
			body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		root.add_child(act)
		await physics_frame
		await physics_frame
		_space = root.world_3d.direct_space_state
		var spots := _flood()
		_build_shells(act)
		await physics_frame
		await physics_frame
		var before := _rays
		for i: int in spots.size():
			var turn := Basis(Vector3.UP, i * 1.7)
			for k: int in SPHERE_RAYS:
				var height := 1.0 - 2.0 * (k + 0.5) / SPHERE_RAYS
				var ring := sqrt(1.0 - height * height)
				_cast(spots[i] + Vector3.UP * EYES, turn * Vector3(ring * cos(k * 2.399963), height, ring * sin(k * 2.399963)), "")
		for joint: Array in JOINTS:
			_sweep(joint, spots)
		print("ОБХОД  арка %s: мест %d, лучей %d" % ["открыта" if state == "saved" else "под замком", spots.size(), _rays - before])
		for body: RID in _shells:
			PhysicsServer3D.free_rid(body)
		_shells.clear()
		act.free()
		await physics_frame
	var keys := _found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _found[a].count > _found[b].count)
	for key: String in keys:
		var item := _found[key]
		print("ЩЕЛЬ   %-8s %4d лучей  %s  у %s  глаза %s  %s" % [item.kind, item.count, item.mesh, item.point, item.eyes, item.joint])
	print("ИТОГ  щелей %d, лучей в изнанку декора вплотную к стене %d, лучей %d" % [keys.size(), _decor, _rays])
	quit(0 if keys.is_empty() else 1)


## Места через SPHERE_STEP, куда игрок доходит от начальных точек.
func _flood() -> Array[Vector3]:
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY
	capsule.height = 1.5
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = capsule
	fit.collision_mask = 17
	var seen: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector3] = []
	queue.assign(SEEDS)
	var taken: Dictionary[Vector2i, bool] = {}
	var spots: Array[Vector3] = []
	var index := 0
	while index < queue.size():
		var from := queue[index]
		index += 1
		var cell := Vector2i(roundi(from.x / SPHERE_STEP), roundi(from.z / SPHERE_STEP))
		if not taken.has(cell):
			taken[cell] = true
			spots.append(from)
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var to := from + side * GRID
			var key := Vector2i(roundi(to.x / GRID), roundi(to.z / GRID))
			if seen.has(key):
				continue
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.6, to + Vector3.DOWN * 0.6, 17))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
				continue
			to.y = hit.position.y
			fit.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * 1.06)
			if not _space.intersect_shape(fit, 1).is_empty():
				continue
			seen[key] = true
			queue.append(to)
	return spots


func _read_places() -> void:
	var text := FileAccess.get_file_as_string(ACT)
	var block := RegEx.create_from_string("id=\"MM_(\\w+)\"\\][^\\[]*?buffer = PackedFloat32Array\\(([^)]*)\\)")
	for found: RegExMatch in block.search_all(text):
		var numbers := found.get_string(2).split_floats(", ")
		var places: Array[Transform3D] = []
		for i: int in range(0, numbers.size(), 12):
			places.append(Transform3D(Vector3(numbers[i], numbers[i + 4], numbers[i + 8]), Vector3(numbers[i + 1], numbers[i + 5], numbers[i + 9]), Vector3(numbers[i + 2], numbers[i + 6], numbers[i + 10]), Vector3(numbers[i + 3], numbers[i + 7], numbers[i + 11])))
		_places[found.get_string(1)] = places


## Каждый видимый меш становится телом из своих же треугольников. Экземпляры MultiMesh делят одну форму.
func _build_shells(act: Node3D) -> void:
	for item: GeometryInstance3D in act.find_children("*", "GeometryInstance3D", true, false):
		var path := String(act.get_path_to(item))
		if not item.is_visible_in_tree() or SKIPPED.any(func(part: String) -> bool: return path.contains(part)):
			continue
		var multi := item as MultiMeshInstance3D
		var mesh: Mesh = multi.multimesh.mesh if multi != null else (item as MeshInstance3D).mesh if item is MeshInstance3D else null
		if mesh == null:
			continue
		var places: Array[Transform3D] = [Transform3D.IDENTITY]
		if multi != null:
			places.assign(_places[String(multi.name)])
		var faces := mesh.get_faces()
		for place: Transform3D in places:
			var spot := item.global_transform * place
			var real := spot * faces
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(real)
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_add_shape(body, shape.get_rid())
			PhysicsServer3D.body_set_collision_layer(body, 1 << 20)
			PhysicsServer3D.body_set_collision_mask(body, 0)
			PhysicsServer3D.body_set_space(body, root.world_3d.space)
			_shells[body] = {"mesh": path, "faces": real, "shape": shape}


## Лучи в стык из ближних мест, случайно по его объёму. Узор всегда один и тот же.
func _sweep(joint: Array, spots: Array[Vector3]) -> void:
	var middle: Vector3 = joint[1]
	var eyes: Array[Vector3] = []
	for spot: Vector3 in spots:
		if Vector2(spot.x - middle.x, spot.z - middle.z).length() < JOINT_REACH:
			eyes.append(spot + Vector3.UP * EYES)
	if eyes.is_empty():
		print("ВНИМАНИЕ  к стыку «%s» не подойти" % joint[0])
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in JOINT_RAYS:
		var from := eyes[i % eyes.size()]
		var half: Vector3 = joint[2]
		var to := middle + Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y), rng.randf_range(-half.z, half.z))
		_cast(from, from.direction_to(to), joint[0])


func _cast(from: Vector3, way: Vector3, joint: String) -> void:
	_rays += 1
	var leak := _trace(from, way)
	if leak.is_empty():
		return
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(way)
	var reach := maxf(CRACK, from.distance_to(leak.point) * CRACK_FAR)
	var seen := 0
	for shift: Vector3 in [side, -side, up, -up]:
		seen += int(not _trace(from + shift * reach, way).is_empty())
	if seen < 3:
		return
	if leak.kind == "изнанка":
		_decor += 1
		return
	var key := "%s %s %s" % [leak.kind, leak.mesh, ((leak.point as Vector3) / 0.5).round()]
	if not _found.has(key):
		_found[key] = {"kind": leak.kind, "count": 0, "mesh": leak.mesh, "point": (leak.point as Vector3).snappedf(0.01), "eyes": from.snappedf(0.01), "joint": joint}
	_found[key].count += 1


## Идёт по лучу сквозь изнанки до первой лицевой грани. Пусто — всё в порядке.
func _trace(from: Vector3, way: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + way * FAR, 1 << 20)
	var first := {}
	var hit := _space.intersect_ray(query)
	while not hit.is_empty() and not _is_front(hit, way):
		if first.is_empty():
			first = hit
		query.from = (hit.position as Vector3) + way * 0.001
		hit = _space.intersect_ray(query)
	if hit.is_empty() and way.y < sin(deg_to_rad(SKYLINE_DEG)):
		return {"kind": "пустота", "point": first.position if not first.is_empty() else from + way * 3.0, "mesh": _shells[first.rid].mesh if not first.is_empty() else "—"}
	if first.is_empty():
		return {}
	var gap := INF if hit.is_empty() else (first.position as Vector3).distance_to(hit.position)
	if gap <= SKIN:
		return {}
	return {"kind": "просвет" if gap > BACKING else "изнанка", "point": first.position, "mesh": _shells[first.rid].mesh}


func _is_front(hit: Dictionary, way: Vector3) -> bool:
	var faces: PackedVector3Array = _shells[hit.rid].faces
	var i: int = hit.face_index * 3
	return Plane(faces[i], faces[i + 1], faces[i + 2]).normal.dot(way) < 0.0
