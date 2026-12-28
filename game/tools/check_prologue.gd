extends SceneTree
## Автопроверка пролога: пробуждение и кадры-вспышки, старт без фонаря, фонарь у костей, надпись, срыв лебёдки, колумбарий, клин,
## Звонарь над решёткой в обоих вариантах, починка и подъём решётки, выход к двери. Отдельно — выход в главное меню посреди пробуждения и из Акта II,
## автосохранение при входе в акт и «Продолжить».
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_prologue.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- walk, -- closed, -- edges, -- wall, -- pit, -- restart, -- save, -- dark и -- assets в конце команды.

const COLUMBARIUM: String = "Columbarium"
## Где игрок стоит у клина и где видно Звонаря, в координатах акта.
const PIN_SPOT: Vector3 = Vector3(15.6, 0.05, 0.2)
const VIEW_SPOT: Vector3 = Vector3(14.8, 0.05, 0.25)
const GRATE: Vector3 = Vector3(11.9, 4.1, 0.0)
const MAX_TRIANGLES: Dictionary[String, int] = {"winch_pin": 500, "crypt_ceiling_grate": 4000, "crypt_memorial": 1000, "crypt_skeleton": 4000, "crypt_columbarium": 35000,
	"crypt_pit": 3000, "crypt_pit_grate": 4000, "crypt_pit_lantern": 1000, "crypt_pit_relics": 6000}

var _failed: int = 0
var _shell: Node
var _act: Node3D
var _hud: Node
var _player: CharacterBody3D
var _audio: Node
var _chapters: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_audio = root.get_node("AudioManager")
	_chapters = root.get_node("ChapterManager")
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "walk" in parts:
		await _check_awakening()
		await _check_lantern()
		await _check_inscription()
		await _check_slip()
		await _check_columbarium()
		await _check_omen_open()
		await _check_repair()
	if parts.is_empty() or "closed" in parts:
		await _check_omen_closed()
	if parts.is_empty() or "edges" in parts:
		await _check_omen_edges()
		await _check_omen_far()
	if parts.is_empty() or "wall" in parts:
		await _check_lantern_at_walls()
	if parts.is_empty() or "pit" in parts:
		await _check_pit()
		await _check_sarcophagus()
	if parts.is_empty() or "restart" in parts:
		await _check_restart_while_waking()
		await _check_restart_from_act2()
	if parts.is_empty() or "save" in parts:
		await _check_save()
	if parts.is_empty() or "dark" in parts:
		await _check_grate_depth()
		await _check_ash()
		await _check_darkness()
	if parts.is_empty() or "assets" in parts:
		await _check_assets()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


## Новая игра сразу с Акта I. Пробуждение можно пропустить, а фонарь — сразу поднять.
func _new_game(skip_awakening: bool, take_lantern: bool = false) -> void:
	_chapters.launch_standalone(1)
	await _frames(4)
	_find_shell()
	if skip_awakening:
		_act._awakening.skip()
		await _wait(1.0)
	if take_lantern:
		_act._floor_lantern.interact()
		_act._is_title_pending = false
		await _wait(1.0)


func _find_shell() -> void:
	_shell = current_scene
	_act = _shell.act_level
	_hud = _shell.hud
	_player = _shell.player


