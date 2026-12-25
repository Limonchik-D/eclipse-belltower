extends SceneTree
## Автопроверка Акта III: дверь из Акта II и судьба Послушника в темноте, автосохранение, титр, план собора, обход Звонаря, погоня, органы чувств и вспышки.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_act3.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- leave, -- save, -- plan, -- patrol, -- chase и -- senses в конце команды.

const FRAME: float = 1.0 / 60.0
const CHASE_LIMIT: float = 15.0
## Обход длиной около 200 м на 1.9 м/с. Дольше этого — Звонарь где-то застрял.
const PATROL_LIMIT: float = 170.0
## Доля обхода, когда вспышка выдала бы игрока в лучшем месте укрытия, %. Открытое место — 13–16%.
const SHELTER_EXPOSURE: float = 2.5
## Западные ниши рукавов видны издалека сквозь арку бокового прохода: полуукрытие, вдвое лучше открытого места.
const HALF_SHELTER_EXPOSURE: float = 6.5
## Столько секунд хватает стамины.
const SPRINT_SEC: float = 3.4
const MAX_STILL: float = 0.5
## Центр полукружия Хоров, вокруг него идёт Деамбулаторий.
const APSE: Vector3 = Vector3(0.0, 0.0, -22.2)
const OPEN_SPOT: Vector3 = Vector3(0.0, 0.0, -3.6)
## Здесь игрок не мешает обходу: глухой торец южного бокового прохода за западной дверью.
const AWAY: Vector3 = Vector3(8.6, 0.0, 13.0)
const PORTAL_LINE: String = "Путь к Колокольне заперт засовом капелл"

var _failed: int = 0
var _shell: Node
var _act: Node3D
var _player: CharacterBody3D
var _hud: Node
var _chapters: Node
var _audio: Node
var _bellringer: CharacterBody3D
var _perception: Node3D
var _ai_states: Dictionary
var _caught: bool = false
var _noises: int = 0
var _glows: int = 0
## Сколько кадров Звонарь был внутри камня или мебели и где впервые.
var _inside_frames: int = 0
var _inside_spot: Vector3
## Узел ветки Б, за звуками которого следит проверка ухода.
var _branch: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_chapters = root.get_node("ChapterManager")
	_audio = root.get_node("AudioManager")
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "leave" in parts:
		await _check_leave()
	if parts.is_empty() or "save" in parts:
		await _check_save()
	if parts.is_empty() or "plan" in parts:
		await _check_plan()
		await _check_portal()
	if parts.is_empty() or "patrol" in parts:
		await _check_patrol()
	if parts.is_empty() or "chase" in parts:
		await _check_chase()
	if parts.is_empty() or "senses" in parts:
		await _check_senses()
		await _check_flash()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


