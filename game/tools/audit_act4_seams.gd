extends SceneTree
## Аудит щелей Акта IV: из каждого места, куда может встать игрок, лучи идут во все стороны и вплотную к каждому открытому краю кладки.
## Щель — это луч, который первым встретил изнанку грани (она не рисуется, сквозь неё видно насквозь) или ушёл в пустоту там, где пустоты нет.
## Запуск из корня репозитория:
## godot --headless --path game -s res://tools/audit_act4_seams.gd
## С окном (без --headless) дополнительно снимает контрольные камеры ложными цветами: изнанка розовая, пустота зелёная. Снимки ложатся в папку после --shots=.
## Код выхода 1, если щели есть. Меши по отдельности проверяет tools/audit_glb.py.

const ACT: String = "res://scenes/acts/Act4_Belltower_Roof.tscn"
## Отсюда расходится обход мест, где игрок может стоять: ярусы, звонница, крыша, башенка.
const SEEDS: Array[Vector3] = [Vector3(0.0, 0.0, -4.25), Vector3(3.0, 7.0, -3.5), Vector3(-2.8, 14.0, -4.3), Vector3(3.6, 21.0, -3.6), Vector3(4.55, 21.0, -12.0), Vector3(16.85, 21.0, -36.0)]
const GRID: float = 0.25
## Глаза игрока и тело. Радиус чуть меньше настоящего 0.56: взгляд вплотную к стене тоже проверяется.
const EYES: float = 1.58
const BODY: float = 0.5
## Лучей во все стороны из одного места и шаг между такими местами, м.
const SPHERE_RAYS: int = 900
const SPHERE_STEP: float = 0.75
const FAR: float = 130.0
## Щель уже этого между изнанкой и камнем за ней глазу не видна, м.
const SKIN: float = 0.05
## За изнанкой декора стена не дальше этого: видно камень, а не дыру. Такие места только считаются, м.
const BACKING: float = 0.9
## Ближе этого к глазам — камера вошла в сам предмет (распахнутая створка коллизии не имеет), а не щель, м.
const HEAD: float = 0.2
## Такие места считаются, но щелями не являются.
const HARMLESS: Array[String] = ["изнанка", "внутри"]
## Настоящую щель видно и на столько в стороне: уже полутора миллиметров не разглядеть, м.
const CRACK: float = 0.0015
## К открытому краю лучи идут из ближних мест, мимо края с обеих сторон, м.
const EDGE_REACH: float = 6.0
const EDGE_OFFSET: float = 0.006
const EDGE_EYES: int = 3
## Ниже этого уровня глаз пустоты быть не должно нигде; выше — только если взгляд идёт круто вниз.
const OPEN_AIR: float = 20.0
const STEEP: float = -0.5
## Глаза ниже: крыша не рисуется (roof_visible_height акта).
const ROOF_SEEN: float = 17.0
## Половина зала башни и высоты, между которыми в стенах звонницы стоят открытые проёмы, м.
const HALL: float = 5.5
const OPENINGS: Vector2 = Vector2(22.1, 28.4)
const LAYER_TOWER: int = 1 << 20
const LAYER_ROOF: int = 1 << 21
## Живое, полупрозрачное и эффекты: щелями не бывают.
const SKIPPED: Array[String] = ["FacelessBellringer", "NoviceLight", "Atmosphere", "FalseMiracle", "BloodTrail", "MasonMark", "Splashes", "EclipseSeal"]
## Контрольные камеры: название, глаза, цель, угол обзора.
const CAMERAS: Array[Array] = [
	["yard_door_down", Vector3(17.35, 18.4, -41.85), Vector3(17.02, 16.82, -42.2), 75.0],
	["yard_door_low", Vector3(17.45, 17.05, -41.6), Vector3(17.0, 16.85, -42.1), 60.0],
	["yard_door_side", Vector3(17.0, 17.6, -41.5), Vector3(17.45, 16.85, -42.05), 60.0],
	["roof_door_inside", Vector3(4.3, 22.58, -5.1), Vector3(4.3, 21.0, -5.8), 75.0],
	["roof_door_low", Vector3(4.3, 21.2, -4.8), Vector3(4.3, 21.0, -5.8), 60.0],
	["roof_door_outside", Vector3(4.3, 22.58, -7.6), Vector3(4.3, 21.0, -6.7), 75.0],
	["tower_gate", Vector3(0.0, 1.58, -5.6), Vector3(0.0, 0.0, -7.4), 80.0],
	["turret_entrance", Vector3(16.85, 22.58, -38.2), Vector3(16.85, 21.0, -39.3), 80.0],
]
const SHOT_SIZE: Vector2i = Vector2i(960, 720)
## %s — цвет изнанки: у материалов, которые рисуются с обеих сторон, она не дыра.
const FALSE_COLOUR: String = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;\nvoid fragment() { vec3 stone = vec3(0.02 + 0.3 * abs(dot(NORMAL, VIEW))); ALBEDO = FRONT_FACING ? stone : %s; }"

