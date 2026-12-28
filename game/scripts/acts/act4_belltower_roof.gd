extends ActLevel
## Акт IV: башня-колокольня, четыре яруса, и свинцовая крыша. Путь на ярус 3 открывает упавший трап, путь на крышу — упавший колокол.
## Схваткой на звоннице управляет BelfryDuel, грозой и двумя сценами на крыше — RoofStorm, FalseMiracle и NoviceLight.

## Пауза перед вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 1.4
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
## Камера видит шпиль целиком и двор под крышей. В соборе дальность своя, её возвращает конец акта.
@export var camera_far: float = 120.0
@export_group("Трап")
## Выше этого игрок уже на ярусе 2 и видит поднятый трап.
@export var trap_thought_height: float = 6.8
@export var trap_thought: String = "TOWER_THOUGHT_TRAP"
@export var trap_fallen_thought: String = "TOWER_THOUGHT_FALLEN"
## Навигация, когда трап лежит. До того в регионе стоит карта с поднятым трапом.
@export var lowered_navmesh: NavigationMesh
@export_group("Чтение")
## Ближе этого Звонарь обрывает чтение, если видит игрока. Погоня обрывает его на любом расстоянии.
@export var panel_threat_distance: float = 6.0
## А ближе этого — даже из-за преграды.
@export var panel_touch_distance: float = 3.0
@export_group("Приход Звонаря")
## Он входит в башню, когда игрок поднялся выше этого или задержался внизу дольше стольких секунд.
@export var emerge_player_height: float = 3.5
@export var emerge_max_wait: float = 40.0
## За сколько секунд до скрипа врат звучат два удара его колокольчика.
@export var emerge_chimes_sec: Vector2 = Vector2(3.0, 1.4)
## Сколько секунд после гибели игрока его нет.
@export var respawn_grace_sec: float = 6.0
@export_group("Звонница")
## Выше этого игрок на звоннице: здесь он теперь и возрождается.
@export var belfry_height: float = 20.8
@export_group("Крыша")
## Ниже этой высоты глаз крыши не видно ни из одного проёма: она не рисуется.
@export var roof_visible_height: float = 17.0
## Капля падает, когда до неё остаётся столько метров.
@export var drop_distance: float = 0.8
@export_group("Рана берёт своё")
## Какой доли силы рана достигает к двери башенки. Остальное приходит на её ступенях.
@export_range(0.0, 1.0) var wound_roof_share: float = 0.55
## Не быстрее этого в секунду: и бегом по крыше слабость не накатывает рывком.
@export var wound_rate: float = 0.3
@export_group("Спуск во двор")
## Створка уходит в темноту двора.
@export var yard_door_angle_deg: float = 26.0
@export var yard_door_sec: float = 1.4
## Узкая створка со щеколдой, а не тяжёлые врата.
@export var yard_door_sound: StringName = &"TurretDoorOpen"
## Шаги во двор уже в темноте: сколько их, пауза после здоровой и после больной ноги, на сколько каждый следующий тише.
@export var descent_steps: int = 4
@export var descent_step_sec: Vector2 = Vector2(0.45, 0.7)
@export var descent_step_fade_db: float = -3.0

## Сколько ещё ждать Звонаря. Меньше нуля — он уже в башне.
var _emerge_left: float = 0.0
var _emerge_chimes: int = 0
## После гибели срок задан, высота игрока его не сокращает.
var _is_respawned: bool = false
var _is_trap_seen: bool = false
var _is_belfry_reached: bool = false
var _open_card: EngravingCard
var _is_leaving: bool = false
var _previous_far: float = 0.0

@onready var _bellringer: FacelessBellringer = $FacelessBellringer
@onready var _porch: Marker3D = $SpawnPoints/BellringerPorch
@onready var _trap_checkpoint: Marker3D = $SpawnPoints/CheckpointTrap
@onready var _belfry_checkpoint: Marker3D = $SpawnPoints/CheckpointBelfry
@onready var _duel: BelfryDuel = $Tower/Belfry/BelfryDuel
@onready var _gate: TowerGate = $Interactables/TowerGate
@onready var _clockwork: TowerClockwork = $Tower/TowerClockwork
@onready var _note: Engraving = $Interactables/PredecessorNote
@onready var _roof_door: RoofDoor = $Interactables/RoofDoor
@onready var _descent: HoldHandle = $Interactables/Descent
@onready var _yard_leaf: Node3D = $Roof/StairTurret/YardLeaf
@onready var _yard_leaf_closed: float = _yard_leaf.rotation.y
@onready var _rain_sound: RainSound = $Atmosphere/StormRain
@onready var _roof: Node3D = $Roof
@onready var _blood_trail: Node3D = $Roof/BloodTrail
@onready var _miracle: FalseMiracle = $Roof/FalseMiracle
@onready var _mason_mark: DiscoverySpot = $Roof/MasonMark/Discovery
@onready var _roof_storm: RoofStorm = $Roof/RoofStorm
@onready var _novice_light: NoviceLight = $Roof/Courtyard/NoviceLight
@onready var _wounded: WoundedState = $Wounded
@onready var _roof_launch: Marker3D = $SpawnPoints/RoofLaunch
@onready var _navigation: NavigationRegion3D = $NavigationRegion3D


