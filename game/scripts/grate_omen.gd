class_name GrateOmen
extends Node3D
## Предзнаменование: Звонарь проходит по потолочной решётке колумбария над головой игрока. Одна проходка, без ИИ и без смерти.
## Фонарь открыт или игрок бежит — Звонарь замирает над прутьями, склоняет капюшон и бьёт в колокол. Закрыт — проходит мимо.
## Над пустым крылом он не звонит и не останавливается: игрок должен быть внутри колумбария и не дальше notice_radius.

## Проходка кончилась. was_seen — игрок видел его в проёме.
signal finished(result: Result, was_seen: bool)

enum Step { IDLE, WALKING, WAITING, STARING, DONE }
## Прошёл мимо, заметил огонь, услышал бег.
enum Result { PASSED, SAW_LIGHT, HEARD_STEPS }

@export var walk_speed: float = 1.7
@export_group("Ожидание у края")
## Если игрок не смотрит на решётку, Звонарь выходит на неё не сразу. Угол от взгляда до решётки, градусы.
@export var view_angle_deg: float = 60.0
## Дальше этого по полу край продуха закрывает капюшон.
@export var view_distance: float = 3.8
@export var max_wait: float = 12.0
@export_group("Звонарь смотрит вниз")
## Дальше этого по горизонтали он не замечает ни огня, ни бега.
@export var notice_radius: float = 11.0
## За сколько секунд опускается капюшон.
@export var bow_duration: float = 0.9
@export var max_bow_deg: float = 72.0
@export var max_turn_deg: float = 60.0
## Удар колокола: секунды от остановки.
@export var toll_time: float = 1.3
@export var stare_after_toll: float = 1.5
## Фонарь закрыли до удара — удара не будет, столько секунд он ещё ждёт.
@export var leave_delay_quiet: float = 1.0
## Фонарь закрыли после удара.
@export var leave_delay_closed: float = 0.5
@export_group("Решётка")
## Ближе этого до середины решётки шаг приходится на железо или на край рамы: прутья дрожат, сыплется пыль.
@export var iron_half_length: float = 2.4
## Шаг по камню у самого края тоже стряхивает пыль.
@export var dust_distance: float = 4.0
@export var shake_height: float = 0.012
@export var shake_duration: float = 0.35
## Насколько вздрагивает камера от шага по железу.
@export var camera_shake: float = 0.16
## Звон колокольчика на ходу: секунды от начала.
@export var chime_times: Array[float] = [1.6, 7.5]

var step: Step = Step.IDLE
var result: Result = Result.PASSED

var _player: PlayerController
var _time: float = 0.0
var _wait_time: float = 0.0
var _stare_time: float = 0.0
var _leave_at: float = 0.0
var _has_tolled: bool = false
var _is_light_gone: bool = false
var _was_seen: bool = false
var _chimes_played: int = 0
var _shake_tween: Tween

@onready var _walker: Node3D = $Walker
@onready var _visual: BellringerVisual = $Walker/BellringerModel
@onready var _head_point: Marker3D = $Walker/HeadPoint
@onready var _start_point: Marker3D = $Points/Start
@onready var _edge_point: Marker3D = $Points/Edge
@onready var _stop_point: Marker3D = $Points/Stop
@onready var _far_edge_point: Marker3D = $Points/FarEdge
@onready var _end_point: Marker3D = $Points/End
## Порог колумбария: по ту сторону — зал Крипты.
@onready var _threshold_point: Marker3D = $Points/Threshold
@onready var _grate: Node3D = $Grate
@onready var _grate_rest_y: float = _grate.position.y
@onready var _dust: GPUParticles3D = $Dust
@onready var _step_sfx: AudioStreamPlayer3D = $Walker/StepSfx
@onready var _iron_sfx: AudioStreamPlayer3D = $Walker/IronSfx
@onready var _chime_sfx: AudioStreamPlayer3D = $Walker/ChimeSfx
@onready var _alert_sfx: AudioStreamPlayer3D = $Walker/AlertSfx


func _ready() -> void:
	set_physics_process(false)
	_walker.hide()
	_visual.process_mode = Node.PROCESS_MODE_DISABLED
	_visual.footstep.connect(_on_footstep)


## Идёт ли проходка прямо сейчас.
func is_running() -> bool:
	return step in [Step.WALKING, Step.WAITING, Step.STARING]


