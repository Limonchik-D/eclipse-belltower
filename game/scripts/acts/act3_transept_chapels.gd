extends ActLevel
## Акт III: Средокрестие, Трансепт, Хоры, Деамбулаторий и пять капелл. Рычаги капелл отпирают портал в Башню.

## Пауза перед вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
@export_group("Хроника последней службы")
@export var chronicle_flash: Texture2D
## Пауза между кадром-вспышкой и мыслью.
@export var chronicle_thought_delay: float = 0.6
@export var chronicle_thought: String = "Они заперли небо своими руками. Ради покоя."
@export_group("Чтение")
## Ближе этого Звонарь обрывает чтение, если видит игрока. Погоня обрывает его на любом расстоянии.
@export var panel_threat_distance: float = 6.0
## А ближе этого — даже из-за преграды.
@export var panel_touch_distance: float = 3.0
@export_group("Венец Капелл")
## Пюпитры с эпитафиями пяти капелл.
@export var epitaphs: Array[Engraving] = []
## Игрок взялся за рычаг, не прочитав табличку у портала или ни одной эпитафии.
@export var early_lever_thought: String = "Противовесы связаны с северным засовом. Сначала нужно понять порядок."
@export var series_failed_thought: String = "Цепи сорвались обратно. Не те имена — или не тот порядок."
@export var solved_thought: String = "Засов на севере отошёл. Путь в колокольню открыт."
@export_group("Звонарь после развязки ветки Б")
## Послушник погиб в темноте перехода: Звонарь ещё идёт из нефа, столько секунд его нет.
@export var act3_post_abandon_delay_sec: float = 20.0
## За сколько секунд до выхода звучат два удара его колокольчика.
@export var emerge_chimes_sec: Vector2 = Vector2(3.0, 1.4)
## Ближе этого к игроку он не появляется.
@export var emerge_min_distance: float = 8.0
## Откуда он выходит: за плечами арок капелл, с кольца их не видно.
@export var emerge_points: Array[Marker3D] = []

## Сколько ещё ждать Звонаря. Меньше нуля — он уже в обходе.
var _emerge_left: float = -1.0
var _emerge_point: Marker3D
var _emerge_chimes: int = 0
var _is_chronicle_read: bool = false
var _reveal_tween: Tween
## Открытая карточка: хроника, эпитафия или табличка.
var _open_card: EngravingCard
var _is_plaque_read: bool = false
var _is_epitaph_read: bool = false
var _is_early_thought_shown: bool = false
var _is_failure_thought_shown: bool = false
var _is_solved_thought_lost: bool = false
## Створки башни поддались: за порогом Звонарь игрока не достанет.
var _is_leaving: bool = false

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _arrival_door: StairDoor = $Interactables/ArrivalDoor
@onready var _tower_door: TowerDoor = $Interactables/TowerDoor
@onready var _tower_plaque: Engraving = $Interactables/TowerPlaque
@onready var _puzzle: ChapelPuzzle = $ChapelPuzzle
@onready var _epitaph: Inscription = $Cathedral/Choir/StatuePlinth/Epitaph
@onready var _chronicle: Engraving = $Interactables/Chronicle
@onready var _panic_flash: PanicFlashOverlay = $PanicFlashOverlay


func _ready() -> void:
	super()
	_bellringer.player_caught.connect(_on_player_caught)
	_chronicle.reading_changed.connect(_on_chronicle_reading_changed)
	for engraving: Engraving in _get_engravings():
		engraving.reading_changed.connect(_on_reading_changed.bind(engraving))
		engraving.reading_changed.connect(_record_engraving.bind(engraving))
	_puzzle.lever_gripped.connect(_on_lever_gripped)
	_puzzle.lever_pulled.connect(_on_lever_pulled)
	_puzzle.series_failed.connect(_on_series_failed)
	_puzzle.solved.connect(_on_chapels_solved)
	_tower_door.opening.connect(_on_tower_opening)


