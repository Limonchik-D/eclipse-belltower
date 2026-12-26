class_name NoviceLight
extends Node3D
## Такт 2 на крыше, живой огонёк. Спасённый Послушник с фонарём выходит из-за склепа, хромая, идёт вдоль ограды к дренажной арке, медлит и уходит.
## Кого не спасли, того во дворе нет: темнота та же, только никто не идёт. Герой молчит в обоих случаях.

enum Phase { WAITING, WALKING, PAUSED, LEAVING, EMPTY, OVER }

## Место у пролома в парапете: отсюда виден двор.
@export var lookout: Marker3D
## Маршрут по порядку: начало за склепом, повороты, предпоследняя точка — порог арки, последняя — за оградой.
@export var route: Array[Marker3D]
@export_group("Взгляд вниз")
@export var zone_radius: float = 2.8
@export var look_angle_deg: float = 38.0
@export var look_sec: float = 0.5
## Мысль о горгулье должна уйти с экрана раньше, чем появится огонёк.
@export var silence_sec: float = 1.0
## Столько во дворе темно, если идти некому. Молния ждёт.
@export var empty_sec: float = 14.0
@export_group("Хромота")
## Здоровый шаг короткий по времени и широкий, больной — долгий и мелкий.
@export var good_step_sec: float = 0.5
@export var good_step_length: float = 0.75
@export var good_step_dip: float = 0.08
@export var lame_step_sec: float = 0.85
@export var lame_step_length: float = 0.45
@export var lame_step_dip: float = 0.3
@export_group("Огонёк")
@export var fade_in_sec: float = 0.4
@export var flicker: float = 0.1
@export var pause_sec: float = 1.9
@export var breath_delay_sec: float = 0.5
@export var breath_boost_db: float = -10.0

var phase: Phase = Phase.WAITING

var _player: PlayerController
var _hud: GameHud
var _lightning: LightningController
var _path := Curve3D.new()
var _arch_way: float = 0.0
var _phase_time: float = 0.0
var _walk_time: float = 0.0
var _look_time: float = 0.0
var _silence: float = 0.0
var _has_breathed: bool = false
var _is_here: bool = false

@onready var _flame: MeshInstance3D = $Flame
@onready var _lamp: OmniLight3D = $Lamp
@onready var _lamp_energy: float = _lamp.light_energy


func _ready() -> void:
	hide()
	set_physics_process(false)


func setup(player: PlayerController, hud: GameHud, lightning: LightningController) -> void:
	_player = player
	_hud = hud
	_lightning = lightning
	for i: int in route.size():
		if i == route.size() - 1:
			_arch_way = _path.get_baked_length()
		_path.add_point(route[i].global_position)
	set_physics_process(true)


func is_shining() -> bool:
	return phase in [Phase.WALKING, Phase.PAUSED, Phase.LEAVING]


func _physics_process(delta: float) -> void:
	_phase_time += delta
	match phase:
		Phase.WAITING:
			_wait_for_look(delta)
		Phase.WALKING:
			_walk(delta)
			if _get_way() >= _arch_way:
				_set_phase(Phase.PAUSED)
		Phase.PAUSED:
			_shine(1.0)
			if not _has_breathed and _phase_time >= breath_delay_sec:
				_has_breathed = true
				if _is_at_lookout():
					AudioManager.play(&"ThoughtAccent", breath_boost_db)
			if _phase_time >= pause_sec:
				_set_phase(Phase.LEAVING)
		Phase.LEAVING:
			_walk(delta)
			if _get_way() >= _path.get_baked_length():
				hide()
				_finish()
		Phase.EMPTY:
			if _phase_time >= empty_sec:
				_finish()


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0


## Пока игрок у пролома, молния молчит: во дворе должно быть темно, есть там кто-то или нет.
func _wait_for_look(delta: float) -> void:
	var is_here := _is_at_lookout()
	if is_here != _is_here:
		_is_here = is_here
		_lightning.is_held = is_here
	_silence = 0.0 if _hud.is_line_shown() else _silence + delta
	var camera := _player.camera
	var to_start := route[0].global_position - camera.global_position
	var is_looking := is_here and not _player.is_reading and rad_to_deg((-camera.global_basis.z).angle_to(to_start)) <= look_angle_deg
	_look_time = _look_time + delta if is_looking else 0.0
	if _look_time < look_sec or _silence < silence_sec:
		return
	if ChapterManager.novice_fate == ChapterManager.NoviceFate.SAVED:
		# Сначала фаза: по ней огонёк разгорается с нуля
		_set_phase(Phase.WALKING)
		_walk(0.0)
		show()
	else:
		_set_phase(Phase.EMPTY)


func _is_at_lookout() -> bool:
	var offset := lookout.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length() <= zone_radius


func _finish() -> void:
	_lightning.is_held = false
	_set_phase(Phase.OVER)
	set_physics_process(false)


## Пройдено по маршруту, м. Больная нога тянет: рывок, задержка, рывок.
func _get_way() -> float:
	var cycle := good_step_sec + lame_step_sec
	var time := fmod(_walk_time, cycle)
	var way := floorf(_walk_time / cycle) * (good_step_length + lame_step_length)
	way += good_step_length * smoothstep(0.0, good_step_sec, time)
	return way + lame_step_length * smoothstep(good_step_sec, cycle, time)


func _walk(delta: float) -> void:
	_walk_time += delta
	var time := fmod(_walk_time, good_step_sec + lame_step_sec)
	var is_lame := time >= good_step_sec
	var ratio := (time - good_step_sec) / lame_step_sec if is_lame else time / good_step_sec
	# Проседает сразу, выпрямляется медленно
	var dip := (lame_step_dip if is_lame else good_step_dip) * sin(PI * sqrt(ratio))
	var way := _get_way()
	global_position = _path.sample_baked(way) + Vector3.DOWN * dip
	# За аркой фонарь двор уже не освещает: ограда закрыла его
	var gone := smoothstep(_arch_way, _path.get_baked_length(), way)
	_shine(1.0 - gone)


func _shine(lamp_ratio: float) -> void:
	var tremble := 1.0 - flicker * (0.5 + 0.5 * sin(_phase_time * 17.0 + 2.0 * sin(_phase_time * 7.3)))
	var strength := 1.0 if phase != Phase.WALKING else smoothstep(0.0, fade_in_sec, _phase_time)
	_flame.set_instance_shader_parameter(&"strength", strength * tremble)
	_lamp.light_energy = _lamp_energy * strength * tremble * lamp_ratio
