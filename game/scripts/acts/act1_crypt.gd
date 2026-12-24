extends ActLevel
## Акт I: крипта, рычаг, решётка, лестница и дверь в неф.

## Реплика героя на площадке перед дверью.
@export_multiline var landing_line: String = ""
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

@onready var _winch_lever: StaticBody3D = $Interactables/WinchLever
@onready var _engraving: Engraving = $Interactables/CryptEngraving
@onready var _portcullis_gate: StaticBody3D = $Interactables/PortcullisGate
@onready var _stair_door: StairDoor = $NaveThreshold/StairDoor
@onready var _landing_area: Area3D = $NaveThreshold/LandingArea
@onready var _gate_dust: GPUParticles3D = $Atmosphere/GateDustParticles
@onready var _move_hint: TutorialHint = $Hints/MoveHint
@onready var _lantern_hint: TutorialHint = $Hints/LanternHint
@onready var _sprint_hint: TutorialHint = $Hints/SprintHint
@onready var _sprint_hint_area: Area3D = $Hints/SprintHintArea


func _ready() -> void:
	super()
	set_process(false)
	_winch_lever.connect(&"lever_pulled", _portcullis_gate.open_gate)
	_portcullis_gate.connect(&"gate_opening", _on_gate_opening)
	_stair_door.opening.connect(_on_stair_door_opening)
	ChapterManager.act_change_failed.connect(_on_act_change_failed)


func start() -> void:
	show_act_title()
	_engraving.reading_changed.connect(player.set_reading)
	_move_hint.begin(hud)
	player.lantern_toggled.connect(_lantern_hint.finish.unbind(1))
	_sprint_hint_area.body_entered.connect(_sprint_hint.begin.bind(hud).unbind(1))
	_landing_area.body_entered.connect(hud.show_thought.bind(landing_line).unbind(1), CONNECT_ONE_SHOT)
	set_process(true)


## Следит, не сделал ли игрок сам то, о чём говорят подсказки.
func _process(_delta: float) -> void:
	if not player.controls_enabled:
		return
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO:
		_move_hint.finish()
	if player.is_sprinting:
		_sprint_hint.finish()


func _on_gate_opening() -> void:
	player.add_camera_shake(0.55)
	_gate_dust.emitting = true
	_lantern_hint.begin(hud)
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
