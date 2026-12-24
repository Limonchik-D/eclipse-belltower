extends SceneTree
## Автопроверка стелса Звонаря: погоня у колонны, что он замечает за спиной и сбоку, лязг цепей на печати. Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_stealth.gd
## С --fixed-fps 60 каждый кадр — ровно 1/60 с игрового времени, и проверка идёт быстрее реального времени.
## Код выхода 1, если есть провал.

const FRAME: float = 1.0 / 60.0
## Колонна NavePillarL2 нефа, сечение 1.9 × 1.9 м.
const PILLAR: Vector3 = Vector3(-4.8, 2.6, -37.0)
const CHASE_LIMIT: float = 15.0
## Открытое место в центре нефа, лицом к алтарю (-Z).
const OPEN_SPOT: Vector3 = Vector3(0.0, 2.6, -33.0)

var _failed: int = 0
var _shell: Node
var _player: CharacterBody3D
var _bellringer: CharacterBody3D
var _perception: Node3D
var _caught: bool = false
var _noises: int = 0
var _glows: int = 0
## Перечисление AIState Звонаря. Берётся из его скрипта при запуске: класс по имени здесь не виден до автозагрузок.
var _ai_states: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _frames(30)
	current_scene.start_play()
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
	_perception.noise_heard.connect(func(_point: Vector3) -> void: _noises += 1)
	_perception.glow_noticed.connect(func(_point: Vector3) -> void: _glows += 1)
	# Игрок стоит там, где его поставили
	_player.set_physics_process(false)
	while not _bellringer._is_navigation_ready():
		await physics_frame

	await _check_chase_at_pillar()
	await _check_behind_back()
	await _check_flank()
	await _check_seal_strain()
	await _check_reactions()
	await _check_strain_stops()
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
		_bellringer._agent.target_position = OPEN_SPOT + Vector3(0.0, 0.0, -12.0)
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