## Яма: решётку переходят шагом и бегом в обе стороны, взгляд и ноги она держит, внутри ни одной лампы, молния туда не светит.
func _check_pit() -> void:
	await _new_game(true, true)
	_shell.lightning.set_process(false)
	var pit: Node3D = _act.get_node("CryptGeometry/DoubtersPit")
	var center := pit.global_position
	for run: Array in [["с юга на север", Vector3(0.1, 0, 2.2)], ["с севера на юг", Vector3(-0.1, 0, -2.2)], ["с запада на восток", Vector3(-2.2, 0, 0.1)], ["наискось бегом", Vector3(1.7, 0, 1.7)]]:
		var from: Vector3 = center + run[1] + Vector3.UP * 0.05
		var to: Vector3 = center - run[1]
		await _stand(from, to + Vector3.UP * 1.5)
		var sprints: bool = run[0] == "наискось бегом"
		if sprints:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		var lowest := 1.0
		var highest := -1.0
		var frames := 0
		while Vector2(_player.global_position.x - from.x, _player.global_position.z - from.z).length() < from.distance_to(to) - 0.1 and frames < 240:
			await physics_frame
			frames += 1
			lowest = minf(lowest, _player.global_position.y)
			highest = maxf(highest, _player.global_position.y)
		Input.action_release("move_forward")
		Input.action_release("sprint")
		_check("Яма, %s: решётка держит и не цепляет" % run[0], frames < 240 and lowest > -0.06 and highest < 0.08, "%.1f с, высота %.3f…%.3f" % [frames / 60.0, lowest, highest])
	var space := _act.get_world_3d().direct_space_state
	var holes: Array[Vector2] = []
	for i: int in 27:
		for j: int in 27:
			var spot := center + Vector3(-1.3 + 0.1 * i, 0.5, -1.3 + 0.1 * j)
			for layer: int in [1, 16]:
				# Слой 5 есть только у самой решётки, пол вокруг — слой 1
				if layer == 16 and maxf(absf(spot.x - center.x), absf(spot.z - center.z)) > 1.2:
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 3.0, layer))
				if hit.is_empty() or absf(hit.position.y) > 0.005:
					holes.append(Vector2(spot.x, spot.z))
	_check("Яма: проём перекрыт вровень с полом на слоях 1 и 5", holes.is_empty(), str(holes))
	_check("Яма: своего света нет", pit.find_children("*", "Light3D", true, false).is_empty())
	var lightning_mask: int = _act.get_node("Lighting/LightningLeft").light_cull_mask | _act.get_node("Lighting/LightningRight").light_cull_mask
	var lit: Array[String] = []
	for mesh: MeshInstance3D in pit.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers & lightning_mask != 0:
			lit.append(mesh.name)
	_check("Яма: молния сквозь пол не светит", lit.is_empty(), str(lit))
	var slabs: MeshInstance3D = pit.get_node("Pit/PitFloor")
	var bottom := (slabs.global_transform * slabs.get_aabb()).position.y
	_check("Яма: глубина 2.0–2.4 м", bottom <= -2.0 and bottom >= -2.4, "%.2f м" % bottom)
	# Пол — один рисунок до самой решётки: обвязка целиком под плитами, куски пола сходятся встык и одним материалом
	var rim: MeshInstance3D = pit.get_node("Pit/PitRim")
	_check("Яма: обвязка не выходит на поверхность пола", (rim.global_transform * rim.get_aabb()).end.y <= -0.099)
	var pieces: Array[Rect2] = []
	var materials := {}
	for mesh: MeshInstance3D in _act.get_node("CryptGeometry/Floor").find_children("Mesh*", "MeshInstance3D", false, false):
		var box := mesh.global_transform * mesh.get_aabb()
		pieces.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		materials[mesh.material_override] = true
	var uncovered := 0
	var doubled := 0
	for i: int in 41:
		for j: int in 41:
			var spot := Vector2(center.x - 1.4 + 0.07 * i, center.z - 1.4 + 0.07 * j)
			var covers := pieces.filter(func(piece: Rect2) -> bool: return piece.has_point(spot)).size()
			if maxf(absf(spot.x - center.x), absf(spot.y - center.z)) < 1.0:
				doubled += covers
			else:
				uncovered += int(covers == 0)
				doubled += int(covers > 1)
	_check("Яма: плиты пола доходят до проёма без щелей и нахлёстов", uncovered == 0 and doubled == 0 and materials.size() == 1, "щелей %d, нахлёстов %d, материалов %d" % [uncovered, doubled, materials.size()])
	var fetters: MeshInstance3D = pit.get_node("Grate/Model/GrateFetters")
	var iron := fetters.global_transform * fetters.get_aabb()
	var triangles := 0
	for surface: int in fetters.mesh.get_surface_count():
		triangles += (fetters.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check("Яма: петли и замок — только вид, не выше 7 см, до 500 треугольников", iron.end.y <= 0.07 and triangles <= 500 and fetters.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and pit.find_children("*", "Area3D", true, false).is_empty(), "%.3f м, %d треуг." % [iron.end.y, triangles])


## Саркофаг: замкнут, грани наружу, коллайдер повторяет корпус. Раньше крышка смотрела внутрь, и сквозь неё был виден пол.
func _check_sarcophagus() -> void:
	var stone: MeshInstance3D = _act.get_node("Interactables/CryptMemorial/Memorial/MemorialStone")
	var edges: Dictionary[String, int] = {}
	var volume := 0.0
	for surface: int in stone.mesh.get_surface_count():
		var arrays := stone.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, indices.size(), 3):
			var corners: Array[Vector3] = [points[indices[i]], points[indices[i + 1]], points[indices[i + 2]]]
			volume -= corners[0].dot(corners[1].cross(corners[2])) / 6.0
			for k: int in 3:
				# Соседняя грань проходит общее ребро в обратную сторону: у замкнутого тела сумма по каждому ребру равна нулю
				var a := str(corners[k].snapped(Vector3.ONE * 0.0005))
				var b := str(corners[(k + 1) % 3].snapped(Vector3.ONE * 0.0005))
				var key := a + b if a < b else b + a
				edges[key] = edges.get(key, 0) + (1 if a < b else -1)
	var open_edges := edges.values().filter(func(sum: int) -> bool: return sum != 0).size()
	_check("Саркофаг замкнут, нормали наружу", open_edges == 0 and volume > 0.5, "открытых рёбер %d, объём %.2f м³" % [open_edges, volume])
	var space := _act.get_world_3d().direct_space_state
	var origin: Vector3 = _act.get_node("Interactables/CryptMemorial").global_position
	for ray: Array in [["сверху", Vector3(0.1, 2, -0.23), Vector3(0.1, 0, -0.23), 0.89], ["сзади", Vector3(0.1, 0.4, -2), Vector3(0.1, 0.4, 0), -0.46], ["сбоку", Vector3(2, 0.4, -0.23), Vector3(0, 0.4, -0.23), 0.95]]:
		for layer: int in [1, 16]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin + ray[1], origin + ray[2], layer))
			var spot: Vector3 = hit.position - origin if not hit.is_empty() else Vector3.INF
			var value: float = {"сверху": spot.y, "сзади": spot.z, "сбоку": spot.x}[ray[0]]
			_check("Саркофаг %s, слой %d: коллайдер по корпусу" % [ray[0], 1 if layer == 1 else 5], absf(value - ray[3]) < 0.02, "%.2f" % value)
	# Капсула радиусом 0.56 м упёрлась в крышку, глаза на 1.58 м, взгляд на верхний край надписи
	var gaze := PhysicsRayQueryParameters3D.create(origin + Vector3(0.585, 1.58, 0.63), origin + Vector3(0.585, 0.64, 0.0), 5)
	gaze.collide_with_areas = true
	var seen := space.intersect_ray(gaze)
	_check("Саркофаг: верхняя строка надписи читается вплотную", not seen.is_empty() and seen.collider is Area3D, str(seen.get("collider")))


