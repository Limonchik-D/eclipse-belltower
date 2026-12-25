extends ActLevel
## Акт II: неф, три железные печати, «Свет Окна-Розы», кодовый засов Врат Средокрестия и Звонарь.

const TOTAL_SEALS: int = 3

## Пауза перед вспышкой при входе в неф: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
## Как далеко слышен срыв печати. Больше диагонали нефа: Звонарь слышит его отовсюду.
@export var seal_noise_radius: float = 60.0
@export_group("Врата Средокрестия")
## Пауза между последним препятствием и движением створок.
@export var gates_open_delay: float = 1.15
@export var thought_after_projection: String = "Три знака на плитах. Засов на вратах ждёт именно их."
## Печати сорваны, код ещё не набран.
@export var thought_bolt_holds: String = "Цепи упали. Засов ещё держит."
## Код набран, печати ещё целы.
@export var thought_chains_hold: String = "Засов отошёл. Остались цепи."
@export_group("Осмотр")
## Ближе этого Звонарь обрывает осмотр записки или засова. Погоня обрывает его на любом расстоянии.
@export var panel_threat_distance: float = 6.0

var _seals_broken: int = 0
var _unlock_tween: Tween
## Открытая карточка или окно засова. Мир за ними не стоит, поэтому закрыть их может и Звонарь.
var _open_panel: CanvasLayer

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _bell: SwingingBell = $CathedralNave/EclipseBell
@onready var _stair_door: StairDoor = $CathedralNave/StairDoor
@onready var _crossing_gates: CrossingGates = $Interactables/CrossingGates
@onready var _siege: TriforiumSiege = $TriforiumSiege
@onready var _novice: NoviceNiche = $NoviceNiche
@onready var _rose: RosePuzzle = $RosePuzzle
@onready var _engravings: Array[Engraving] = [
	$SecondFloorPoints/RoseTablet,
	$SecondFloorPoints/Clue_Lectern_N3,
	$SecondFloorPoints/Clue_Crawling_N5,
	$SecondFloorPoints/Clue_Relief_S5,
]
@onready var _seals: Array[IronSeal] = [
	$Interactables/IronSealLeft,
	$Interactables/IronSealRight,
	$Interactables/IronSealAltar,
]


func _ready() -> void:
	super()
	for seal: IronSeal in _seals:
		seal.seal_broken.connect(_on_seal_broken)
	_crossing_gates.gates_opening.connect(_on_crossing_gates_opening)
	_crossing_gates.gates_opening.connect(_novice.abandonment.on_gates_opening)
	_crossing_gates.code = _rose.target_slabs
	_crossing_gates.bolt_drawn.connect(_on_bolt_drawn)
	_crossing_gates.drawn_bolt_inspected.connect(_on_drawn_bolt_inspected)
	_crossing_gates.reading_changed.connect(_on_reading_changed.bind(_crossing_gates.code_lock))
	for engraving: Engraving in _engravings:
		engraving.reading_changed.connect(_on_reading_changed.bind(engraving.card))
	_rose.first_projection_finished.connect(_on_first_projection_finished)
	_bellringer.player_caught.connect(_on_player_caught)


func _physics_process(_delta: float) -> void:
	if _open_panel != null and _is_threatened():
		_open_panel.call(&"close")


func start() -> void:
	_stair_door.close()
	_bellringer.set_player(player)
	_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	for seal: IronSeal in _seals:
		seal.noise_made.connect(_bellringer.perception.hear_noise)
	for source: Node in [_novice, _novice.lock, _rose, _crossing_gates]:
		source.connect(&"noise_made", _bellringer.perception.hear_noise)
	_rose.begin(lightning)
	_siege.begin(player, _bellringer)
	_novice.begin(player, hud, _bellringer)
	player.look_target_changed.connect(_on_look_target_changed)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


## Печати, осада и Послушник начинаются заново. Решённая Роза и отодвинутый засов остаются: ответ игрок уже знает.
func reset_to_checkpoint() -> void:
	_kill_unlock_tween()
	_seals_broken = 0
	for seal: IronSeal in _seals:
		seal.reset_seal()
	_crossing_gates.reset_gates()
	_siege.reset()
	_novice.reset_to_checkpoint()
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


## У Врат Средокрестия игрок видит, сколько цепей ещё держится.
func _on_look_target_changed(target: Node) -> void:
	if target == _crossing_gates and not _crossing_gates.is_open:
		hud.show_seal_counter(_seals_broken, TOTAL_SEALS)


func _on_seal_broken(_seal_index: int) -> void:
	_seals_broken = mini(_seals_broken + 1, TOTAL_SEALS)
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)
	player.add_camera_shake(0.52)
	_bellringer.perception.hear_noise(player.global_position, seal_noise_radius)
	_crossing_gates.release_chain(_seals_broken)

	# Колокол под сводом раскачивается: звук FuneralBell дадут удары языка о юбку
	_bell.ring()

	if _seals_broken < TOTAL_SEALS:
		return
	if _crossing_gates.is_bolt_drawn:
		_open_gates()
	else:
		hud.show_thought(thought_bolt_holds)


func _on_bolt_drawn() -> void:
	if _seals_broken >= TOTAL_SEALS:
		_open_gates()
	else:
		_on_drawn_bolt_inspected()


func _on_drawn_bolt_inspected() -> void:
	# Врата уже вот-вот откроются
	if _seals_broken >= TOTAL_SEALS:
		return
	hud.show_thought(thought_chains_hold)
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)


## Печати сорваны и код верный: порядок не важен.
func _open_gates() -> void:
	_kill_unlock_tween()
	_unlock_tween = create_tween()
	_unlock_tween.tween_interval(gates_open_delay)
	_unlock_tween.tween_callback(_crossing_gates.unlock_and_open)


func _on_first_projection_finished() -> void:
	# Игрока поймали во время проекции: мысль придёт со следующей
	if not player.controls_enabled:
		_rose.has_projected = false
		return
	hud.show_thought(thought_after_projection)


## Пока игрок рассматривает записку или засов, он стоит на месте.
func _on_reading_changed(is_reading: bool, panel: CanvasLayer) -> void:
	_open_panel = panel if is_reading else null
	player.set_reading(is_reading)


func _is_threatened() -> bool:
	return _bellringer.ai_state == FacelessBellringer.AIState.CHASE or _bellringer.global_position.distance_to(player.global_position) < panel_threat_distance


func _on_player_caught() -> void:
	_kill_unlock_tween()
	if _open_panel != null:
		_open_panel.call(&"close")
	player_caught.emit(_bellringer)


func _on_crossing_gates_opening() -> void:
	player.add_camera_shake(0.75)
	lightning.strike()


func _kill_unlock_tween() -> void:
	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
