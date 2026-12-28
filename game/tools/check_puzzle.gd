extends SceneTree
## Автопроверка «Света Окна-Розы» и засова Врат: улики, штурвалы, лучи, окно засова, оба порядка открытия, звуки и утварь Послушника.
## Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_puzzle.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- clues, -- rose, -- lock, -- novice, -- props и -- journal в конце команды.

const FRAME: float = 1.0 / 60.0
## Проход за Вратами: сюда Звонарь не заходит и не видит.
const SAFE_SPOT: Vector3 = Vector3(0.0, 2.6, -68.0)
const FAR_SPOT: Vector3 = Vector3(0.0, 2.6, -22.0)
const SIGNS: Array[String] = ["Затмение", "Колокол", "Оковы", "Глаз", "Ладонь", "Шаг"]
const WHEEL_NAMES: Array[String] = ["Страж", "Судья", "Свидетель"]
## Ответ: Страж — Шаг, Судья — Глаз, Свидетель — Ладонь.
const ANSWER: Array[int] = [5, 3, 4]
const PROP_LAYER_NICHE: int = 16

var _failed: int = 0
var _shell: Node
var _act: Node3D
var _hud: Node
var _player: CharacterBody3D
var _bellringer: CharacterBody3D
var _rose: Node3D
var _gates: Node3D
var _lock: CanvasLayer
var _heard: Array[float] = []
var _triangles: Dictionary[Mesh, TriangleMesh] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await _frames(30)
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "clues" in parts:
		await _load_act()
		await _check_clues()
		_check_optimization()
	if parts.is_empty() or "rose" in parts:
		await _load_act()
		await _check_wheels()
		await _check_projection()
		await _check_respawn()
	if parts.is_empty() or "lock" in parts:
		await _load_act()
		await _check_lock_window()
		await _check_threat()
		await _check_code_then_seals()
		await _load_act()
		await _check_seals_then_code()
	if parts.is_empty() or "novice" in parts:
		await _load_act()
		_check_novice()
	if parts.is_empty() or "props" in parts:
		await _check_props()
	if parts.is_empty() or "journal" in parts:
		await _load_act()
		await _check_journal()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


## Акт II с нуля. Гроза и Звонарь стоят: время и угрозу задаёт сама проверка.
func _load_act() -> void:
	root.get_node("ChapterManager").launch_standalone(2)
	await _frames(30)
	_shell = current_scene
	await _run_until(func() -> bool: return _shell.act_level != null and _shell.state == 1, 60.0)
	if _shell.state != 1:
		print("ПРОВАЛ  Акт II не загрузился")
		quit(1)
		return
	_shell.lightning.set_process(false)
	_act = _shell.act_level
	_hud = _shell.hud
	_player = _shell.player
	_bellringer = _act.get_node("FacelessBellringer")
	_bellringer.set_physics_process(false)
	_bellringer.global_position = SAFE_SPOT
	_rose = _act.get_node("RosePuzzle")
	_gates = _act.get_node("Interactables/CrossingGates")
	_lock = _gates.code_lock
	_heard.clear()
	_bellringer.perception.noise_heard.connect(func(_point: Vector3, radius: float) -> void: _heard.append(radius))
	# Вспышка при входе и титр акта отыграли
	await _wait(5.0)


