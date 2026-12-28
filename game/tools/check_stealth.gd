extends SceneTree
## Автопроверка стелса Звонаря: погоня у колонны, вокруг канделябров и паломников, что он замечает за спиной и сбоку, лязг цепей на печати, вспышки молнии,
## полный обход нефа, приход к печатям, подъём на второй этаж по обеим башням, вспышка сквозь аркады эмпор, верхний патруль, осада трифория, обе ветки Послушника, прут, «тихий чекпоинт» печатей и мысль о Звонаре. Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_stealth.gd
## С --fixed-fps 60 каждый кадр — ровно 1/60 с игрового времени, и проверка идёт быстрее реального времени.
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- nave, -- gallery, -- upper, -- siege, -- novice, -- checkpoint и -- stairs в конце команды.

const FRAME: float = 1.0 / 60.0
## Колонна NavePillarL2 нефа, сечение 1.9 × 1.9 м.
const PILLAR: Vector3 = Vector3(-4.8, 2.6, -37.0)
const CHASE_LIMIT: float = 15.0
## Открытое место в центре нефа, лицом к алтарю (-Z).
const OPEN_SPOT: Vector3 = Vector3(0.0, 2.6, -33.0)
## Проход за Вратами: сюда Звонарь не заходит и не видит.
const SAFE_SPOT: Vector3 = Vector3(0.0, 2.6, -68.0)
## Полный обход дольше этого — Звонарь где-то застрял. Расчёт по длине маршрута — около 58 с.
const PATROL_LIMIT: float = 75.0
## Медианный приход к сорванной печати не быстрее этого: вдвое дольше, чем уйти шагом за ближайшую колонну (2.5 с).
const FAIR_ARRIVAL: float = 5.0
## Разница высот, при которой Звонарь уже на другом этаже или витке лестницы.
const SAME_FLOOR: float = 2.2
## Пол эмпор и западной трибуны.
const GALLERY_Y: float = 14.15
## Середины травей эмпор и столбы между ними, координата z.
const BAYS: Array[float] = [-25.0, -33.0, -41.0, -49.0, -57.0]
const GALLERY_PIERS: Array[float] = [-29.0, -37.0, -45.0, -53.0]
## Откуда спускаться: угол винта и высота над полом нефа чуть ниже верхней площадки. Числа из tools/build_nave_towers.py.
## Подъём начинается сразу за откосом портала.
const STAIR_FOOT_DEG: float = 28.0
const STAIR_TOP_DEG: float = 660.0
const STAIR_TOP_HEIGHT: float = 11.1
## Южные ниши, куда игроку не войти: в травее 2 завал, в травее 4 балка Послушника.
const BLOCKED_SOUTH_NICHES: Array[float] = [-33.0, -49.0]

var _failed: int = 0
var _shell: Node
var _player: CharacterBody3D
var _bellringer: CharacterBody3D
var _perception: Node3D
var _caught: bool = false
var _noises: int = 0
var _glows: int = 0
## Канделябры и «Покорные» нефа и эмпор и самый узкий зазор между ними и Звонарём за все проверки, где он ходит сам. Меньше нуля — зашёл внутрь.
var _obstacles: Array[Node3D] = []
var _narrowest_gap: float = INF
## Перечисление AIState Звонаря. Берётся из его скрипта при запуске: класс по имени здесь не виден до автозагрузок.
var _ai_states: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _frames(30)
	current_scene.start_play()
	current_scene.act_level._awakening.skip()
	current_scene.act_level._floor_lantern.interact()
	await root.get_node("ChapterManager").change_act(2)
	await _frames(30)
	_shell = current_scene
	_shell.lightning.set_process(false)
	_player = _shell.player
	_bellringer = _shell.act_level.get_node("FacelessBellringer")
	_perception = _bellringer.perception
	_ai_states = _bellringer.get_script().get_script_constant_map()["AIState"]
	# Поимка не запускает сцену смерти: проверка только отмечает её
	for connection: Dictionary in _bellringer.player_caught.get_connections():
		_bellringer.player_caught.disconnect(connection.callable)
	_bellringer.player_caught.connect(func() -> void: _caught = true)
	_perception.noise_heard.connect(func(_point: Vector3, _radius: float) -> void: _noises += 1)
	_perception.glow_noticed.connect(func(_point: Vector3) -> void: _glows += 1)
	# Игрок стоит там, где его поставили
	_player.set_physics_process(false)
	while not _bellringer._is_navigation_ready():
		await physics_frame

	for props: String in ["CathedralNave/NaveProps", "CathedralNave/SecondFloor/Props"]:
		for node: Node in _shell.act_level.get_node(props).get_children():
			if node.scene_file_path in ["res://scenes/Candelabra.tscn", "res://scenes/PilgrimKneeling.tscn"]:
				_obstacles.append(node)
	physics_frame.connect(_track_obstacles)

	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "nave" in parts:
		await _check_chase_at_pillar()
		await _check_chase_at_obstacles()
		await _check_behind_back()
		await _check_flank()
		await _check_seal_strain()
		await _check_reactions()
		await _check_strain_stops()
		await _check_lightning()
		await _check_patrol()
		await _check_seal_arrival()
	if parts.is_empty() or "gallery" in parts:
		await _check_gallery_lightning()
		await _check_climb()
		await _check_player_at_collapse()
	if parts.is_empty() or "upper" in parts:
		await _check_upper_patrol()
		await _check_occupied_stair()
	if parts.is_empty() or "siege" in parts:
		await _check_siege()
		await _check_triforium_passage()
	if parts.is_empty() or "novice" in parts:
		await _check_novice_abandoned()
		await _check_novice_passed_by()
		await _check_novice_saved()
	if parts.is_empty() or "checkpoint" in parts:
		await _check_seal_checkpoint()
		await _check_sighting()
	if parts.is_empty() or "stairs" in parts:
		await _check_player_on_stairs()
	_check("Канделябры и паломники: в патруле, погоне и у печатей не прошёл насквозь", _narrowest_gap > -0.02, "самый узкий зазор %.2f м" % _narrowest_gap)
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


## Игрок стоит за колонной, Звонарь в погоне с другой стороны: 8 мест игрока × 8 мест Звонаря.
## Звонарь теряет игрока из виду, идёт к последней точке, огибает колонну и должен поймать за 15 с.
func _check_chase_at_pillar() -> void:
	var map: RID = _bellringer._agent.get_navigation_map()
	var caught := 0
	var longest := 0.0
	for i: int in 8:
		var player_angle := TAU * i / 8.0
		var player_pos := _on_navmesh(map, PILLAR + Vector3(cos(player_angle), 0.0, sin(player_angle)) * 2.0)
		for j: int in 8:
			var start_angle := player_angle + PI + deg_to_rad((j - 3.5) * 15.0)
			var start := _on_navmesh(map, PILLAR + Vector3(cos(start_angle), 0.0, sin(start_angle)) * 3.2)
			var time := await _chase(player_pos, start)
			if time < 0.0:
				print("  не пойман: игрок %s, Звонарь %s" % [player_pos, start])
			if time >= 0.0:
				caught += 1
				longest = maxf(longest, time)
	_check("Погоня у колонны", caught == 64, "%d из 64, дольше всех %.2f с" % [caught, longest])


## Канделябр или паломник ровно между игроком и Звонарём, с четырёх сторон: обходит и ловит, а не упирается.
func _check_chase_at_obstacles() -> void:
	var map: RID = _bellringer._agent.get_navigation_map()
	var caught := 0
	var longest := 0.0
	var outside := 0
	for obstacle: Node3D in _obstacles:
		var center := obstacle.global_position
		outside += int(_flat_distance(NavigationServer3D.map_get_closest_point(map, center), center) > _base_radius(obstacle))
		for i: int in 4:
			var side := Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 2.2
			var time := await _chase(_on_navmesh(map, center + side), _on_navmesh(map, center - side))
			if time < 0.0:
				print("  не пойман: %s, сторона %d" % [obstacle.name, i])
			else:
				caught += 1
				longest = maxf(longest, time)
	_check("Навмеш обходит канделябры и паломников", outside == _obstacles.size() and outside > 0, "%d из %d" % [outside, _obstacles.size()])
	_check("Погоня вокруг канделябров и паломников", caught == _obstacles.size() * 4, "%d из %d, дольше всех %.2f с" % [caught, _obstacles.size() * 4, longest])