## Игрок уходит через настоящую дверь. Случаи: не встретил, встретил и ушёл, уже звал, развязка уже началась, освободил.
func _check_leave() -> void:
	for case: String in ["не встретил", "ушёл", "уже звал", "развязка идёт", "развязка идёт, загрузка долгая", "освободил"]:
		var title := "Уход, %s: " % case
		await _open_act(2)
		_shell.lightning.set_process(false)
		_bellringer.set_physics_process(false)
		var niche: Node3D = _act.get_node("NoviceNiche")
		_branch = niche.abandonment
		var states: Dictionary = niche.get_script().get_script_constant_map()["State"]
		var door: Node3D = _act.get_node("CathedralNave/BelltowerPassage/TranseptDoor")
		if case == "не встретил":
			_check("Дверь стоит в проходе за Вратами, подсказка есть", door.get_interact_prompt() == "E — открыть дверь")
		_player.global_position = Vector3(0.0, 2.6, -72.0)
		match case:
			"ушёл":
				niche.state = states["LEFT"]
			"уже звал":
				niche.state = states["MET"]
				_branch._has_called_out = true
			"развязка идёт", "развязка идёт, загрузка долгая":
				niche.state = states["LEFT"]
				_bellringer.global_position = _branch.global_position
				_branch._take_novice()
				await _wait(1.0)
			"освободил":
				niche.state = states["FREED"]
				_chapters.novice_fate = 1
		var heard: Dictionary[String, bool] = {}
		var watch := func() -> void:
			if not is_instance_valid(_branch):
				return
			for sfx: String in ["RattleSfx", "CallOutSfx", "PleaSfx", "GrilleSfx", "CrySfx", "StrikeSfx"]:
				if (_branch.get_node(sfx) as AudioStreamPlayer3D).playing:
					heard[sfx] = true
			if is_instance_valid(_bellringer) and _bellringer.alert_3d.playing:
				heard["Toll"] = true
			if (_audio.find_child("PlayerFootsteps", true, false) as AudioStreamPlayer).playing:
				heard["Steps"] = true
		var pleas := {"count": 0, "was_playing": false}
		var count_pleas := func() -> void:
			var is_playing: bool = is_instance_valid(_branch) and (_branch.get_node("PleaSfx") as AudioStreamPlayer3D).playing
			pleas.count += int(is_playing and not pleas.was_playing)
			pleas.was_playing = is_playing
		physics_frame.connect(watch)
		physics_frame.connect(count_pleas)
		_chapters.debug_load_delay = 2.5 if case.ends_with("долгая") else 0.0
		await _stand(Vector3(0.0, 2.6, -74.4), door.global_position + Vector3.UP * 1.5)
		_tap("interact")
		await _frames(5)
		var time := await _until(func() -> bool: return _chapters.current_act == 3, 40.0)
		physics_frame.disconnect(watch)
		physics_frame.disconnect(count_pleas)
		_chapters.debug_load_delay = 0.0
		if case.begins_with("развязка идёт"):
			_check(title + "доиграла с того же места, не сначала", pleas.count == 1 and not heard.has("RattleSfx") and not heard.has("CallOutSfx"), "мольба %d раз" % pleas.count)
		var is_told := not case in ["не встретил", "освободил"]
		_check(title + "Акт III открылся с экрана в темноте", _chapters.current_act == 3 and is_equal_approx(_shell._fade_rect.modulate.a, 1.0), "через %.1f с" % time)
		_check(title + "в темноте слышны шаги", heard.has("Steps"))
		_check(title + ("развязка прозвучала целиком" if is_told else "развязки не слышно"),
			(["GrilleSfx", "Toll", "CrySfx", "StrikeSfx"].all(func(sfx: String) -> bool: return heard.has(sfx))) == is_told
			and (is_told or not heard.has("RattleSfx")), str(heard.keys()))
		if case in ["ушёл", "уже звал"]:
			_check(title + "зовёт один раз за игру", heard.has("CallOutSfx") == (case == "ушёл") and heard.has("PleaSfx") == (case == "уже звал"))
		var fate: int = {"не встретил": 0, "освободил": 1}.get(case, 2)
		var file := ConfigFile.new()
		file.load(_chapters._save_path)
		_check(title + "судьба записана в сохранение Акта III", _chapters.novice_fate == fate and file.get_value("progress", "novice_fate", -1) == fate and file.get_value("progress", "current_act", -1) == 3,
			"судьба %d" % _chapters.novice_fate)
		await _until(func() -> bool: return _shell.state == 1, 5.0)
		await _frames(2)
		_find()
		_check(title + "Акт II выгружен, дверь за спиной закрыта", root.find_children("Act2*", "", true, false).is_empty() and _act.name.begins_with("Act3")
			and _act.get_node("Interactables/ArrivalDoor").get_interact_prompt() == "" and _act.get_node("Interactables/ArrivalDoor/CloseSfx").playing)
		if case == "не встретил":
			await _check_entrance()


## Сначала вспышка, потом титр. Первая вспышка игрока не выдаёт.
func _check_entrance() -> void:
	# Звонарь стоит на оси зала лицом к игроку: выдать может только вспышка
	_bellringer.set_physics_process(false)
	_place_bellringer(Vector3.ZERO, PI)
	var flash := {"count": 0, "title_before": false}
	_shell.lightning.flashed.connect(func() -> void: flash.count += 1)
	var time := await _until(func() -> bool:
		flash.title_before = flash.title_before or _hud.act_title.visible
		return flash.count > 0, 4.0)
	_check("Вход: вспышка раньше титра", flash.count == 1 and not flash.title_before, "через %.2f с" % time)
	await _frames(3)
	_check("Вход: первая вспышка не выдаёт игрока", flash.count == 1 and not _perception.is_player_detected)
	await _wait(_act.act_title_delay + 0.3)
	_check("Вход: титр «%s»" % _act.act_title, _hud.act_title.visible and _act.act_title.begins_with("АКТ III — "))
	_shell.lightning.strike()
	await _until(func() -> bool: return flash.count > 1, 2.0)
	await _frames(2)
	_check("Вход: следующая на том же месте выдаёт", _perception.is_player_detected)
	_check("Вход: алого и рассвета нет", _chapters.red_accent_intensity == 0.0 and _chapters.dawn_tint_intensity == 0.0)


