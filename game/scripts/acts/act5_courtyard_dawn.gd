extends ActLevel
## Акт V: южный двор собора, ограда и дорога. Врагов нет, гроза уходит. Дренажная арка открыта, только если Послушник спасён.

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
@export_group("Рана")
## Капля падает, когда до неё остаётся столько метров.
@export var drop_distance: float = 0.9

var _previous_far: float = 0.0

@onready var _arch_open: Node3D = $Yard/DrainageArch/StateSaved
@onready var _arch_locked: Node3D = $Yard/DrainageArch/StateLocked
@onready var _arch_lock_shape: CollisionShape3D = $Yard/DrainageArch/StateLocked/Body/Col
@onready var _passage: LowPassage = $Yard/DrainageArch/Passage
@onready var _blood_trail: Node3D = $BloodTrail
@onready var _rain_sound: AudioStreamPlayer = $Atmosphere/StormRain


func _ready() -> void:
	super()
	set_physics_process(false)


func setup(p_player: PlayerController, p_hud: GameHud, p_lightning: LightningController) -> void:
	super(p_player, p_hud, p_lightning)
	_set_arch_open(ChapterManager.novice_fate == ChapterManager.NoviceFate.SAVED)
	_previous_far = player.camera.far
	player.camera.far = camera_far
	lightning.set_pace(storm_interval)
	lightning.intensity_changed.connect(_delay_thunder)
	create_tween().tween_property(_rain_sound, "volume_db", rain_volume_db, rain_fade_sec)


func start() -> void:
	_passage.setup(player)
	set_physics_process(true)
	var tween := create_tween()
	tween.tween_interval(entrance_flash_delay)
	tween.tween_callback(lightning.strike)
	tween.tween_interval(act_title_delay)
	tween.tween_callback(show_act_title)


func _exit_tree() -> void:
	if player != null:
		player.camera.far = _previous_far
	if is_instance_valid(lightning):
		lightning.reset()


func _physics_process(_delta: float) -> void:
	for drop: Node3D in _blood_trail.get_children():
		if not drop.visible and player.global_position.distance_to(drop.global_position) <= drop_distance:
			drop.show()


## Послушник отжал решётку и ушёл первым. Без него ход заперт, и остаётся брешь в ограде.
func _set_arch_open(is_open: bool) -> void:
	_arch_open.visible = is_open
	_arch_locked.visible = not is_open
	_arch_lock_shape.disabled = is_open


## Задержка грома задаётся до удара: он читает её на самом ярком кадре.
func _delay_thunder(intensity: float) -> void:
	if intensity > 0.0 and AudioManager.thunder.next_delay < 0.0:
		AudioManager.thunder.next_delay = randf_range(thunder_delay.x, thunder_delay.y)