func _physics_process(delta: float) -> void:
	if _emerge_left >= 0.0:
		_update_emergence(delta)
	if _open_card != null and _is_threatened():
		_open_card.close()


func start() -> void:
	_arrival_door.close()
	_tower_door.touched.connect(hud.show_thought)
	_epitaph.touched.connect(hud.show_thought)
	_epitaph.touched.connect(func(line: String) -> void: clue_read.emit(_epitaph.journal_title, line))
	player.lantern_toggled.connect(_on_lantern_toggled)
	_on_lantern_toggled(player.lantern_open)
	_bellringer.set_player(player)
	if ChapterManager.is_novice_just_lost:
		_emerge_left = act3_post_abandon_delay_sec
	else:
		_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	_puzzle.noise_made.connect(_bellringer.perception.hear_noise)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


## Снятый засов и прочитанное остаются, незаконченная тройка рычагов — нет.
func reset_to_checkpoint() -> void:
	_puzzle.reset_unfinished()
	_tower_door.reset_door()
	_emerge_left = -1.0
	_bellringer.set_active(true)
	if _is_solved_thought_lost:
		_is_solved_thought_lost = false
		hud.show_thought(solved_thought)


## Первая вспышка только показывает зал. Со следующей молния выдаёт игрока Звонарю.
func _strike_entrance_flash() -> void:
	lightning.flashed.connect(_on_entrance_flashed, CONNECT_ONE_SHOT)
	lightning.strike()


func _on_entrance_flashed() -> void:
	lightning.flashed.connect(_bellringer.perception.on_lightning_flash)
	var tween := create_tween()
	tween.tween_interval(act_title_delay)
	tween.tween_callback(show_act_title)


## Два удара колокольчика из выбранной точки, потом выход. Некуда выйти незаметно или игрок читает — отсчёт стоит.
func _update_emergence(delta: float) -> void:
	_emerge_left -= delta
	if _emerge_chimes == 0 and _emerge_left <= emerge_chimes_sec.x:
		_emerge_point = _find_emerge_point()
		if _emerge_point == null or _is_busy_reading():
			_emerge_left = emerge_chimes_sec.x
			return
		_chime_from_emerge_point()
	elif _emerge_chimes == 1 and _emerge_left <= emerge_chimes_sec.y:
		_chime_from_emerge_point()
	elif _emerge_left <= 0.0:
		_emerge_chimes = 0
		# Игрок успел подойти: Звонарь выйдет в другом месте или позже
		if not _is_hidden_from_player(_emerge_point.global_position) or _is_busy_reading():
			_emerge_left = emerge_chimes_sec.x
			return
		_emerge_left = -1.0
		_bellringer.emerge_at(_emerge_point.global_transform)


func _chime_from_emerge_point() -> void:
	_emerge_chimes += 1
	_bellringer.chime_from_afar(_emerge_point.global_position)


## Дальняя от игрока точка, которую он не видит.
func _find_emerge_point() -> Marker3D:
	var best: Marker3D = null
	for point: Marker3D in emerge_points:
		if not _is_hidden_from_player(point.global_position):
			continue
		if best == null or player.global_position.distance_to(point.global_position) > player.global_position.distance_to(best.global_position):
			best = point
	return best


func _is_hidden_from_player(point: Vector3) -> bool:
	return player.global_position.distance_to(point) >= emerge_min_distance and not _bellringer.is_place_visible_from(point, player.camera.global_position)


func _is_busy_reading() -> bool:
	return _open_card != null or _is_revealing()


func _is_revealing() -> bool:
	return _reveal_tween != null and _reveal_tween.is_valid()


func _get_engravings() -> Array[Engraving]:
	var engravings: Array[Engraving] = [_chronicle, _tower_plaque]
	engravings.append_array(epitaphs)
	return engravings