## Обычный старт из меню: темнота, вдох, три кадра памяти, колокол, веки, подъём с пола. Пауза посреди вспышки.
func _check_awakening() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _wait(0.5)
	_find_shell()
	_shell.get_node("MenuLayer/InteractiveMenu/%StartButton").pressed.emit()
	var scene: Node = _act._awakening
	await _until(func() -> bool: return scene.is_playing, 3.0)
	var flash: CanvasLayer = scene.get_node("PanicFlashOverlay")
	var eyelids: ShaderMaterial = scene.get_node("Sight/Eyelids").material
	_check("Пробуждение: темно, управления и фонаря нет", scene.get_node("Sight").visible and is_zero_approx(eyelids.get_shader_parameter(&"openness"))
		and not _player.controls_enabled and not _player.has_lantern and not _player.lantern_open)
	_check("Пробуждение: глаза у самого пола, голова на боку", _head_height() > 0.24 and _head_height() < 0.36 and absf(rad_to_deg(_player.camera.rotation.z)) > 5.0,
		"%.2f м, крен %.0f°" % [_head_height(), rad_to_deg(_player.camera.rotation.z)])
	_check("Пробуждение: гроза ждёт", not _shell.lightning.is_processing())
	var inhale := await _until(func() -> bool: return _playing("WakeBreath"), 3.0)
	_check("Пробуждение: тяжёлый вдох в темноте", _playing("WakeBreath") and not flash.visible, "через %.1f с" % inhale)
	await _until(func() -> bool: return flash.visible, 3.0)
	_check("Кадр 1: дорога и низкий удар", flash.get_node("Frame").texture == scene.road_frame and _playing("FlashPulse"))
	await _frames(3)

	# Быстрая пауза посреди вспышки
	await _key(KEY_ESCAPE)
	_check("Пауза во вспышке: кадр спрятан, меню видно", paused and not flash.visible and _shell.get_node("MenuLayer/PauseMenu").visible)
	await create_timer(1.0, true).timeout
	await _key(KEY_ESCAPE)
	_check("Снята: кадр вернулся, управление не включилось", not paused and flash.visible and scene.is_playing and not _player.controls_enabled)
	await _until(func() -> bool: return not flash.visible, 2.0)
	_check("Кадр 1: наезд до 1.04", absf(flash.get_node("Frame").scale.x - 1.04) < 0.005, "%.3f" % flash.get_node("Frame").scale.x)
	await _until(func() -> bool: return _playing("FuneralBellFar"), 2.0)
	_check("Темнота между вспышками: далёкий колокол", _playing("FuneralBellFar") and not flash.visible)
	await _until(func() -> bool: return flash.visible, 4.0)
	_check("Кадр 2: двор собора", flash.get_node("Frame").texture == scene.courtyard_frame and _playing("FlashPulse"))
	var print_material: ShaderMaterial = flash.get_node("Frame").material
	var negative := await _until(func() -> bool: return is_zero_approx(print_material.get_shader_parameter(&"negative")), 1.0)
	_check("Кадр 2: негатив около 0.15 с", negative > 0.1 and negative < 0.2, "%.2f с" % negative)
	var length := negative + await _until(func() -> bool: return not flash.visible, 2.0)
	_check("Кадр 2: 1.25–1.35 с, потом темнота", length >= 1.24 and length <= 1.36 and is_zero_approx(eyelids.get_shader_parameter(&"openness")), "%.2f с" % length)
	await _until(func() -> bool: return flash.visible, 4.0)
	_check("Кадр 3: врата и удар створок", flash.get_node("Frame").texture == scene.gates_frame and _playing("GateSlam"))
	length = await _until(func() -> bool: return not flash.visible, 2.0)
	_check("Кадр 3: 1.25–1.35 с", length >= 1.24 and length <= 1.36, "%.2f с" % length)
	var panic := (load("res://scenes/ui/PanicFlashOverlay.tscn") as PackedScene).instantiate()
	_check("Вспышка паники в игре осталась короткой", is_equal_approx(panic.duration, 0.35), "%.2f с" % panic.duration)
	panic.free()
	await _until(func() -> bool: return eyelids.get_shader_parameter(&"openness") > 0.98, 6.0)
	_check("Веки разошлись, герой ещё лежит", _head_height() < 0.4)
	var start := _player.global_position
	Input.action_press("move_forward")
	var rise := await _until(func() -> bool: return _player.controls_enabled, 6.0)
	Input.action_release("move_forward")
	_check("Встал: управление вернулось, голова ровно", rise > 2.0 and absf(rad_to_deg(_player.camera.rotation.z)) < 0.5 and _head_height() > 1.4, "%.2f м" % _head_height())
	_check("До этого с места не сошёл", _player.global_position.distance_to(start) < 0.1)
	_check("После пробуждения: гроза идёт, веки убраны", _shell.lightning.is_processing() and not scene.get_node("Sight").visible and not _act.is_intro_playing)
	_player.global_position = start


## Фонарь тлеет у костей. До него — темнота, пустая рука и лебёдка на ощупь.
func _check_lantern() -> void:
	var lantern: Node3D = _act._floor_lantern
	var ember: OmniLight3D = lantern.get_node("Model/Ember")
	var to: Vector3 = lantern.global_position - _player.camera.global_position
	var distance := Vector2(to.x, to.z).length()
	_check("Фонарь на полу в 2.5–3.5 м и в поле зрения", distance >= 2.5 and distance <= 3.5 and _player.camera.is_position_in_frustum(lantern.global_position), "%.2f м" % distance)
	_check("Уголёк: слабый, серый, без тени", ember.visible and ember.omni_range <= 3.0 and not ember.shadow_enabled and is_zero_approx(ember.light_color.s), "%.1f м" % ember.omni_range)
	_check("В руке пусто, света нет", not _player.lantern_rig.visible and not _is_player_lit())
	await _key(KEY_F)
	_check("F без фонаря ничего не делает", not _player.lantern_open and not _is_player_lit())
	await _until(func() -> bool: return _prompt() == "WASD — идти", 4.0)
	_check("Титра ещё нет, есть подсказка движения", _prompt() == "WASD — идти" and not _hud.act_title.visible, _prompt())

	var lever: Node3D = _act._winch_lever
	await _stand(Vector3(1.9, 0.05, -6.6), lever.global_position + Vector3.UP)
	_tap("interact")
	await _wait(0.5)
	_check("Лебёдка в темноте: мысль о фонаре, срыва нет", _line().contains(tr(_act.thought_no_lantern)) and not lever.has_slipped, _line())
	await _stand(Vector3(0.0, 0.05, 6.1), lantern.global_position + Vector3.UP * 0.15)
	_check("Фонарь: подсказка", _prompt() == "E — поднять фонарь", _prompt())
	_tap("interact")
	await _wait(0.1)
	_check("Фонарь поднят: с пола исчез, рука ещё внизу, щёлкнула шторка", not lantern.get_node("Model").visible and _player.lantern_rig.visible and _player._rig_drop > 0.2 and _playing("LanternOpen"),
		"%.2f м" % _player._rig_drop)
	await _wait(_player.lantern_raise_duration + 0.3)
	_check("Фонарь в руке: свет открыт", _player.lantern_open and _is_player_lit() and is_zero_approx(_player._rig_drop))
	_check("Подсказка F не лезет сразу", _prompt() != "F — закрыть фонарь", _prompt())
	# Открытая карточка гравюры придерживает титр акта: под ней его не увидеть
	_player.global_position = Vector3(0.0, 0.05, -1.0)
	_hud.clear()
	_player.set_reading(true)
	await _wait(0.5)
	_check("Титр ждёт, пока закроют карточку", _act._is_title_pending and not _hud.act_title.visible)
	_player.set_reading(false)
	_player.global_position = _act._floor_lantern.global_position + Vector3(0.0, 0.05, 1.2)


