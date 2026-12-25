extends ActLevel
## Акт III: Средокрестие, Трансепт, Хоры, Деамбулаторий и пять капелл. Портал в Башню пока заперт.

## Пауза перед вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 0.9
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _arrival_door: StairDoor = $Interactables/ArrivalDoor
@onready var _tower_door: Inscription = $Interactables/TowerDoor


func _ready() -> void:
	super()
	_bellringer.player_caught.connect(func() -> void: player_caught.emit(_bellringer))


func start() -> void:
	_arrival_door.close()
	_tower_door.touched.connect(hud.show_thought)
	_bellringer.set_player(player)
	_bellringer.set_active(true)
	player.noise_made.connect(_bellringer.perception.hear_noise)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


func reset_to_checkpoint() -> void:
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
