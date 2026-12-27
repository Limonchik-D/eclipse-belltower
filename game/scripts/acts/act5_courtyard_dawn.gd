extends ActLevel
## Акт V: южный двор собора, ограда и дорога. Врагов нет, гроза уходит, герой еле идёт и роняет кровь.
## Дренажная арка открыта, только если Послушник спасён. Иначе он тащит обломок надгробия к бреши и перелезает через пики.

## Пауза перед далёкой вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 1.6
## Пауза между вспышкой и титром акта.
@export var act_title_delay: float = 0.9
## Камера видит собор от дороги и холмы за ним. Прежнюю дальность возвращает конец акта.
@export var camera_far: float = 270.0
@export_group("Погода")
## Далёкие молнии: от x до y секунд между ними.
@export var storm_interval: Vector2 = Vector2(12.0, 20.0)
## Гроза ушла: гром доходит через столько секунд после вспышки.
@export var thunder_delay: Vector2 = Vector2(2.2, 4.0)
@export var rain_volume_db: float = -5.0
@export var rain_fade_sec: float = 1.8
@export_group("Шаги")
@export var mud_steps: StringName = &"MudSteps"
@export var stone_steps: StringName = &"PlayerFootsteps"
@export_group("Завал главных ворот")
@export_multiline var gate_thought: String = "Ноги не держат. Но стоять на коленях больше нельзя."
## Мысль приходит, когда до GateThoughtSpot остаётся столько метров.
@export var gate_thought_distance: float = 3.0
@export var prompt_rubble: String = "E — осмотреть завал"
@export var rubble_line: String = "Камни до верха. Руками не разобрать."
@export_group("Запертая арка")
@export var prompt_lock: String = "E — проверить решётку"
@export var lock_line: String = "Замок не поддаётся. Нужно искать другой выход."
@export var lock_shake: float = 0.22
@export_group("Брешь")
@export var breach_line: String = "Высоко. Нужна опора под ноги."
## Вспышка показывает мокрую плиту через столько секунд после этих слов.
@export var breach_flash_delay: float = 0.8

var _previous_far: float = 0.0
var _is_gate_thought_said: bool = false
var _ground: VisibleGround

@onready var _arch_open: Node3D = $Yard/DrainageArch/StateSaved
@onready var _arch_locked: Node3D = $Yard/DrainageArch/StateLocked
@onready var _arch_lock_shape: CollisionShape3D = $Yard/DrainageArch/StateLocked/Body/Col
@onready var _arch_pried_shape: CollisionShape3D = $Yard/DrainageArch/StateSaved/Body/Col
@onready var _lock_handle: TapHandle = $Yard/DrainageArch/StateLocked/LockHandle
@onready var _lock_rattle: AudioStreamPlayer3D = $Yard/DrainageArch/StateLocked/Rattle
@onready var _farewell: NoviceFarewell = $Yard/DrainageArch/StateSaved/Farewell
@onready var _passage: LowPassage = $Yard/DrainageArch/Passage
@onready var _rubble_handle: TapHandle = $Yard/MainGates/RubbleHandle
@onready var _gate_spot: Marker3D = $Yard/MainGates/GateThoughtSpot
@onready var _breach: FenceBreach = $Yard/Breach
@onready var _ground_model: Node3D = $Yard/Ground
@onready var _blood_trail: BloodTrail = $BloodTrail
@onready var _wounded: WoundedState = $Wounded
@onready var _rain_sound: AudioStreamPlayer = $Atmosphere/StormRain


func _ready() -> void:
	super()
	set_physics_process(false)


