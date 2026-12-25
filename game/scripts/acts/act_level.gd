class_name ActLevel
extends Node3D
## Основа сцены акта. Внутри акта только уровень: игрок, HUD и постобработка живут в Game.tscn.
## Если запустить сцену акта отдельно (F6), она сама поднимет оболочку и начнёт игру с этого акта.

signal player_caught(killer: FacelessBellringer)

@export var act: Acts.Id = Acts.Id.NONE
## Титр акта. Когда его показать, решает сам акт.
@export var act_title: String = ""
## Куда игрок попадает при входе в акт.
@export var entry_point: Marker3D
## Где игрок возрождается после смерти.
@export var checkpoint_point: Marker3D
@export_group("Звук")
## Фоновая петля акта: имя узла в AudioManager.tscn.
@export var ambience: StringName = &"CryptAmbience"
@export_range(0.1, 1.0) var footstep_reverb_room_size: float = 0.62
@export_range(0.0, 0.85) var footstep_reverb_wet: float = 0.34

var player: PlayerController
var hud: GameHud
var lightning: LightningController
## Идёт вступительная сцена: управление игроку вернёт сам акт.
var is_intro_playing: bool = false


func _ready() -> void:
	if get_parent() == get_tree().root:
		ChapterManager.launch_standalone.call_deferred(act)


## Вызывает оболочка сразу после добавления акта в дерево.
func setup(p_player: PlayerController, p_hud: GameHud, p_lightning: LightningController) -> void:
	player = p_player
	hud = p_hud
	lightning = p_lightning
	AudioManager.set_footstep_reverb(footstep_reverb_room_size, footstep_reverb_wet)
	AudioManager.play_ambience(ambience)
	for receiver: Node in get_tree().get_nodes_in_group(&"lightning_receiver"):
		if is_ancestor_of(receiver):
			lightning.intensity_changed.connect(Callable(receiver, &"set_lightning_intensity"))


## Игрок получил управление. Акты дополняют этот метод своей логикой.
func start() -> void:
	show_act_title()


func show_act_title() -> void:
	hud.show_act_title(act_title)


## Возврат акта в состояние контрольной точки после смерти игрока.
func reset_to_checkpoint() -> void:
	pass
