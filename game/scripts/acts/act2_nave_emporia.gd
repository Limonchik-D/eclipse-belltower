extends ActLevel
## Акт II: неф, три железные печати, врата Колокольни и Звонарь.

const TOTAL_SEALS: int = 3

## Пауза перед вспышкой при входе в неф: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Как далеко слышен срыв печати. Больше диагонали нефа: Звонарь слышит его отовсюду.
@export var seal_noise_radius: float = 60.0

var _seals_broken: int = 0
var _unlock_tween: Tween
var _rng := RandomNumberGenerator.new()

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _belltower_door: Node3D = $Interactables/BelltowerDoor
@onready var _bell_player: AudioStreamPlayer = $Audio/FuneralBellPlayer
@onready var _seals: Array[StaticBody3D] = [
	$Interactables/IronSealLeft,
	$Interactables/IronSealRight,
	$Interactables/IronSealAltar,
]


func _ready() -> void:
	super()
	_rng.randomize()
	for seal: StaticBody3D in _seals:
		seal.connect(&"seal_broken", _on_seal_broken)
	_belltower_door.connect(&"door_opening", _on_belltower_door_opening)
	_belltower_door.connect(&"door_opened", _on_belltower_door_opened)
	_bellringer.player_caught.connect(_on_player_caught)


func start() -> void:
	super()
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)
	_bellringer.set_player(player)
	_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


func reset_to_checkpoint() -> void:
	_kill_unlock_tween()
	_seals_broken = 0
	for seal: StaticBody3D in _seals:
		seal.call(&"reset_seal")
	_belltower_door.call(&"reset_door")
	_bellringer.set_active(true)
	hud.show_seal_counter(_seals_broken, TOTAL_SEALS)
	hud.show_ephemeral_notice("Акт II начат заново — сорвите 3 железные печати, избегая Звонаря", 3.6)


## Первая вспышка только показывает зал. Со следующей молния выдаёт игрока Звонарю.
func _strike_entrance_flash() -> void:
	lightning.flashed.connect(_on_entrance_flashed, CONNECT_ONE_SHOT)
	lightning.strike()


func _on_entrance_flashed() -> void:
	lightning.flashed.connect(_bellringer.perception.on_lightning_flash)


func _on_seal_broken(_seal_index: int) -> void:
	_seals_broken = mini(_seals_broken + 1, TOTAL_SEALS)
	hud.update_seal_counter(_seals_broken, TOTAL_SEALS)
	player.add_camera_shake(0.52)
	_bellringer.perception.hear_noise(player.global_position, seal_noise_radius)
	_belltower_door.call(&"release_chain", _seals_broken)

	# Далёкий удар погребального колокола сразу после лязга цепи
	var bell_tween := create_tween()
	bell_tween.tween_interval(0.38)
	bell_tween.tween_callback(_play_distant_bell)

	if _seals_broken >= TOTAL_SEALS:
		_kill_unlock_tween()
		_unlock_tween = create_tween()
		_unlock_tween.tween_interval(1.15)
		_unlock_tween.tween_callback(Callable(_belltower_door, &"unlock_and_open"))
	else:
		var remaining := TOTAL_SEALS - _seals_broken
		var word := "печать" if remaining == 1 else "печати"
		hud.show_ephemeral_notice("Железная печать сорвана... Осталось: %d %s" % [remaining, word], 3.2)


func _on_player_caught() -> void:
	_kill_unlock_tween()
	player_caught.emit(_bellringer)


func _on_belltower_door_opening() -> void:
	player.add_camera_shake(0.75)
	lightning.strike()
	hud.show_ephemeral_notice("Все печати сорваны — массивные врата Колокольни открываются...", 4.2)


func _on_belltower_door_opened() -> void:
	hud.show_ephemeral_notice("Тёмный проход к Колокольне открыт", 3.6)


func _play_distant_bell() -> void:
	_bell_player.pitch_scale = _rng.randf_range(0.92, 1.02)
	_bell_player.volume_db = -2.5
	_bell_player.play()


func _kill_unlock_tween() -> void:
	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