var _act: Node3D
var _cameras: Array[Array] = CAMERAS
var _space: PhysicsDirectSpaceState3D
## Щели по местам: ключ — имя меша и ячейка 0.5 м.
var _found: Dictionary[String, Dictionary] = {}
## Тело аудита → меш, треугольники и видны ли они с обеих сторон.
var _shells: Dictionary[RID, Dictionary] = {}
var _rays: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for is_open: bool in [false, true]:
		# Состояния независимы: -- closed и -- open можно запустить одновременно
		if ("open" if not is_open else "closed") in OS.get_cmdline_user_args():
			continue
		_act = (load(ACT) as PackedScene).instantiate()
		# Скрипт акта поднял бы всю игру: нужна только геометрия
		_act.set_script(null)
		_act.process_mode = Node.PROCESS_MODE_DISABLED
		_act.get_node("Atmosphere/StormRain").free()
		for body: CollisionObject3D in _act.find_children("*", "CollisionObject3D", true, false):
			body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		root.add_child(_act)
		if is_open:
			_act.get_node("Tower/TowerClockwork").call(&"lower_at_once")
			_act.get_node("Interactables/RoofDoor").call(&"stand_open")
			(_act.get_node("Roof/StairTurret/YardLeaf") as Node3D).rotate_y(deg_to_rad(26.0))
		await physics_frame
		await physics_frame
		_space = root.world_3d.direct_space_state
		var spots := _flood()
		var edges := _build_shells()
		await physics_frame
		await physics_frame
		var before := _rays
		# С окном только камеры: лучи одинаковы и без него
		if DisplayServer.get_name() == "headless":
			_look_around(spots)
			_look_at_edges(spots, edges)
		print("ОБХОД  %s: мест %d, открытых краёв у мешей %d, лучей %d" % ["трап лежит, двери открыты" if is_open else "трап поднят, двери закрыты", spots.size(), edges.size(), _rays - before])
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
				await _shoot(arg.trim_prefix("--shots="), "open" if is_open else "closed")
		for body: RID in _shells:
			PhysicsServer3D.free_rid(body)
		_shells.clear()
		_act.free()
		await physics_frame
	var keys := _found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _found[a].count > _found[b].count)
	var holes := 0
	for key: String in keys:
		var item := _found[key]
		if item.kind not in HARMLESS:
			holes += 1
		print("%s  %-8s %5d лучей  %s  у %s  глаза %s" % ["ДЕКОР" if item.kind in HARMLESS else "ЩЕЛЬ ", item.kind, item.count, item.mesh, item.point, item.eyes])
	print("ИТОГ  щелей %d, мест с изнанкой декора вплотную к стене %d, лучей %d" % [holes, keys.size() - holes, _rays])
	quit(0 if holes == 0 else 1)


## Все места, куда игрок доходит от начальных точек: пол под ногами пологий, тело помещается.
func _flood() -> Array[Vector3]:
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY
	capsule.height = 1.5
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = capsule
	fit.collision_mask = 17
	var seen: Dictionary[Vector3i, bool] = {}
	var found: Array[Vector3] = []
	found.assign(SEEDS)
	var index := 0
	while index < found.size():
		var from := found[index]
		index += 1
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var to := from + side * GRID
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.6, to + Vector3.DOWN * 0.6, 17))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			to.y = hit.position.y
			var key := Vector3i(roundi(to.x / GRID), roundi(to.y / 0.5), roundi(to.z / GRID))
			if seen.has(key) or absf(to.y - from.y) > 0.25:
				continue
			fit.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * (0.26 + 0.75))
			if not _space.intersect_shape(fit, 1).is_empty():
				continue
			seen[key] = true
			found.append(to)
	return found


## Каждый видимый меш становится телом из своих же треугольников. Возвращает открытые края мешей: середина и направление.
func _build_shells() -> Array[Array]:
	var edges: Array[Array] = []
	var open_edges: Dictionary[Mesh, PackedVector3Array] = {}
	for mesh: MeshInstance3D in _act.find_children("*", "MeshInstance3D", true, false):
		var path := String(_act.get_path_to(mesh))
		if mesh.mesh == null or not mesh.is_visible_in_tree() or SKIPPED.any(func(part: String) -> bool: return path.contains(part)):
			continue
		if not open_edges.has(mesh.mesh):
			open_edges[mesh.mesh] = _get_open_edges(mesh.mesh.get_faces())
		var ends := mesh.global_transform * open_edges[mesh.mesh]
		for i: int in range(0, ends.size(), 2):
			edges.append([(ends[i] + ends[i + 1]) * 0.5, (ends[i + 1] - ends[i]).normalized()])
		for surface: int in mesh.mesh.get_surface_count():
			var faces := mesh.global_transform * _get_surface_faces(mesh.mesh, surface)
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_add_shape(body, shape.get_rid())
			PhysicsServer3D.body_set_collision_layer(body, LAYER_ROOF if path.begins_with("Roof/") else LAYER_TOWER)
			PhysicsServer3D.body_set_collision_mask(body, 0)
			PhysicsServer3D.body_set_space(body, root.world_3d.space)
			_shells[body] = {"mesh": path, "faces": faces, "two_sided": _is_two_sided(mesh.get_active_material(surface)), "shape": shape}
	return edges


