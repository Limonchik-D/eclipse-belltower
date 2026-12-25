class_name BellringerSighting
extends Node
## Мысль героя о Звонаре. Встреча запоминается сразу, а мысль ждёт, пока герой в безопасности и экран свободен. Один раз за акт.

@export_multiline var thought: String = ""
## Раньше стольких секунд мысль не звучит: экран занят входом в неф и титром акта.
@export var start_delay: float = 8.0
@export_group("Встреча")
## Звонарь в кадре и не за стеной: не дальше стольких метров и не меньше стольких секунд.
@export var sight_distance: float = 12.0
@export var sight_sec: float = 0.4
## Молния показывает его издалека, хватает одной вспышки.
@export var flash_distance: float = 30.0
## Ближе этого на том же этаже герой слышит его и не глядя.
@export var near_distance: float = 7.0
@export var same_floor_height: float = 2.5
## Куда смотреть на Звонаря: высота груди над его ступнями.
@export var chest_height: float = 1.4
@export_flags_3d_physics var sight_blockers: int = 1
@export_group("Мысль")
## Сколько секунд Звонарь уже спокоен.
@export var calm_sec: float = 1.0

var is_met: bool = false

var _player: PlayerController
var _hud: GameHud
var _bellringer: FacelessBellringer
var _time: float = 0.0
var _sight_time: float = 0.0
var _calm_time: float = 0.0


func _ready() -> void:
	set_physics_process(false)


func begin(player: PlayerController, hud: GameHud, bellringer: FacelessBellringer, lightning: LightningController) -> void:
	_player = player
	_hud = hud
	_bellringer = bellringer
	lightning.flashed.connect(_on_lightning_flashed)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time += delta
	if not _player.controls_enabled:
		_calm_time = 0.0
		return
	if not is_met:
		_watch(delta)
		return
	_calm_time = _calm_time + delta if _bellringer.ai_state == FacelessBellringer.AIState.PATROL else 0.0
	if _time < start_delay or _calm_time < calm_sec or not _is_screen_free():
		return
	set_physics_process(false)
	_hud.show_thought(thought)


func _watch(delta: float) -> void:
	var offset := _bellringer.global_position - _player.global_position
	_sight_time = _sight_time + delta if _is_in_view(sight_distance) else 0.0
	is_met = _sight_time >= sight_sec or (offset.length() <= near_distance and absf(offset.y) <= same_floor_height)


func _on_lightning_flashed() -> void:
	if _player.controls_enabled and _is_in_view(flash_distance):
		is_met = true


func _is_in_view(distance: float) -> bool:
	var camera := get_viewport().get_camera_3d()
	var chest := _bellringer.global_position + Vector3.UP * chest_height
	if camera.global_position.distance_to(chest) > distance or not camera.is_position_in_frustum(chest):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, chest, sight_blockers)
	query.exclude = [_player.get_rid(), _bellringer.get_rid()]
	return camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Ни титра, ни другой строки, и игрок не читает и ничего не держит.
func _is_screen_free() -> bool:
	return not (_hud.is_line_shown() or _hud.act_title.visible or _hud.hold_ring.visible or _player.is_reading)