## Каждая улика под рукой: подсказка, карточка, текст, серая картинка. Знаки на медальонах названы.
func _check_clues() -> void:
	var points := "SecondFloorPoints/"
	for step: Array in [
		["RoseTablet", "E — осмотреть табличку", Vector3(1.35, 14.2, -16.4), Vector3(1.35, 15.3, -15.2), ["Страж", "Судья", "Свидетель", "Ни один знак не повторяется", "три плиты"], ""],
		["Clue_Lectern_N3", "E — ", Vector3(-6.9, 14.2, -41.0), Vector3(-5.7, 15.2, -41.0), ["Покорные", "Судья", "прямо напротив на круге"], "О СУДЬЕ"],
		["Clue_Crawling_N5", "E — ", Vector3(-9.6, 14.2, -59.2), Vector3(-11.7, 15.3, -59.6), ["Страж смотрит туда же", "несломленный"], "О СТРАЖЕ"],
		["Clue_Relief_S5", "E — ", Vector3(9.8, 14.2, -59.6), Vector3(11.7, 15.5, -59.6), ["Свидетель", "на одной оси с Судьёй"], "О СВИДЕТЕЛЕ"],
	]:
		var clue: Node3D = _act.get_node(points + step[0])
		await _stand(step[2], step[3])
		_check("%s: подсказка" % step[0], _prompt().begins_with(step[1]), _prompt())
		_tap("interact")
		await _wait(0.6)
		var card: CanvasLayer = clue.card
		var caption: String = tr(card.caption)
		_check("%s: карточка держит игрока на месте" % step[0], _player.is_reading)
		_check("%s: карточка открыта, текст на месте" % step[0], card.visible and step[4].all(func(part: String) -> bool: return caption.contains(part)), caption)
		_check("%s: заголовок «%s»" % [step[0], step[5]], tr(card.title) == step[5] and card.get_node("%TitlePlate").is_visible_in_tree() == (step[5] != "") and tr(card.get_node("%Title").text) == step[5])
		var label: Label = card.get_node("%Caption")
		var text_height := label.get_line_count() * label.get_line_height() + (label.get_line_count() - 1) * label.get_theme_constant("line_spacing")
		_check("%s: подпись помещается в рамку" % step[0], text_height <= label.size.y, "строк %d, %.0f из %.0f px" % [label.get_line_count(), text_height, label.size.y])
		_check("%s: не длиннее 25 слов" % step[0], _word_count(caption) <= 25, "%d" % _word_count(caption))
		var image: Image = card.texture.get_image()
		_check("%s: картинка серая и не пустая" % step[0], image.get_format() == Image.FORMAT_L8 and _is_drawn(image), "%d × %d" % [image.get_width(), image.get_height()])
		await _key(KEY_ESCAPE)
		await _wait(0.6)
		_check("%s: Esc закрыл карточку, паузы нет" % step[0], not card.visible and not paused and not _player.is_reading)
	for step: Array in [["Clue_Kneeling_N1", Vector3(-9.6, 14.2, -26.9), "Затмение", Vector3(-11.6, 15.5, -27.6)], ["Clue_Crawling_N5", Vector3(-9.8, 14.2, -60.2), "Шаг", (_act.get_node(points + "Clue_Crawling_N5/StepMedallion/InteractZone/Col") as Node3D).global_position]]:
		var medallion: Node3D = null
		var clue: Node = _act.get_node(points + step[0])
		for node: Node in [clue] + clue.find_children("*", "", true, false):
			if node.has_method("get_interact_prompt") and tr(node.get_interact_prompt()).contains(step[2]):
				medallion = node
		_check("%s: медальон назван «%s»" % [step[0], step[2]], medallion != null)
		if medallion != null:
			await _stand(step[1], step[3])
			_check("%s: имя знака видно под прицелом" % step[0], _prompt().contains(step[2]), _prompt())
	_hud.clear()
	_rose.wheels[0].interact()
	await _wait(0.6)
	_check("Улики прочитаны: у штурвала подсказки нет", not _hud.line_panel.visible, tr(_hud.line_label.text))
	# Из соседней оконной ниши улики не видно: сквозь простенок её не осмотреть
	for step: Array in [["Clue_Relief_S5", Vector3(12.0, 14.2, -57.6)], ["Clue_Crawling_N5", Vector3(-12.0, 14.2, -57.6)], ["Clue_Kneeling_N1", Vector3(-12.0, 14.2, -25.6)]]:
		await _stand(step[1], (_act.get_node(points + step[0]) as Node3D).global_position + Vector3.UP * 1.4)
		_check("%s: сквозь стену подсказки нет" % step[0], _prompt() == "", _prompt())


## Мелкие предметы фазы: без теней, без новых источников света, с дальностью видимости.
func _check_optimization() -> void:
	var lights := 0
	var shadows: Array[String] = []
	var unlimited: Array[String] = []
	var places: Array[Node] = [_rose, _act.get_node("SecondFloorPoints"), _act.get_node("NoviceNiche/Relics"), _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock"),
		_gates.get_node("LeftDoorPivot/LeftDoorBody/BoltKeeper"), _act.get_node("CathedralNave/SecondFloor/WesternTribune/Shutters")]
	for place: Node in places:
		lights += place.find_children("*", "Light3D", true, false).size()
		for mesh: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
			if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not _is_pilgrim(mesh):
				shadows.append(str(place.get_path_to(mesh)))
	for mesh: GeometryInstance3D in _act.get_node("NoviceNiche/Relics").find_children("*", "GeometryInstance3D", true, false):
		if mesh.visibility_range_end < 28.0 or mesh.visibility_range_end > 32.0:
			unlimited.append(mesh.name)
	_check("Новых источников света нет", lights == 0, "%d" % lights)
	_check("Новые предметы не бросают теней", shadows.is_empty(), str(shadows))
	_check("Утварь камеры видна не дальше 28–32 м", unlimited.is_empty(), str(unlimited))


func _is_pilgrim(node: Node) -> bool:
	while node != null and node != _act:
		if node.scene_file_path.get_file().begins_with("pilgrim_"):
			return true
		node = node.get_parent()
	return false