func _get_surface_faces(mesh: Mesh, surface: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_INDEX] == null:
		return vertices
	var faces := PackedVector3Array()
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		faces.append(vertices[index])
	return faces


func _is_two_sided(material: Material) -> bool:
	if material is BaseMaterial3D:
		return (material as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
	return material is ShaderMaterial and (material as ShaderMaterial).shader.code.contains("cull_disabled")


## Рёбра без встречного, парами точек.
func _get_open_edges(faces: PackedVector3Array) -> PackedVector3Array:
	var ids: Dictionary[Vector3i, int] = {}
	var balance: Dictionary[Vector2i, int] = {}
	var ends: Dictionary[Vector2i, Vector2i] = {}
	for i: int in range(0, faces.size(), 3):
		for k: int in 3:
			var a := _get_id(ids, faces[i + k])
			var b := _get_id(ids, faces[i + (k + 1) % 3])
			if a == b:
				continue
			var key := Vector2i(mini(a, b), maxi(a, b))
			balance[key] = balance.get(key, 0) + (1 if a < b else -1)
			ends[key] = Vector2i(i + k, i + (k + 1) % 3)
	var open := PackedVector3Array()
	for key: Vector2i in balance:
		if balance[key] != 0:
			open.append(faces[ends[key].x])
			open.append(faces[ends[key].y])
	return open


func _get_id(ids: Dictionary[Vector3i, int], point: Vector3) -> int:
	var key := Vector3i((point * 2000.0).round())
	if not ids.has(key):
		ids[key] = ids.size()
	return ids[key]


## Во все стороны, из мест через SPHERE_STEP. Узор лучей в каждом месте повёрнут по-своему.
func _look_around(spots: Array[Vector3]) -> void:
	var taken: Dictionary[Vector3i, bool] = {}
	for spot: Vector3 in spots:
		var key := Vector3i((spot / SPHERE_STEP).round())
		if taken.has(key):
			continue
		taken[key] = true
		var turn := Basis(Vector3.UP, taken.size() * 1.7) * Basis(Vector3.RIGHT, taken.size() * 0.9)
		for i: int in SPHERE_RAYS:
			var height := 1.0 - 2.0 * (i + 0.5) / SPHERE_RAYS
			var angle := i * 2.399963
			_cast(spot + Vector3.UP * EYES, turn * Vector3(sqrt(1.0 - height * height) * cos(angle), height, sqrt(1.0 - height * height) * sin(angle)))


## Вплотную к открытым краям: щель всегда начинается у края.
func _look_at_edges(spots: Array[Vector3], edges: Array[Array]) -> void:
	var cells: Dictionary[Vector3i, Array] = {}
	for spot: Vector3 in spots:
		var cell := Vector3i((spot / EDGE_REACH).floor())
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(spot + Vector3.UP * EYES)
	for edge: Array in edges:
		var middle: Vector3 = edge[0]
		var home := Vector3i(((middle - Vector3.UP * EYES) / EDGE_REACH).floor())
		var eyes: Array[Vector3] = []
		for x: int in [-1, 0, 1]:
			for y: int in [-1, 0, 1]:
				for z: int in [-1, 0, 1]:
					for point: Vector3 in cells.get(home + Vector3i(x, y, z), []):
						if point.distance_to(middle) < EDGE_REACH:
							eyes.append(point)
		if eyes.is_empty():
			continue
		for i: int in EDGE_EYES:
			var from := eyes[(eyes.size() - 1) * i / maxi(EDGE_EYES - 1, 1)]
			var way := from.direction_to(middle)
			var side := way.cross(edge[1]).normalized() * EDGE_OFFSET
			_cast(from, from.direction_to(middle + side))
			_cast(from, from.direction_to(middle - side))


func _cast(from: Vector3, way: Vector3) -> void:
	_rays += 1
	var leak := _trace(from, way)
	if leak.is_empty():
		return
	# Луч, прошедший точно по шву двух граней, — погрешность счёта: настоящую щель видят и соседние лучи
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(way)
	var seen := 0
	for shift: Vector3 in [side, -side, up, -up]:
		seen += int(not _trace(from + shift * CRACK, way).is_empty())
	if seen >= 3:
		_note(leak.kind, from, leak.point, leak.mesh)


## Идёт по лучу сквозь изнанки до первой лицевой грани. Пусто — всё в порядке.
func _trace(from: Vector3, way: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + way * FAR, LAYER_TOWER | (LAYER_ROOF if from.y >= ROOF_SEEN else 0))
	var first := {}
	var hit := _space.intersect_ray(query)
	while not hit.is_empty() and not _is_front(hit, way):
		if first.is_empty():
			first = hit
		query.from = (hit.position as Vector3) + way * 0.001
		hit = _space.intersect_ray(query)
	if first.is_empty():
		if hit.is_empty() and (from.y < OPEN_AIR or way.y < STEEP) and not _is_through_opening(from, way):
			return {"kind": "пустота", "point": _get_wall_point(from, way), "mesh": "—"}
		return {}
	var gap := INF if hit.is_empty() else (first.position as Vector3).distance_to(hit.position)
	if gap <= SKIN:
		return {}
	if from.distance_to(first.position) < HEAD:
		return {"kind": "внутри", "point": first.position, "mesh": _shells[first.rid].mesh}
	return {"kind": "просвет" if gap > BACKING else "изнанка", "point": first.position, "mesh": _shells[first.rid].mesh}


## Снизу сквозь колодец видны проёмы звонницы, а в них небо: это не щель.
func _is_through_opening(from: Vector3, way: Vector3) -> bool:
	if from.y > OPEN_AIR:
		return false
	var reach := minf((HALL * signf(way.x) - from.x) / way.x if way.x != 0.0 else INF, (HALL * signf(way.z) - from.z) / way.z if way.z != 0.0 else INF)
	var height := from.y + way.y * reach
	return height > OPENINGS.x and height < OPENINGS.y


## Где луч уходит в пустоту: у стены башни или пола под ногами.
func _get_wall_point(from: Vector3, way: Vector3) -> Vector3:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * FAR, 17))
	return hit.position if not hit.is_empty() else from + way * 3.0


