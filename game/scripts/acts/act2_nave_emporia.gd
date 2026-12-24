extends ActLevel
## Акт II: неф, три железные печати, Врата Средокрестия и Звонарь.

const TOTAL_SEALS: int = 3

## Пауза перед вспышкой при входе в неф: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
## Как далеко слышен срыв печати. Больше диагонали нефа: Звонарь слышит его отовсюду.
@export var seal_noise_radius: float = 60.0

var _seals_broken: int = 0
var _unlock_tween: Tween

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _bell: SwingingBell = $CathedralNave/EclipseBell
@onready var _stair_door: StairDoor = $CathedralNave/StairDoor
@onready var _crossing_gates: CrossingGates = $Interactables/CrossingGates
@onready var _siege: TriforiumSiege = $TriforiumSiege
@onready var _novice: NoviceNiche = $NoviceNiche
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
	_bellringer.player_caught.connect(_on_player_caught)


func start() -> void:
	_stair_door.close()
	_bellringer.set_player(player)
	_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	for seal: IronSeal in _seals:
		seal.noise_made.connect(_bellringer.perception.hear_noise)
	for source: Node in [_novice, _novice.lock]:
		source.connect(&"noise_made", _bellringer.perception.hear_noise)
	_siege.begin(player, _bellringer)
	_novice.begin(player, hud, _bellringer)
	player.look_target_changed.connect(_on_look_target_changed)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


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

	if _seals_broken >= TOTAL_SEALS:
		_kill_unlock_tween()
		_unlock_tween = create_tween()
		_unlock_tween.tween_interval(1.15)
		_unlock_tween.tween_callback(_crossing_gates.unlock_and_open)


func _on_player_caught() -> void:
	_kill_unlock_tween()
	player_caught.emit(_bellringer)


func _on_crossing_gates_opening() -> void:
	player.add_camera_shake(0.75)
	lightning.strike()


func _kill_unlock_tween() -> void:
	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
