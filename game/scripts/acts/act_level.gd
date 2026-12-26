class_name ActLevel
extends Node3D
## Основа сцены акта. Внутри акта только уровень: игрок, HUD и постобработка живут в Game.tscn.
## Если запустить сцену акта отдельно (F6), она сама поднимет оболочку и начнёт игру с этого акта.

signal player_caught(killer: FacelessBellringer)
## Игрок прочитал улику: она попадает в «Записи паломника». Прочитанное до подбора тоже не пропадает.
signal clue_read(title: String, text: String)

@export var act: Acts.Id = Acts.Id.NONE
## Титр акта. Когда его показать, решает сам акт.
@export var act_title: String = ""
## Куда игрок попадает при входе в акт.
@export var entry_point: Marker3D
## Где игрок возрождается после смерти.
@export var checkpoint_point: Marker3D
@export_group("Записи паломника")
## Книжка, которую можно взять в этом акте. Если записи паломника уже у игрока, она исчезает.
@export var journal_pickup: PickupItem
@export var journal_thought: String = "Записи паломника и обломок угля. В темноте память подводит быстрее ног."
@export_group("Звук")
## Фоновая петля акта: имя узла в AudioManager.tscn.
@export var ambience: StringName = &"CryptAmbience"
@export_range(0.1, 1.0) var footstep_reverb_room_size: float = 0.62
@export_range(0.0, 0.85) var footstep_reverb_wet: float = 0.34
@export_group("Дверь в следующий акт")
## Сколько секунд видно, как расходятся створки, прежде чем экран начнёт темнеть.
@export var door_fade_delay: float = 0.6
## Если загрузка затянулась, в темноте скрипит дверь: раз в столько секунд.
@export var long_load_creak_interval: float = 5.0
@export var long_load_creak_boost_db: float = -8.0
## Петля следующего акта. Начинает звучать, как только дверь приоткрылась.
@export var next_ambience: StringName = &"NaveWind"

var player: PlayerController
var hud: GameHud
var lightning: LightningController
## Идёт вступительная сцена: управление игроку вернёт сам акт.
var is_intro_playing: bool = false

var _exit_door: StairDoor
var _door_tween: Tween
var _creak_tween: Tween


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
	if journal_pickup == null:
		return
	if ChapterManager.has_journal:
		journal_pickup.queue_free()
	else:
		journal_pickup.taken.connect(_on_journal_taken)


## Игрок получил управление. Акты дополняют этот метод своей логикой.
func start() -> void:
	show_act_title()


func show_act_title() -> void:
	hud.show_act_title(act_title)


## Экран чёрный, следующий акт уже загружен. Акт может доиграть свою историю звуком: ChapterManager дождётся конца.
func finish_in_darkness() -> void:
	if _creak_tween != null:
		_creak_tween.kill()


## Игрок открыл дверь в следующий акт. Если тот не загрузится, дверь захлопнется перед ним.
func _leave_through(door: StairDoor, next_act: Acts.Id) -> void:
	_exit_door = door
	if not ChapterManager.act_change_failed.is_connected(_on_act_change_failed):
		ChapterManager.act_change_failed.connect(_on_act_change_failed)
	AudioManager.play_ambience(next_ambience)
	_door_tween = create_tween()
	_door_tween.tween_interval(door_fade_delay)
	_door_tween.tween_callback(ChapterManager.change_act.bind(next_act))
	_creak_tween = create_tween().set_loops()
	_creak_tween.tween_interval(long_load_creak_interval)
	_creak_tween.tween_callback(AudioManager.play.bind(&"StairDoorOpen", long_load_creak_boost_db))


func _on_act_change_failed(_act: Acts.Id) -> void:
	_creak_tween.kill()
	_exit_door.close()
	AudioManager.play_ambience(ambience)


## Звонарь не даёт читать записи паломника. margin — запас, м: открыть книжку можно чуть дальше, чем она захлопнется.
func is_journal_threatened(_margin: float = 0.0) -> bool:
	return false


## Запись появляется, как только карточка открылась: Звонарь может оборвать чтение, но не память.
func _record_engraving(is_reading: bool, engraving: Engraving) -> void:
	if is_reading:
		clue_read.emit(engraving.journal_title if engraving.card.title.is_empty() else engraving.card.title, engraving.card.caption)


func _on_journal_taken() -> void:
	ChapterManager.has_journal = true
	hud.show_item(journal_pickup.item_name, journal_pickup.icon)
	hud.show_thought(journal_thought)


## Возврат акта в состояние контрольной точки после смерти игрока.
func reset_to_checkpoint() -> void:
	pass