func _ready() -> void:
	super()
	_bellringer.player_caught.connect(_on_player_caught)
	_note.reading_changed.connect(_on_reading_changed.bind(_note))
	_note.reading_changed.connect(_record_engraving.bind(_note))
	_clockwork.trap_released.connect(_on_trap_released)
	_clockwork.trap_landed.connect(_on_trap_landed)
	_descent.finished.connect(_on_descent)
	_duel.player_wounded.connect(func() -> void: _wounded.setup(player, 0.0))
	_duel.started.connect(func() -> void: _emerge_left = -1.0)
	_duel.bellringer_fallen.connect(AchievementManager.unlock.bind(AchievementManager.Id.ACT4_BELL))
	_mason_mark.found.connect(AchievementManager.unlock.bind(AchievementManager.Id.MASON_MARK))
	set_physics_process(false)


func _exit_tree() -> void:
	if player != null:
		player.camera.far = _previous_far
		player.floor_block_on_wall = true
		_wounded.release()
	# Ушёл, не досмотрев двор: молния не должна остаться выключенной в следующем акте
	if is_instance_valid(lightning):
		lightning.reset()


func start() -> void:
	_previous_far = player.camera.far
	player.camera.far = camera_far
	# Вдоль перил и стен марша игрок скользит плавно, а не прыгает по уклону
	player.floor_block_on_wall = false
	_gate.close()
	_bellringer.set_player(player)
	_emerge_left = emerge_max_wait
	player.noise_made.connect(_bellringer.perception.hear_noise)
	player.lantern_toggled.connect(_on_lantern_toggled)
	_on_lantern_toggled(player.lantern_open)
	_clockwork.noise_made.connect(_bellringer.perception.hear_noise)
	_clockwork.jammed.connect(hud.show_thought)
	_roof_door.touched.connect(hud.show_thought)
	_roof_door.opening.connect(_on_roof_door_opening)
	_duel.setup(player, hud, lightning)
	_duel.noise_made.connect(_bellringer.perception.hear_noise)
	_miracle.setup(player, hud, lightning)
	_roof_storm.setup(player, lightning)
	_novice_light.setup(player, hud, lightning)
	match ChapterManager.debug_spot:
		ChapterManager.DebugSpot.BELFRY:
			_start_at_belfry()
		ChapterManager.DebugSpot.ROOF:
			_start_on_roof()
	ChapterManager.debug_spot = ChapterManager.DebugSpot.START
	set_physics_process(true)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(_strike_entrance_flash)


func _physics_process(delta: float) -> void:
	var eyes := player.camera.global_position
	_roof.visible = eyes.y >= roof_visible_height
	if _emerge_left >= 0.0:
		_update_emergence(delta)
	if _open_card != null and is_journal_threatened():
		_open_card.close()
	if not _is_trap_seen and player.global_position.y >= trap_thought_height:
		_is_trap_seen = true
		if not _clockwork.is_lowered():
			hud.show_thought(trap_thought)
	if not _is_belfry_reached and player.global_position.y >= belfry_height:
		_is_belfry_reached = true
		ChapterManager.save_checkpoint(_belfry_checkpoint)
	if ChapterManager.player_wounded:
		_drip_on_roof()
	if ChapterManager.bellringer_defeated:
		_deepen_wound(delta)


## Схватка кончилась, и рана берёт своё: на крыше герой хромает всё тяжелее, в башенке уже не бежит, у двери во двор еле идёт.
func _deepen_wound(delta: float) -> void:
	var eyes := player.camera.global_position
	var depth := _rain_sound.get_turret_depth(eyes)
	var goal := lerpf(wound_roof_share, 1.0, depth)
	if depth < 0.0:
		var top := _rain_sound.turret_top.global_position
		var way := _roof_launch.global_position.distance_to(top)
		goal = wound_roof_share * clampf(1.0 - eyes.distance_to(top) / way, 0.0, 1.0)
	else:
		_wounded.exhaust()
	if _is_leaving:
		goal = 1.0
	if goal > _wounded.severity:
		_wounded.severity = move_toward(_wounded.severity, goal, wound_rate * delta)


## Раненый роняет редкие капли по дороге к коньку.
func _drip_on_roof() -> void:
	for drop: Node3D in _blood_trail.get_children():
		if not drop.visible and player.global_position.distance_to(drop.global_position) <= drop_distance:
			drop.show()


## Панель отладки: игрок у входа на звонницу, трап лежит, Звонаря в башне нет, пока не взят топор.
func _start_at_belfry() -> void:
	_clockwork.lower_at_once()
	_emerge_left = -1.0
	player.place_at(_belfry_checkpoint.global_transform)


## Панель отладки: схватка уже выиграна, игрок ранен и стоит у открытой двери на крышу.
func _start_on_roof() -> void:
	_start_at_belfry()
	_duel.lie_finished()
	_wounded.setup(player, 0.0)
	_roof_door.stand_open()
	player.place_at(_roof_launch.global_transform)