func _check_inscription() -> void:
	var stone: Node3D = _act.get_node("Interactables/CryptMemorial/Inscription")
	_hud.clear()
	await _stand(Vector3(0.1, 0.05, 5.6), stone.global_position)
	_check("Надпись: подсказка", _prompt() == "E — прочесть надпись", _prompt())
	_tap("interact")
	await _wait(0.5)
	_check("Надпись прочитана", _line() == tr(stone.line) and tr(stone.line).contains("Не жди, пока позовут") and tr(stone.line).contains("Выходи сам"), _line())
	_hud.clear()
	await _stand(Vector3(0.0, 0.05, -1.0), Vector3(0.0, 1.5, -8.0))
	await _wait(0.5)
	_check("Титр акта: когда отошёл с фонарём", _hud.act_title.visible)


## Первый рывок: барабан проворачивается и срывается, решётка дёргается, одна мысль.
func _check_slip() -> void:
	var lever: Node3D = _act._winch_lever
	var gate: Node3D = _act._portcullis_gate
	var drum: Node3D = lever._drum
	var gate_rest := gate.position.y
	var drum_rest := drum.rotation.x
	await _stand(Vector3(1.9, 0.05, -6.6), lever.global_position + Vector3.UP)
	_check("Лебёдка: подсказка", _prompt() == "E — потянуть рычаг", _prompt())
	_tap("interact")
	await _wait(0.28)
	_check("Рывок: барабан и решётка дёрнулись вместе", gate.position.y > gate_rest + 0.04 and absf(drum.rotation.x - drum_rest) > 0.05 and lever.get_node("SlipSfx").playing,
		"%.2f м, %.0f°" % [gate.position.y - gate_rest, rad_to_deg(drum.rotation.x - drum_rest)])
	await _wait(0.5)
	_check("Рывок: всё сорвалось обратно, решётка закрыта", is_equal_approx(gate.position.y, gate_rest) and is_equal_approx(drum.rotation.x, drum_rest) and not gate.is_open)
	await _wait(1.0)
	_check("Рывок: мысль о клине", _line().contains(tr(_act.thought_no_pin)), _line())
	_check("Без клина: другая подсказка", _prompt() == "Нужен железный клин для лебёдки", _prompt())
	_hud.clear()
	_tap("interact")
	await _wait(1.5)
	_check("Второй раз ни рывка, ни мысли", not _hud.is_line_shown() and is_equal_approx(gate.position.y, gate_rest))


func _check_columbarium() -> void:
	await _stand(Vector3(3.0, 0.05, 0.0), Vector3(12.0, 1.6, 0.0))
	Input.action_press("move_forward")
	await _until(func() -> bool: return _player.global_position.x > 6.8, 5.0)
	_check("Вход в колумбарий: подсказка фонаря", _prompt() == "F — закрыть фонарь", _prompt())
	var way_in := await _until(func() -> bool: return _player.global_position.x > 15.5, 10.0)
	_check("Пешком из зала до гробницы", _player.global_position.x > 15.5, "от арки за %.1f с" % way_in)
	Input.action_release("move_forward")
	await _stand(Vector3(15.5, 0.05, 0.0), Vector3(3.0, 1.6, 0.0))
	Input.action_press("move_forward")
	await _until(func() -> bool: return _player.global_position.x < 3.0, 10.0)
	_check("Пешком обратно в зал", _player.global_position.x < 3.0, "x %.1f" % _player.global_position.x)
	Input.action_release("move_forward")
	await _stand(Vector3(6.6, 0.05, 0.0), Vector3(12.0, 1.5, 0.0))
	var epitaph: Node3D = _act.get_node(COLUMBARIUM + "/Epitaph")
	_check("Эпитафия: не длиннее 20 слов", tr(epitaph.line).split(" ", false).size() <= 20, "%d" % tr(epitaph.line).split(" ", false).size())
	await _key(KEY_F)
	_check("Закрыл фонарь: подсказка ушла", not _player.lantern_open and _prompt() == "", _prompt())
	await _stand(Vector3(8.2, 0.05, -0.1), epitaph.global_position)
	_check("Эпитафия: подсказка", _prompt() == "E — прочесть надпись", _prompt())
	_tap("interact")
	await _wait(0.5)
	_check("Надпись при закрытом фонаре: не прочесть", _line().contains(tr(_act.thought_lantern_closed)), _line())
	await _key(KEY_F)
	_hud.clear()
	_tap("interact")
	await _wait(0.5)
	_check("Эпитафия прочитана", _line() == tr(epitaph.line), _line())
	_check("Далёкий колокол молчит, пока на экране строка", not _act._far_bell.is_processing())
	_hud.clear()
	await _frames(3)
	_check("Далёкий колокол: раз в 35–55 с, глухой", _act._far_bell.is_processing() and _act._far_bell.min_interval == 35.0 and _act._far_bell.max_interval == 55.0 and _act._far_bell.bus == &"Ambience")


func _take_pin() -> void:
	var pin: Node3D = _act._winch_pin
	_hud.clear()
	await _stand(PIN_SPOT, pin.global_position)
	_check("Клин: подсказка", _prompt() == "E — взять железный клин", _prompt())
	_tap("interact")
	await _wait(0.4)
	_check("Клин взят: звук, плашка с иконкой", pin.get_node("TakeSfx").playing and _hud.item_notice.visible and tr(_hud.item_label.text) == "Железный клин" and _hud.item_icon.texture != null
		and not pin.get_node("Model").visible and _act._winch_lever.has_pin, _hud.item_label.text)
	_check("Клин взят: шаги наверху, гроза стихла", _act._omen.is_running() and not _shell.lightning.is_processing())