func setup(p_player: PlayerController, p_hud: GameHud, p_lightning: LightningController) -> void:
	super(p_player, p_hud, p_lightning)
	var is_saved := ChapterManager.novice_fate == ChapterManager.NoviceFate.SAVED
	_set_arch_open(is_saved)
	_previous_far = player.camera.far
	player.camera.far = camera_far
	lightning.set_pace(storm_interval)
	lightning.intensity_changed.connect(_delay_thunder)
	create_tween().tween_property(_rain_sound, "volume_db", rain_volume_db, rain_fade_sec)

	_ground = VisibleGround.new(_ground_model, &"Water")
	_wounded.setup(player)
	_breach.setup(player, _wounded, _ground, _rain_sound, not is_saved)
	_breach.scene_started.connect(_set_scene_playing.bind(true))
	_breach.scene_ended.connect(_set_scene_playing.bind(false))
	_breach.inspected.connect(_on_breach_inspected)
	_breach.climbed.connect(_blood_trail.restart)
	_rubble_handle.prompt = prompt_rubble
	_rubble_handle.struck.connect(_on_rubble_inspected)
	_lock_handle.prompt = "" if is_saved else prompt_lock
	_lock_handle.struck.connect(_on_lock_tried)


func start() -> void:
	_passage.setup(player)
	_blood_trail.setup(player, _ground, _ground_model)
	if _arch_open.visible:
		_farewell.setup(player)
		_farewell.thought_ready.connect(hud.show_thought)
		_farewell.note.reading_changed.connect(_on_note_reading_changed)
	set_physics_process(true)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(lightning.strike)
	tween.tween_interval(act_title_delay)
	tween.tween_callback(show_act_title)


func _exit_tree() -> void:
	if player != null:
		player.camera.far = _previous_far
		_wounded.release()
	if is_instance_valid(lightning):
		lightning.reset()


func _physics_process(_delta: float) -> void:
	_update_footsteps()
	if not _is_gate_thought_said and player.global_position.distance_to(_gate_spot.global_position) <= gate_thought_distance:
		_say_gate_thought()


## Послушник отжал решётку и ушёл первым. Без него ход заперт, и остаётся брешь в ограде.
func _set_arch_open(is_open: bool) -> void:
	_arch_open.visible = is_open
	_arch_locked.visible = not is_open
	_arch_lock_shape.disabled = is_open
	_arch_pried_shape.disabled = not is_open


## Двор и дорога — раскисшая земля, порог башенки — камень.
func _update_footsteps() -> void:
	for i: int in player.get_slide_collision_count():
		var touched := player.get_slide_collision(i)
		var under_foot := touched.get_collider() as Node
		if under_foot != null and touched.get_normal().y > 0.7:
			player.footstep_event = mud_steps if _ground_model.is_ancestor_of(under_foot) else stone_steps


func _set_scene_playing(is_playing: bool) -> void:
	is_intro_playing = is_playing
	player.set_controls_enabled(not is_playing)


func _say_gate_thought() -> void:
	_is_gate_thought_said = true
	hud.show_thought(gate_thought)


## Первый взгляд на завал — мысль, повторный — только то, что видно. Поверх мысли фраза не ложится.
func _on_rubble_inspected() -> void:
	if not _is_gate_thought_said:
		_say_gate_thought()
	elif not hud.is_line_shown():
		hud.show_speech(rubble_line)


func _on_lock_tried() -> void:
	_lock_rattle.play()
	player.add_camera_shake(lock_shake)
	hud.show_speech(lock_line)


## Герой ищет глазами опору, и далёкая вспышка освещает мокрое надгробие у тропы.
func _on_breach_inspected() -> void:
	hud.show_speech(breach_line)
	if _breach.slab.dragged <= 0.0:
		create_tween().tween_callback(lightning.strike).set_delay(breach_flash_delay)


func _on_note_reading_changed(is_reading: bool) -> void:
	player.set_reading(is_reading)
	_record_engraving(is_reading, _farewell.note)


## Задержка грома задаётся до удара: он читает её на самом ярком кадре.
func _delay_thunder(intensity: float) -> void:
	if intensity > 0.0 and AudioManager.thunder.next_delay < 0.0:
		AudioManager.thunder.next_delay = randf_range(thunder_delay.x, thunder_delay.y)
