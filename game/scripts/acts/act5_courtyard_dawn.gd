extends ActLevel
## Акт V: южный двор собора, ограда и дорога. Врагов нет, гроза уходит, герой еле идёт и роняет кровь.
## Дренажная арка открыта, только если Послушник спасён. Иначе он тащит обломок надгробия к бреши и перелезает через пики.
## За оградой оба пути сходятся: последняя мысль, пригорок, рассвет над собором и конец игры.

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
## Под крышей сторожки дождь глуше: срез фильтра, Гц, и насколько быстро он меняется.
@export var indoor_cutoff_hz: float = 1300.0
@export var indoor_response: float = 6.0
@export_group("Шаги")
@export var mud_steps: StringName = &"MudSteps"
@export var stone_steps: StringName = &"PlayerFootsteps"
@export_group("Завал главных ворот")
@export_multiline var gate_thought: String = "YARD_THOUGHT_GATE"
## Мысль приходит, когда до GateThoughtSpot остаётся столько метров.
@export var gate_thought_distance: float = 3.0
@export var prompt_rubble: String = "YARD_RUBBLE_LOOK"
@export var rubble_line: String = "YARD_RUBBLE"
@export_group("Брешь")
@export var breach_line: String = "YARD_BREACH"
## После этих слов взгляд сам ведёт к плите у ограды: пауза и время поворота, с. Игрок может перебить его мышью.
@export var breach_look_delay: float = 0.6
@export var breach_look_sec: float = 0.9
@export_group("Колодец")
@export var prompt_well: String = "YARD_WELL_LOOK"
@export var well_line: String = "YARD_WELL"
@export_group("За оградой")
@export_multiline var road_thought: String = "YARD_THOUGHT_ROAD"
## Мысль приходит через столько секунд после перелаза или выхода из арки: герой уже встал и спокойно идёт.
@export var road_thought_delay: float = 2.4

var _previous_far: float = 0.0
var _is_gate_thought_said: bool = false
var _is_road_thought_said: bool = false
var _is_on_road: bool = false
var _road_time: float = 0.0
var _ground: VisibleGround

@onready var _arch_open: Node3D = $Yard/DrainageArch/StateSaved
@onready var _arch_locked: Node3D = $Yard/DrainageArch/StateLocked
@onready var _arch_lock_shape: CollisionShape3D = $Yard/DrainageArch/StateLocked/Body/Col
@onready var _arch_pried_shape: CollisionShape3D = $Yard/DrainageArch/StateSaved/Body/Col
@onready var _arch_pry: ArchPry = $Yard/DrainageArch/StateLocked
@onready var _lodge: WatchLodge = $Yard/Lodge
@onready var _lodge_shelter: GPUParticlesCollisionBox3D = $Atmosphere/LodgeShelter
@onready var _farewell: NoviceFarewell = $Yard/DrainageArch/StateSaved/Farewell
@onready var _passage: LowPassage = $Yard/DrainageArch/Passage
@onready var _rubble_handle: TapHandle = $Yard/MainGates/RubbleHandle
@onready var _gate_spot: Marker3D = $Yard/MainGates/GateThoughtSpot
@onready var _breach: FenceBreach = $Yard/Breach
@onready var _slab_flash: LightningRig = $Yard/Breach/SlabFlash
@onready var _well_handle: TapHandle = $Yard/Well/WellHandle
@onready var _ground_model: Node3D = $Yard/Ground
@onready var _blood_trail: BloodTrail = $BloodTrail
@onready var _wounded: WoundedState = $Wounded
@onready var _rain: RainVolume = $Atmosphere/Rain
@onready var _rain_sound: AudioStreamPlayer = $Atmosphere/StormRain
@onready var _rain_filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(RainSound.FILTER_BUS), 0)
@onready var _breach_block: Node3D = $Road/BreachBlock
@onready var _breach_block_shape: CollisionShape3D = $Road/BreachBlock/Body/Col
@onready var _roadside: Marker3D = $Road/RoadsideSpot
@onready var _dawn: DawnFinale = $DawnFinale
@onready var _dawn_start: Marker3D = $Road/DawnDebugSpot
@onready var _dawn_start_arch: Marker3D = $Road/DawnDebugSpotArch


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
	_arch_pry.setup(player, _wounded, not is_saved)
	_arch_pry.line_ready.connect(hud.show_speech)
	_arch_pry.scene_started.connect(_set_scene_playing.bind(true))
	_arch_pry.scene_ended.connect(_set_scene_playing.bind(false))
	_arch_pry.crowbar_lost.connect(hud.hide_item)
	_arch_pry.bled.connect(_blood_trail.spill_at)
	_well_handle.prompt = prompt_well
	_well_handle.struck.connect(hud.show_speech.bind(well_line))
	_well_handle.struck.connect(_on_well_watch_seen)
	_lodge.setup(is_saved)
	_lodge.line_ready.connect(hud.show_speech)
	_lodge.crowbar_taken.connect(_on_crowbar_taken)
	_lodge.reading_changed.connect(_on_reading_changed.bind(_lodge.record))
	_lodge.line_ready.connect(_on_well_watch_seen.unbind(1))
	_lodge.crowbar_taken.connect(_on_well_watch_seen.unbind(1))
	_lodge.reading_changed.connect(_on_well_watch_seen.unbind(1))