## Штурвалы: подсказка, шаг 60° за 0.35 с, шум 17.5 м, полный круг, заслонка идёт следом. Неверная комбинация ничего не даёт.
func _check_wheels() -> void:
	_check("Старт Розы неверный", not _rose.is_solved and _rose.wheels.any(func(wheel: Node3D) -> bool: return not wheel.is_aligned()))
	_check("Ответ: Шаг, Глаз, Ладонь", _rose.wheels.map(func(wheel: Node3D) -> int: return wheel.target_sign) == ANSWER)
	for i: int in 3:
		var wheel: Node3D = _rose.wheels[i]
		var spot: Vector3 = wheel.get_node("StandPoint").global_position
		await _stand(spot + Vector3.UP * 0.05, wheel.global_position + Vector3.UP * 1.35)
		var start: int = wheel.start_sign
		_check("Штурвал %d: подсказка" % (i + 1), _prompt() == "E — повернуть «%s» [%s]" % [["Стража", "Судью", "Свидетеля"][i], SIGNS[start]], _prompt())
		_heard.clear()
		_hud.clear()
		var ring_from: float = wheel.ring.rotation.z
		var wheel_from: float = wheel.get_node("Model/Wheel").rotation.z
		_tap("interact")
		await _wait(0.1)
		_tap("interact")
		await _wait(wheel.turn_duration)
		var is_hinted: bool = _hud.line_panel.visible and tr(_hud.line_label.text).contains("Три имени на стойках. Ответы должны быть где-то на галереях.")
		_check("Штурвал %d: мысль об уликах — только на первом повороте" % (i + 1), is_hinted == (i == 0), tr(_hud.line_label.text))
		var turned: float = angle_difference(wheel.get_node("Model/Wheel").rotation.z, wheel_from)
		_check("Штурвал %d: один знак за раз, 60° по часовой, кольцо вместе с колесом" % (i + 1), wheel.current_sign == (start + 1) % 6 and absf(rad_to_deg(turned) - 60.0) < 0.5
			and absf(angle_difference(wheel.ring.rotation.z, ring_from) - turned) < 0.01, "%.1f°" % rad_to_deg(turned))
		await _frames(3)
		_check("Штурвал %d: подсказка сменилась" % (i + 1), _prompt().contains(SIGNS[(start + 1) % 6]), _prompt())
	_heard.clear()
	_bellringer.reset_patrol()
	_bellringer.global_position = _rose.wheels[0].get_node("StandPoint").global_position + Vector3(0.0, 0.0, -16.0)
	_rose.wheels[0].interact()
	_check("Скрежет слышит Звонарь в 16 м: радиус 17.5 м", _heard == [17.5], str(_heard))
	_bellringer.global_position = SAFE_SPOT
	_heard.clear()
	await _wait(0.5)
	_rose.wheels[0].interact()
	_check("Из дальнего конца собора скрежет не слышен", _heard.is_empty(), str(_heard))
	await _wait(0.5)
	for i: int in 6:
		_rose.wheels[0].interact()
		await _wait(0.4)
	_check("Шесть поворотов — полный круг", _rose.wheels[0].current_sign == (_rose.wheels[0].start_sign + 3) % 6, SIGNS[_rose.wheels[0].current_sign])
	_shell.lightning.strike()
	await _wait(2.0)
	_check("Неверная комбинация: молния лучей не даёт", not _rose.is_solved and _visible_beams() == 0 and _glowing_slabs().is_empty())