func _check_save() -> void:
	_check("Автотест не трогает сохранение игрока", _chapters._save_path != _chapters.SAVE_PATH and _chapters._save_path.contains("test"))
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	await _open_act(2)
	_chapters.novice_fate = 1
	await _chapters.change_act(3)
	_chapters.return_to_title()
	await _wait(0.5)
	_chapters._read_save()
	_shell = current_scene
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	var button: Button = menu.get_node("%ContinueButton")
	_check("Меню: «Продолжить (Акт III)»", button.visible and button.text == "Продолжить (Акт III)" and button.has_focus(), button.text)
	_check("Меню: судьба до «Продолжить» не решена", _chapters.novice_fate == 0)
	button.pressed.emit()
	# Акт грузится в фоне по настоящим часам, а не по игровым
	var deadline := Time.get_ticks_msec() + 60000
	while (current_scene == null or current_scene == _shell or current_scene.state != 1) and Time.get_ticks_msec() < deadline:
		await process_frame
	await _wait(1.2)
	_find()
	_check("Продолжить: Акт III с начала, управление и фонарь при игроке", _chapters.current_act == 3 and _player.controls_enabled and _player.has_lantern and not _shell._fade_rect.visible)
	_check("Продолжить: игрок у входа, судьба Послушника сохранена", _player.global_position.distance_to(_act.entry_point.global_position) < 0.5 and _chapters.novice_fate == 1)
	_check("Файл игрока не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)


## Всё, что обещает план: маркеры фаз 4Б–4В, лампы, тени, окклюдеры, бюджет.
func _check_plan() -> void:
	await _open_act(3)
	_bellringer.set_physics_process(false)
	var missing: Array[String] = []
	for i: int in range(1, 6):
		for spot: String in ["TombSpot", "LecternSpot", "LeverSpot", "RelicSpot"]:
			if not _act.get_node_or_null("Cathedral/Chapels/Chapel_%d/%s" % [i, spot]) is Marker3D:
				missing.append("%d/%s" % [i, spot])
	var plinth := _act.get_node("Cathedral/Choir/StatuePlinth/StatuePlinthSpot") as Marker3D
	_check("Пять капелл, в каждой четыре маркера; маркер статуи", missing.is_empty() and plinth != null, str(missing))
	_check("Маркер статуи стоит на верху постамента", absf(_drop(plinth.global_position + Vector3.UP * 0.5) - plinth.global_position.y) < 0.03, "%.2f м" % plinth.global_position.y)
	_check("Статуи ещё нет", _act.find_children("*Statue*", "MeshInstance3D", true, false).is_empty())
	var wrong_lights: Array[String] = []
	for light: Light3D in _act.find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D and light.editor_only:
			continue
		if light.shadow_enabled or (light is SpotLight3D and light.spot_angle > 60.0):
			wrong_lights.append(light.name)
	_check("Лампы: без теней и не шире 60°", wrong_lights.is_empty(), str(wrong_lights))
	var shadows: Dictionary[String, bool] = {}
	var wide_view: Dictionary[String, bool] = {}
	var no_lod: Dictionary[String, bool] = {}
	var small: Array[String] = ["VaultWeb", "Ribs", "Arch", "Detail", "Trim", "Tracery", "Glass", "Shafts", "Carving", "Chain", "Bolt", "Keepers", "Counterweight", "IronLeft", "IronRight", "Mensa"]
	for mesh: MeshInstance3D in _act.get_node("Cathedral").find_children("*", "MeshInstance3D", true, false) + _act.get_node("Interactables/TowerDoor").find_children("*", "MeshInstance3D", true, false):
		var path := mesh.mesh.resource_path
		if path.contains("act3_") and mesh.name in small and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows[path] = true
		if path.contains("act3_") and mesh.name == "Carving" and mesh.visibility_range_end > 32.0 or (mesh.name == "Carving" and is_zero_approx(mesh.visibility_range_end)):
			wide_view[path] = true
	_check("Мелкий декор не бросает теней", shadows.is_empty(), str(shadows.keys()))
	_check("Резьба скамей гаснет не дальше 32 м", wide_view.is_empty(), str(wide_view.keys()))
	for file: String in DirAccess.get_files_at("res://assets/models"):
		if file.begins_with("act3_") and file.ends_with(".import") and not FileAccess.get_file_as_string("res://assets/models/" + file).contains("meshes/generate_lods=true"):
			no_lod[file] = true
	_check("LOD у всех модулей включён", no_lod.is_empty(), str(no_lod.keys()))
	_check("Окклюдеры расставлены", _act.find_children("*", "OccluderInstance3D", true, false).size() >= 30, "%d" % _act.find_children("*", "OccluderInstance3D", true, false).size())
	# Подсвечники и паутина не висят и не входят в камень
	var bad_props: Array[String] = []
	for prop: Node3D in _act.get_node("Props").get_children():
		if prop.scene_file_path.ends_with("Candelabra.tscn"):
			var gap := _gap_to_stone(prop.global_position + Vector3.UP * 1.0)
			if gap < 0.39 or absf(_drop(prop.global_position + Vector3.UP * 0.3) - prop.global_position.y) > 0.02:
				bad_props.append("%s %.2f м" % [prop.name, gap])
	_check("Канделябры стоят на полу, зазор от камня есть", bad_props.is_empty(), str(bad_props))


## Портал отвечает на E и в него нельзя войти. Игрок обходит весь план своим телом и не проваливается.
func _check_portal() -> void:
	var door: Node3D = _act.get_node("Interactables/TowerDoor")
	await _stand(Vector3(-12.6, 0.05, 0.0), door.global_position + Vector3(0.5, 1.6, 0.0))
	_check("Портал: подсказка есть", _prompt() != "", _prompt())
	_tap("interact")
	await _wait(0.4)
	_check("Портал: «%s»" % PORTAL_LINE, _hud.line_label.text.contains(PORTAL_LINE), _hud.line_label.text)
	# Взгляд Звонаря сквозь створки не проходит
	var ray := PhysicsRayQueryParameters3D.create(Vector3(-12.0, 1.5, 0.0), Vector3(-18.0, 1.5, 0.0), 1)
	_check("Портал закрыт камнем для взгляда", not root.world_3d.direct_space_state.intersect_ray(ray).is_empty())
	# Игрок толкается во все стороны из каждой точки плана: наружу не выйти
	_player.set_physics_process(false)
	var starts: Array[Node] = _act.get_node("PatrolRoute").get_children()
	for i: int in range(1, 6):
		starts.append(_act.get_node("Cathedral/Chapels/Chapel_%d/TombSpot" % i))
	var escaped: Array[String] = []
	for start: Node3D in starts:
		for i: int in 16:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			_player.global_position = start.global_position + Vector3.UP * 0.05
			for step: int in 240:
				_player.velocity = direction * 8.0 + Vector3.DOWN * 2.0
				_player.move_and_slide()
			var spot := _player.global_position
			var is_inside := absf(spot.x) < 14.9 and spot.z < 14.2 and spot.z > -38.0 and spot.y > -0.1 and spot.y < 1.0
			if not is_inside:
				escaped.append("%s %d° → %s" % [start.name, i * 22, spot])
		await physics_frame
	_check("Из собора нельзя выйти и провалиться", escaped.is_empty(), str(escaped.slice(0, 4)))
	_player.set_physics_process(true)


## Полный круг своим ходом и ещё первые точки второго.
func _check_patrol() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	_player.global_position = AWAY
	_bellringer.reset_patrol()
	physics_frame.connect(_track_inside)
	var points: Array[Marker3D] = _bellringer.patrol_points
	var visited: Dictionary[Marker3D, bool] = {}
	var still := 0.0
	var stops := 0
	var longest_still := 0.0
	var time := 0.0
	var travelled := 0.0
	var last := _bellringer.global_position
	var states: Dictionary[int, bool] = {}
	var highest := 0.0
	var shelters := _shelters()
	var seen: Dictionary[String, float] = {}
	await _wait(1.0)
	while time < PATROL_LIMIT and (visited.size() < points.size() or _bellringer._patrol_idx < 3):
		await physics_frame
		time += FRAME
		travelled += last.distance_to(_bellringer.global_position)
		last = _bellringer.global_position
		states[_bellringer.ai_state] = true
		highest = maxf(highest, absf(_bellringer.global_position.y))
		for shelter: Array in shelters:
			for i: int in shelter[1].size():
				if _would_flash_reveal(shelter[1][i]):
					var key := "%s/%d" % [shelter[0], i]
					seen[key] = seen.get(key, 0.0) + FRAME
		if _bellringer.velocity.length() < 0.3 or _bellringer.get_real_velocity().length() < 0.3:
			still += FRAME
			longest_still = maxf(longest_still, still)
			stops += int(still > MAX_STILL and still - FRAME <= MAX_STILL)
		else:
			still = 0.0
		for point: Marker3D in points:
			if _flat(point.global_position, _bellringer.global_position) < 1.0:
				visited[point] = true
	_check("Полный обход: все точки", visited.size() == points.size(), "%d из %d за %.0f с, %.0f м, средняя %.2f м/с" % [visited.size(), points.size(), time, travelled, travelled / time])
	_check("Обход: остановок дольше %.1f с нет" % MAX_STILL, stops == 0, "%d, дольше всего %.2f с" % [stops, longest_still])
	_check("Обход: всё время патруль, пол под ногами", states.keys() == [_ai_states["PATROL"]] and highest < 0.1, "отклонение по высоте %.2f м" % highest)
	_report_inside("Обход")
	# В каждом укрытии есть место, которое вспышка почти никогда не выдаёт
	for shelter: Array in shelters:
		var best := INF
		var text: Array[String] = []
		for i: int in shelter[1].size():
			var part: float = seen.get("%s/%d" % [shelter[0], i], 0.0) / time * 100.0
			best = minf(best, part)
			text.append("%.1f%%" % part)
		_check("Под вспышкой за круг: %s" % shelter[0], best <= shelter[2] if shelter[2] > 0.0 else best > HALF_SHELTER_EXPOSURE * 1.5, ", ".join(text))


## Игрок за камнем, Звонарь в погоне с другой стороны: четыре пилона и четыре колонны полукружия, по 64 случая. Потом бегство по кольцу.
func _check_chase() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_player.set_lantern_open(false)
	_player.set_physics_process(false)
	physics_frame.connect(_track_inside)
	var map: RID = _bellringer._agent.get_navigation_map()
	var groups: Array[Array] = [["вокруг пилонов", ["Crossing/PierNW", "Crossing/PierNE", "Crossing/PierSW", "Crossing/PierSE"], 2.2, 3.4],
		["вокруг колонн запада", ["WestBays/PierN2", "WestBays/PierS2"], 1.7, 2.8]]
	for group: Array in groups:
		var caught := 0
		var total := 0
		var longest := 0.0
		var per_pier: int = 64 / group[1].size()
		for pier: String in group[1]:
			var center: Vector3 = (_act.get_node("Cathedral/" + pier) as Node3D).global_position
			for i: int in per_pier:
				var angle := TAU * (i % 8) / 8.0
				var start_angle := angle + PI + deg_to_rad((i / 8 - per_pier / 16.0 + 0.5) * 30.0)
				var player_pos := _on_navmesh(map, center + Vector3(cos(angle), 0.0, sin(angle)) * group[2])
				var start := _on_navmesh(map, center + Vector3(cos(start_angle), 0.0, sin(start_angle)) * group[3])
				var time := await _chase(player_pos, start)
				total += 1
				if time < 0.0:
					print("  не пойман: %s, игрок %s, Звонарь %s" % [pier, player_pos, start])
				else:
					caught += 1
					longest = maxf(longest, time)
		_check("Погоня %s" % group[0], caught == 64 and total == 64, "%d из %d, дольше всех %.2f с" % [caught, total, longest])
	# Кольцо: 8 мест игрока × 8 мест Звонаря по дуге Деамбулатория, между ними изломы и колонны
	var ring_caught := 0
	var ring_longest := 0.0
	for i: int in 8:
		for j: int in 8:
			var player_pos := _on_navmesh(map, _ring(-80.0 + 160.0 * i / 7.0, 7.4))
			var start_deg := -80.0 + 160.0 * j / 7.0
			var start := _on_navmesh(map, _ring(start_deg if j != i else start_deg + (25.0 if i < 4 else -25.0), 7.0))
			var time := await _chase(player_pos, start)
			if time < 0.0:
				print("  не пойман: кольцо, игрок %s, Звонарь %s" % [player_pos, start])
			else:
				ring_caught += 1
				ring_longest = maxf(ring_longest, time)
	_check("Погоня по Деамбулаторию", ring_caught == 64, "%d из 64, дольше всех %.2f с" % [ring_caught, ring_longest])
	# Утварь Хоров и канделябры: Звонарь обходит, а не упирается
	var props_caught := 0
	var props_total := 0
	var obstacles: Array[Node3D] = [_act.get_node("Cathedral/Choir/HighAltar"), _act.get_node("Cathedral/Choir/StatuePlinth")]
	for prop: Node3D in _act.get_node("Props").get_children():
		if prop.scene_file_path.ends_with("Candelabra.tscn"):
			obstacles.append(prop)
	for obstacle: Node3D in obstacles:
		for i: int in 4:
			var side := Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 2.4
			var player_pos := _on_navmesh(map, obstacle.global_position + side)
			var time := await _chase(player_pos, _on_navmesh(map, obstacle.global_position - side))
			props_total += 1
			if time < 0.0:
				print("  не пойман: %s, сторона %d, игрок %s" % [obstacle.name, i, player_pos])
			props_caught += int(time >= 0.0)
	_check("Погоня вокруг алтаря, постамента и канделябров", props_caught == props_total, "%d из %d" % [props_caught, props_total])
	await _check_spots_reachable(map)
	await _check_escape()
	_report_inside("Погоня")


## Из ниш и капелл Звонарь достаёт: укрытие прячет от взгляда, но не спасает, если он уже видел, куда игрок зашёл.
func _check_spots_reachable(map: RID) -> void:
	var spots: Dictionary[String, Vector3] = {}
	for i: int in range(1, 6):
		spots["капелла %d" % i] = (_act.get_node("Cathedral/Chapels/Chapel_%d" % i) as Node3D).to_global(Vector3(-4.6, 0.0, -1.0))
	for niche: Array in _niches():
		spots[niche[0]] = niche[1]
	var lost: Array[String] = []
	for spot: String in spots:
		var center := _on_navmesh(map, spots[spot])
		var start := NavigationServer3D.map_get_closest_point(map, center + (Vector3(0.0, 0.0, center.z) - center).normalized() * 5.0)
		if await _chase(spots[spot], start) < 0.0:
			lost.append("%s: Звонарь в %.2f м" % [spot, _flat(_bellringer.global_position, spots[spot])])
	_check("Погоня в капеллы и ниши", lost.is_empty(), "%d мест %s" % [spots.size(), str(lost)])


## Бегство по кольцу от капеллы I к V: спринтом от погони уходят, шагом — нет.
func _check_escape() -> void:
	for is_sprint: bool in [true, false]:
		var speed: float = _player.sprint_speed if is_sprint else _player.walk_speed
		var degrees := -85.0
		_player.set_lantern_open(true)
		_player.global_position = _ring(degrees, 7.2)
		var start := _ring(degrees, 7.2) + Vector3(0.0, 0.0, 3.6)
		_place_bellringer(start, 0.0)
		_bellringer.set_physics_process(true)
		_bellringer.last_known_pos = _player.global_position
		_bellringer._set_state(_ai_states["CHASE"])
		var time := 0.0
		while time < SPRINT_SEC:
			degrees += rad_to_deg(speed * FRAME / 7.2)
			_player.global_position = _ring(degrees, 7.2)
			await physics_frame
			time += FRAME
			if _caught:
				break
		var gap := _flat(_player.global_position, _bellringer.global_position)
		if is_sprint:
			_check("Бегство по кольцу спринтом: разрыв растёт", not _caught and gap > 3.6, "%.1f м через %.1f с" % [gap, time])
		else:
			_check("Бегство по кольцу шагом: Звонарь догоняет", _caught or gap < 2.0, "%.1f м через %.1f с" % [gap, time])
	_bellringer.set_physics_process(false)
	_player.set_lantern_open(false)


## Конус, боковое зрение и слух в новом зале. Звонарь стоит у восточных пилонов спиной к Хорам.
func _check_senses() -> void:
	await _open_act(3)
	_shell.lightning.set_process(false)
	_bellringer.set_physics_process(false)
	_player.set_physics_process(false)
	await _frames(3)
	_check("Пороги: конус 120°, бок 170° и 9.5 м, спринт 14 м", is_equal_approx(_perception.view_angle_deg, 120.0) and is_equal_approx(_perception.peripheral_lantern_angle_deg, 170.0)
		and is_equal_approx(_perception.peripheral_lantern_range, 9.5) and is_equal_approx(_player.sprint_noise_radius, 14.0))
	# Взгляд на запад. Угол, расстояние, фонарь, обнаружен, замечен свет
	for step: Array in [[0.0, 15.0, true, true, false], [0.0, 15.0, false, false, false], [55.0, 6.0, true, true, false], [75.0, 7.0, true, false, true], [-75.0, 7.0, true, false, true],
			[90.0, 7.0, true, false, false], [75.0, 10.5, true, false, false], [180.0, 4.2, true, false, true], [180.0, 6.0, true, false, false]]:
		_place_bellringer(OPEN_SPOT + Vector3(0.0, 0.0, 1.6), PI)
		_player.set_lantern_open(step[2])
		_player.global_position = _around(step[0], step[1])
		await _frames(2)
		_glows = 0
		var is_detected := false
		for frame: int in 60:
			await physics_frame
			_perception.update(FRAME)
			is_detected = is_detected or _perception.is_player_detected
		_check("Взгляд: %.0f°, %.1f м, фонарь %s" % [step[0], step[1], "открыт" if step[2] else "закрыт"], is_detected == step[3] and (_glows > 0) == step[4], "обнаружен %s, свет %d" % [is_detected, _glows])
	for distance: float in [13.5, 14.5]:
		_place_bellringer(Vector3(0.0, 0.0, 9.0), 0.0)
		_player.global_position = Vector3(0.0, 0.0, 9.0 - distance)
		_noises = 0
		_player.noise_made.emit(_player.global_position, _player.sprint_noise_radius)
		_check("Спринт в %.1f м: %s" % [distance, "слышит" if distance < 14.0 else "не слышит"], (_noises == 1) == (distance < 14.0))


## Вспышка выдаёт в открытом Средокрестии и на оси Хоров, а за пилоном и преградой — нет. Фонарь закрыт. Ниши и капеллы проверяет обход.
func _check_flash() -> void:
	_player.set_lantern_open(false)
	var hidden := 0
	var exposed := 0
	var piers: Array[String] = ["NW", "NE", "SW", "SE"]
	for pier: String in piers:
		var center: Vector3 = (_act.get_node("Cathedral/Crossing/Pier" + pier) as Node3D).global_position
		# Звонарь в середине зала, игрок на той же линии за пилоном, потом рядом с ним в рукаве
		var outward := center.normalized()
		hidden += int(not await _flash(Vector3.ZERO, center + outward * 1.6))
		exposed += int(await _flash(Vector3.ZERO, center + Vector3(signf(center.x) * 1.8, 0.0, -signf(center.z) * 2.4)))
	_check("Вспышка: за пилоном не выдаёт", hidden == 4, "%d из 4" % hidden)
	_check("Вспышка: рядом с пилоном выдаёт", exposed == 4, "%d из 4" % exposed)
	_check("Вспышка: открытое Средокрестие, 12 м", await _flash(Vector3(0.0, 0.0, 9.0), Vector3(0.0, 0.0, -3.0)))
	_check("Вспышка: рукав насквозь, 20 м", await _flash(Vector3(-10.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)))
	_check("Вспышка: ось Хоров от алтаря до Средокрестия", await _flash(Vector3(0.0, 0.0, -15.6), Vector3(0.0, 0.0, 0.0)))
	_check("Вспышка: за спиной не выдаёт", not await _flash(Vector3.ZERO, Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, -6.0)))
	var chapel_open := 0
	for i: int in range(1, 6):
		var chapel: Node3D = _act.get_node("Cathedral/Chapels/Chapel_%d" % i)
		chapel_open += int(await _flash(_ring(-108.0 + 36.0 * i, 7.0), chapel.to_global(Vector3(-4.0, 0.0, 0.0))))
	_check("Вспышка: посреди капеллы напротив входа выдаёт", chapel_open == 5, "%d из 5" % chapel_open)
	_check("Вспышка: через 72° кольца видно, через 144° — нет", await _flash(_ring(-36.0, 7.4), _ring(36.0, 7.4)) and not await _flash(_ring(-72.0, 7.4), _ring(72.0, 7.4)))
	# Преграда выше глаз Звонаря, парапет полукружия — ниже
	_check("Вспышка: преграда Хоров закрывает", not await _flash(Vector3(7.2, 0.0, -20.1), Vector3(3.4, 0.0, -20.1)))
	_check("Вспышка: поверх парапета полукружия видно", await _flash(_ring(36.0, 7.0), _ring(36.0, 3.2)))