func begin(player: PlayerController) -> void:
	if step != Step.IDLE:
		return
	_player = player
	_walker.global_transform = _start_point.global_transform
	_walker.reset_physics_interpolation()
	_walker.show()
	_visual.process_mode = Node.PROCESS_MODE_INHERIT
	_visual.set_state(BellringerVisual.State.PATROL)
	step = Step.WALKING
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time += delta
	if _chimes_played < chime_times.size() and _time >= chime_times[_chimes_played]:
		_chimes_played += 1
		if step == Step.WALKING and _is_player_near():
			_chime_sfx.play()
	match step:
		Step.WALKING:
			_walk(delta)
		Step.WAITING:
			_visual.animate(delta, 0.0, 0.0)
			_wait_time += delta
			if _is_grate_in_view() or _wait_time >= max_wait:
				step = Step.WALKING
		Step.STARING:
			_visual.animate(delta, 0.0, 0.0)
			_stare(delta)


func _walk(delta: float) -> void:
	_visual.animate(delta, walk_speed, 0.4)
	_visual.head_pitch = move_toward(_visual.head_pitch, 0.0, delta * deg_to_rad(max_bow_deg) / bow_duration)
	_visual.head_yaw = move_toward(_visual.head_yaw, 0.0, delta * deg_to_rad(max_turn_deg) / bow_duration)
	var before := _get_progress(_walker)
	_walker.global_position = _walker.global_position.move_toward(_end_point.global_position, walk_speed * delta)
	var now := _get_progress(_walker)
	var edge := _get_progress(_edge_point)
	var stop := _get_progress(_stop_point)
	if before < edge and now >= edge and not _is_grate_in_view():
		step = Step.WAITING
		return
	var is_on_grate := now >= stop and now <= _get_progress(_far_edge_point)
	if is_on_grate:
		_was_seen = _was_seen or _is_grate_in_view()
		if result == Result.PASSED and _is_player_near() and (_player.lantern_open or _player.is_sprinting):
			_start_staring()
			return
	if now >= _get_progress(_end_point) - 0.01:
		_finish()


func _start_staring() -> void:
	result = Result.SAW_LIGHT if _player.lantern_open else Result.HEARD_STEPS
	step = Step.STARING
	_stare_time = 0.0
	_leave_at = toll_time + stare_after_toll


## Капюшон следит за игроком. Закрытый фонарь или уход из крыла отпускает Звонаря раньше, бегом его уже не обмануть.
func _stare(delta: float) -> void:
	_stare_time += delta
	var to_player := _walker.global_transform.affine_inverse() * _player.camera.global_position - _head_point.position
	var turn := clampf(atan2(-to_player.x, -to_player.z), -deg_to_rad(max_turn_deg), deg_to_rad(max_turn_deg))
	var bow := clampf(atan2(-to_player.y, Vector2(to_player.x, to_player.z).length()), 0.0, deg_to_rad(max_bow_deg))
	var weight := 1.0 - exp(-3.0 * delta / bow_duration)
	_visual.head_yaw = lerpf(_visual.head_yaw, turn, weight)
	_visual.head_pitch = lerpf(_visual.head_pitch, bow, weight)
	var is_dark := result == Result.SAW_LIGHT and not _player.lantern_open
	if (is_dark or not _is_player_near()) and not _is_light_gone:
		_is_light_gone = true
		_leave_at = minf(_leave_at, _stare_time + (leave_delay_closed if _has_tolled else leave_delay_quiet))
	if not _has_tolled and not _is_light_gone and _stare_time >= toll_time:
		_has_tolled = true
		_alert_sfx.play()
		_visual.shake_bell()
		_player.add_camera_shake(camera_shake * 2.0)
	if _stare_time >= _leave_at:
		step = Step.WALKING


func _finish() -> void:
	step = Step.DONE
	set_physics_process(false)
	_walker.queue_free()
	finished.emit(result, _was_seen)


## Сколько метров пути от начала до узла.
func _get_progress(node: Node3D) -> float:
	var direction := _start_point.global_position.direction_to(_end_point.global_position)
	return (node.global_position - _start_point.global_position).dot(direction)


func _is_player_near() -> bool:
	var offset := _player.global_position - _walker.global_position
	return Vector2(offset.x, offset.z).length() <= notice_radius and _get_progress(_player) >= _get_progress(_threshold_point)


func _is_grate_in_view() -> bool:
	var camera := _player.camera
	var to_grate := _grate.global_position - camera.global_position
	if Vector2(to_grate.x, to_grate.z).length() > view_distance:
		return false
	return (-camera.global_basis.z).angle_to(to_grate) <= deg_to_rad(view_angle_deg)


func _on_footstep() -> void:
	_step_sfx.play()
	var distance := absf(_get_progress(_walker) - _get_progress(_grate))
	if distance <= dust_distance:
		_dust.restart()
	if distance > iron_half_length:
		return
	_iron_sfx.play()
	_player.add_camera_shake(camera_shake)
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(_shake_grate, 1.0, 0.0, shake_duration)


func _shake_grate(strength: float) -> void:
	_grate.position.y = _grate_rest_y + sin(strength * 40.0) * shake_height * strength