## Верная тройка: щелчок, гул, молния через 2–3 с, лучи I → II → III с шагом 0.45 с, плиты, мысль один раз, повтор на каждой вспышке.
func _check_projection() -> void:
	await _solve_rose()
	_check("Верная тройка: Роза решена, штурвалы заперты, гул", _rose.is_solved and _rose.wheels.all(func(wheel: Node3D) -> bool: return wheel.is_locked) and _rose.get_node("ResonanceSfx").playing)
	_rose.wheels[0].interact()
	_check("Запертый штурвал не крутится", _rose.wheels[0].current_sign == ANSWER[0])
	var flash := {"time": -1.0, "clock": 0.0}
	_shell.lightning.flashed.connect(func(_strength: float = 0.0) -> void: flash.time = flash.clock, CONNECT_ONE_SHOT)
	var lit := {}
	var glowing := {}
	var most := 0
	while flash.clock < 9.0:
		await physics_frame
		flash.clock += FRAME
		for i: int in 3:
			if _rose.beams[i].visible and not lit.has(i):
				lit[i] = flash.clock
		for number: int in _glowing_slabs():
			if not glowing.has(number):
				glowing[number] = flash.clock
		most = maxi(most, _visible_beams())
		if _rose.has_projected and tr(_hud.line_label.text).contains(tr(_act.thought_after_projection)):
			break
	_check("Молния бьёт сама через 2–3 с", flash.time >= 1.9 and flash.time <= 3.2, "%.2f с" % flash.time)
	_check("Лучи по порядку, шаг 0.45 с", lit.size() == 3 and absf(lit[1] - lit[0] - 0.45) < 0.05 and absf(lit[2] - lit[1] - 0.45) < 0.05 and most == 3, str(lit.values()))
	_check("Светятся плиты 3, 6 и 1 в этом порядке", glowing.keys() == [3, 6, 1], str(glowing.keys()))
	_check("Лучи без теней и источников света", _rose.beams.all(func(beam: MeshInstance3D) -> bool: return beam.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	for i: int in 3:
		var slab: Node3D = _rose.slabs[_rose.target_slabs[i] - 1]
		var foot: Vector3 = _rose.beams[i].to_global(Vector3.DOWN * 0.5)
		_check("Луч %d упирается в свою плиту" % (i + 1), foot.distance_to(slab.global_position) < 0.05, "%.3f м" % foot.distance_to(slab.global_position))
	_check("Мысль после первой проекции", tr(_hud.line_label.text).contains("Три знака на плитах"), tr(_hud.line_label.text))
	await _wait(6.0)
	_check("Проекция погасла", _visible_beams() == 0 and _glowing_slabs().is_empty())
	_hud.clear()
	_shell.lightning.strike()
	await _wait(1.9)
	_check("Следующая вспышка повторяет проекцию", _visible_beams() == 3 and _glowing_slabs().size() == 3)
	await _wait(5.0)
	_check("Мысль второй раз не звучит", not _hud.line_panel.visible, tr(_hud.line_label.text))
	for i: int in 6:
		_check("Плита %d — знак номер %d" % [i + 1, i + 1], not _rose.slabs[i].find_children("*", "", true, false).is_empty() and _rose.slabs[i].scene_file_path.ends_with("nave_sigil_%d.glb" % (i + 1)), _rose.slabs[i].scene_file_path)
	# Плиты заподлицо и не мешают ходьбе
	_check("Плиты без коллизий", _rose.find_children("*", "CollisionObject3D", true, false).is_empty())


## Возрождение у входа: решённая Роза остаётся решённой.
func _check_respawn() -> void:
	_act.reset_to_checkpoint()
	# Поймали посреди первой проекции: мысль приходит со следующей вспышкой после возрождения
	_rose.has_projected = false
	_player.set_controls_enabled(false)
	_hud.clear()
	_shell.lightning.strike()
	await _wait(5.0)
	var is_silent: bool = not _hud.line_panel.visible
	_player.set_controls_enabled(true)
	_shell.lightning.strike()
	await _wait(4.5)
	_check("Поимка во время проекции мысль не съедает", is_silent and _hud.line_panel.visible and tr(_hud.line_label.text).contains(tr(_act.thought_after_projection)), tr(_hud.line_label.text))
	_check("Возрождение: Роза решена, штурвалы заперты", _rose.is_solved and _rose.wheels.all(func(wheel: Node3D) -> bool: return wheel.is_locked))


## Окно засова: открывается на E, мир идёт, клавиши крутят диски, неверный код — скрежет и шум 8 м, Esc и правая кнопка закрывают.
func _check_lock_window() -> void:
	await _open_lock()
	_check("Засов: окно открыто, мир не на паузе, игрок стоит", _lock.visible and not paused and _player.is_reading and _player.controls_enabled)
	var spot := _player.global_position
	Input.action_press("move_back")
	await _wait(0.4)
	Input.action_release("move_back")
	_check("Засов: за окном игрок не ходит", _player.global_position.distance_to(spot) < 0.05)
	var before: Array[int] = _lock.get_code()
	var disc_rest: float = _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock/Disc2").rotation.z
	await _key(KEY_D)
	await _key(KEY_W)
	var after: Array[int] = _lock.get_code()
	_check("Засов: D и W — второй диск на знак дальше", after[0] == before[0] and after[1] == before[1] % 6 + 1 and after[2] == before[2], "%s → %s" % [before, after])
	await _wait(0.4)
	var disc_turned: float = _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock/Disc2").rotation.z
	await _key(KEY_S)
	await _key(KEY_A)
	var disc: Node3D = _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock/Disc2")
	await _wait(0.4)
	_check("Засов: S возвращает знак, диск на створке тоже", absf(angle_difference(disc.rotation.z, disc_rest)) < 0.01 and absf(rad_to_deg(angle_difference(disc_rest, disc_turned))) > 59.0, "%.0f°" % rad_to_deg(angle_difference(disc_rest, disc_turned)))
	_check("Засов: S возвращает знак", _lock.get_code() == before, str(_lock.get_code()))
	await _wait(0.4)
	var up: BaseButton = _lock.get_node("%Dial3").get_node("%UpButton")
	await _click(up)
	_check("Засов: стрелка мышью крутит свой диск", _lock.get_code()[2] != before[2] and _lock.get_code()[0] == before[0], str(_lock.get_code()))

	await _wait(0.3)
	before = _lock.get_code()
	var selected: int = _lock._selected
	await _tilt_stick(JOY_AXIS_LEFT_Y, -1.0)
	after = _lock.get_code()
	_check("Стик: один наклон — один знак", after[selected] == before[selected] % 6 + 1, "%s → %s" % [before, after])
	await _tilt_stick(JOY_AXIS_LEFT_X, 1.0)
	_check("Стик: один наклон — один диск", _lock._selected == (selected + 1) % 3)
	_heard.clear()
	_bellringer.reset_patrol()
	_bellringer.global_position = _player.global_position + Vector3(-5.6, 0.0, 3.0)
	await _click(_lock.get_node("%TurnButton"))
	_check("Неверный код: скрежет, шум 8 м, окно открыто", _gates.get_node("LockJamSfx").playing and _heard == [8.0] and _lock.is_open and not _gates.is_bolt_drawn, str(_heard))
	# Окно игры растянули: рамка после дрожи всё равно посередине
	var old_size := root.size
	root.size = Vector2i(1680, 720)
	await _frames(3)
	_lock.show_jammed()
	await _wait(0.4)
	var panel: Control = _lock.get_node("%Panel")
	var middle: float = panel.position.x + panel.size.x * 0.5
	_check("Дрожь рамки не сдвигает её с середины", absf(middle - (panel.get_parent() as Control).size.x * 0.5) < 1.0, "%.0f из %.0f" % [middle, (panel.get_parent() as Control).size.x])
	root.size = old_size
	await _frames(3)
	_check("Неверный код: окно говорит об этом", tr(_lock.get_node("%Status").text) == tr(_lock.text_jammed), tr(_lock.get_node("%Status").text))
	_bellringer.global_position = FAR_SPOT
	_bellringer.reset_patrol()
	await _key(KEY_ESCAPE)
	_check("Esc: окно закрыто сразу, паузы нет", not _lock.visible and not paused and not _player.is_reading and _shell.state == 1)
	await _open_lock()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(3)
	_check("Правая кнопка: окно закрыто", not _lock.visible and not _player.is_reading)


## Угроза: Звонарь ближе порога, погоня с любого расстояния и сама поимка закрывают окно и карточку.
func _check_threat() -> void:
	await _open_lock()
	_bellringer.global_position = _player.global_position + Vector3(0.0, 0.0, _act.panel_threat_distance + 1.0)
	await _frames(30)
	var is_calm: bool = _lock.is_open
	_bellringer.global_position = _player.global_position + Vector3(0.0, 0.0, _act.panel_threat_distance - 0.5)
	await _frames(2)
	_check("Звонарь подошёл ближе порога: окно закрылось", is_calm and not _lock.visible and not _player.is_reading)
	_bellringer.global_position = FAR_SPOT
	await _open_lock()
	var was_open: bool = _lock.is_open
	_bellringer._set_state(_bellringer.get_script().get_script_constant_map()["AIState"]["CHASE"])
	await _frames(2)
	_check("Погоня: окно закрылось", was_open and not _lock.visible and not _player.is_reading)
	_bellringer.reset_patrol()
	_bellringer.global_position = FAR_SPOT
	# Карточку улики Звонарь обрывает так же
	var clue: Node3D = _act.get_node("SecondFloorPoints/Clue_Lectern_N3")
	await _stand(Vector3(-6.9, 14.2, -41.0), Vector3(-5.7, 15.2, -41.0))
	_tap("interact")
	await _wait(0.5)
	was_open = clue.card.visible and _player.is_reading
	_bellringer.global_position = _player.global_position + Vector3(0.0, 0.0, _act.panel_threat_distance - 0.5)
	await _wait(0.5)
	_check("Звонарь подошёл: карточка закрылась", was_open and not clue.card.visible and not _player.is_reading)
	_bellringer.global_position = FAR_SPOT
	await _open_lock()
	was_open = _lock.is_open
	var catches: Array = _bellringer.player_caught.get_connections()
	_check("Поимка подключена к акту", catches.any(func(connection: Dictionary) -> bool: return connection.callable.get_object() == _act))
	_bellringer.player_caught.emit()
	await _frames(1)
	_check("Поимка: окно закрылось", was_open and not _lock.visible)
	# Дальше — сцена смерти, экран поимки и возрождение у входа
	await _run_until(func() -> bool: return _hud.caught_overlay.visible, 20.0)
	await _wait(1.0)
	_shell._on_retry_requested()
	await _wait(2.0)
	_bellringer.set_physics_process(false)
	_bellringer.global_position = SAFE_SPOT
	_check("После поимки игрок снова управляем", _player.controls_enabled and not _player.is_reading)


## Сначала код, потом печати.
func _check_code_then_seals() -> void:
	_bellringer.global_position = FAR_SPOT
	var bolt: Node3D = _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock/Bolt")
	var bolt_rest := bolt.position.x
	await _enter_code()
	_check("Верный код: знаки на дисках — Рассечённый круг, Звезда, Трилистник", _dial_signs() == ["sigil_split_circle", "sigil_star", "sigil_trefoil"], str(_dial_signs()))
	await _key(KEY_W)
	_check("Верный код: диски заперты", _lock.get_code() == _rose.target_slabs and tr(_lock.get_node("%Status").text) == tr(_lock.text_accepted), str(_lock.get_code()))
	_check("Верный код: щелчок, брус отошёл", _gates.is_bolt_drawn and _gates.get_node("LockOpenSfx").playing)
	await _wait(1.2)
	_check("Брус ушёл из скобы", absf(bolt.position.x - bolt_rest) > 0.3, "%.2f м" % (bolt.position.x - bolt_rest))
	_check("Верный код без печатей: окно закрылось, Врата держат цепи", not _lock.visible and not _gates.is_open and tr(_hud.line_label.text).contains(tr(_act.thought_chains_hold)) and tr(_hud.seal_counter_label.text) == "Печати: 0 / 3", tr(_hud.line_label.text))
	await _stand(FAR_SPOT, FAR_SPOT + Vector3.BACK * 5.0)
	_hud.clear()
	await _stand_at_lock()
	_check("Отодвинутый засов: подсказка осталась", _prompt() == "E — осмотреть засов", _prompt())
	_tap("interact")
	await _wait(0.3)
	_check("Отодвинутый засов: мысль о цепях, окна нет", not _lock.visible and tr(_hud.line_label.text).contains(tr(_act.thought_chains_hold)) and _hud.seal_counter.visible)
	_act.reset_to_checkpoint()
	_check("Возрождение: засов остался отодвинут", _gates.is_bolt_drawn)
	_bellringer.set_physics_process(false)
	_bellringer.global_position = FAR_SPOT
	await _break_seals(3)
	_check("Код → печати: Врата открылись", _gates.is_open)
	await _check_open_gates()


## Сначала печати, потом код. Ветка Б Послушника взводится только открытием Врат.
func _check_seals_then_code() -> void:
	_bellringer.global_position = FAR_SPOT
	await _break_seals(3)
	_check("Печати без кода: Врата держит засов", not _gates.is_open and tr(_hud.line_label.text).contains(tr(_act.thought_bolt_holds)), tr(_hud.line_label.text))
	var branch: Node3D = _act.get_node("NoviceNiche").abandonment
	_check("Врата закрыты: ветка Б не взведена", not branch._are_gates_open)
	_hud.clear()
	await _enter_code()
	await _key(KEY_ESCAPE)
	_tap("interact")
	await _frames(3)
	_check("Печати и код есть: о цепях уже не говорит", not tr(_hud.line_label.text).contains(tr(_act.thought_chains_hold)) or not _hud.line_panel.visible, tr(_hud.line_label.text))
	await _wait(_act.gates_open_delay + 0.3)
	_check("Печати → код: Врата открылись", _gates.is_open and not _lock.visible)
	_check("Врата открыты: ветка Б взведена", branch._are_gates_open)
	await _check_open_gates()


func _check_open_gates() -> void:
	await _wait(_gates.open_duration + 0.3)
	_check("Створки распахнуты внутрь", rad_to_deg(_gates.left_pivot.rotation.y) > 90.0 and rad_to_deg(_gates.right_pivot.rotation.y) < -90.0, "%.0f° и %.0f°" % [rad_to_deg(_gates.left_pivot.rotation.y), rad_to_deg(_gates.right_pivot.rotation.y)])
	_player.global_position = _gates.global_position + Vector3(0.0, 0.05, 2.0)
	_look_at(_gates.global_position + Vector3(0.0, 1.6, -6.0))
	Input.action_press("move_forward")
	await _wait(2.0)
	Input.action_release("move_forward")
	_check("Игрок проходит в открытые Врата", _player.global_position.z < _gates.global_position.z - 1.5, "z = %.1f" % _player.global_position.z)
	_check("Открытые Врата: подсказки нет", _gates.get_interact_prompt() == "")


## Правки 3Б.1: утварь ризницы, время прощания и порядок звуков решётки.
func _check_novice() -> void:
	var niche: Node3D = _act.get_node("NoviceNiche")
	var relics: Node3D = niche.get_node("Relics")
	var parts: Array[Node] = relics.find_children("*", "MeshInstance3D", true, false)
	var names: Array = parts.map(func(mesh: Node) -> String: return mesh.name)
	_check("Камера: доски, фолианты, свитки, кадило, тряпьё, камни", ["ShelfPlanks", "Tomes", "Parchment", "ReliquaryIron", "Rags", "ShelfStone"].all(func(part: String) -> bool: return part in names), str(names))
	_check("Камера: слой 5, без теней", parts.all(func(mesh: MeshInstance3D) -> bool: return mesh.layers == PROP_LAYER_NICHE and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	_check("Камера: кувшинов не осталось", niche.find_children("*Jug*", "", true, false).is_empty() and niche.find_children("*Shelf*Storage*", "", true, false).is_empty())
	var farewell: float = _hud.get_line_time(niche.parting_line)
	_check("Прощание держится 4.5–5 с", farewell >= 4.5 and farewell <= 5.0, "%.2f с" % farewell)
	var branch: Node3D = niche.abandonment
	_check("Ветка Б: крик → решётка → звон → крик → удар", 0.0 < branch.grille_time and branch.grille_time < branch.alert_time and branch.alert_time < branch.cry_time and branch.cry_time < branch.strike_time,
		"%.1f, %.1f, %.1f, %.1f с" % [branch.grille_time, branch.alert_time, branch.cry_time, branch.strike_time])
	_check("Ветка Б: у решётки есть звук", branch.get_node("GrilleSfx").stream != null)


## Цепи «Покорных» и нити паутины держатся за камень, а не за воздух. Оба акта, по видимой геометрии.
func _check_props() -> void:
	for path: String in ["res://scenes/acts/Act1_Crypt.tscn", "res://scenes/acts/Act2_Nave_Emporia.tscn"]:
		var act: Node3D = (load(path) as PackedScene).instantiate()
		act.set_script(null)
		root.add_child(act)
		await _frames(3)
		var loose: Array[String] = []
		var pilgrims := 0
		var webs := 0
		for node: Node in act.find_children("*", "Node3D", true, false):
			var place := node as Node3D
			if node.scene_file_path.ends_with("PilgrimKneeling.tscn"):
				pilgrims += 1
				# Плита 10 × 11 см утоплена на 2 см: за её углами камень не глубже 3 см
				for corner: Vector2 in [Vector2(-0.034, 0.036), Vector2(0.034, 0.036), Vector2(0.0, -0.036)]:
					var from := place.to_global(Vector3(-0.3 + corner.x, 0.312 + corner.y, 0.56))
					var depth := _distance_to_stone(act, place, from, place.global_basis.z) - 0.08
					if absf(depth) > 0.03:
						loose.append("%s: плита %.3f м" % [act.get_path_to(node), depth])
			elif node.scene_file_path.ends_with("cobweb_corner.glb"):
				webs += 1
				# Крайние и средние крепления на обеих осях
				for point: Vector3 in [Vector3(0.66, 0.0, 0.0), Vector3(1.47, 0.0, 0.0), Vector3(0.0, -0.63, 0.0), Vector3(0.0, -1.4, 0.0)]:
					var gap := _gap_to_stone(act, place, place.to_global(point))
					if gap > 0.05:
						loose.append("%s: нить %s, %.3f м" % [act.get_path_to(node), point, gap])
				for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
					if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or mesh.visibility_range_end < 28.0 or mesh.visibility_range_end > 30.0:
						loose.append("%s: тень или дальность" % act.get_path_to(node))
		_check("%s: цепи и паутина держатся за камень" % path.get_file(), loose.is_empty() and pilgrims > 0 and webs > 0, "«Покорных» %d, паутин %d %s" % [pilgrims, webs, loose])
		act.queue_free()
		await _frames(3)
	for step: Array in [["penitent_collar", 700], ["iron_prybar", 600], ["cobweb_corner", 1800]]:
		var model: Node = (load("res://assets/models/%s.glb" % step[0]) as PackedScene).instantiate()
		var triangles := 0
		var is_shadowless := true
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			is_shadowless = is_shadowless and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for surface: int in mesh.mesh.get_surface_count():
				triangles += (mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		_check("%s: не больше %d треугольников, без теней" % step, triangles <= step[1] and is_shadowless, "%d" % triangles)
		model.free()


## Самый короткий путь до камня вдоль осей и диагоналей.
func _gap_to_stone(act: Node3D, own: Node3D, point: Vector3) -> float:
	var gap := INF
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				var side := Vector3(x, y, z)
				if side != Vector3.ZERO:
					gap = minf(gap, absf(_distance_to_stone(act, own, point - side.normalized() * 0.1, side.normalized()) - 0.1))
	return gap


func _distance_to_stone(act: Node3D, own: Node3D, from: Vector3, direction: Vector3) -> float:
	var nearest := INF
	for mesh: MeshInstance3D in act.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or own.is_ancestor_of(mesh) or not mesh.is_visible_in_tree() or not (mesh.global_transform * mesh.get_aabb()).grow(0.01).intersects_ray(from, direction):
			continue
		if not _triangles.has(mesh.mesh):
			_triangles[mesh.mesh] = mesh.mesh.generate_triangle_mesh()
		var to_local := mesh.global_transform.affine_inverse()
		var hit: Dictionary = _triangles[mesh.mesh].intersect_ray(to_local * from, to_local.basis * direction)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(mesh.global_transform * (hit.position as Vector3)))
	return nearest


## Записи паломника: книжка лежит на скамье у входа, прочитанное вписывается до и после подбора, без дублей. Заметки и записи смерть не стирает.
func _check_journal() -> void:
	var chapters := root.get_node("ChapterManager")
	var journal: CanvasLayer = _shell.get_node("JournalOverlay")
	var pickup: Node3D = _act.journal_pickup
	var triangles := 0
	var shadows := 0
	for mesh: MeshInstance3D in pickup.find_children("*", "MeshInstance3D", true, false):
		shadows += int(mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		for surface: int in mesh.mesh.get_surface_count():
			triangles += (mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check("Записи паломника: до 600 треугольников, без теней, тела нет", triangles > 0 and triangles <= 600 and shadows == 0 and pickup.find_children("*", "PhysicsBody3D", true, false).is_empty(), "%d" % triangles)
	_check("Записи паломника: у входа в неф", pickup.global_position.distance_to(_act.entry_point.global_position) < 6.0, "%.1f м" % pickup.global_position.distance_to(_act.entry_point.global_position))
	_tap("journal")
	await _frames(3)
	_check("Записей паломника нет: J молчит", not chapters.has_journal and not journal.is_open and not _player.is_reading)
	# До подбора: киот под прицелом и карточка «О СУДЬЕ»
	await _stand(Vector3(-9.6, 14.2, -26.9), Vector3(-11.6, 15.5, -27.6))
	await _read_clue("Clue_Lectern_N3", Vector3(-6.9, 14.2, -41.0), Vector3(-5.7, 15.2, -41.0))
	await _stand(Vector3(-1.2, 2.6, -26.3), pickup.global_position + Vector3.UP * 0.05)
	_check("Записи паломника: «E — взять записи паломника»", _prompt() == "E — взять записи паломника", _prompt())
	_hud.clear()
	_tap("interact")
	await _wait(0.6)
	_check("Подбор: плашка с иконкой", _hud.item_notice.visible and tr(_hud.item_label.text) == "Записи паломника [J]" and _hud.item_icon.texture.resource_path.ends_with("journal.svg") and is_equal_approx(_hud.item_notice_duration, 3.5), tr(_hud.item_label.text))
	_check("Подбор: улики, прочитанные раньше, зажигают индикатор", _hud.new_clue_indicator.is_visible_in_tree())
	_check("Подбор: мысль", _hud.line_panel.visible and tr(_hud.line_label.text).contains("Записи паломника и обломок угля. В темноте память подводит быстрее ног."), tr(_hud.line_label.text))
	_check("Подбор: книжки на скамье больше нет, флаг стоит", chapters.has_journal and not pickup.get_node("Model").visible and pickup.get_interact_prompt() == "")
	var expected: Array[Array] = [["КИОТ НА ГАЛЕРЕЕ", "Знак «Затмение»"]]
	expected.append(_clue_text("Clue_Lectern_N3", "О СУДЬЕ"))
	_check("Записи: прочитанное до подбора вписано", _journal_entries(journal) == expected, str(_journal_entries(journal)))
	await _read_clue("RoseTablet", Vector3(1.35, 14.2, -16.4), Vector3(1.35, 15.3, -15.2))
	await _read_clue("Clue_Relief_S5", Vector3(9.8, 14.2, -59.6), Vector3(11.7, 15.5, -59.6))
	await _read_clue("Clue_Crawling_N5", Vector3(-9.6, 14.2, -59.2), Vector3(-11.7, 15.3, -59.6))
	await _read_clue("Clue_Lectern_N3", Vector3(-6.9, 14.2, -41.0), Vector3(-5.7, 15.2, -41.0))
	await _read_clue("RoseTablet", Vector3(1.35, 14.2, -16.4), Vector3(1.35, 15.3, -15.2))
	expected.append(_clue_text("RoseTablet", "ТАБЛИЧКА У ОКНА-РОЗЫ"))
	expected.append(_clue_text("Clue_Relief_S5", "О СВИДЕТЕЛЕ"))
	expected.append(_clue_text("Clue_Crawling_N5", "О СТРАЖЕ"))
	_check("Записи Акта II: пять улик в порядке нахождения, дословно, без дублей", _journal_entries(journal) == expected, "%d" % _journal_entries(journal).size())
	_tap("journal")
	await _wait(0.4)
	_check("J открывает: записи на странице, строки «Листы пусты.» нет", journal.is_open and journal.visible and _player.is_reading and not journal.get_node("%EmptyLabel").visible and not paused)
	_check("Индикатор погас вместе с открытием", not _hud.new_clue_indicator.visible)
	journal.get_node("%Notes").text = "Шаг, глаз, ладонь"
	_tap("journal")
	await _frames(3)
	_bellringer.player_caught.emit()
	await _run_until(func() -> bool: return _hud._is_caught_input_ready, 20.0)
	_shell._on_retry_requested()
	await _wait(0.5)
	_check("После гибели записи, заметки и книжка на месте", _shell.state == 1 and chapters.has_journal and _journal_entries(journal) == expected and journal.get_node("%Notes").text == "Шаг, глаз, ладонь" and not pickup.get_node("Model").visible)


func _read_clue(clue: String, point: Vector3, target: Vector3) -> void:
	await _stand(point, target)
	_tap("interact")
	await _wait(0.6)
	await _key(KEY_ESCAPE)
	await _wait(0.5)


func _clue_text(clue: String, title: String) -> Array:
	return [title, tr(_act.get_node("SecondFloorPoints/" + clue).card.caption)]


## Что написано на левой странице: заголовок и текст каждой записи сверху вниз.
func _journal_entries(journal: CanvasLayer) -> Array[Array]:
	var entries: Array[Array] = []
	for entry: Node in journal.get_node("%Entries").get_children():
		entries.append([tr(entry.get_node("Title").text), tr(entry.get_node("Text").text)])
	return entries


func _solve_rose() -> void:
	for i: int in 3:
		while _rose.wheels[i].current_sign != ANSWER[i]:
			_rose.wheels[i].interact()
			await _wait(0.4)


func _visible_beams() -> int:
	return _rose.beams.filter(func(beam: MeshInstance3D) -> bool: return beam.visible).size()


## Номера плит, которые сейчас светятся.
func _glowing_slabs() -> Array[int]:
	var numbers: Array[int] = []
	for i: int in _rose.slabs.size():
		for mesh: MeshInstance3D in _rose.slabs[i].find_children("*", "MeshInstance3D", true, false):
			var glow: Variant = mesh.get_instance_shader_parameter(&"glow")
			if glow != null and glow > 0.0:
				numbers.append(i + 1)
				break
	return numbers


func _stand_at_lock() -> void:
	await _stand(_gates.global_position + Vector3(0.5, 0.05, 2.0), _gates.get_node("RightDoorPivot/RightDoorBody/CodeLock").global_position)


func _open_lock() -> void:
	await _stand_at_lock()
	_tap("interact")
	await _wait(0.3)


## Набирает код с плит клавишами, как игрок.
func _enter_code() -> void:
	await _open_lock()
	_check("Засов: окно открылось", _lock.is_open)
	for dial: int in 3:
		# Окно помнит, какой диск крутили последним
		for step: int in 3:
			if _lock._selected == dial:
				break
			await _key(KEY_D)
		for turn: int in 6:
			if _lock.get_code()[dial] == _rose.target_slabs[dial]:
				break
			await _key(KEY_W)
			await _wait(0.25)
	await _key(KEY_E)


## Имена картинок, которые игрок видит в середине дисков.
func _dial_signs() -> Array[String]:
	var names: Array[String] = []
	for dial: String in ["%Dial1", "%Dial2", "%Dial3"]:
		names.append((_lock.get_node(dial).get_node("%Current") as TextureRect).texture.resource_path.get_file().get_basename())
	return names


## Стик наклоняют и отпускают плавно: событий много, наклон один.
func _tilt_stick(axis: JoyAxis, side: float) -> void:
	for amount: float in [0.3, 0.55, 0.7, 0.85, 1.0, 0.95, 0.8, 0.6, 0.3, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = amount * side
		Input.parse_input_event(event)
		await _frames(1)


func _break_seals(count: int) -> void:
	for index: int in count:
		_act.get_node("Interactables/" + ["IronSealLeft", "IronSealRight", "IronSealAltar"][index]).interact()
	_bellringer.set_physics_process(false)
	await _wait(1.6)


func _word_count(text: String) -> int:
	return text.replace("—", " ").split(" ", false).size()


## В картинке есть и чёрное, и белое, а не одна заливка.
func _is_drawn(image: Image) -> bool:
	var small := image.duplicate() as Image
	small.resize(32, 42)
	var white := 0
	for x: int in 32:
		for y: int in 42:
			white += int(small.get_pixel(x, y).r > 0.5)
	return white > 130 and white < 1210


func _prompt() -> String:
	return tr(_hud.prompt_label.text) if _hud.prompt_panel.is_visible_in_tree() else ""


func _stand(point: Vector3, target: Vector3) -> void:
	_player.global_position = point
	_player.velocity = Vector3.ZERO
	await _frames(20)
	_look_at(target)
	await _frames(4)


func _look_at(target: Vector3) -> void:
	var to: Vector3 = target - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_player.head.rotation.x = _player._pitch


func _tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func _click(control: Control) -> void:
	var spot := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = spot
	motion.global_position = spot
	root.push_input(motion, true)
	await _frames(2)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = spot
		event.global_position = spot
		root.push_input(event, true)
		await _frames(2)


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _run_until(done: Callable, limit: float) -> void:
	var time := 0.0
	while time < limit and not done.call():
		await physics_frame
		time += FRAME


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