## Осмотрен колодец или то, что лежит в сторожке.
func _on_well_watch_seen() -> void:
	AchievementManager.unlock(AchievementManager.Id.WELL_WATCH)


func start() -> void:
	_passage.setup(player)
	_blood_trail.setup(player, _ground, _ground_model)
	if _arch_open.visible:
		_farewell.setup(player)
		_farewell.thought_ready.connect(hud.show_thought)
		_farewell.note.reading_changed.connect(_on_reading_changed.bind(_farewell.note))
	_dawn.setup(player, _wounded, lightning, _rain, _rain_sound)
	_dawn.began.connect(_set_scene_playing.bind(true))
	_dawn.carried.connect(_blood_trail.restart)
	_dawn.finished.connect(ChapterManager.complete_act)
	if ChapterManager.debug_spot == ChapterManager.DebugSpot.DAWN:
		player.place_at((_dawn_start_arch if _arch_open.visible else _dawn_start).global_transform)
		_is_road_thought_said = true
	ChapterManager.debug_spot = ChapterManager.DebugSpot.START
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
	_rain_filter.cutoff_hz = AudioManager.OPEN_CUTOFF_HZ
	if is_instance_valid(lightning):
		lightning.reset()


func _physics_process(delta: float) -> void:
	_update_footsteps()
	_muffle_rain(delta)
	_follow_road(delta)
	if not _is_gate_thought_said and player.global_position.distance_to(_gate_spot.global_position) <= gate_thought_distance:
		_say_gate_thought()


## Послушник отжал решётку и ушёл первым. Без него ход заперт, и остаётся брешь в ограде.
func _set_arch_open(is_open: bool) -> void:
	_arch_open.visible = is_open
	_arch_locked.visible = not is_open
	_arch_lock_shape.disabled = is_open
	_arch_pried_shape.disabled = not is_open
	_breach_block.visible = not is_open
	_breach_block_shape.disabled = is_open
	_dawn.set_way(is_open)


## Дождь стучит по кровле сторожки, а не вокруг головы.
func _muffle_rain(delta: float) -> void:
	var offset := (player.camera.global_position - _lodge_shelter.global_position).abs() - _lodge_shelter.size * 0.5
	var is_indoors := maxf(offset.x, maxf(offset.y, offset.z)) < 0.0
	_rain_filter.cutoff_hz = lerpf(_rain_filter.cutoff_hz, indoor_cutoff_hz if is_indoors else AudioManager.OPEN_CUTOFF_HZ, 1.0 - exp(-indoor_response * delta))


## За оградой в тучах открывается просвет, а чуть позже приходит последняя мысль. Пока идёт сцена или на экране другая строка, она ждёт.
func _follow_road(delta: float) -> void:
	if is_intro_playing or player.global_position.x < _roadside.global_position.x:
		return
	if not _is_on_road:
		_is_on_road = true
		_dawn.open_beacon()
	_road_time += delta
	if not _is_road_thought_said and _road_time >= road_thought_delay and not hud.is_line_shown():
		_is_road_thought_said = true
		hud.show_thought(road_thought)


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


func _on_crowbar_taken(crowbar: PickupItem) -> void:
	hud.show_item(crowbar.item_name, crowbar.icon)
	_arch_pry.arm()


## Герой ищет глазами опору и находит: молния освещает расколотую плиту у той же ограды.
func _on_breach_inspected() -> void:
	hud.show_speech(breach_line)
	if _breach.slab.dragged > 0.0:
		return
	if not lightning.intensity_changed.is_connected(_light_slab):
		lightning.intensity_changed.connect(_light_slab)
	var tween := create_tween()
	tween.tween_interval(breach_look_delay)
	tween.tween_callback(func() -> void: player.steer_look(_breach.slab.global_position, breach_look_sec))
	tween.tween_interval(breach_look_sec)
	tween.tween_callback(lightning.strike)


## Пока плиту не сдвинули, каждая молния показывает её снова.
func _light_slab(intensity: float) -> void:
	_slab_flash.set_lightning_intensity(intensity if _breach.slab.dragged <= 0.0 else 0.0)


func _on_reading_changed(is_reading: bool, engraving: Engraving) -> void:
	player.set_reading(is_reading)
	_record_engraving(is_reading, engraving)


## Задержка грома задаётся до удара: он читает её на самом ярком кадре.
func _delay_thunder(intensity: float) -> void:
	if intensity > 0.0 and AudioManager.thunder.next_delay < 0.0:
		AudioManager.thunder.next_delay = randf_range(thunder_delay.x, thunder_delay.y)