## Фонарь открыт: Звонарь замирает, склоняет капюшон к игроку, один удар, 1.5 с, уходит.
func _check_omen_open() -> void:
	await _take_pin()
	var omen: Node3D = _act._omen
	var steps: Dictionary = omen.get_script().get_script_constant_map()["Step"]
	var walker: Node3D = omen.get_node("Walker")
	var visual: Node = walker.get_node("BellringerModel")
	var start := walker.global_position
	await _stand(VIEW_SPOT, GRATE)
	await _until(func() -> bool: return omen.step == steps["STARING"], 12.0)
	_check("Фонарь открыт: Звонарь замер над прутьями", omen.step == steps["STARING"] and absf(walker.global_position.x - GRATE.x) < 1.6 and walker.global_position.y > 3.7, str(walker.global_position))
	_check("Перед ним: колокольчик и шаги по железу", omen._chimes_played >= 1 and omen._shake_tween != null and start.x < walker.global_position.x, "звонов %d, дрожь %s" % [omen._chimes_played, omen._shake_tween != null])
	var stood := walker.global_position
	var alert: AudioStreamPlayer3D = walker.get_node("AlertSfx")
	var toll := await _until(func() -> bool: return alert.playing, 4.0)
	_check("Один удар колокола, капюшон опущен к игроку", alert.playing and rad_to_deg(visual.head_pitch) > 20.0, "через %.1f с, %.0f°" % [toll, rad_to_deg(visual.head_pitch)])
	var stare := await _until(func() -> bool: return omen.step != steps["STARING"], 4.0)
	_check("Стоит ещё 1.5 с и уходит", absf(stare - 1.5) < 0.1 and stood.is_equal_approx(walker.global_position), "%.2f с" % stare)
	await _until(func() -> bool: return omen.step == steps["DONE"], 15.0)
	await _frames(3)
	_check("Ушёл и освобождён, игрок цел", not is_instance_valid(walker) and _shell.state == 1)
	_check("Мысль: смотрел на огонь", _line().contains(tr(_act.thought_he_saw_light)), _line())
	await _wait(_act.storm_return_delay + 0.2)
	_check("Гроза вернулась", _shell.lightning.is_processing())


## Клин встаёт в храповик, и только потом идёт рычаг. Решётка, цепь, барабан и шкивы — один путь. Дальше лестница и дверь.
func _check_repair() -> void:
	var lever: Node3D = _act._winch_lever
	var gate: Node3D = _act._portcullis_gate
	_hud.clear()
	await _stand(Vector3(1.9, 0.05, -6.6), lever.global_position + Vector3.UP)
	_check("С клином: подсказка", _prompt() == "E — вставить клин и поднять решётку", _prompt())
	var seat: Transform3D = lever._pin.transform
	_tap("interact")
	await _wait(0.2)
	_check("Клин в кадре, решётка ещё стоит", lever._pin.visible and not gate.is_open)
	await _until(func() -> bool: return gate.is_open, 2.0)
	_check("Клин на месте — пошла решётка", lever._pin.transform.is_equal_approx(seat) and lever.get_node("PinSfx").playing and gate.is_open)
	await _wait(gate.open_duration + 0.2)
	var rigging: Node3D = _act.get_node("Interactables/WinchRigging")
	var lift: float = gate.position.y - gate._start_y
	_check("Решётка поднята, цепь, барабан и шкивы прошли тот же путь", is_equal_approx(lift, gate.open_height) and is_equal_approx(rigging.chain.travel, -lift)
		and absf(angle_difference(lever._drum.rotation.x, lift / rigging.drum_radius)) < 0.01 and rigging.pulleys[1].get_node("Wheel").quaternion.get_angle() > 0.0, "%.2f м" % lift)
	await _stand(Vector3(0.0, 0.05, -8.5), Vector3(0.0, 1.5, -20.0))
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	_check("Проход под решёткой свободен", _player.global_position.z < -10.8, "z %.1f" % _player.global_position.z)
	var door: Node3D = _act._stair_door
	await _stand(Vector3(0.0, 2.6, -20.6), door.global_position + Vector3.UP * 1.5)
	_check("Дверь в неф", _prompt() == "E — открыть дверь", _prompt())
	# Акт II грузится в фоне: выйти раньше — оборвать загрузку
	while ResourceLoader.load_threaded_get_status("res://scenes/acts/Act2_Nave_Emporia.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame


## Фонарь закрыт: проходит мимо. Без удара, без остановки.
func _check_omen_closed() -> void:
	await _new_game(true, true)
	await _take_pin()
	_player.set_lantern_open(false)
	await _stand(VIEW_SPOT, GRATE)
	var omen: Node3D = _act._omen
	var steps: Dictionary = omen.get_script().get_script_constant_map()["Step"]
	var seen := {"stared": false, "tolled": false}
	await _until(func() -> bool:
		seen.stared = seen.stared or omen.step == steps["STARING"]
		if omen.step == steps["DONE"]:
			return true
		seen.tolled = seen.tolled or omen._has_tolled
		return false, 25.0)
	_check("Фонарь закрыт: прошёл, не заметив", omen.step == steps["DONE"] and not seen.stared and not seen.tolled)
	await _frames(3)
	_check("Мысль: прошёл мимо", _line().contains(tr(_act.thought_he_passed)), _line())
	_act._on_pin_taken()
	_check("Второй раз он не приходит", not omen.is_running())


## Игрок не смотрит — Звонарь ждёт у края. Закрыл фонарь под взглядом — удара нет. Ушёл в Акт II посреди сцены — гроза вернулась.
func _check_omen_edges() -> void:
	await _new_game(true, true)
	await _take_pin()
	var omen: Node3D = _act._omen
	var steps: Dictionary = omen.get_script().get_script_constant_map()["Step"]
	await _until(func() -> bool: return omen.step == steps["WAITING"], 6.0)
	await _wait(3.0)
	_check("Игрок не дошёл: Звонарь ждёт у края", omen.step == steps["WAITING"])
	await _stand(VIEW_SPOT, GRATE)
	await _until(func() -> bool: return omen.step == steps["STARING"], 6.0)
	await _wait(0.5)
	_player.set_lantern_open(false)
	var alert: AudioStreamPlayer3D = omen.get_node("Walker/AlertSfx")
	var tolled := {"yes": false}
	var left := await _until(func() -> bool:
		tolled.yes = tolled.yes or alert.playing
		return omen.step != steps["STARING"], 4.0)
	_check("Закрыл фонарь под взглядом: удара нет, ушёл раньше", not tolled.yes and left < 1.2, "через %.1f с" % left)
	_check("Гроза пока молчит", not _shell.lightning.is_processing())
	await _chapters.change_act(2)
	_check("Уход из акта посреди сцены возвращает грозу", _shell.lightning.is_processing())
	_check("Фонарь в Акте II при игроке", _player.has_lantern and not _player.lantern_open)


## Игрок взял клин и ушёл в зал с открытым фонарём: Звонарь проходит над пустым крылом молча. То же, если уйти у него из-под взгляда.
func _check_omen_far() -> void:
	for is_noticed: bool in [false, true]:
		await _new_game(true, true)
		await _take_pin()
		var omen: Node3D = _act._omen
		var steps: Dictionary = omen.get_script().get_script_constant_map()["Step"]
		if is_noticed:
			await _stand(VIEW_SPOT, GRATE)
			await _until(func() -> bool: return omen.step == steps["STARING"], 12.0)
		# До решётки отсюда 7.4 м — ближе радиуса, но между ними стена зала
		_player.global_position = Vector3(4.5, 0.05, 0.0)
		var rang := {"yes": false}
		omen.get_node("Walker/ChimeSfx").stop()
		await _until(func() -> bool:
			if omen.step == steps["DONE"]:
				return true
			rang.yes = rang.yes or omen._has_tolled or omen.get_node("Walker/ChimeSfx").playing
			return false, 30.0)
		_check("Игрок в зале%s: ни удара, ни колокольчика" % (", ушёл из-под взгляда" if is_noticed else ""), omen.step == steps["DONE"] and not rang.yes and _player.lantern_open
			and (is_noticed or omen.result == 0))


## Игрок упирается в стену зала и в дверь на лестнице под разными углами: ни одна вершина фонаря не уходит в камень.
func _check_lantern_at_walls() -> void:
	await _new_game(true, true)
	var base: Vector3 = _player._rig_base_pos
	await _stand(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.5, -8.0))
	await _wait(0.5)
	_check("Фонарь на просторе: на своём месте", _player._wall_shift < 0.005, "%.3f м" % _player._wall_shift)
	var vertices: Array[Array] = []
	for mesh: MeshInstance3D in _player.lantern_model.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			var unique: Dictionary[Vector3, bool] = {}
			for vertex: Vector3 in mesh.mesh.get_faces():
				unique[vertex] = true
			vertices.append([mesh, unique.keys()])
	for spot: Array in [["Стена", Vector3(-4.2, 0.05, 2.4), Vector3.LEFT], ["Дверь", Vector3(0.0, 2.6, -21.0), Vector3.FORWARD]]:
		var into: Vector3 = spot[2]
		var deepest := 0.0
		var pulled := 0.0
		for yaw: float in [-60.0, -40.0, -20.0, 0.0, 20.0, 40.0, 60.0]:
			for pitch: float in [-50.0, 0.0, 35.0]:
				_player.global_position = spot[1]
				_player.velocity = Vector3.ZERO
				_player.rotation.y = atan2(-into.x, -into.z) + deg_to_rad(yaw)
				_player._pitch = deg_to_rad(pitch)
				_player.head.rotation.x = _player._pitch
				# Вплотную: игрок сам прижимается к поверхности
				for i: int in 45:
					_player.velocity = into * 2.0
					await physics_frame
				await process_frame
				# Камень между глазами и вершиной — вершина ушла в него
				var eyes: Vector3 = _player.camera.global_position
				for entry: Array in vertices:
					for vertex: Vector3 in entry[1]:
						var point: Vector3 = entry[0].global_transform * vertex
						var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, point, 1))
						if not hit.is_empty():
							deepest = maxf(deepest, point.distance_to(hit.position))
				pulled = maxf(pulled, _player._wall_shift)
		_check("Фонарь, %s: не проваливается, отходит к груди" % spot[0], is_zero_approx(deepest) and pulled > 0.02, "вглубь %.1f см, отошёл на %.1f см" % [deepest * 100.0, pulled * 100.0])
	await _stand(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.5, -8.0))
	await _wait(0.8)
	_check("Отошёл от стены: фонарь вернулся", _player.lantern_rig.position.distance_to(base) < 0.02, "%.3f м" % _player.lantern_rig.position.distance_to(base))


