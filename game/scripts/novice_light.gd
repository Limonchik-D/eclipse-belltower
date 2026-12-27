class_name NoviceLight
extends Node3D
## Такт 2 на крыше, живой Послушник. Спасённый выходит с фонарём из-за склепа, хромая, идёт вдоль ограды к дренажной арке, оглядывается на башню,
## сгибается под сводом и уходит. Миг темноты, и холодная вспышка показывает пустой двор и открытую арку. Кого не спасли, того во дворе нет: одна холодная вспышка показывает пустое кладбище и решётку на замке, и снова темно. Взгляд при этом не наезжает.
## Герой молчит в обоих случаях.

enum Phase { WAITING, WALKING, PAUSED, LEAVING, GONE, EMPTY, OVER }

## Место у пролома в парапете: отсюда виден двор, здесь же взгляд наезжает.
@export var lookout: LookoutZoom
## Маршрут по земле, по порядку: начало за склепом, повороты, предпоследняя точка — перед аркой, последняя — за оградой.
@export var route: Array[Marker3D]
@export_group("Взгляд вниз")
## Ближе этого к пролому молния молчит.
@export var zone_radius: float = 2.8
## Он выходит, когда наезд пройден на столько.
@export_range(0.0, 1.0) var start_zoom: float = 0.8
## Мысль о горгулье должна уйти с экрана раньше, чем появится огонёк.
@export var silence_sec: float = 1.0
@export_group("Пустой двор")
## Решётка на замке в дренажной арке: стоит, если Послушника не спасли. Та же, что в Акте V.
@export var grille: Node3D
## Столько он вглядывается в темноту, прежде чем ударит вспышка.
@export var empty_look_sec: float = 0.6
## Столько после вспышки во дворе темно, и молния ждёт.
@export var empty_sec: float = 7.0
@export_group("Ушёл")
## Столько темно после того, как он скрылся в арке вместе с фонарём. Потом бьёт вспышка.
@export var gone_flash_sec: float = 0.7
## Игрок отвёл взгляд: вспышка ждёт его, но не дольше этого.
@export var gone_wait_sec: float = 3.0
## Гром далёкий: приходит через столько после вспышки.
@export var gone_thunder_sec: float = 1.1
## Столько после вспышки снова темно.
@export var gone_dark_sec: float = 3.0
@export_group("Походка")
@export var walk_speed: float = 0.8
## Под сводом он идёт согнувшись и медленнее.
@export var stoop_speed: float = 0.62
## Скорость, при которой стопы клипов limp_walk и stoop_walk не скользят.
@export var clip_speed: float = 0.48
@export var turn_speed: float = 2.4
## Через столько метров после порога арки его фонарь начинает уходить за ограду.
@export var lamp_fade_after: float = 0.7
@export_group("У арки")
@export var pause_sec: float = 1.9
## Начало подъёма фонаря, конец подъёма и начало опускания, с.
@export var raise_times: Vector3 = Vector3(0.3, 0.7, 1.4)
## На сколько он разворачивается к башне, оглядываясь.
@export var look_back_deg: float = 80.0
@export var breath_delay_sec: float = 0.5
@export var breath_boost_db: float = -10.0
@export_group("Огонёк")
@export var fade_in_sec: float = 0.4
@export var flicker: float = 0.1

var phase: Phase = Phase.WAITING

var _player: PlayerController
var _hud: GameHud
var _lightning: LightningController
var _path := Curve3D.new()
var _arch_way: float = 0.0
var _way: float = 0.0
var _yaw: float = 0.0
var _phase_time: float = 0.0
var _silence: float = 0.0
var _has_breathed: bool = false
var _is_here: bool = false
var _is_saved: bool = false
var _look_time: float = 0.0
## Сколько темноты после вспышки.
var _dark_sec: float = 0.0

@onready var _novice: NoviceVisual = $Novice
@onready var _lantern: Node3D = $Lantern
@onready var _flame: MeshInstance3D = $Lantern/Flame
@onready var _lamp: OmniLight3D = $Lantern/Lamp
@onready var _lamp_energy: float = _lamp.light_energy


func _ready() -> void:
	hide()
	set_physics_process(false)