## Сделанное в башне остаётся: трап лежит, записка прочитана. Звонарь снова входит снизу.
## Кто дошёл до звонницы, начинает схватку заново: Звонарь придёт, когда игрок возьмёт топор.
func reset_to_checkpoint() -> void:
	_clockwork.settle()
	_bellringer.set_active(false)
	_gate.reset_gate(_bellringer)
	_emerge_chimes = 0
	_is_respawned = true
	if _is_belfry_reached:
		_emerge_left = -1.0
		_duel.reset()
		_wounded.release()
	else:
		_emerge_left = respawn_grace_sec


func finish_in_darkness() -> void:
	super()
	_bellringer.set_active(false)
	# Пока слышны шаги в темноте, крыша молчит
	_roof_storm.set_physics_process(false)
	_miracle.set_physics_process(false)
	_novice_light.set_physics_process(false)
	_novice_light.lookout.stop()
	if _open_card != null:
		_open_card.close()
	if _is_leaving:
		_rain_sound.fade_out()
		await _walk_out()


## Экран уже чёрный: слышны только неровные шаги по мокрому двору, ливень уходит вместе с ними.
func _walk_out() -> void:
	for i: int in descent_steps:
		AudioManager.play(&"PlayerFootsteps", descent_step_fade_db * i)
		await get_tree().create_timer(descent_step_sec.x if i % 2 == 0 else descent_step_sec.y, false).timeout


func is_journal_threatened(margin: float = 0.0) -> bool:
	return _bellringer.is_disturbing(panel_threat_distance + margin, panel_touch_distance + margin)


## Первая вспышка только показывает башню. Со следующей молния выдаёт игрока Звонарю.
func _strike_entrance_flash() -> void:
	lightning.flashed.connect(_on_entrance_flashed, CONNECT_ONE_SHOT)
	lightning.strike()


func _on_entrance_flashed() -> void:
	lightning.flashed.connect(_bellringer.perception.on_lightning_flash)
	var tween := create_tween()
	tween.tween_interval(act_title_delay)
	tween.tween_callback(show_act_title)


## Два удара колокольчика за вратами, скрип створок — и он в башне. Врата видно и слышно с любого яруса.
func _update_emergence(delta: float) -> void:
	if not _is_respawned and _emerge_chimes == 0 and player.global_position.y >= emerge_player_height:
		_emerge_left = minf(_emerge_left, emerge_chimes_sec.x)
	_emerge_left -= delta
	if _emerge_chimes == 0 and _emerge_left <= emerge_chimes_sec.x:
		_chime_behind_gate()
	elif _emerge_chimes == 1 and _emerge_left <= emerge_chimes_sec.y:
		_chime_behind_gate()
	elif _emerge_left < 0.0:
		_emerge_chimes = 0
		_bellringer.emerge_at(_porch.global_transform)
		_gate.let_through(_bellringer)


func _chime_behind_gate() -> void:
	_emerge_chimes += 1
	_bellringer.chime_from_afar(_porch.global_position)


func _on_lantern_toggled(is_open: bool) -> void:
	_note.is_lit = is_open


## Пока игрок читает, он стоит на месте.
func _on_reading_changed(is_reading: bool, engraving: Engraving) -> void:
	_open_card = engraving.card if is_reading else null
	player.set_reading(is_reading)


## Дверь открывается внутрь: герой тянет её на себя и отступает из-под створки.
func _on_roof_door_opening(hinge: Vector3, reach: float) -> void:
	ChapterManager.preload_act(Acts.Id.COURTYARD)
	var offset := player.global_position - hinge
	offset.y = 0.0
	if offset.length() < reach:
		player.shove(offset.normalized() * (reach - offset.length()) * player.shove_damping)


func _on_trap_released() -> void:
	hud.show_thought(trap_fallen_thought)


func _on_trap_landed() -> void:
	_navigation.navigation_mesh = lowered_navmesh
	ChapterManager.save_checkpoint(_trap_checkpoint)


## Дверь ведёт во двор, в Акт V.
func _on_descent() -> void:
	_descent.is_done = true
	_is_leaving = true
	if not ChapterManager.act_change_failed.is_connected(_on_yard_failed):
		ChapterManager.act_change_failed.connect(_on_yard_failed)
	AudioManager.play(yard_door_sound)
	_rain_sound.open_yard()
	_swing_yard_leaf(deg_to_rad(yard_door_angle_deg))
	ChapterManager.change_act(Acts.Id.COURTYARD)


## Двор не загрузился: дверь закрывается, спуститься можно ещё раз.
func _on_yard_failed(_act: Acts.Id) -> void:
	_descent.is_done = false
	_is_leaving = false
	_rain_sound.close_yard()
	AudioManager.play(yard_door_sound)
	_swing_yard_leaf(0.0)


func _swing_yard_leaf(angle: float) -> void:
	create_tween().tween_property(_yard_leaf, "rotation:y", _yard_leaf_closed + angle, yard_door_sec).set_trans(Tween.TRANS_SINE)


func _on_player_caught() -> void:
	if _is_leaving:
		return
	if _open_card != null:
		_open_card.close()
	player_caught.emit(_bellringer)