## Название, места внутри, куда игрок входит всем телом (радиус 0.56 м), сколько процентов обхода они могут быть видны (0 — открытое место). В капеллах — оба простенка у входа.
func _shelters() -> Array[Array]:
	var list: Array[Array] = [["открытое Средокрестие", [Vector3.ZERO], 0.0], ["середина кольца", [_ring(0.0, 6.2)], 0.0]]
	for niche: Array in _niches():
		list.append([niche[0], niche[2], HALF_SHELTER_EXPOSURE if niche[0].ends_with("WallWest") else SHELTER_EXPOSURE])
	for i: int in range(1, 6):
		var chapel: Node3D = _act.get_node("Cathedral/Chapels/Chapel_%d" % i)
		list.append(["капелла %d" % i, [chapel.to_global(Vector3(-1.48, 0.0, 1.92)), chapel.to_global(Vector3(-1.48, 0.0, -1.92))], SHELTER_EXPOSURE])
	return list


## Сверкни сейчас молния — увидел бы Звонарь игрока, стоящего здесь? Тот же расчёт, что в BellringerPerception.
func _would_flash_reveal(spot: Vector3) -> bool:
	var eyes: Vector3 = _perception.global_position
	var gaze: Vector3 = -_perception.global_basis.z
	var offset := Vector3(spot.x - eyes.x, 0.0, spot.z - eyes.z)
	if rad_to_deg(Vector3(gaze.x, 0.0, gaze.z).angle_to(offset)) > _perception.view_angle_deg * 0.5:
		return false
	for point: Marker3D in _player.sight_points:
		var target := spot + point.global_position - _player.global_position
		if root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, target, _perception.sight_blockers)).is_empty():
			return true
	return false