## Сохраняется только вход в новый акт. «Продолжить» возвращает в начало этого акта, «Начать путь» — в Крипту.
func _check_save() -> void:
	var file: String = _chapters._save_path
	_check("Автотест не трогает сохранение игрока", file != _chapters.SAVE_PATH and file.contains("test"), file)
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_chapters._read_save()
	var player_save := FileAccess.get_file_as_bytes(_chapters.SAVE_PATH)
	change_scene_to_file("res://scenes/Game.tscn")
	await _wait(0.5)
	_find_shell()
	var menu: Control = _shell.get_node("MenuLayer/InteractiveMenu")
	_check("Без сохранения: пункта «Продолжить» нет, активен «Начать путь»", not menu.get_node("%ContinueButton").visible and menu.get_node("%StartButton").has_focus())

	await _new_game(true, true)
	_check("Акт I сам по себе не сохраняется", not FileAccess.file_exists(file))
	_chapters.novice_fate = 2
	await _chapters.change_act(2)
	_check("Вход в Акт II сохранён", FileAccess.file_exists(file))
	# Судьба, решённая внутри акта, в файл не попадает: акт начнётся сначала вместе с ней
	_chapters.novice_fate = 1
	_find_shell()
	_act.get_node("FacelessBellringer").set_physics_process(false)
	_act._seals[0].interact()

	await _to_title()
	_chapters._read_save()
	menu = _shell.get_node("MenuLayer/InteractiveMenu")
	var button: Button = menu.get_node("%ContinueButton")
	_check("Главное меню: первым стоит «Продолжить (Акт II)»", button.visible and tr(button.text) == "Продолжить (Акт II)" and button.has_focus()
		and menu.get_node("Menu").get_children().filter(func(item: Node) -> bool: return item is Button)[0] == button, tr(button.text))
	button.pressed.emit()
	# Акт грузится в фоне по настоящим часам, а не по игровым
	var deadline := Time.get_ticks_msec() + 60000
	while (current_scene == null or current_scene == _shell or current_scene.state != 1) and Time.get_ticks_msec() < deadline:
		await process_frame
	await _wait(1.2)
	_find_shell()
	_check("Продолжить: Акт II с начала, управление и фонарь при игроке", _chapters.current_act == 2 and _shell.state == 1 and _player.controls_enabled and _player.has_lantern and _player.lantern_open
		and not menu_is_open() and not root.disable_3d and not _shell._fade_rect.visible and _act._seals_broken == 0)
	_check("Продолжить: игрок у входа", _player.global_position.distance_to(_act.entry_point.global_position) < 0.5)
	_check("Продолжить: судьба Послушника — как при входе в акт", _chapters.novice_fate == 2, str(_chapters.novice_fate))

	await _to_title()
	_check("В меню судьба снова не решена", _chapters.novice_fate == 0)
	_shell.get_node("MenuLayer/InteractiveMenu/%StartButton").pressed.emit()
	await _until(func() -> bool: return _shell.state == 1, 5.0)
	# Оболочка ещё показывает первые кадры: закрыть её раньше нельзя
	await _frames(4)
	_check("Начать путь: Акт I, пробуждение, старое сохранение ещё цело", _chapters.current_act == 1 and _act._awakening.is_playing and _chapters.novice_fate == 0 and _chapters.saved_act == 2)

	# Испорченные файлы: пункта нет, игра не падает
	for content: String in ["мусор", "[progress]\ncurrent_act=99\nnovice_fate=0\n", "[progress]\ncurrent_act=\"II\"\nnovice_fate=0\n", "[progress]\ncurrent_act=2\nnovice_fate=7\n"]:
		var broken := FileAccess.open(file, FileAccess.WRITE)
		broken.store_string(content)
		broken.close()
		_chapters._read_save()
		_check("Испорченное сохранение: продолжать нечего", _chapters.saved_act == 0, content.replace("\n", " "))
	_check("Файл игрока за всю проверку не изменился", FileAccess.get_file_as_bytes(_chapters.SAVE_PATH) == player_save)


