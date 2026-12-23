extends SceneTree
## Автопроверка стелса Звонаря: погоня у колонны и что он замечает за спиной. Запуск из корня репозитория:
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
	await _check_reactions()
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


func _watch_behind(spot: Vector3, distance: float, lantern_open: bool) -> Dictionary:
	_place_bellringer(spot, 0.0)
	_player.set_lantern_open(lantern_open)
	_player.global_position = _behind(distance)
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
	_bellringer.model_root.rotation = Vector3.ZERO
	_bellringer._hood_pivot.rotation = Vector3.ZERO
	_bellringer.perception.reset()


## Точка за спиной Звонаря на заданном расстоянии от его глаз по горизонтали.
func _behind(distance: float) -> Vector3:
	var eyes: Vector3 = _perception.global_position
	var back: Vector3 = _perception.global_basis.z
	back.y = 0.0
	var point := eyes + back.normalized() * distance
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