## Шесть укрытий: название, середина и места внутри. По две ниши в рукавах и по одной в боковых проходах Хоров.
func _niches() -> Array[Array]:
	var list: Array[Array] = []
	for arm: String in ["TranseptNorth", "TranseptSouth"]:
		for wall: String in ["WallWest", "WallEast"]:
			var node: Node3D = _act.get_node("Cathedral/%s/%s" % [arm, wall])
			var side := 1.0 if node.scene_file_path.ends_with("SideR.tscn") else -1.0
			list.append(["ниша %s/%s" % [arm, wall], node.to_global(Vector3(-1.6, 0.0, side * 2.35)),
				[-0.72, 0.0, 0.72].map(func(shift: float) -> Vector3: return node.to_global(Vector3(-1.82, 0.0, side * (2.35 + shift))))])
	for wall: String in ["WallN2", "WallS3"]:
		var node: Node3D = _act.get_node("Cathedral/ChoirAisles/" + wall)
		list.append(["ниша " + wall, node.to_global(Vector3(-1.2, 0.0, 0.0)), [-0.37, 0.0, 0.37].map(func(shift: float) -> Vector3: return node.to_global(Vector3(-1.32, 0.0, shift)))])
	return list


## Капсула чуть тоньше тела: касание стены не считается, вход в неё — считается.
func _track_inside() -> void:
	if not is_instance_valid(_bellringer) or not _bellringer.is_physics_processing():
		return
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 2.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _bellringer.global_position + Vector3.UP * 1.4)
	query.collision_mask = 17
	query.exclude = [_bellringer.get_rid(), _player.get_rid()]
	if not _bellringer.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		if _inside_frames == 0:
			_inside_spot = _bellringer.global_position
		_inside_frames += 1


