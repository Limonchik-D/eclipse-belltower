extends ActLevel
## Акт III: Средокрестие, Трансепт, Хоры, Деамбулаторий и пять капелл. Портал в Башню пока заперт.

## Пауза перед вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
@export_group("Хроника последней службы")
@export var chronicle_flash: Texture2D
## Пауза между кадром-вспышкой и мыслью.
@export var chronicle_thought_delay: float = 0.6
@export var chronicle_thought: String = "Они заперли небо своими руками. Ради покоя."
## Ближе этого Звонарь обрывает чтение, если видит игрока. Погоня обрывает его на любом расстоянии.
@export var panel_threat_distance: float = 6.0
## А ближе этого — даже из-за преграды.
@export var panel_touch_distance: float = 3.0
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

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _arrival_door: StairDoor = $Interactables/ArrivalDoor
@onready var _tower_door: Inscription = $Interactables/TowerDoor
@onready var _epitaph: Inscription = $Cathedral/Choir/StatuePlinth/Epitaph
@onready var _chronicle: Engraving = $Interactables/Chronicle
@onready var _panic_flash: PanicFlashOverlay = $PanicFlashOverlay


func _ready() -> void:
	super()
	_bellringer.player_caught.connect(_on_player_caught)
	_chronicle.reading_changed.connect(_on_reading_changed)


func _physics_process(delta: float) -> void:
	if _emerge_left >= 0.0:
		_update_emergence(delta)
	if _chronicle.card.is_open and _is_threatened():
		_chronicle.card.close()


func start() -> void:
	_arrival_door.close()
	for inscription: Inscription in [_tower_door, _epitaph]:
		inscription.touched.connect(hud.show_thought)
	_bellringer.set_player(player)
	if ChapterManager.is_novice_just_lost:
		_emerge_left = act3_post_abandon_delay_sec
	else:
		_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


func reset_to_checkpoint() -> void:
	_emerge_left = -1.0
	_bellringer.set_active(true)


## Первая вспышка только показывает зал. Со следующей молния выдаёт игрока Звонарю.
func _strike_entrance_flash() -> void:
	lightning.flashed.connect(_on_entrance_flashed, CONNECT_ONE_SHOT)
	lightning.strike()


func _on_entrance_flashed() -> void:
	lightning.flashed.connect(_bellringer.perception.on_lightning_flash)
	var tween := create_tween()
	tween.tween_interval(act_title_delay)
	tween.tween_callback(show_act_title)


## Два удара колокольчика из выбранной точки, потом выход. Некуда выйти незаметно или игрок занят хроникой — отсчёт стоит.
func _update_emergence(delta: float) -> void:
	_emerge_left -= delta
	if _emerge_chimes == 0 and _emerge_left <= emerge_chimes_sec.x:
		_emerge_point = _find_emerge_point()
		if _emerge_point == null or _is_busy_with_chronicle():
			_emerge_left = emerge_chimes_sec.x
			return
		_chime_from_emerge_point()
	elif _emerge_chimes == 1 and _emerge_left <= emerge_chimes_sec.y:
		_chime_from_emerge_point()
	elif _emerge_left <= 0.0:
		_emerge_chimes = 0
		# Игрок успел подойти: Звонарь выйдет в другом месте или позже
		if not _is_hidden_from_player(_emerge_point.global_position) or _is_busy_with_chronicle():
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


func _is_busy_with_chronicle() -> bool:
	return _chronicle.card.is_open or _is_revealing()


func _is_revealing() -> bool:
	return _reveal_tween != null and _reveal_tween.is_valid()


## Пока игрок читает, он стоит на месте. Закрыл сам — вспышка и мысль. Книгу закрыл Звонарь — всё повторится при новом чтении.
func _on_reading_changed(is_reading: bool) -> void:
	player.set_reading(is_reading)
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
	if _bellringer.ai_state == FacelessBellringer.AIState.INACTIVE:
		return false
	var distance := _bellringer.global_position.distance_to(player.global_position)
	return (
		_bellringer.ai_state == FacelessBellringer.AIState.CHASE
		or distance < panel_touch_distance
		or (distance < panel_threat_distance and _bellringer.perception.has_line_of_sight())
	)


func _cancel_reveal() -> void:
	if _is_revealing():
		_reveal_tween.kill()
	_panic_flash.cancel()


func _on_player_caught() -> void:
	_cancel_reveal()
	_chronicle.card.close()
	player_caught.emit(_bellringer)