func setup(player: PlayerController, hud: GameHud, lightning: LightningController) -> void:
	_player = player
	_hud = hud
	_lightning = lightning
	lookout.setup(player)
	_prepare_yard()
	for i: int in route.size():
		if i == route.size() - 1:
			_arch_way = _path.get_baked_length()
		_path.add_point(route[i].global_position)
	_novice.set_blindfolded(false)
	_novice.walk_by_hand()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_phase_time += delta
	_keep_dark()
	match phase:
		Phase.WAITING:
			_wait_for_look(delta)
		Phase.WALKING:
			_walk(walk_speed, delta)
			if _way >= _arch_way:
				_set_phase(Phase.PAUSED)
		Phase.PAUSED:
			_look_back(delta)
			if not _has_breathed and _phase_time >= breath_delay_sec:
				_has_breathed = true
				if _is_here:
					AudioManager.play(&"ThoughtAccent", breath_boost_db)
			if _phase_time >= pause_sec:
				_set_phase(Phase.LEAVING)
		Phase.LEAVING:
			_walk(stoop_speed, delta)
			if _way >= _path.get_baked_length():
				hide()
				_set_phase(Phase.GONE)
		Phase.GONE:
			_flash_after_him()
		Phase.EMPTY:
			if _phase_time >= _dark_sec:
				_finish()


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0


## Судьба Послушника решена ещё в Акте II: от неё зависит и решётка, и наезд взгляда.
func _prepare_yard() -> void:
	_is_saved = ChapterManager.novice_fate == ChapterManager.NoviceFate.SAVED
	lookout.can_zoom = _is_saved
	grille.visible = not _is_saved


## Пока игрок у пролома, молния молчит: во дворе должно быть темно, есть там кто-то или нет.
func _keep_dark() -> void:
	_is_here = _is_at_lookout()
	if _is_here:
		_lightning.hold(self)
	else:
		_lightning.release(self)


func _wait_for_look(delta: float) -> void:
	_silence = 0.0 if _hud.is_line_shown() else _silence + delta
	if not _is_here or _silence < silence_sec:
		_look_time = 0.0
		return
	if not _is_saved:
		_look_time = _look_time + delta if lookout.is_gazing() else 0.0
		if _look_time >= empty_look_sec - lookout.dwell_sec:
			_flash(empty_sec)
	elif lookout.amount >= start_zoom:
		_set_phase(Phase.WALKING)
		_yaw = _get_heading()
		_novice.pose(&"limp_walk")
		_walk(walk_speed, 0.0)
		show()


## Огонька больше нет. Вспышка показывает то, что осталось: кресты, склеп, ограду и открытую арку. Кто уже отошёл от пролома, её не ждёт.
func _flash_after_him() -> void:
	if not _is_here:
		_finish()
	elif _phase_time >= gone_flash_sec and lookout.is_gazing() or _phase_time >= gone_flash_sec + gone_wait_sec:
		AudioManager.thunder.next_delay = gone_thunder_sec
		_flash(gone_dark_sec)


func _flash(dark_sec: float) -> void:
	_dark_sec = dark_sec
	_set_phase(Phase.EMPTY)
	_lightning.strike()


func _is_at_lookout() -> bool:
	var offset := lookout.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length() <= zone_radius


func _finish() -> void:
	_lightning.release(self)
	_set_phase(Phase.OVER)
	set_physics_process(false)


## Клип идёт ровно настолько, насколько он прошёл: стопы не скользят.
func _walk(speed: float, delta: float) -> void:
	_way += speed * delta
	_yaw = rotate_toward(_yaw, _get_heading(), turn_speed * delta)
	if phase == Phase.LEAVING:
		_novice.pose(&"stoop_walk")
	_novice.advance(delta * speed / clip_speed)
	_place(0.0)
	# За аркой фонарь двор уже не освещает: ограда закрыла его
	_shine(1.0 - smoothstep(_arch_way + lamp_fade_after, _path.get_baked_length(), _way))


## У порога он оборачивается к башне и приподнимает фонарь.
func _look_back(delta: float) -> void:
	var raised := smoothstep(raise_times.x, raise_times.y, _phase_time) * (1.0 - smoothstep(raise_times.z, pause_sec, _phase_time))
	_novice.advance(0.0)
	_place(raised)
	_shine(1.0)


func _get_heading() -> float:
	var ahead := _path.sample_baked(_way + 0.3) - _path.sample_baked(_way - 0.3)
	return atan2(ahead.x, ahead.z)


func _place(raised: float) -> void:
	global_position = _path.sample_baked(_way)
	rotation.y = _yaw + deg_to_rad(look_back_deg) * raised
	_novice.raise_lantern(raised)
	# Фонарь висит на руке отвесно
	_lantern.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), _novice.lantern_hand.global_position)


func _shine(lamp_ratio: float) -> void:
	var tremble := 1.0 - flicker * (0.5 + 0.5 * sin(_phase_time * 17.0 + 2.0 * sin(_phase_time * 7.3)))
	var strength := 1.0 if phase != Phase.WALKING else smoothstep(0.0, fade_in_sec, _phase_time)
	_flame.set_instance_shader_parameter(&"strength", strength * tremble)
	_lamp.light_energy = _lamp_energy * strength * tremble * lamp_ratio