func _report_inside(title: String) -> void:
	physics_frame.disconnect(_track_inside)
	_check(title + ": сквозь камень и мебель не проходит", _inside_frames == 0, "" if _inside_frames == 0 else "%d кадров, впервые %s" % [_inside_frames, _inside_spot])
	_inside_frames = 0


func _chase(player_pos: Vector3, start: Vector3) -> float:
	_player.global_position = player_pos
	_place_bellringer(start, atan2(start.x - player_pos.x, start.z - player_pos.z))
	_bellringer.set_physics_process(true)
	_bellringer.last_known_pos = player_pos
	_bellringer._set_state(_ai_states["CHASE"])
	var time := 0.0
	while time < CHASE_LIMIT:
		# Погоня по памяти: иначе, потеряв игрока, он ушёл бы искать
		if _bellringer.ai_state != _ai_states["CHASE"] and _bellringer.ai_state != _ai_states["INVESTIGATE"]:
			break
		await physics_frame
		time += FRAME
		if _caught:
			_bellringer.set_physics_process(false)
			return time
	_bellringer.set_physics_process(false)
	return -1.0


## Звонарь смотрит на игрока, если не сказано, куда ещё.
func _flash(bellringer_spot: Vector3, player_spot: Vector3, look_at: Vector3 = Vector3.INF) -> bool:
	var target := player_spot if look_at == Vector3.INF else look_at
	_place_bellringer(bellringer_spot, atan2(bellringer_spot.x - target.x, bellringer_spot.z - target.z))
	_player.global_position = player_spot
	await physics_frame
	await physics_frame
	_perception.on_lightning_flash()
	return _perception.is_player_detected