func menu_is_open() -> bool:
	return _shell.get_node("MenuLayer/InteractiveMenu").visible


## Пауза → «В главное меню» → подтверждение.
func _to_title() -> void:
	await _key(KEY_ESCAPE)
	_shell.get_node("MenuLayer/PauseMenu/%MainMenuButton").pressed.emit()
	_shell.get_node("MenuLayer/PauseMenu/%LeaveButton").pressed.emit()
	await _wait(0.5)
	_find_shell()


## Полный сброс: из паузы в главное меню и «Начать путь».
func _start_again() -> void:
	await _to_title()
	_shell.get_node("MenuLayer/InteractiveMenu/%StartButton").pressed.emit()
	await _until(func() -> bool: return _shell.state == 1, 5.0)
	await _frames(4)


## Перезапуск посреди вспышки: сцена с начала, звуки и управление не залипают.
func _check_restart_while_waking() -> void:
	await _new_game(false)
	await _until(func() -> bool: return _act._awakening.get_node("PanicFlashOverlay").visible, 5.0)
	var old := _shell
	await _start_again()
	_check("Новая игра из кадра памяти: сцена с начала", _shell != old and not paused and _act._awakening.is_playing and not _act._awakening.get_node("PanicFlashOverlay").visible and not _player.controls_enabled)
	for i: int in 6:
		await _key(KEY_ESCAPE)
	_check("Частая пауза: управление не проскочило", not paused and not _player.controls_enabled)
	var time := await _until(func() -> bool: return _player.controls_enabled, 20.0)
	_check("Новая игра: проснулся и пошёл", _player.controls_enabled and not _player.has_lantern, "через %.1f с" % time)


## В обоих актах сделано всё, что можно запомнить. Новая игра стирает каждый след.
func _check_restart_from_act2() -> void:
	await _new_game(true, true)
	_act._winch_lever.interact()
	_act._winch_pin.interact()
	await _wait(1.0)
	_act._winch_lever.interact()
	await _wait(1.0)
	await _chapters.change_act(2)
	_find_shell()
	_act.get_node("FacelessBellringer").set_physics_process(false)
	_act.get_node("SecondFloorPoints/Struggler_S3/IronPrybar").interact()
	for wheel: Node3D in _act.get_node("RosePuzzle").wheels:
		while not wheel.is_aligned():
			wheel.interact()
			await _wait(wheel.turn_duration + 0.05)
	for seal: Node3D in _act._seals:
		seal.interact()
		seal.sealed_confirmed = true
	_chapters.novice_fate = 1
	await _wait(0.5)
	_check("Перед перезапуском всё сделано", _act.get_node("RosePuzzle").is_solved and _act._seals_broken == 3 and _act.get_node("NoviceNiche").lock.has_prybar)
	await _start_again()
	_check("Заново, Акт I: пробуждение, фонаря нет", _chapters.current_act == 1 and _act._awakening.is_playing and not _player.has_lantern and not _player.lantern_open)
	_check("Заново, Акт I: фонарь, клин, лебёдка и решётка на местах", not _act._floor_lantern.is_taken and not _act._winch_pin.is_taken and not _act._winch_lever.has_pin and not _act._winch_lever.has_slipped
		and not _act._winch_lever.is_pulled and _act._winch_lever.is_dark and not _act._winch_lever._pin.visible and not _act._portcullis_gate.is_open and _act._omen.step == 0)
	_act._awakening.skip()
	_act._floor_lantern.interact()
	await _wait(1.0)
	await _chapters.change_act(2)
	_find_shell()
	_act.get_node("FacelessBellringer").set_physics_process(false)
	var niche: Node3D = _act.get_node("NoviceNiche")
	_check("Заново, Акт II: печати, Роза и засов", _act._seals_broken == 0 and _act._seals.all(func(seal: Node3D) -> bool: return not seal.is_broken and not seal.sealed_confirmed)
		and not _act.get_node("RosePuzzle").is_solved and not _act.get_node("Interactables/CrossingGates").is_open and not _act.get_node("Interactables/CrossingGates").is_bolt_drawn)
	_check("Заново, Акт II: прут и Послушник", not niche.lock.has_prybar and not niche.lock.is_broken and niche.state == 0 and not niche.abandonment._has_called_out and _chapters.novice_fate == 0
		and not _act.get_node("SecondFloorPoints/Struggler_S3/IronPrybar").is_taken)