## Пока игрок читает, он стоит на месте. Карточку закрыл Звонарь — не прочитано.
func _on_reading_changed(is_reading: bool, engraving: Engraving) -> void:
	_open_card = engraving.card if is_reading else null
	player.set_reading(is_reading)
	if is_reading or _is_threatened():
		return
	if engraving == _tower_plaque:
		_is_plaque_read = true
	elif engraving in epitaphs:
		_is_epitaph_read = true


func _on_lantern_toggled(is_open: bool) -> void:
	for engraving: Engraving in _get_engravings():
		engraving.is_lit = is_open


## Закрыл сам — вспышка и мысль. Книгу закрыл Звонарь — всё повторится при новом чтении.
func _on_chronicle_reading_changed(is_reading: bool) -> void:
	if is_reading:
		# Книгу открыли снова, не дождавшись мысли: под карточкой её не видно, она прозвучит в следующий раз
		_cancel_reveal()
		return
	if _is_chronicle_read or _is_threatened():
		return
	_panic_flash.flash(chronicle_flash)
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(_panic_flash.duration + chronicle_thought_delay)
	_reveal_tween.tween_callback(func() -> void:
		_is_chronicle_read = true
		hud.show_thought(chronicle_thought)
	)


## Южный боковой проход рядом, но за глухой преградой: там Звонарь чтению не мешает.
func _is_threatened() -> bool:
	return is_journal_threatened()


func is_journal_threatened(margin: float = 0.0) -> bool:
	return _bellringer.is_disturbing(panel_threat_distance + margin, panel_touch_distance + margin)


func _cancel_reveal() -> void:
	if _is_revealing():
		_reveal_tween.kill()
	_panic_flash.cancel()


func _on_lever_gripped() -> void:
	if _is_early_thought_shown or (_is_plaque_read and _is_epitaph_read):
		return
	_is_early_thought_shown = true
	hud.show_thought(early_lever_thought)


## О третьем рычаге счётчик молчит: ответ даёт сам механизм.
func _on_lever_pulled(count: int) -> void:
	var total := _puzzle.correct_order.size()
	if count == total:
		hud.hide_counter()
		return
	hud.show_lever_counter(count, total)
	_tower_door.show_progress(count)


func _on_series_failed() -> void:
	_tower_door.drop_bolt()
	if not _is_failure_thought_shown:
		_is_failure_thought_shown = true
		hud.show_thought(series_failed_thought)


func _on_chapels_solved() -> void:
	_tower_door.release_bolt()
	ChapterManager.preload_act(Acts.Id.BELLTOWER)
	hud.show_thought(solved_thought)


## Створки поддались: за порогом Акт IV.
func _on_tower_opening() -> void:
	_is_leaving = true
	if not ChapterManager.act_change_failed.is_connected(_on_act_change_failed):
		ChapterManager.act_change_failed.connect(_on_act_change_failed)
	var tween := create_tween()
	tween.tween_interval(door_fade_delay)
	tween.tween_callback(ChapterManager.change_act.bind(Acts.Id.BELLTOWER))


## Башня не загрузилась: створки захлопнулись, игрок остался в соборе.
func _on_act_change_failed(_act: Acts.Id) -> void:
	_is_leaving = false
	_tower_door.close()


func finish_in_darkness() -> void:
	super()
	_bellringer.set_active(false)
	# Игрок успел открыть табличку у портала: в Акте IV она осталась бы на экране
	if _open_card != null:
		_open_card.close()


func _on_player_caught() -> void:
	if _is_leaving:
		return
	_cancel_reveal()
	# Цепи не срываются поверх сцены смерти, а весть о снятом засове дождётся возрождения
	_puzzle.reset_unfinished()
	_is_solved_thought_lost = _puzzle.chapels_solved and (not _tower_door.is_unlocked or hud.is_line_shown())
	if _open_card != null:
		_open_card.close()
	player_caught.emit(_bellringer)