func _track_obstacles() -> void:
	if not is_instance_valid(_bellringer) or not _bellringer.is_physics_processing():
		return
	var body: float = ((_bellringer.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).radius
	for obstacle: Node3D in _obstacles:
		if absf(obstacle.global_position.y - _bellringer.global_position.y) > SAME_FLOOR:
			continue
		_narrowest_gap = minf(_narrowest_gap, _flat_distance(obstacle.global_position, _bellringer.global_position) - _base_radius(obstacle) - body)


func _base_radius(obstacle: Node3D) -> float:
	return ((obstacle.get_node("Base/Col") as CollisionShape3D).shape as CylinderShape3D).radius * obstacle.global_basis.get_scale().x


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _chase(player_pos: Vector3, start: Vector3) -> float:
	_player.global_position = player_pos
	_place_bellringer(start, atan2(start.x - player_pos.x, start.z - player_pos.z))
	_bellringer.set_physics_process(true)
	_bellringer.last_known_pos = player_pos
	_bellringer._set_state(_ai_states["CHASE"])
	var time := 0.0
	while time < CHASE_LIMIT:
		await physics_frame
		time += FRAME
		if _caught:
			return time
	return -1.0


## Только восприятие, Звонарь стоит на месте лицом к алтарю. Игрок за спиной на заданном расстоянии.
func _check_behind_back() -> void:
	_bellringer.set_physics_process(false)
	var glow_range: float = _perception.lantern_glow_range
	var click_range: float = _player.lantern_toggle_noise_radius
	_check("Пороги из @export", is_equal_approx(glow_range, 4.5) and is_equal_approx(click_range, 5.5), "свет %.1f м, щелчок %.1f м" % [glow_range, click_range])

	var seen := await _watch_behind(OPEN_SPOT, 9.0, true)
	_check("9 м за спиной, фонарь открыт: не обнаружен", not seen.detected and seen.glows == 0)
	seen = await _watch_behind(OPEN_SPOT, glow_range + 0.5, true)
	_check("%.1f м за спиной, фонарь открыт: света не замечает" % (glow_range + 0.5), not seen.detected and seen.glows == 0)
	seen = await _watch_behind(OPEN_SPOT, glow_range - 0.3, true)
	_check("%.1f м за спиной, фонарь открыт: замечает свет" % (glow_range - 0.3), not seen.detected and seen.glows > 0, "через %.2f с" % seen.first_glow)
	seen = await _watch_behind(OPEN_SPOT, glow_range - 0.3, false)
	_check("%.1f м за спиной, фонарь закрыт: не замечает" % (glow_range - 0.3), not seen.detected and seen.glows == 0)
	# Звонарь у колонны спиной к ней, игрок по ту сторону колонны
	seen = await _watch_behind(PILLAR + Vector3(0.0, 0.0, -2.5), 4.0, true)
	_check("4 м за спиной за колонной, фонарь открыт: не замечает", not seen.detected and seen.glows == 0)

	for distance: float in [click_range - 0.5, click_range + 0.5]:
		_place_bellringer(OPEN_SPOT, 0.0)
		_player.set_lantern_open(false)
		_player.global_position = _behind(distance)
		_noises = 0
		_player.toggle_lantern()
		_player.toggle_lantern()
		var heard := _noises
		_check("Щелчок шторки в %.1f м за спиной: %s" % [distance, "слышит" if distance < click_range else "не слышит"], heard == (2 if distance < click_range else 0), "%d из 2" % heard)
	_player.set_lantern_open(true)


## Боковое зрение: открытый фонарь сбоку, вне конуса 120°. Угол отсчитывается от направления взгляда.
func _check_flank() -> void:
	var angle: float = _perception.peripheral_lantern_angle_deg
	var distance: float = _perception.peripheral_lantern_range
	var delay: float = _perception.glow_notice_delay
	_check("Боковое зрение из @export", is_equal_approx(angle, 170.0) and is_equal_approx(distance, 9.5) and is_equal_approx(delay, 0.25), "%.0f°, %.1f м, %.2f с" % [angle, distance, delay])
	# Угол, расстояние, фонарь открыт, замечает ли
	for step: Array in [[75.0, 8.0, true, true], [-75.0, 8.0, true, true], [80.0, 7.0, true, true], [-80.0, 7.0, true, true],
			[78.0, 7.5, false, false], [78.0, 10.0, true, false], [90.0, 7.5, true, false], [-90.0, 7.5, true, false]]:
		var seen := await _watch(OPEN_SPOT, step[0], step[1], step[2])
		_check("Сбоку %.0f°, %.1f м, фонарь %s: %s" % [step[0], step[1], "открыт" if step[2] else "закрыт", "замечает" if step[3] else "не замечает"],
			not seen.detected and (seen.glows > 0) == step[3] and (not step[3] or absf(seen.first_glow - delay) <= 2.0 * FRAME), "через %.2f с" % seen.first_glow if step[3] else "")
	# Звонарь западнее колонны лицом к алтарю, игрок восточнее: между ними камень
	var hidden := await _watch(PILLAR + Vector3(-3.0, 0.0, 0.0), -80.0, 6.0, true)
	_check("Сбоку -80°, 6 м, но за колонной: не замечает", not hidden.detected and hidden.glows == 0)


## Игрок тянет цепи печати: первый лязг сразу, дальше раз в seal_strain_noise_interval, пока держит E.
func _check_seal_strain() -> void:
	var seal: Node3D = _shell.act_level.get_node("Interactables/IronSealLeft")
	var radius: float = seal.seal_strain_noise_radius
	_check("Лязг цепей тише бега и срыва печати", is_equal_approx(radius, 7.5) and radius < _player.sprint_noise_radius and radius < _shell.act_level.seal_noise_radius, "%.1f м" % radius)
	for distance: float in [7.0, 9.0]:
		_place_bellringer(seal.global_position + Vector3(distance, 0.0, 0.0), 0.0)
		_noises = 0
		seal.begin_hold()
		var at_start := _noises
		await _frames(roundi(seal.seal_strain_noise_interval * 2.5 / FRAME))
		seal.cancel_hold()
		var held := _noises
		await _frames(roundi(seal.seal_strain_noise_interval * 2.0 / FRAME))
		var audible := distance < radius
		_check("Лязг цепей в %.0f м: %s" % [distance, "слышит сразу и пока держат E" if audible else "не слышит"],
			at_start == int(audible) and held == (3 if audible else 0) and _noises == held, "%d раз(а), после отпускания %d" % [held, _noises - held])


## Цепи смолкают не только когда E отпустили, но и когда печать сорвана или акт откатился к чекпойнту.
func _check_strain_stops() -> void:
	var seal: Node3D = _shell.act_level.get_node("Interactables/IronSealLeft")
	var strains := {"count": 0}
	seal.noise_made.connect(func(_point: Vector3, _radius: float) -> void: strains.count += 1)
	for step: Array in [["печать сорвана", seal.interact], ["откат к чекпойнту", seal.reset_seal]]:
		seal.reset_seal()
		seal.begin_hold()
		strains.count = 0
		(step[1] as Callable).call()
		await _frames(roundi(seal.seal_strain_noise_interval * 2.5 / FRAME))
		_check("Лязг цепей, %s: смолкает" % step[0], strains.count == 0, "%d раз(а)" % strains.count)


func _watch_behind(spot: Vector3, distance: float, lantern_open: bool) -> Dictionary:
	return await _watch(spot, 180.0, distance, lantern_open)


## Две секунды восприятия. Игрок под углом angle_deg от направления взгляда: плюс — слева, минус — справа.
func _watch(spot: Vector3, angle_deg: float, distance: float, lantern_open: bool) -> Dictionary:
	_place_bellringer(spot, 0.0)
	_player.set_lantern_open(lantern_open)
	_player.global_position = _around(angle_deg, distance)
	_glows = 0
	var result := {"detected": false, "glows": 0, "first_glow": -1.0}
	for frame: int in 120:
		await physics_frame
		_perception.update(FRAME)
		result.detected = result.detected or _perception.is_player_detected
		if _glows > 0 and result.first_glow < 0.0:
			result.first_glow = (frame + 1) * FRAME
	result.glows = _glows
	return result


## Целиком, с ИИ: свет и щелчок близко за спиной переводят Звонаря в INVESTIGATE, а развернувшись, он видит игрока.
func _check_reactions() -> void:
	var states: Array[int] = []
	var record := func(state: int) -> void: states.append(state)
	_bellringer.state_changed.connect(record)
	var investigate: int = _ai_states["INVESTIGATE"]
	var chase: int = _ai_states["CHASE"]

	_place_bellringer(OPEN_SPOT, 0.0)
	_player.set_lantern_open(true)
	_player.global_position = _behind(4.0)
	_bellringer.reset_patrol()
	_place_bellringer(OPEN_SPOT, 0.0)
	states.clear()
	_bellringer.set_physics_process(true)
	var time := await _run_until(func() -> bool: return chase in states or _caught, 4.0)
	_check("Свет в 4 м за спиной: INVESTIGATE, разворот, погоня", states.size() >= 2 and states[0] == investigate and chase in states, "%s за %.2f с" % [_names(states), time])

	_player.set_lantern_open(false)
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_place_bellringer(OPEN_SPOT, 0.0)
	_player.global_position = _behind(5.0)
	states.clear()
	_bellringer.set_physics_process(true)
	await _frames(10)
	_player.toggle_lantern()
	_player.toggle_lantern()
	await _frames(10)
	_check("Щелчок в 5 м за спиной: INVESTIGATE", states == [investigate], _names(states))

	# Фонарь открыт сбоку: Звонарь оборачивается на свет и уже основным конусом видит игрока
	for angle: float in [78.0, -78.0]:
		_bellringer.set_physics_process(false)
		_bellringer.reset_patrol()
		_place_bellringer(OPEN_SPOT, 0.0)
		_player.set_lantern_open(true)
		_player.global_position = _around(angle, 7.5)
		# Идёт прямо к алтарю: первая точка патруля увела бы взгляд в сторону от света
		_bellringer._agent.target_position = OPEN_SPOT + Vector3(0.0, 0.0, -10.0)
		states.clear()
		_bellringer.set_physics_process(true)
		time = await _run_until(func() -> bool: return chase in states or _caught, 4.0)
		_check("Свет сбоку %.0f°, 7.5 м: INVESTIGATE, разворот, погоня" % angle, states.size() >= 2 and states[0] == investigate and chase in states, "%s за %.2f с" % [_names(states), time])

	# Лязг цепей в 7 м: Звонарь идёт проверить печать. Игрок далеко, с закрытым фонарём
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	var seal: Node3D = _shell.act_level.get_node("Interactables/IronSealLeft")
	_place_bellringer(seal.global_position + Vector3(7.0, 0.0, 0.0), 0.0)
	_player.set_lantern_open(false)
	_player.global_position = OPEN_SPOT + Vector3(0.0, 0.0, 9.0)
	states.clear()
	_bellringer.set_physics_process(true)
	seal.begin_hold()
	await _frames(10)
	seal.cancel_hold()
	_check("Лязг цепей в 7 м: INVESTIGATE к печати", states == [investigate] and _bellringer.last_known_pos.is_equal_approx(seal.global_position), _names(states))
	_bellringer.set_physics_process(false)
	_bellringer.state_changed.disconnect(record)


## Вспышка выдаёт на открытом месте с любого расстояния, а за каждой из восьми колонн — нет. Фонарь закрыт.
func _check_lightning() -> void:
	_bellringer.set_physics_process(false)
	_player.set_lantern_open(false)
	var hidden := 0
	var exposed := 0
	var pillars: Array[Node3D] = []
	for side: String in ["L", "R"]:
		for i: int in range(1, 5):
			pillars.append(_shell.act_level.get_node("CathedralNave/Pillars/NavePillar%s%d" % [side, i]))
	for pillar: Node3D in pillars:
		# Звонарь западнее колонны лицом к алтарю, игрок вплотную за ней, потом в двух шагах сбоку
		var gaze_spot := Vector3(pillar.global_position.x, OPEN_SPOT.y, pillar.global_position.z + 6.0)
		hidden += int(not await _flash(gaze_spot, gaze_spot + Vector3(0.0, 0.0, -7.7)))
		exposed += int(await _flash(gaze_spot, gaze_spot + Vector3(-signf(pillar.global_position.x) * 2.4, 0.0, -7.7)))
	_check("Вспышка: за колонной не выдаёт", hidden == pillars.size(), "%d из %d" % [hidden, pillars.size()])
	_check("Вспышка: рядом с колонной выдаёт", exposed == pillars.size(), "%d из %d" % [exposed, pillars.size()])
	var entrance := Vector3(0.0, OPEN_SPOT.y, -26.0)
	_check("Вспышка в 17 м по оси, у алтарной печати: выдаёт", await _flash(entrance, Vector3(0.0, OPEN_SPOT.y, -43.4)))
	_check("Вспышка вдоль бокового нефа в 23 м: выдаёт", await _flash(Vector3(-8.0, OPEN_SPOT.y, -26.0), Vector3(-9.4, OPEN_SPOT.y, -49.0)))
	_check("Вспышка за спиной Звонаря: не выдаёт", not await _flash(OPEN_SPOT, OPEN_SPOT + Vector3(0.0, 0.0, 6.0)))


func _flash(bellringer_spot: Vector3, player_spot: Vector3) -> bool:
	_place_bellringer(bellringer_spot, 0.0)
	_player.global_position = player_spot
	await physics_frame
	await physics_frame
	_perception.on_lightning_flash()
	return _perception.is_player_detected


## Полный круг патруля своим ходом: каждая точка достигнута, на месте Звонарь не застревает.
func _check_patrol() -> void:
	_player.set_lantern_open(false)
	_player.global_position = SAFE_SPOT
	_bellringer.reset_patrol()
	_bellringer.set_physics_process(true)
	var points: Array[Marker3D] = _bellringer.patrol_points
	var visited: Dictionary[Marker3D, bool] = {}
	var still := 0.0
	var longest_still := 0.0
	var time := 0.0
	while time < PATROL_LIMIT and visited.size() < points.size():
		await physics_frame
		time += FRAME
		still = still + FRAME if _bellringer.velocity.length() < 0.3 else 0.0
		longest_still = maxf(longest_still, still)
		for point: Marker3D in points:
			var offset := point.global_position - _bellringer.global_position
			if Vector2(offset.x, offset.z).length() < 1.0 and absf(offset.y) < SAME_FLOOR:
				visited[point] = true
	_check("Полный обход нефа", visited.size() == points.size() and longest_still < 1.0, "%d из %d точек за %.1f с, стоял не дольше %.2f с" % [visited.size(), points.size(), time, longest_still])
	_bellringer.set_physics_process(false)


## Печать сорвана, Звонарь в точке маршрута. Сколько он идёт до места, где стоял игрок.
func _check_seal_arrival() -> void:
	for seal_name: String in ["IronSealRight", "IronSealAltar", "IronSealLeft"]:
		var seal: Node3D = _shell.act_level.get_node("Interactables/" + seal_name)
		var stand := seal.global_position + seal.global_basis.z * 1.5
		var times: Array[float] = []
		var stuck := 0
		for point: Marker3D in _bellringer.patrol_points:
			_bellringer.set_physics_process(false)
			_bellringer.reset_patrol()
			_place_bellringer(point.global_position, 0.0)
			_player.global_position = SAFE_SPOT
			_bellringer.set_physics_process(true)
			_perception.hear_noise(stand, _shell.act_level.seal_noise_radius)
			var arrived := func() -> bool: return Vector2(_bellringer.global_position.x - stand.x, _bellringer.global_position.z - stand.z).length() < _bellringer.catch_distance
			var time := await _run_until(arrived, 20.0)
			stuck += int(not arrived.call())
			times.append(time)
		times.sort()
		var median := times[times.size() / 2]
		_check("%s: приход после срыва" % seal_name, stuck == 0 and median >= FAIR_ARRIVAL, "от %.1f до %.1f с, медиана %.1f с" % [times[0], times[-1], median])
	_bellringer.set_physics_process(false)


## Вспышка и второй этаж. Снизу игрока выдаёт только полоса у парапета, столбы и ниши прячут.
func _check_gallery_lightning() -> void:
	_bellringer.set_physics_process(false)
	_player.set_lantern_open(false)
	var floor_spots: Array[Vector3] = []
	for point: Marker3D in _bellringer.patrol_points:
		floor_spots.append(point.global_position)
	var open_count := 0
	var pier_count := 0
	var pier_total := 0
	var niche_count := 0
	for side: float in [-1.0, 1.0]:
		for z: float in BAYS:
			open_count += int(await _is_exposed_from(floor_spots, Vector3(side * 5.05, GALLERY_Y, z)))
			if side < 0.0 or not z in BLOCKED_SOUTH_NICHES:
				niche_count += int(not await _is_exposed_from(floor_spots, Vector3(side * 12.4, GALLERY_Y, z)))
		for z: float in GALLERY_PIERS:
			# Столб прячет от того, кто по другую его сторону: игрок стоит в тени столба от каждой точки обхода
			var pier := Vector3(side * 4.8, GALLERY_Y, z)
			for watcher: Vector3 in floor_spots:
				var away := Vector3(pier.x - watcher.x, 0.0, pier.z - watcher.z).normalized()
				# С точки под самой эмпорой видно только её плиту
				if away.x * side <= 0.0:
					continue
				var spots: Array[Vector3] = [watcher]
				pier_total += 1
				var is_hidden := not await _is_exposed_from(spots, pier + away * 1.5)
				pier_count += int(is_hidden)
				if not is_hidden:
					print("  виден за столбом: игрок %s, Звонарь %s" % [pier + away * 1.5, watcher])
	_check("Вспышка с пола нефа: у парапета в арке выдаёт", open_count == 10, "%d из 10" % open_count)
	_check("Вспышка с пола нефа: за столбом эмпоры не выдаёт", pier_total > 0 and pier_count == pier_total, "%d из %d" % [pier_count, pier_total])
	_check("Вспышка с пола нефа: в нише не выдаёт", niche_count == 8, "%d из 8" % niche_count)

	# Снизу прячет уже плита пола, поэтому саму нишу проверяет Звонарь на той же эмпоре: он смотрит вдоль стены
	var niche_hidden := 0
	var wall_exposed := 0
	for side: float in [-1.0, 1.0]:
		for z: float in BAYS:
			if side > 0.0 and z in BLOCKED_SOUTH_NICHES:
				continue
			var along: Array[Vector3] = [Vector3(side * 9.0, GALLERY_Y, z + (8.0 if z < -41.0 else -8.0))]
			niche_hidden += int(not await _is_exposed_from(along, Vector3(side * 12.4, GALLERY_Y, z)))
			wall_exposed += int(await _is_exposed_from(along, Vector3(side * 10.4, GALLERY_Y, z)))
	_check("Вспышка вдоль эмпоры: в нише не выдаёт", niche_hidden == 8, "%d из 8" % niche_hidden)
	_check("Вспышка вдоль эмпоры: у стены перед нишей выдаёт", wall_exposed == 8, "%d из 8" % wall_exposed)

	# Звонарь на эмпоре напротив, на той же высоте: плита не мешает, спасает только столб
	var hidden := 0
	var exposed := 0
	for side: float in [-1.0, 1.0]:
		for z: float in GALLERY_PIERS:
			var watcher: Array[Vector3] = [Vector3(-side * 6.4, GALLERY_Y, z + 2.0)]
			hidden += int(not await _is_exposed_from(watcher, Vector3(side * 6.1, GALLERY_Y, z - 0.35)))
			exposed += int(await _is_exposed_from(watcher, Vector3(side * 6.1, GALLERY_Y, z + 3.0)))
	_check("Вспышка с эмпоры напротив: за столбом не выдаёт", hidden == 8, "%d из 8" % hidden)
	_check("Вспышка с эмпоры напротив: в открытой арке выдаёт", exposed == 8, "%d из 8" % exposed)


## Звонарь в каждой из точек смотрит на игрока. Выдаёт ли вспышка хотя бы из одной.
func _is_exposed_from(spots: Array[Vector3], player_spot: Vector3) -> bool:
	_player.global_position = player_spot
	for spot: Vector3 in spots:
		_place_bellringer(spot, atan2(spot.x - player_spot.x, spot.z - player_spot.z))
		await physics_frame
		await physics_frame
		_perception.on_lightning_flash()
		if _perception.is_player_detected:
			return true
	return false


## Шум на втором этаже: Звонарь поднимается по ближней башне, осматривается у цели и сам возвращается в обход.
func _check_climb() -> void:
	var points: Node3D = _shell.act_level.get_node("SecondFloorPoints")
	var map: RID = _bellringer._agent.get_navigation_map()
	_player.set_lantern_open(false)
	for step: Array in [["StairNorth", "RoseWheel_1"], ["StairNorth", "Clue_Crawling_N5"], ["StairSouth", "RoseWheel_3"], ["StairSouth", "../NoviceNiche"]]:
		var tower: Vector3 = _shell.act_level.get_node("CathedralNave/Towers/" + step[0]).global_position
		var noise: Vector3 = points.get_node(step[1]).global_position
		var goal := NavigationServer3D.map_get_closest_point(map, noise)
		_bellringer.set_physics_process(false)
		_bellringer.reset_patrol()
		_place_bellringer(Vector3(tower.x, 2.55, -24.0), 0.0)
		_player.global_position = SAFE_SPOT
		var trace := {"in_tower": 0, "still": 0.0, "longest_still": 0.0}
		var walk := func() -> void:
			var spot: Vector3 = _bellringer.global_position
			if _flat_distance(spot, tower) < 3.1 and spot.y > 4.0 and spot.y < GALLERY_Y - 1.0:
				trace.in_tower += 1
			var is_walking: bool = _bellringer.ai_state != _ai_states["SEARCH"]
			trace.still = trace.still + FRAME if is_walking and _bellringer.velocity.length() < 0.3 else 0.0
			trace.longest_still = maxf(trace.longest_still, trace.still)
		_bellringer.set_physics_process(true)
		physics_frame.connect(walk)
		_perception.hear_noise(noise, _shell.act_level.seal_noise_radius)
		var up := await _run_until(func() -> bool: return _bellringer.ai_state == _ai_states["SEARCH"], 90.0)
		var miss: float = _bellringer.global_position.distance_to(goal)
		var climbed: int = trace.in_tower
		_check("%s, шум у %s: поднялся и осматривается" % step, _bellringer.ai_state == _ai_states["SEARCH"] and miss < 1.2 and climbed > 60 and trace.longest_still < 1.0,
			"за %.1f с, до цели %.2f м, стоял не дольше %.2f с" % [up, miss, trace.longest_still])
		var on_patrol := func() -> bool:
			return _bellringer.ai_state == _ai_states["PATROL"] and absf(_bellringer.global_position.y - 2.55) < 0.5 and _bellringer._agent.is_navigation_finished()
		var down := await _run_until(on_patrol, 120.0)
		_check("%s, от %s: спустился и дошёл до точки обхода" % step, on_patrol.call() and trace.longest_still < 1.0, "за %.1f с" % down)
		physics_frame.disconnect(walk)
	_bellringer.set_physics_process(false)


## Пока игрок внизу, обход только по нефу. Поднялся — после форы Звонарь идёт и по эмпорам, не бросая первый этаж. Спустился — уходит вниз.
func _check_upper_patrol() -> void:
	var upstairs := Vector3(12.4, GALLERY_Y, -41.0)
	var record := {"max_y": -INF, "min_y": INF}
	var watch := func() -> void:
		record.max_y = maxf(record.max_y, _bellringer.global_position.y)
		record.min_y = minf(record.min_y, _bellringer.global_position.y)
	physics_frame.connect(watch)
	_player.set_lantern_open(false)
	_player.global_position = SAFE_SPOT
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_bellringer.set_physics_process(true)
	await _frames(roundi(60.0 / FRAME))
	_check("Игрок внизу: обход не поднимается", record.max_y < 4.0, "выше всего %.1f м" % record.max_y)

	_player.global_position = upstairs
	var is_upper := func() -> bool: return _bellringer._route == _bellringer.upper_patrol_points
	var grace := await _run_until(is_upper, 40.0)
	_check("Игрок поднялся: фора перед верхним обходом", absf(grace - _bellringer.upper_patrol_grace_sec) < 0.2, "%.1f с" % grace)
	var visited: Dictionary[Marker3D, bool] = {}
	var points: Array[Marker3D] = _bellringer.upper_patrol_points
	var floors: Array[int] = []
	var is_whole := func() -> bool:
		for point: Marker3D in points:
			if _bellringer.global_position.distance_to(point.global_position) < 1.0:
				visited[point] = true
		if not _bellringer._is_on_stairs(_bellringer.global_position.y):
			var level := int(_bellringer.global_position.y > 8.0)
			if floors.is_empty() or floors[-1] != level:
				floors.append(level)
		for point: Marker3D in points:
			if not point in visited:
				return false
		return true
	var time := await _run_until(is_whole, 300.0)
	_check("Верхний обход: все точки обоих этажей", is_whole.call() and floors.count(1) >= 2 and floors.count(0) >= 2 and not _caught, "за %.0f с, этажи по порядку %s" % [time, floors])

	await _run_until(func() -> bool: return _bellringer.global_position.y > 13.5 and _bellringer.ai_state == _ai_states["PATROL"], 90.0)
	_player.global_position = SAFE_SPOT
	var down := await _run_until(func() -> bool: return _bellringer.global_position.y < 3.0, 60.0)
	_check("Игрок спустился: Звонарь возвращается в неф", _bellringer.global_position.y < 3.0 and not is_upper.call(), "за %.1f с" % down)
	_player.global_position = upstairs
	grace = await _run_until(is_upper, 40.0)
	_check("Повторный подъём: фора короче", absf(grace - _bellringer.upper_patrol_regrace_sec) < 0.2, "%.1f с" % grace)
	physics_frame.disconnect(watch)
	_bellringer.set_physics_process(false)


## Игрок на винтовой лестнице: обход не входит в эту башню, пока не истечёт запас терпения.
func _check_occupied_stair() -> void:
	var tower: Vector3 = _shell.act_level.get_node("CathedralNave/Towers/StairSouth").global_position
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_bellringer._route = _bellringer.upper_patrol_points
	_bellringer._time_upstairs = 1000.0
	_place_bellringer(Vector3(8.0, 2.55, -26.0), 0.0)
	_bellringer._go_to_patrol_point(7)
	_player.set_lantern_open(false)
	_player.global_position = tower + Vector3(1.9, 6.0, 0.0)
	_bellringer.set_physics_process(true)
	var is_inside := func() -> bool: return _bellringer._is_on_stairs(_bellringer.global_position.y) and _flat_distance(_bellringer.global_position, tower) < 3.2
	var time := await _run_until(is_inside, 19.0)
	_check("Игрок в башне: патруль туда не идёт", not is_inside.call() and not _caught, "%.0f с" % time)

	# Отсидеться на середине лестницы нельзя
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_bellringer.set_physics_process(true)
	var is_upper := func() -> bool: return _bellringer._route == _bellringer.upper_patrol_points
	time = await _run_until(is_upper, 40.0)
	_check("Игрок застрял на лестнице: верхний обход всё равно начнётся", is_upper.call() and absf(time - _bellringer.stair_linger_sec) < 0.2, "%.1f с" % time)
	_bellringer.set_physics_process(false)


## Осада. Тревога рядом, игрок внутри: до срока Звонарь не входит, потом звонит, ждёт и проходит трифорий насквозь.
func _check_siege() -> void:
	var siege: Node3D = _shell.act_level.get_node("TriforiumSiege")
	var triforium: Vector3 = siege.global_position
	var map: RID = _bellringer._agent.get_navigation_map()
	var inside := triforium + Vector3(0.0, 0.0, -1.3)
	var is_in_passage := func() -> bool: return siege.get_node("Zone").overlaps_body(_bellringer)
	var is_reachable := func() -> bool:
		var path := NavigationServer3D.map_get_path(map, triforium + Vector3(-6.4, 0.0, 4.0), inside, true)
		return not path.is_empty() and path[-1].distance_to(inside) < 1.0
	_check("Трифорий: без осады пути туда нет", not is_reachable.call())

	# Игрок вышел раньше срока
	await _begin_alarm(inside)
	await _frames(roundi(6.0 / FRAME))
	var early: float = siege.pressure
	_player.global_position = SAFE_SPOT
	await _run_until(func() -> bool: return siege.pressure == 0.0, 60.0)
	_check("Осада: вышел до срока и всё стихло — отсчёт сброшен", early > 3.0 and siege.pressure == 0.0 and not siege.is_access_open, "набралось %.1f с" % early)

	# Игрок остаётся, шум рядом повторяется
	var warned := {"time": -1.0}
	_bellringer.siege_warned.connect(func() -> void: warned.time = 0.0, CONNECT_ONE_SHOT)
	await _begin_alarm(inside)
	var time := 0.0
	var alarmed := 0.0
	while warned.time < 0.0 and time < 60.0:
		await physics_frame
		time += FRAME
		if _bellringer.is_alarmed():
			alarmed += FRAME
		if _bellringer.ai_state == _ai_states["PATROL"]:
			_perception.hear_noise(inside, 30.0)
		if is_in_passage.call():
			break
	_check("Осада: до звона Звонарь внутрь не входит", warned.time >= 0.0 and not is_in_passage.call() and alarmed >= siege.triforium_siege_sec - 0.5, "звон через %.1f с, тревоги %.1f с" % [time, alarmed])
	_check("Осада: предупредительный звон слышен", _bellringer.alert_3d.playing)
	var first_toll: float = _bellringer.alert_3d.get_playback_position()
	_bellringer.alert_3d.stop()
	await _frames(roundi((_bellringer.siege_toll_gap + 0.1) / FRAME))
	_check("Осада: второй удар колокола", _bellringer.alert_3d.playing, "первый с %.2f с" % first_toll)
	var wait := await _run_until(func() -> bool: return _bellringer.ai_state != _ai_states["SIEGE"], 10.0)
	_check("Осада: пауза между звоном и входом", absf(wait + _bellringer.siege_toll_gap + 0.1 - _bellringer.siege_warning_sec) < 0.2, "%.1f с" % (wait + _bellringer.siege_toll_gap + 0.1))
	_caught = false
	var caught_in := await _run_until(func() -> bool: return _caught, 15.0)
	_check("Осада: остался внутри — пойман", _caught and is_in_passage.call(), "через %.1f с после входа" % caught_in)

	# Игрок уходит во время предупреждения: Звонарь проходит насквозь и снова не может войти
	siege.reset()
	await _begin_alarm(inside)
	siege.pressure = siege.triforium_siege_sec
	await _run_until(func() -> bool: return siege.is_access_open, 30.0)
	_player.set_lantern_open(false)
	_player.global_position = SAFE_SPOT
	var entered := {"yes": false, "last_x": 0.0}
	var closed := await _run_until(func() -> bool:
		if is_in_passage.call():
			entered.yes = true
			entered.last_x = _bellringer.global_position.x
		return not siege.is_access_open, 90.0)
	await _frames(5)
	_check("Осада: ушёл — Звонарь вошёл с севера, вышел на юг, проход снова закрыт", entered.yes and entered.last_x > 4.0 and not siege.is_access_open and not is_reachable.call() and not is_in_passage.call(), "за %.1f с" % closed)

	# Вернулся внутрь, пока Звонарь ещё не ушёл: проход всё равно закроется, без нового звона он не войдёт
	siege._set_access(true)
	_bellringer.reset_patrol()
	_player.global_position = inside
	closed = await _run_until(func() -> bool: return not siege.is_access_open, 5.0)
	_check("Осада: игрок снова внутри — проход закрылся", not siege.is_access_open, "за %.1f с" % closed)
	_player.global_position = SAFE_SPOT
	_bellringer.set_physics_process(false)


## Стресс-тест узкого прохода: в осаде Звонарь идёт насквозь с обоих входов, откуда бы ни подошёл, и не встаёт в дверях, даже когда видит игрока.
## В погоне путь считается каждый кадр, поэтому именно там он застревал в разрыве навмешей.
func _check_triforium_passage() -> void:
	var siege: Node3D = _shell.act_level.get_node("TriforiumSiege")
	var origin: Vector3 = siege.global_position
	for side: float in [-1.0, 1.0]:
		var entrance := "севера" if side < 0.0 else "юга"
		var slowest := 0.0
		var longest_stop := 0.0
		var passed := 0
		var starts: Array[Vector3] = [Vector3(5.7, 0.0, 3.0), Vector3(6.58, 0.0, 6.0), Vector3(7.4, 0.0, 2.0), Vector3(8.6, 0.0, 1.0)]
		for start: Vector3 in starts:
			await _open_siege(siege, origin + Vector3(start.x * side, 0.0, start.z), SAFE_SPOT)
			var result := await _walk_passage(func() -> bool: return (_bellringer.global_position.x - origin.x) * side < -6.0 and _bellringer.global_position.z > origin.z + 0.6, 20.0)
			passed += int(result.x < 20.0)
			slowest = maxf(slowest, result.x)
			longest_stop = maxf(longest_stop, result.y)
		_check("Трифорий с %s: прошёл насквозь" % entrance, passed == starts.size() and longest_stop < 0.5, "%d из %d, до %.1f с, остановка до %.2f с" % [passed, starts.size(), slowest, longest_stop])

		# Игрок стоит на виду: за самой дверью, в углу, посередине и у дальней двери
		var caught := 0
		slowest = 0.0
		var hideouts: Array[Vector3] = [Vector3(6.6, 0.0, -1.17), Vector3(6.6, 0.0, -1.45), Vector3(6.95, 0.0, -1.45), Vector3(0.0, 0.0, -1.3), Vector3(-6.6, 0.0, -1.45)]
		for spot: Vector3 in hideouts:
			await _open_siege(siege, origin + Vector3(6.4 * side, 0.0, 4.0), origin + Vector3(spot.x * side, 0.0, spot.z))
			var result := await _walk_passage(func() -> bool: return _caught, 15.0)
			caught += int(_caught)
			slowest = maxf(slowest, result.x)
		_check("Трифорий с %s: увидел игрока и дошёл до него" % entrance, caught == hideouts.size(), "%d из %d, до %.1f с" % [caught, hideouts.size(), slowest])

		# Игрок бежит через проход и дальше по эмпоре, Звонарь за ним
		await _open_siege(siege, origin + Vector3(6.4 * side, 0.0, 4.0), origin + Vector3(4.5 * side, 0.0, -1.3))
		var route: Array[Vector3] = [origin + Vector3(-6.58 * side, 0.0, -1.3), origin + Vector3(-6.58 * side, 0.0, 1.2), origin + Vector3(-6.6 * side, 0.0, 14.0)]
		var flight := await _walk_passage(func() -> bool:
			if not route.is_empty():
				_player.global_position = _player.global_position.move_toward(route[0], _player.sprint_speed * FRAME)
				if _player.global_position.is_equal_approx(route[0]):
					route.pop_front()
			return (_bellringer.global_position.x - origin.x) * side < -5.8 and _bellringer.global_position.z > origin.z + 2.0, 20.0)
		_check("Трифорий с %s: погоня сквозь проход на эмпору" % entrance, flight.x < 20.0 and flight.y < 0.5 and not _caught, "за %.1f с, остановка до %.2f с" % [flight.x, flight.y])
	siege.reset()
	_player.global_position = SAFE_SPOT
	_bellringer.set_physics_process(false)


## Проход открыт, предупреждение отзвучало: Звонарь идёт из spot к дальней двери.
func _open_siege(siege: Node3D, spot: Vector3, player_spot: Vector3) -> void:
	_bellringer.set_physics_process(false)
	siege.reset()
	_bellringer.reset_patrol()
	_player.set_lantern_open(false)
	_player.global_position = SAFE_SPOT
	_place_bellringer(spot, 0.0)
	# Прошлое закрытие прохода должно дойти до карты навигации раньше нового открытия
	await _frames(10)
	siege._set_access(true)
	var far_door: Marker3D = siege.get_node("DoorSouth" if spot.x < siege.global_position.x else "DoorNorth")
	# Карта навигации обновляется в фоне по настоящим часам: в игре на это уходит часть предупреждения, здесь ждём короткого пути
	var deadline := Time.get_ticks_msec() + 5000
	while _bellringer.get_path_length_to(far_door.global_position) > 40.0 and Time.get_ticks_msec() < deadline:
		await physics_frame
	siege._calm_time = 0.0
	_player.global_position = player_spot
	_bellringer._start_investigation(far_door.global_position)
	_bellringer.set_physics_process(true)


## Ведёт сцену до done или до limit. Возвращает время и самую долгую остановку: сколько секунд подряд он топтался в круге 0.25 м.
func _walk_passage(done: Callable, limit: float) -> Vector2:
	var time := 0.0
	var longest := 0.0
	var anchor := _bellringer.global_position
	var still := 0.0
	while time < limit and not done.call() and not _caught:
		await physics_frame
		time += FRAME
		# Осмотр на месте — не застревание
		if _flat_distance(anchor, _bellringer.global_position) > 0.25 or _bellringer.ai_state == _ai_states["SEARCH"]:
			anchor = _bellringer.global_position
			still = 0.0
		else:
			still += FRAME
			longest = maxf(longest, still)
	return Vector2(time, longest)


## Звонарь на эмпоре у северной двери услышал шум из трифория.
func _begin_alarm(noise: Vector3) -> void:
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_caught = false
	_player.set_lantern_open(false)
	_player.global_position = noise
	_place_bellringer(Vector3(-6.4, GALLERY_Y, -53.0), 0.0)
	await _frames(3)
	_bellringer.set_physics_process(true)
	_perception.hear_noise(noise, 30.0)


## Ветка Б: услышал мольбу, ушёл, открыл Врата, спустился. Звонарь поднимается к нише, Послушник пропадает, решение запомнено.
func _check_novice_abandoned() -> void:
	await _reload_act()
	var niche: Node3D = _shell.act_level.get_node("NoviceNiche")
	var branch: Node3D = niche.abandonment
	var states: Dictionary = niche.get_script().get_script_constant_map()["State"]
	var fates: Dictionary = root.get_node("ChapterManager").get_script().get_script_constant_map()["NoviceFate"]
	var chapters := root.get_node("ChapterManager")
	var hud: Node = _shell.hud
	_bellringer.set_physics_process(false)
	_bellringer.reset_patrol()
	_player.set_lantern_open(false)
	_check("Послушник: в начале решения нет", chapters.novice_fate == fates["UNDECIDED"] and niche.state == states["UNMET"])

	# Не встретил — ничего не происходит
	_player.global_position = SAFE_SPOT
	branch.on_gates_opening()
	await _frames(roundi(20.0 / FRAME))
	_check("Послушник: не встретил — ветка Б молчит", niche.state == states["UNMET"] and branch.step == 0)

	var near := niche.global_position + Vector3(-1.6, 0.0, 0.0)
	_player.global_position = near
	await _frames(20)
	_check("Послушник: мысль о холоде", tr(hud.line_label.text).contains(tr(niche.cold_thought)) and hud.line_panel.visible, tr(hud.line_label.text))
	await _run_until(func() -> bool: return tr(hud.line_label.text) == tr(niche.plea_line), 15.0)
	_check("Послушник: под мольбой слышен всхлип от ниши", niche.get_node("SpeechSfx").playing)
	_check("Послушник: мольба услышана", tr(hud.line_label.text) == tr(niche.plea_line) and niche.state == states["MET"], tr(hud.line_label.text))
	_player.global_position = Vector3(6.0, GALLERY_Y, -26.0)
	await _run_until(func() -> bool: return niche._line_left < 0.5, 12.0)
	hud.show_thought("Чужая строка")
	await _frames(roundi(1.5 / FRAME))
	_check("Послушник: шёпот не обрывает чужую строку", tr(hud.line_label.text).contains("Чужая строка"), tr(hud.line_label.text))
	await _run_until(func() -> bool: return niche.state == states["LEFT"], 12.0)
	_check("Послушник: шёпот вслед, слышно, откуда он", tr(hud.line_label.text) == tr(niche.whisper_line) and niche.get_node("SpeechSfx").playing and niche.get_node("SpeechSfx").max_distance > 24.0, tr(hud.line_label.text))

	# Наверху ничего не случится, сколько ни жди
	await _frames(roundi(15.0 / FRAME))
	_check("Ветка Б: пока игрок наверху, не начинается", branch.step == 0 and niche.state == states["LEFT"])
	_place_bellringer(Vector3(0.0, 2.55, -57.0), 0.0)
	_player.global_position = SAFE_SPOT
	_bellringer.set_physics_process(true)
	var start := await _run_until(func() -> bool: return branch.step == 1, 20.0)
	await _frames(3)
	_check("Ветка Б: игрок внизу, Врата открыты — лязг сверху", absf(start - branch.player_below_sec) < 0.3 and branch.get_node("RattleSfx").playing, "через %.1f с" % start)
	await _frames(60)
	_check("Ветка Б: Звонарь бежит к нише", _bellringer.ai_state == _ai_states["INVESTIGATE"] and _bellringer._is_rushing, "%.1f м/с" % _bellringer.velocity.length())

	# Поймал игрока до развязки: Послушник ещё жив
	niche.reset_to_checkpoint()
	_check("Ветка Б: смерть игрока до удара — Послушник жив", niche.state == states["LEFT"] and branch.step == 0 and chapters.novice_fate == fates["UNDECIDED"])
	branch.on_gates_opening()
	var calls := {"count": 0}
	branch.called_out.connect(func() -> void: calls.count += 1)
	await _run_until(func() -> bool: return branch.step == 1, 20.0)
	var call_out := await _run_until(func() -> bool: return calls.count > 0, 6.0)
	await _frames(3)
	_check("Ветка Б: зов сверху через 3.5–4 с, Звонарь ещё не добежал", call_out >= 3.5 and call_out <= 4.0 and branch.step == 1 and branch.get_node("CallOutSfx").playing
		and tr(hud.line_label.text) == tr(niche.call_out_line) and hud.line_panel.visible and not branch.get_node("RattleSfx").playing, "через %.1f с: %s" % [call_out, tr(hud.line_label.text)])
	var plea := await _run_until(func() -> bool: return branch.step == 2, 60.0)
	_check("Ветка Б: крик, когда Звонарь уже рядом", branch.step == 2 and branch.get_node("PleaSfx").playing and _bellringer.global_position.y > 13.0, "через %.1f с" % plea)
	# Игрок отвлёк Звонаря после крика: удара не будет, пока тот не вернётся
	await _frames(60)
	var beside := _bellringer.global_position
	_bellringer.global_position = Vector3(6.0, GALLERY_Y, -24.0)
	await _frames(3)
	_check("Ветка Б: Звонарь отвлёкся после крика — удара нет", branch.step == 0 and niche.state == states["LEFT"] and not branch.get_node("PleaSfx").playing)
	_bellringer.global_position = beside
	await _run_until(func() -> bool: return branch.step == 2, 60.0)
	var tear := await _run_until(func() -> bool: return branch.get_node("GrilleSfx").playing, 10.0)
	_check("Ветка Б: срыв решётки слышен после крика", absf(tear - branch.grille_time) < 0.2, "через %.1f с" % tear)
	await _frames(2)
	_check("Ветка Б: створка вылетает вместе со звуком, проход открыт", _is_grille_broken(niche) and niche.get_node("CellRegion").enabled and niche.state == states["LEFT"])
	# Отвлёкся уже после срыва: решётка обратно не встаёт, второго срыва нет
	beside = _bellringer.global_position
	_bellringer.global_position = Vector3(6.0, GALLERY_Y, -24.0)
	await _frames(3)
	_check("Ветка Б: отвлёкся после срыва — решётка открыта, Послушник жив", branch.step == 0 and _is_grille_broken(niche) and niche.state == states["LEFT"])
	_bellringer.global_position = beside
	await _run_until(func() -> bool: return branch.step == 2, 60.0)
	var repeated := {"is_torn_again": false}
	var strike := await _run_until(func() -> bool:
		repeated.is_torn_again = repeated.is_torn_again or branch.get_node("GrilleSfx").playing
		return niche.state == states["DEAD"], 10.0)
	_check("Ветка Б: второй раз решётку не рвут", not repeated.is_torn_again)
	_check("Ветка Б: зовёт один раз за игру", calls.count == 1, "%d" % calls.count)
	_check("Ветка Б: удар и тишина", absf(strike - branch.strike_time) < 0.2 and branch.get_node("StrikeSfx").playing and not niche.get_node("BreathSfx").playing, "через %.1f с" % strike)
	_check("Ветка Б: ABANDONED запомнено", chapters.novice_fate == fates["ABANDONED"])
	await _frames(60)
	_check("Ветка Б: решётка выломана внутрь", _is_grille_broken(niche))
	_check("Ветка Б: ниша пуста, замок открыт", not niche.get_node("Novice").is_visible_in_tree() and niche.get_node("EmptyShackle").visible and niche.lock.get_interact_prompt() == "")
	var back := await _run_until(func() -> bool: return _bellringer.ai_state == _ai_states["PATROL"] and _bellringer.global_position.y < 3.0, 90.0)
	_check("Ветка Б: Звонарь вернулся в неф", _bellringer.global_position.y < 3.0, "за %.1f с" % back)
	niche.reset_to_checkpoint()
	_check("Ветка Б: смерть игрока её не отменяет", niche.state == states["DEAD"] and chapters.novice_fate == fates["ABANDONED"] and _is_grille_broken(niche))
	# Пустая камера — не убежище: Звонарь дотягивается до игрока и внутри
	_bellringer.set_physics_process(false)
	var depth := await _walk_into_cell(niche)
	_check("Ветка Б: игрок входит в пустую камеру", depth < -1.2, "Z = %.2f" % depth)
	_player.set_physics_process(false)
	_player.global_position = niche.to_global(Vector3(0.3, 0.05, -1.5))
	_caught = false
	_place_bellringer(niche.to_global(Vector3(-4.0, 0.05, 1.4)), 0.0)
	await _frames(3)
	_bellringer.set_physics_process(true)
	_perception.hear_noise(_player.global_position, 30.0)
	await _run_until(func() -> bool: return _caught, 20.0)
	_check("Ветка Б: Звонарь достаёт игрока в камере", _caught, "Звонарь в %.2f м" % _bellringer.global_position.distance_to(_player.global_position))
	_player.global_position = SAFE_SPOT
	_bellringer.set_physics_process(false)


## Прошёл мимо не останавливаясь, потом умер рядом с нишей.
func _check_novice_passed_by() -> void:
	await _reload_act()
	var niche: Node3D = _shell.act_level.get_node("NoviceNiche")
	var states: Dictionary = niche.get_script().get_script_constant_map()["State"]
	var hud: Node = _shell.hud
	_player.global_position = Vector3(8.0, GALLERY_Y, -36.0)
	await _run_until(func() -> bool:
		_player.global_position.z -= 2.7 * FRAME
		return _player.global_position.z < -60.0, 20.0)
	await _run_until(func() -> bool: return niche.state == states["LEFT"], 10.0)
	_check("Прошёл мимо шагом: шёпот вслед, ветка Б взведена", niche.state == states["LEFT"] and tr(hud.line_label.text) == tr(niche.whisper_line), tr(hud.line_label.text))

	await _reload_act()
	niche = _shell.act_level.get_node("NoviceNiche")
	hud = _shell.hud
	_player.global_position = niche.global_position + Vector3(-1.6, 0.0, 0.0)
	await _frames(120)
	_player.set_controls_enabled(false)
	hud.clear()
	await _frames(roundi(8.0 / FRAME))
	_check("Умер у ниши: Послушник молчит", not hud.line_panel.visible and tr(hud.line_label.text) != tr(niche.plea_line))
	niche.reset_to_checkpoint()
	_player.global_position = SAFE_SPOT
	_player.set_controls_enabled(true)
	await _frames(roundi(4.0 / FRAME))
	_check("Возродился у входа: шёпота нет", not hud.line_panel.visible and niche.state == states["LEFT"])


## Ветка А на свежем акте: удержание E, шум на весь неф, подъём, уход в лаз.
func _check_novice_saved() -> void:
	await _reload_act()
	var niche: Node3D = _shell.act_level.get_node("NoviceNiche")
	var states: Dictionary = niche.get_script().get_script_constant_map()["State"]
	var chapters := root.get_node("ChapterManager")
	var fates: Dictionary = chapters.get_script().get_script_constant_map()["NoviceFate"]
	var hud: Node = _shell.hud
	var lock: Node3D = niche.lock
	_check("Новый акт: решение сброшено", chapters.novice_fate == fates["UNDECIDED"] and niche.state == states["UNMET"])
	_place_bellringer(Vector3(8.0, 2.55, -26.0), 0.0)

	_check("Замок: решётка цела", not _is_grille_broken(niche))
	var depth := await _walk_into_cell(niche)
	_check("Ветка А: решётка не пускает в камеру", depth > 0.2, "Z = %.2f" % depth)
	_player.set_physics_process(true)
	await _check_prybar(niche)
	# Издали замок видно, но рука не дотянется
	_player.global_position = niche.to_global(Vector3(-0.9, 0.05, 1.35))
	_look_at_point(lock.global_position)
	await _frames(20)
	_check("Замок: с двух метров подсказки нет", tr(hud.prompt_label.text) != tr(lock.prompt) and not lock.can_hold(), tr(hud.prompt_label.text))
	# Сбоку от арки до замка меньше полутора метров, но между ними каменный откос
	var opening: Vector3 = lock.get_node("InteractZone/Col").global_position
	_player.global_position = niche.to_global(Vector3(-2.2, 0.05, 0.58))
	_look_at_point(opening)
	await _frames(20)
	_check("Замок: сквозь откос не сбить", tr(hud.prompt_label.text) != tr(lock.prompt) and not lock.can_hold(), tr(hud.prompt_label.text))
	# Начал у самого предела и отступил: удержание срывается
	_player.global_position = niche.to_global(Vector3(-0.95, 0.05, 0.85))
	_look_at_point(lock.global_position)
	await _frames(20)
	_player._try_interact()
	Input.action_press("interact")
	await _frames(20)
	var was_holding: bool = hud.hold_ring.visible
	_player.global_position = niche.to_global(Vector3(-0.95, 0.05, 1.25))
	_look_at_point(lock.global_position)
	await _frames(5)
	_check("Замок: отступил дальше руки — сброс", was_holding and not hud.hold_ring.visible and not lock.is_broken)
	Input.action_release("interact")
	_player.global_position = niche.to_global(Vector3(-0.95, 0.05, 0.5))
	_look_at_point(lock.global_position)
	await _frames(20)
	_check("Замок: подсказка", tr(hud.prompt_label.text) == root.get_node("GameSettings").fill_keys(tr(lock.prompt)), tr(hud.prompt_label.text))
	_check("Замок: мысль о звоне сразу, до срыва", tr(hud.line_label.text).contains(tr(niche.lock_thought)), tr(hud.line_label.text))

	var heard: Array[float] = []
	_perception.noise_heard.connect(func(_position: Vector3, radius: float) -> void: heard.append(radius))
	_player._try_interact()
	Input.action_press("interact")
	var shake := 0.0
	for frame: int in 60:
		await physics_frame
		shake = maxf(shake, _player._shake_trauma)
	_check("Замок: кольцо растёт, цепь скрежещет, камера дрожит", hud.hold_ring.visible and lock.get_node("StrainSfx").playing and shake > 0.1, "дрожь до %.2f" % shake)
	Input.action_release("interact")
	await _frames(10)
	_check("Замок: отпустил — сброс", not lock.is_broken and not hud.hold_ring.visible and not lock.get_node("StrainSfx").playing)
	_player._try_interact()
	Input.action_press("interact")
	var held := await _run_until(func() -> bool: return lock.is_broken, 5.0)
	Input.action_release("interact")
	_check("Замок сбит удержанием", lock.is_broken and absf(held - lock.hold_duration) < 0.1 and lock.get_node("BreakSfx").playing, "%.2f с" % held)
	await _frames(roundi(lock.fall_duration / FRAME) + 5)
	var prybar: Node3D = lock.get_node("Prybar")
	var fallen: Vector3 = niche.to_local(prybar.global_position)
	_check("Погнутый прут лежит на полу камеры и больше не в руках", prybar.visible and prybar.get_node("PrybarBent").visible and not prybar.get_node("Prybar").visible and not lock.has_prybar and fallen.y < 0.05 and fallen.z < -0.4, "%s" % fallen)
	_check("Ветка А: Звонарь услышал срыв", heard.has(niche.break_noise_radius), "радиусы %s" % [heard])
	_check("Ветка А: SAVED запомнено", niche.state == states["FREED"] and chapters.novice_fate == fates["SAVED"])
	# Игрок убегает: Звонарю остаётся сам шум
	_player.set_physics_process(false)
	_player.global_position = SAFE_SPOT
	_bellringer._go_to_patrol_point(0)
	_bellringer.set_physics_process(true)
	_perception.hear_noise(lock.global_position, niche.break_noise_radius)
	var top := {"speed": 0.0}
	var arrival := await _run_until(func() -> bool:
		if _bellringer._is_on_stairs(_bellringer.global_position.y):
			top.speed = maxf(top.speed, _bellringer.velocity.length())
		return _bellringer.global_position.y > 13.9, 60.0)
	_check("Ветка А: Звонарь бежит вверх по ЮЗ-лестнице", _bellringer.global_position.y > 13.9 and _bellringer.global_position.x > 0.0 and top.speed > 3.0, "наверху через %.1f с, до %.1f м/с" % [arrival, top.speed])
	var gone := await _run_until(func() -> bool: return not niche.get_node("Novice").visible, 20.0)
	_check("Ветка А: Послушник ушёл в лаз раньше Звонаря", not niche.get_node("Novice").visible and _bellringer.global_position.distance_to(niche.global_position) > 3.0, "через %.1f с после срыва" % (arrival + gone))
	niche.reset_to_checkpoint()
	niche.reset_to_checkpoint()
	_check("Ветка А: решётка осталась заклиненной", not _is_grille_broken(niche))
	_check("Ветка А: смерть игрока её не отменяет", niche.state == states["FREED"] and chapters.novice_fate == fates["SAVED"])
	_bellringer.set_physics_process(false)


## Без прута замок не поддаётся. Прут берут из-под руки «Боровшегося», плашка гаснет сама, смерть его не отнимает.
func _check_prybar(niche: Node3D) -> void:
	var hud: Node = _shell.hud
	var lock: Node3D = niche.lock
	var act: Node3D = _shell.act_level
	var prybar: Node3D = act.get_node("SecondFloorPoints/Struggler_S3/IronPrybar")
	_player.global_position = niche.to_global(Vector3(-0.95, 0.05, 0.5))
	_look_at_point(lock.global_position)
	await _frames(20)
	_check("Замок без прута: подсказка осмотра", tr(hud.prompt_label.text) == root.get_node("GameSettings").fill_keys(tr(lock.prompt_no_tool)) and not lock.can_hold(), tr(hud.prompt_label.text))
	_player._try_interact()
	Input.action_press("interact")
	await _frames(roundi(3.0 / FRAME))
	Input.action_release("interact")
	_check("Замок без прута: удержанием не сбить", not lock.is_broken and not hud.hold_ring.visible and not lock.get_node("StrainSfx").playing)
	await _run_until(func() -> bool: return tr(hud.line_label.text).contains(tr(niche.no_tool_thought)), 20.0)
	_check("Замок без прута: мысль", tr(hud.line_label.text).contains(tr(niche.no_tool_thought)) and not tr(hud.line_label.text).contains(tr(niche.lock_thought)), tr(hud.line_label.text))
	_player._try_interact()
	await _run_until(func() -> bool: return not hud.is_line_shown(), 10.0)
	await _run_until(func() -> bool: return hud.is_line_shown() and tr(hud.line_label.text).contains(tr(niche.no_tool_thought)), 4.0)
	_check("Замок без прута: второе E при той же мысли её не повторяет", not (hud.is_line_shown() and tr(hud.line_label.text).contains(tr(niche.no_tool_thought))), tr(hud.line_label.text))

	_player.global_position = prybar.global_position + Vector3(-1.1, 0.05, 0.3)
	_look_at_point(prybar.global_position)
	await _frames(20)
	_check("Прут: подсказка", tr(hud.prompt_label.text) == "E — взять железный прут", tr(hud.prompt_label.text))
	_player._try_interact()
	await _frames(30)
	_check("Прут взят: лязг, плашка с иконкой, под рукой пусто", prybar.get_node("TakeSfx").playing and hud.item_notice.visible and tr(hud.item_label.text) == "Железный прут" and hud.item_icon.texture != null
		and not prybar.get_node("Model").visible and lock.has_prybar, hud.item_label.text)
	_check("Прут взят: подсказки больше нет", not hud.prompt_panel.visible, tr(hud.prompt_label.text))
	await _frames(roundi((hud.item_notice_duration + hud.seal_counter_fade * 3.0) / FRAME))
	_check("Плашка погасла сама через 3.5 с", not hud.item_notice.visible and is_equal_approx(hud.item_notice_duration, 3.5))
	act.reset_to_checkpoint()
	_bellringer.set_physics_process(false)
	_check("Смерть игрока прут не отнимает", lock.has_prybar and not prybar.get_node("Model").visible)


## «Тихий чекпоинт»: печать закреплена после 10 с спокойного патруля. Расследование держит отсчёт, погоня начинает заново.
func _check_seal_checkpoint() -> void:
	await _reload_act()
	var act: Node3D = _shell.act_level
	var hud: Node = _shell.hud
	var seals: Array = act._seals
	var gates: Node3D = act.get_node("Interactables/CrossingGates")
	var calm: float = act.seal_checkpoint_calm_sec
	_player.global_position = SAFE_SPOT
	_check("Чекпоинт: 10 с спокойствия", is_equal_approx(calm, 10.0))
	seals[0].interact()
	_check("Чекпоинт: срыв печати поднял Звонаря", _bellringer.ai_state == _ai_states["INVESTIGATE"])
	await _stay("INVESTIGATE", calm + 2.0)
	_check("Чекпоинт: пока он ищет, печать не закреплена", not seals[0].sealed_confirmed and is_zero_approx(seals[0].calm_time))
	await _stay("PATROL", calm - 1.0)
	await _stay("SEARCH", 3.0)
	_check("Чекпоинт: поиск держит отсчёт на месте", not seals[0].sealed_confirmed and seals[0].calm_time > calm - 1.2, "%.1f с" % seals[0].calm_time)
	await _stay("CHASE", 0.1)
	_check("Чекпоинт: погоня начинает отсчёт заново", is_zero_approx(seals[0].calm_time))
	await _stay("PATROL", calm - 0.5)
	var is_early: bool = seals[0].sealed_confirmed
	hud.clear()
	await _stay("PATROL", 0.8)
	_check("Чекпоинт: закреплена через 10 с патруля, на экране ничего", not is_early and seals[0].sealed_confirmed and not hud.line_panel.visible and not hud.seal_counter.visible and not hud.item_notice.visible)

	# Вторая сорвана, игрока поймали во время побега
	seals[1].interact()
	await _stay("CHASE", 1.0)
	act.reset_to_checkpoint()
	_bellringer.set_physics_process(false)
	await _frames(3)
	_check("Смерть в побеге: закреплённая сорвана, свежая снова цела", seals[0].is_broken and not seals[1].is_broken and not seals[2].is_broken and act._seals_broken == 1)
	_check("Смерть в побеге: на Вратах две цепи", _visible_chains(gates) == 2, "%d" % _visible_chains(gates))
	act._on_look_target_changed(gates)
	_check("Смерть в побеге: счётчик 1 / 3", tr(hud.seal_counter_label.text) == "Печати: 1 / 3", tr(hud.seal_counter_label.text))
	_check("Смерть в побеге: целая печать снова срывается, сорванная — нет", seals[1].can_hold() and not seals[0].can_hold())

	seals[1].interact()
	await _stay("INVESTIGATE", 1.0)
	_check("Вторая печать: упала ровно одна цепь", _visible_chains(gates) == 1 and act._seals_broken == 2, "%d" % _visible_chains(gates))
	seals[2].interact()
	await _stay("INVESTIGATE", 1.0)
	_check("Три печати, засов держит", _visible_chains(gates) == 0 and not gates.is_open)
	await _stay("PATROL", calm + 0.2)
	act.reset_to_checkpoint()
	_bellringer.set_physics_process(false)
	_check("Три закреплённые печати пережили смерть, Врата держит засов", act._seals_broken == 3 and _visible_chains(gates) == 0 and not gates.is_open)
	# Код набран, Врата открылись, и игрока поймали уже после
	gates.is_bolt_drawn = true
	gates.unlock_and_open()
	await _frames(30)
	var flashes := {"count": 0}
	_shell.lightning.flashed.connect(func(_strength: float = 0.0) -> void: flashes.count += 1)
	act.reset_to_checkpoint()
	_bellringer.set_physics_process(false)
	await _frames(30)
	_check("Смерть после открытия Врат: створки распахнуты без грохота и молнии", gates.is_open and rad_to_deg(gates.left_pivot.rotation.y) > 90.0 and not gates.grind_sfx.playing and flashes.count == 0)
	_check("Смерть после открытия Врат: ветка Б взведена", act.get_node("NoviceNiche").abandonment._are_gates_open)

	# То же с живым Звонарём: сам пришёл, поискал, вернулся в патруль
	await _reload_act()
	act = _shell.act_level
	_check("Акт II с нуля: печати целы, прута нет", act._seals.all(func(seal: Node3D) -> bool: return not seal.is_broken and not seal.sealed_confirmed) and not act.get_node("NoviceNiche").lock.has_prybar)
	_player.global_position = SAFE_SPOT
	_player.set_lantern_open(false)
	_place_bellringer(Vector3(0.0, 2.55, -30.0), 0.0)
	_bellringer.set_physics_process(true)
	act._seals[0].interact()
	var patrol := await _run_until(func() -> bool: return _bellringer.ai_state == _ai_states["PATROL"], 60.0)
	var confirmed := await _run_until(func() -> bool: return act._seals[0].sealed_confirmed, 60.0)
	_check("Живой Звонарь: печать закрепилась через 10 с после возврата в патруль", absf(confirmed - calm) < 0.2, "патруль через %.1f с, ещё %.1f с" % [patrol, confirmed])
	_bellringer.set_physics_process(false)


## Звонарь стоит на месте и держит состояние: проверяется только отсчёт акта.
func _stay(state: String, seconds: float) -> void:
	_bellringer._set_state(_ai_states[state])
	await _frames(roundi(seconds / FRAME))


func _visible_chains(gates: Node3D) -> int:
	return gates.chains_container.get_children().filter(func(chain: Node3D) -> bool: return chain.visible).size()


## Мысль о Звонаре: встреча взглядом, вспышкой или вплотную. Звучит, когда он спокоен, и один раз.
func _check_sighting() -> void:
	for step: Array in [
		["взглядом с 9 м", Vector3(0.0, 0.0, -9.0), false, true],
		["за спиной в 9 м", Vector3(0.0, 0.0, 9.0), false, false],
		["в темноте, 14 м", Vector3(2.5, 0.0, -14.0), false, false],
		["вспышкой с 14 м", Vector3(2.5, 0.0, -14.0), true, true],
		["за спиной в 5 м", Vector3(0.0, 0.0, 5.0), false, true],
	]:
		await _reload_act()
		var sighting: Node = _shell.act_level.get_node("BellringerSighting")
		var hud: Node = _shell.hud
		_player.global_position = OPEN_SPOT
		_look_at_point(OPEN_SPOT + Vector3(0.0, 1.4, -10.0))
		_place_bellringer(SAFE_SPOT, 0.0)
		await _run_until(func() -> bool: return sighting._time > sighting.start_delay, 12.0)
		var is_met_early: bool = sighting.is_met
		hud.clear()
		_bellringer.global_position = OPEN_SPOT + step[1]
		_bellringer._set_state(_ai_states["CHASE"])
		if step[2]:
			_shell.lightning.strike()
		await _frames(roundi(2.0 / FRAME))
		await _stay("SEARCH", sighting.calm_sec + 1.0)
		_check("Встреча %s: %s, в погоне и поиске мысль молчит" % [step[0], "замечен" if step[3] else "не замечен"], not is_met_early and sighting.is_met == step[3] and not hud.line_panel.visible)
		await _stay("PATROL", sighting.calm_sec + 0.3)
		_check("Встреча %s: мысль %s" % [step[0], "звучит" if step[3] else "не звучит"], (hud.line_panel.visible and tr(hud.line_label.text).contains("Он даже не дышит. Только слушает чужой шаг.")) == step[3], tr(hud.line_label.text))
		if step[3]:
			hud.clear()
			_shell.act_level.reset_to_checkpoint()
			_bellringer.set_physics_process(false)
			await _stay("PATROL", 3.0)
			_check("Встреча %s: второй раз не звучит" % step[0], not hud.line_panel.visible)


func _is_grille_broken(niche: Node3D) -> bool:
	var grille := niche.get_node("Grille")
	var is_torn: bool = grille.get_node("GrilleLeafTorn").visible and grille.get_node("WedgePushed").visible
	var is_whole: bool = grille.get_node("GrilleLeaf").visible or grille.get_node("Wedge").visible
	return is_torn and not is_whole and niche.get_node("GrilleBody/ColClosed").disabled


## Идёт прямо в проём решётки. Возвращает, до какой глубины дошёл: Z в осях ниши, прутья на -0.32.
func _walk_into_cell(niche: Node3D) -> float:
	_player.global_position = niche.to_global(Vector3(0.35, 0.05, 1.6))
	_look_at_point(niche.to_global(Vector3(0.35, 1.6, -3.0)))
	_player.set_physics_process(true)
	Input.action_press("move_forward")
	await _frames(120)
	Input.action_release("move_forward")
	await _frames(10)
	return niche.to_local(_player.global_position).z


func _look_at_point(point: Vector3) -> void:
	_player.look_at(Vector3(point.x, _player.global_position.y, point.z))
	var eye: Vector3 = _player.head.global_position
	_player.head.rotation.x = atan2(point.y - eye.y, _flat_distance(eye, point))
	_player._pitch = _player.head.rotation.x


## Акт II с нуля, как после «Продолжить».
func _reload_act() -> void:
	_obstacles.clear()
	root.get_node("ChapterManager").launch_standalone(2)
	await _frames(30)
	_shell = current_scene
	while _shell.act_level == null or _shell.state != 1:
		await physics_frame
	await _frames(30)
	_shell.lightning.set_process(false)
	_player = _shell.player
	_bellringer = _shell.act_level.get_node("FacelessBellringer")
	_perception = _bellringer.perception
	for connection: Dictionary in _bellringer.player_caught.get_connections():
		_bellringer.player_caught.disconnect(connection.callable)
	_bellringer.player_caught.connect(func() -> void: _caught = true)
	_bellringer.set_physics_process(false)
	_player.set_physics_process(false)
	while not _bellringer._is_navigation_ready():
		await physics_frame


## Игрок своим ходом тычется в камни завала Южной эмпоры со всех сторон. Застрять насмерть нельзя: прыжка в игре нет.
func _check_player_at_collapse() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stuck := 0
	var travelled := 0.0
	_player.set_physics_process(true)
	Input.action_press("move_forward")
	for attempt: int in 260:
		if attempt % 10 == 0:
			_player.global_position = Vector3(5.6, GALLERY_Y + 0.05, -33.0 + rng.randf_range(-4.5, 4.5))
		_player.rotation.y = rng.randf_range(-PI, PI)
		var start := _player.global_position
		await _frames(45)
		var moved := _flat_distance(start, _player.global_position)
		travelled += moved
		if moved < 0.05 and not await _can_walk_away():
			stuck += 1
			print("  застрял: %s" % _player.global_position)
			_player.global_position = Vector3(5.6, GALLERY_Y + 0.05, -33.0)
	Input.action_release("move_forward")
	_player.set_physics_process(false)
	_check("Игрок у завала: нигде не застревает", stuck == 0 and travelled > 50.0, "260 попыток, пройдено %.0f м" % travelled)


## Игрок поднимается вплотную к наружной стене, чуть разворачиваясь к ней: скользит вдоль камня, а не встаёт.
func _check_player_on_stairs() -> void:
	var stops := 0
	var runs := 0
	var longest := 0.0
	_player.set_physics_process(true)
	Input.action_press("move_forward")
	# Южная лестница — зеркало северной, поэтому и крутит в другую сторону
	for step: Array in [["StairNorth", -1.0], ["StairSouth", 1.0]]:
		var axis: Vector3 = _shell.act_level.get_node("CathedralNave/Towers/" + step[0]).global_position
		for direction: float in [1.0, -1.0]:
			# Плюс — жмётся к наружной стене, минус — к столбу
			for lean: float in [3.0, 20.0, 45.0, -30.0]:
				var angle: float = deg_to_rad(STAIR_FOOT_DEG if direction > 0.0 else STAIR_TOP_DEG)
				_player.global_position = axis + Vector3(-step[1] * sin(angle) * 2.3, 0.05 if direction > 0.0 else STAIR_TOP_HEIGHT, -cos(angle) * 2.3)
				_player.velocity = Vector3.ZERO
				var still := 0.0
				var time := 0.0
				while time < 40.0 and still < 0.5 and not _is_stair_passed(direction):
					var out := _player.global_position - axis
					out.y = 0.0
					var heading := out.normalized().rotated(Vector3.UP, step[1] * direction * deg_to_rad(90.0 - lean))
					_player.rotation.y = atan2(-heading.x, -heading.z)
					var before := _player.global_position
					await physics_frame
					time += FRAME
					still = still + FRAME if before.distance_to(_player.global_position) < 0.002 else 0.0
				runs += 1
				longest = maxf(longest, time)
				if not _is_stair_passed(direction):
					stops += 1
					print("  встал: %s, %s, уклон к стене %.0f°, %s" % [step[0], "вверх" if direction > 0.0 else "вниз", lean, _player.global_position])
	Input.action_release("move_forward")
	_player.set_physics_process(false)
	_check("Игрок на лестницах вплотную к стене и к столбу, вверх и вниз", stops == 0, "%d проходов, остановок %d, дольше всех %.1f с" % [runs, stops, longest])


func _is_stair_passed(direction: float) -> bool:
	return _player.global_position.y > GALLERY_Y - 0.3 if direction > 0.0 else _player.global_position.y < 2.75


func _can_walk_away() -> bool:
	for i: int in 16:
		var start := _player.global_position
		_player.rotation.y = TAU * i / 16.0
		await _frames(20)
		if _flat_distance(start, _player.global_position) > 0.1:
			return true
	return false


func _run_until(done: Callable, limit: float) -> float:
	var time := 0.0
	while time < limit and not done.call():
		await physics_frame
		time += FRAME
	return time


func _place_bellringer(spot: Vector3, yaw: float) -> void:
	_caught = false
	_bellringer._caught_emitted = false
	_bellringer.global_position = spot
	_bellringer.rotation = Vector3(0.0, yaw, 0.0)
	_bellringer.velocity = Vector3.ZERO
	_bellringer._head_pivot.rotation = Vector3.ZERO
	_bellringer.perception.reset()


func _behind(distance: float) -> Vector3:
	return _around(180.0, distance)


## Точка под углом angle_deg от взгляда Звонаря на заданном расстоянии от его глаз по горизонтали.
func _around(angle_deg: float, distance: float) -> Vector3:
	var eyes: Vector3 = _perception.global_position
	var gaze: Vector3 = -_perception.global_basis.z
	gaze.y = 0.0
	var point := eyes + gaze.normalized().rotated(Vector3.UP, deg_to_rad(angle_deg)) * distance
	return Vector3(point.x, _bellringer.global_position.y, point.z)


func _on_navmesh(map: RID, point: Vector3) -> Vector3:
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return Vector3(snapped.x, point.y, snapped.z)


func _names(states: Array[int]) -> String:
	var names: Array[String] = []
	for state: int in states:
		names.append(_ai_states.find_key(state))
	return " → ".join(names)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