## Бюджет: серые кадры без сжатия, треугольники, тени мелочи, углы ламп, перекрытие.
func _check_assets() -> void:
	for path: String in ["flash_01_road", "flash_02_courtyard", "flash_02_gates"]:
		var image: Image = (load("res://assets/textures/%s.png" % path) as Texture2D).get_image()
		_check("%s: честный серый кадр" % path, image.get_format() == Image.FORMAT_L8, "%d × %d" % [image.get_width(), image.get_height()])
	for model: String in MAX_TRIANGLES:
		var scene := (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
		var count := 0
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for surface: int in mesh.mesh.get_surface_count():
				count += (mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		scene.free()
		_check("%s: не больше %d треугольников" % [model, MAX_TRIANGLES[model]], count <= MAX_TRIANGLES[model], "%d" % count)
	await _new_game(true)
	var wide: Array[String] = []
	for light: SpotLight3D in _act.find_children("*", "SpotLight3D", true, false):
		if light.spot_angle > 60.0:
			wide.append(light.name)
	_check("Нет прожекторов шире 60°", wide.is_empty(), str(wide))
	var shadows: Array[String] = []
	for place: String in ["Interactables/FloorLantern", COLUMBARIUM + "/WinchPin", COLUMBARIUM + "/GrateOmen/Grate", COLUMBARIUM + "/NaveBackdrop", COLUMBARIUM + "/Model", "Interactables/WinchLever/Pin", "Interactables/CryptMemorial/Skeleton", "CryptGeometry/DoubtersPit"]:
		var node := _act.get_node(place)
		for mesh: Node in [node] + node.find_children("*", "GeometryInstance3D", true, false):
			# Стены, своды, портал и полуколонны — крупный силуэт, им тень нужна
			if mesh is GeometryInstance3D and not mesh.name in ["Portal", "Responds", "VaultWebs", "Walls"] and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadows.append(str(_act.get_path_to(mesh)))
	for web: Node in _act.find_children("Cobweb*", "", true, false):
		for mesh: GeometryInstance3D in web.find_children("*", "GeometryInstance3D", true, false):
			if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadows.append(str(_act.get_path_to(mesh)))
	_check("Мелкий декор не бросает теней", shadows.is_empty(), str(shadows))
	var shadow_lights: Array[String] = []
	for light: Light3D in _act.get_node(COLUMBARIUM).find_children("*", "Light3D", true, false):
		if light.shadow_enabled:
			shadow_lights.append(light.name)
	_check("Теневых ламп в колумбарии не больше одной", shadow_lights.size() <= 1, str(shadow_lights))
	_check("Стена между залом и крылом перекрывает вид", _act.get_node(COLUMBARIUM + "/Occluders").find_children("*", "OccluderInstance3D", true, false).size() >= 3)


## Над решёткой камень: луч из глаз игрока сквозь любую точку проёма упирается в кладку, а не уходит в пустоту.
func _check_grate_depth() -> void:
	await _new_game(true, true)
	var faces := PackedVector3Array()
	var place := _act.get_node(COLUMBARIUM)
	for mesh: MeshInstance3D in place.get_node("NaveBackdrop").find_children("*", "MeshInstance3D", true, false) + place.get_node("Model").find_children("Vault*", "MeshInstance3D", true, false):
		faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	var stone := TriangleMesh.new()
	stone.create_from_faces(faces)
	var rays := 0
	var lost: Array[Vector3] = []
	for i: int in 18:
		for j: int in 5:
			var eye := Vector3(7.0 + 0.6 * i, 1.6, -1.4 + 0.7 * j)
			for k: int in 11:
				for m: int in 7:
					var target := GRATE + Vector3(-1.45 + 0.29 * k, 0.0, -0.8 + 0.8 / 3.0 * m)
					rays += 1
					if stone.intersect_ray(eye, eye.direction_to(target)).is_empty():
						lost.append(eye)
	_check("Над решёткой нет пустоты", lost.is_empty(), "лучей %d, мимо камня %d %s" % [rays, lost.size(), str(lost.slice(0, 3))])


## Пепел и пыль видны только на свету: своего свечения у них нет, у самых глаз они гаснут.
func _check_ash() -> void:
	var count := 0
	var wrong: Array[String] = []
	for path: String in ["acts/Act1_Crypt", "acts/Act2_Nave_Emporia", "acts/Act3_Transept_Chapels", "acts/Act4_Belltower_Roof", "architecture/Columbarium", "CrossingGates", "GreatBell", "TowerClockwork"]:
		var scene: Node = load("res://scenes/%s.tscn" % path).instantiate()
		for dust: GPUParticles3D in scene.find_children("*", "GPUParticles3D", true, false):
			if not (dust.name.contains("Ash") or dust.name.contains("Dust")):
				continue
			count += 1
			var material := dust.draw_pass_1.surface_get_material(0) as ShaderMaterial
			if material == null or material.shader.resource_path != "res://assets/shaders/ash_mote.gdshader":
				wrong.append("%s/%s" % [path, dust.name])
		scene.free()
	_check("Пепел и пыль освещаются лампами, сами не светят", count >= 9 and wrong.is_empty(), "%d %s" % [count, str(wrong)])


## Закрытый фонарь, света нет: чёрная тушь без белых точек. Бледные контуры ближних предметов остаются.
func _check_darkness() -> void:
	if DisplayServer.get_name() == "headless":
		print("ПРОПУСК  Чистая темнота: headless не рисует, нужен запуск с окном")
		return
	await _new_game(true, true)
	_shell.lightning.hold(self)
	_hud.hide()
	_player.set_lantern_open(false)
	var brightest := 0.0
	for view: Array in [[Vector3(0, 0.05, 6), Vector3(0, 1.6, -5)], [Vector3(0, 0.05, 0), Vector3(0, 4, -8)], [Vector3(2.5, 0.05, -3), Vector3(-4, 1.8, 3)]]:
		await _stand(view[0], view[1])
		await _wait(1.0)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		for y: int in frame.get_height():
			for x: int in frame.get_width():
				brightest = maxf(brightest, frame.get_pixel(x, y).r)
	_check("Темнота чистая: ничего ярче бледного контура", brightest < 0.3, "самый светлый пиксель %.2f" % brightest)


func _head_height() -> float:
	return _player.camera.global_position.y - _player.global_position.y


func _is_player_lit() -> bool:
	return _player.find_children("*", "Light3D", true, false).any(func(light: Light3D) -> bool: return light.is_visible_in_tree() and light.light_energy > 0.01)


func _playing(event: String) -> bool:
	return (_audio.find_child(event, true, false) as AudioStreamPlayer).playing


func _prompt() -> String:
	return tr(_hud.prompt_label.text) if _hud.prompt_panel.is_visible_in_tree() else ""


func _line() -> String:
	return tr(_hud.line_label.text) if _hud.line_panel.is_visible_in_tree() else ""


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


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


## Ждёт, пока условие не станет верным, но не дольше limit. Возвращает, сколько ждал.
func _until(condition: Callable, limit: float) -> float:
	var time := 0.0
	while time < limit and not condition.call():
		await physics_frame
		time += 1.0 / 60.0
	return time


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, false).timeout
