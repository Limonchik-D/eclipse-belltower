extends ActLevel
## Акт I: пробуждение, фонарь у костей, сорванная лебёдка, колумбарий с клином, Звонарь над решёткой, лестница и дверь в неф.

## Титр акта появляется, когда игрок поднял фонарь и отошёл от него на столько метров.
@export var title_distance: float = 4.0
@export_group("Мысли героя")
## Попытка взяться за лебёдку в темноте или прочесть надпись при закрытом фонаре.
@export var thought_no_lantern: String = "На ощупь не разобрать. Там, у костей, ещё тлеет."
@export var thought_lantern_closed: String = "В темноте не прочесть."
@export var thought_no_pin: String = "Храповик сорван — не хватает железного клина. Без него решётку не удержать."
## Пауза между срывом барабана и мыслью: лязг должен отзвучать.
@export var slip_thought_delay: float = 1.0
@export var thought_he_saw_light: String = "Он смотрел на огонь. Не на меня."
@export var thought_he_passed: String = "Прошёл надо мной. Будто здесь никого нет."
## Реплика героя на площадке перед дверью.
@export_multiline var landing_line: String = ""
@export_group("Предзнаменование")
## Через сколько секунд после последнего шага Звонаря возвращается гроза и сколько ещё молчит далёкий колокол.
@export var storm_return_delay: float = 4.0
@export var bell_silence_after_omen: float = 40.0
@export_group("Переход в неф")
## Сколько секунд видно, как расходятся створки, прежде чем экран начнёт темнеть.
@export var door_fade_delay: float = 0.6
## Если загрузка затянулась, в темноте скрипит дверь: раз в столько секунд.
@export var long_load_creak_interval: float = 5.0
@export var long_load_creak_boost_db: float = -8.0
## Петля нефа. Начинает звучать, как только дверь приоткрылась.
@export var next_ambience: StringName = &"NaveWind"

var _door_tween: Tween
var _creak_tween: Tween
var _is_title_pending: bool = false
## Пока идёт сцена, молния молчит. Гроза общая на всю игру, поэтому акт обязан её вернуть.
var _is_storm_held: bool = false

@onready var _awakening: Awakening = $Awakening
@onready var _floor_lantern: PickupItem = $Interactables/FloorLantern
@onready var _winch_pin: PickupItem = $Columbarium/WinchPin
@onready var _omen: GrateOmen = $Columbarium/GrateOmen
@onready var _inscriptions: Array[Inscription] = [$Interactables/CryptMemorial/Inscription, $Columbarium/Epitaph]
@onready var _far_bell: IntermittentSfx = $Atmosphere/FarBell
## Дальше этой точки, на лестнице, далёкий колокол не слышен.
@onready var _far_bell_limit: Marker3D = $Atmosphere/FarBellLimit
@onready var _winch_lever: WinchLever = $Interactables/WinchLever
@onready var _engraving: Engraving = $Interactables/CryptEngraving
@onready var _portcullis_gate: PortcullisGate = $Interactables/PortcullisGate
@onready var _stair_door: StairDoor = $NaveThreshold/StairDoor
@onready var _landing_area: Area3D = $NaveThreshold/LandingArea
@onready var _gate_dust: GPUParticles3D = $Atmosphere/GateDustParticles
@onready var _move_hint: TutorialHint = $Hints/MoveHint
@onready var _lantern_hint: TutorialHint = $Hints/LanternHint
@onready var _sprint_hint: TutorialHint = $Hints/SprintHint
@onready var _lantern_hint_area: Area3D = $Hints/LanternHintArea
@onready var _sprint_hint_area: Area3D = $Hints/SprintHintArea


func _ready() -> void:
	super()
	is_intro_playing = true
	set_process(false)
	_far_bell.set_process(false)
	_awakening.finished.connect(_on_awakened)
	_floor_lantern.taken.connect(_on_lantern_taken)
	_winch_pin.taken.connect(_on_pin_taken)
	_omen.finished.connect(_on_omen_finished)
	for inscription: Inscription in _inscriptions:
		inscription.touched.connect(_on_inscription_touched)
	_winch_lever.is_dark = true
	_winch_lever.touched_in_dark.connect(_think_of_lantern)
	_winch_lever.slipped.connect(_on_winch_slipped)
	_winch_lever.lever_pulled.connect(_portcullis_gate.open_gate)
	_portcullis_gate.gate_opening.connect(_on_gate_opening)
	_stair_door.opening.connect(_on_stair_door_opening)
	ChapterManager.act_change_failed.connect(_on_act_change_failed)


func _exit_tree() -> void:
	_hold_storm(false)