func _place_bellringer(spot: Vector3, yaw: float) -> void:
	_caught = false
	_bellringer._caught_emitted = false
	_bellringer.global_position = spot
	_bellringer.rotation = Vector3(0.0, yaw, 0.0)
	_bellringer.velocity = Vector3.ZERO
	_bellringer._head_pivot.rotation = Vector3.ZERO
	_perception.reset()


func _around(angle_deg: float, distance: float) -> Vector3:
	var gaze: Vector3 = -_perception.global_basis.z
	gaze.y = 0.0
	var point: Vector3 = _perception.global_position + gaze.normalized().rotated(Vector3.UP, deg_to_rad(angle_deg)) * distance
	return Vector3(point.x, _bellringer.global_position.y, point.z)


## Точка кольца: угол от востока к северу, радиус от центра полукружия.
func _ring(degrees: float, radius: float) -> Vector3:
	return APSE + Vector3(-sin(deg_to_rad(degrees)), 0.0, -cos(deg_to_rad(degrees))) * radius


func _on_navmesh(map: RID, point: Vector3) -> Vector3:
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return Vector3(snapped.x, point.y, snapped.z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Высота опоры под точкой.
func _drop(point: Vector3) -> float:
	var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 5.0, 1))
	return hit.position.y if not hit.is_empty() else INF


