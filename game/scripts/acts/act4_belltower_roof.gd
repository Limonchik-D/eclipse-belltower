extends ActLevel
## Акт IV: башня-колокольня, четыре яруса, и свинцовая крыша. Путь на ярус 3 открывает упавший трап, путь на крышу — упавший колокол.
## Схваткой на звоннице управляет BelfryDuel. Сцены на крыше — Фаза 5В: здесь для них готовы узлы и маркеры.

## Пауза перед вспышкой при входе: экран успевает выйти из затемнения.
@export var entrance_flash_delay: float = 1.4
## Пауза между первой вспышкой и титром акта: титр не должен закрывать её.
@export var act_title_delay: float = 0.9
## Камера видит шпиль целиком и двор под крышей. В соборе дальность своя, её возвращает конец акта.
@export var camera_far: float = 120.0
@export_group("Трап")
## Выше этого игрок уже на ярусе 2 и видит поднятый трап.
@export var trap_thought_height: float = 6.8
@export var trap_thought: String = "Лестница наверху. Кто-то поднял её за собой."
@export var trap_fallen_thought: String = "Он слышал. Наверх."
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
@onready var _roof: Node3D = $Roof
@onready var _navigation: NavigationRegion3D = $NavigationRegion3D


func _ready() -> void:
	super()
	_bellringer.player_caught.connect(_on_player_caught)
	_note.reading_changed.connect(_on_reading_changed.bind(_note))
	_note.reading_changed.connect(_record_engraving.bind(_note))
	_clockwork.trap_released.connect(_on_trap_released)
	_clockwork.trap_landed.connect(_on_trap_landed)
	_descent.finished.connect(_on_descent)
	_duel.started.connect(func() -> void: _emerge_left = -1.0)
	set_physics_process(false)


func _exit_tree() -> void:
	if player != null:
		player.camera.far = _previous_far


func start() -> void:
	_previous_far = player.camera.far
	player.camera.far = camera_far
	_gate.close()
	_bellringer.set_player(player)
	_emerge_left = emerge_max_wait
	player.noise_made.connect(_bellringer.perception.hear_noise)
	player.lantern_toggled.connect(_on_lantern_toggled)
	_on_lantern_toggled(player.lantern_open)
	_clockwork.noise_made.connect(_bellringer.perception.hear_noise)
	_clockwork.jammed.connect(hud.show_thought)
	_roof_door.touched.connect(hud.show_thought)
	_duel.setup(player, hud, lightning)
	if ChapterManager.is_belfry_launch:
		ChapterManager.is_belfry_launch = false
		_start_at_belfry()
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


## Панель отладки: игрок у входа на звонницу, трап лежит, Звонаря в башне нет, пока не взят топор.
func _start_at_belfry() -> void:
	_clockwork.lower_at_once()
	_emerge_left = -1.0
	player.place_at(_belfry_checkpoint.global_transform)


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
	else:
		_emerge_left = respawn_grace_sec


func finish_in_darkness() -> void:
	super()
	_bellringer.set_active(false)
	if _open_card != null:
		_open_card.close()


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


func _on_trap_released() -> void:
	hud.show_thought(trap_fallen_thought)


func _on_trap_landed() -> void:
	_navigation.navigation_mesh = lowered_navmesh
	ChapterManager.save_checkpoint(_trap_checkpoint)


## Спуск ведёт в Акт V, а его ещё нет: за ступенями ждёт экран конца акта.
func _on_descent() -> void:
	_descent.is_done = true
	_is_leaving = true
	ChapterManager.complete_act()


func _on_player_caught() -> void:
	if _is_leaving:
		return
	if _open_card != null:
		_open_card.close()
	player_caught.emit(_bellringer)