func start() -> void:
	_engraving.reading_changed.connect(player.set_reading)
	_lantern_hint_area.body_entered.connect(_show_lantern_hint.unbind(1))
	_sprint_hint_area.body_entered.connect(_sprint_hint.begin.bind(hud).unbind(1))
	_landing_area.body_entered.connect(hud.show_thought.bind(landing_line).unbind(1), CONNECT_ONE_SHOT)
	player.drop_lantern()
	player.lantern_toggled.connect(_on_lantern_toggled)
	_hold_storm(true)
	_awakening.play(player)


func _on_awakened() -> void:
	is_intro_playing = false
	player.set_controls_enabled(true)
	_hold_storm(false)
	_move_hint.begin(hud)
	set_process(true)


## Следит, не сделал ли игрок сам то, о чём говорят подсказки, и когда экран и тишина свободны.
func _process(_delta: float) -> void:
	_far_bell.set_process(_is_quiet())
	if not player.controls_enabled:
		return
	if _is_title_pending and not player.is_reading and not hud.is_line_shown() and player.global_position.distance_to(_floor_lantern.global_position) > title_distance:
		_is_title_pending = false
		show_act_title()
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO:
		_move_hint.finish()
	if player.is_sprinting:
		_sprint_hint.finish()


## Можно ли сейчас ударить далёкому колоколу.
func _is_quiet() -> bool:
	return not (player.is_reading or hud.is_line_shown() or _omen.is_running() or player.global_position.z < _far_bell_limit.global_position.z)


## Остановить или вернуть грозу.
func _hold_storm(is_held: bool) -> void:
	if _is_storm_held == is_held or not is_instance_valid(lightning):
		return
	_is_storm_held = is_held
	lightning.set_process(not is_held)


func _on_lantern_taken() -> void:
	player.take_lantern()
	_winch_lever.is_dark = false
	_is_title_pending = true


func _show_lantern_hint() -> void:
	if player.has_lantern:
		_lantern_hint.begin(hud)


func _on_lantern_toggled(is_open: bool) -> void:
	if player.has_lantern and not is_open:
		_lantern_hint.finish()


func _on_inscription_touched(line: String) -> void:
	if player.lantern_open:
		hud.show_speech(line)
	elif player.has_lantern:
		hud.show_thought(thought_lantern_closed)
	else:
		_think_of_lantern()


func _think_of_lantern() -> void:
	hud.show_thought(thought_no_lantern)


## Барабан сорвался: решётка дёрнулась вместе с ним. Если клин уже найден, сюда не попасть.
func _on_winch_slipped() -> void:
	_portcullis_gate.jolt()
	player.add_camera_shake(0.35)
	var tween := create_tween()
	tween.tween_interval(slip_thought_delay)
	tween.tween_callback(hud.show_thought.bind(thought_no_pin))


func _on_pin_taken() -> void:
	_winch_lever.has_pin = true
	hud.show_item(_winch_pin.item_name, _winch_pin.icon)
	_hold_storm(true)
	_omen.begin(player)


## Мысль приходит, только если игрок видел Звонаря в проёме.
func _on_omen_finished(result: GrateOmen.Result, was_seen: bool) -> void:
	_far_bell.postpone(bell_silence_after_omen)
	if was_seen and result == GrateOmen.Result.SAW_LIGHT:
		hud.show_thought(thought_he_saw_light)
	elif was_seen and result == GrateOmen.Result.PASSED:
		hud.show_thought(thought_he_passed)
	var tween := create_tween()
	tween.tween_interval(storm_return_delay)
	tween.tween_callback(_hold_storm.bind(false))


func _on_gate_opening() -> void:
	player.add_camera_shake(0.55)
	_gate_dust.emitting = true
	_show_lantern_hint()
	# Пока игрок идёт к лестнице, Акт II успевает загрузиться в фоне.
	ChapterManager.preload_act(Acts.Id.NAVE)


func _on_stair_door_opening() -> void:
	AudioManager.play_ambience(next_ambience)
	_door_tween = create_tween()
	_door_tween.tween_interval(door_fade_delay)
	_door_tween.tween_callback(ChapterManager.change_act.bind(Acts.Id.NAVE))
	_creak_tween = create_tween().set_loops()
	_creak_tween.tween_interval(long_load_creak_interval)
	_creak_tween.tween_callback(AudioManager.play.bind(&"StairDoorOpen", long_load_creak_boost_db))


func _on_act_change_failed(_act: Acts.Id) -> void:
	_creak_tween.kill()
	_stair_door.close()
	AudioManager.play_ambience(ambience)