func _gap_to_stone(point: Vector3) -> float:
	var nearest := INF
	for i: int in 24:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + direction * 3.0, 1))
		if not hit.is_empty():
			nearest = minf(nearest, point.distance_to(hit.position))
	return nearest


## Новая игра сразу с нужного акта.
func _open_act(act: int) -> void:
	_chapters.launch_standalone(act)
	await _frames(4)
	await _until(func() -> bool: return current_scene != null and current_scene.get("state") == 1, 10.0)
	_find()
	while not _bellringer._is_navigation_ready():
		await physics_frame


func _find() -> void:
	_shell = current_scene
	_act = _shell.act_level
	_player = _shell.player
	_hud = _shell.hud
	_bellringer = _act.get_node("FacelessBellringer")
	_perception = _bellringer.perception
	_ai_states = _bellringer.get_script().get_script_constant_map()["AIState"]
	# Поимка не запускает сцену смерти: проверка только отмечает её
	for connection: Dictionary in _bellringer.player_caught.get_connections():
		_bellringer.player_caught.disconnect(connection.callable)
	_bellringer.player_caught.connect(func() -> void: _caught = true)
	_perception.noise_heard.connect(func(_point: Vector3, _radius: float) -> void: _noises += 1)
	_perception.glow_noticed.connect(func(_point: Vector3) -> void: _glows += 1)


func _prompt() -> String:
	return _hud.prompt_label.text if _hud.prompt_panel.is_visible_in_tree() else ""


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	await _frames(20)
	var to: Vector3 = target - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_player.head.rotation.x = _player._pitch
	await _frames(4)


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func _until(condition: Callable, limit: float) -> float:
	var time := 0.0
	while time < limit and not condition.call():
		await physics_frame
		time += FRAME
	return time


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, false).timeout