func _is_front(hit: Dictionary, way: Vector3) -> bool:
	var shell := _shells[hit.rid]
	if shell.two_sided:
		return true
	var faces: PackedVector3Array = shell.faces
	var i: int = hit.face_index * 3
	return Plane(faces[i], faces[i + 1], faces[i + 2]).normal.dot(way) < 0.0


func _note(kind: String, from: Vector3, point: Vector3, mesh: String) -> void:
	var key := "%s %s %s" % [kind, mesh, (point / 0.5).round()]
	if not _found.has(key):
		_found[key] = {"kind": kind, "count": 0, "mesh": mesh, "point": point.snappedf(0.01), "eyes": from.snappedf(0.01)}
	_found[key].count += 1


## Ложные цвета: изнанка розовая, пустота зелёная.
func _shoot(folder: String, state: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var hollow := _get_paint("vec3(1.0, 0.0, 1.0)")
	var solid := _get_paint("stone")
	for item: GeometryInstance3D in _act.find_children("*", "GeometryInstance3D", true, false):
		var path := String(_act.get_path_to(item))
		if SKIPPED.any(func(part: String) -> bool: return path.contains(part)):
			item.hide()
		var mesh := item as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			item.material_override = solid
			continue
		var is_solid: Array[bool] = []
		for surface: int in mesh.mesh.get_surface_count():
			is_solid.append(_is_two_sided(mesh.get_active_material(surface)))
		mesh.material_override = null
		for surface: int in is_solid.size():
			mesh.set_surface_override_material(surface, solid if is_solid[surface] else hollow)
	var sky := _act.get_node("StormSky") as WorldEnvironment
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color.GREEN
	root.size = SHOT_SIZE
	var camera := Camera3D.new()
	camera.near = 0.05
	camera.far = FAR
	root.add_child(camera)
	camera.make_current()
	for view: Array in _cameras:
		camera.fov = view[3]
		camera.look_at_from_position(view[1], view[2])
		(_act.get_node("Roof") as Node3D).visible = (view[1] as Vector3).y >= ROOF_SEEN
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder.path_join("%s_%s.png" % [view[0], state]))
		var count := Vector2i.ZERO
		for x: int in range(0, image.get_width(), 2):
			for y: int in range(0, image.get_height(), 2):
				var dot := image.get_pixel(x, y)
				count.x += int(dot.r > 0.9 and dot.g < 0.1 and dot.b > 0.9)
				count.y += int(dot.g > 0.9 and dot.r < 0.1 and dot.b < 0.1)
		print("КАМЕРА  %s, %s: изнанка %d, пустота %d точек" % [view[0], state, count.x, count.y])
	camera.free()


func _get_paint(back: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = FALSE_COLOUR % back
	return paint
