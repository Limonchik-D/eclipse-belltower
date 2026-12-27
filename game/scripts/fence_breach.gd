class_name FenceBreach
extends Node3D
## Выход 3Б: брешь в кованой ограде. С земли до края не достать; игрок подтаскивает плиту, встаёт на неё и перелезает через погнутые пики.
## Позы камеры — маркеры Eyes, места — остальные маркеры сцены.

## Идёт сцена: управление на это время забирает акт.
signal scene_started
signal scene_ended
## Осмотрел брешь без опоры под ноги.
signal inspected
## Герой встал на дороге.
signal climbed

@export_group("Подсказки")
@export var prompt_inspect: String = "{interact} — осмотреть брешь"
@export_group("Плита")
## Шаг в сторону с плитой, подъём её края и удар о цоколь, с.
@export var place_lift_sec: float = 1.05
@export var place_fall_sec: float = 0.18
@export var place_rest_sec: float = 0.35
## На сколько метров край плиты проносят над цоколем.
@export var place_clearance: float = 0.28
@export var place_shake: float = 0.4
@export_group("Перелаз")
## Пока E удерживают, герой уже встаёт на плиту: взгляд поднимается на столько метров.
@export var hold_rise: float = 0.25
## К какой секунде камера приходит в каждую позу из Eyes.
@export var eye_times: PackedFloat32Array = PackedFloat32Array([0.8, 1.4, 1.65, 2.0, 2.6, 2.9, 3.7, 4.6, 5.1, 6.0])
@export var slab_knock_at: float = 0.55
@export var hush_at: float = 1.4
@export var pain_at: float = 1.65
@export var pain_shake: float = 1.0
@export var pike_blood_at: float = 2.1
@export var fall_at: float = 2.9
@export var fall_shake: float = 0.85
## Темнота смыкается от краёв за fall_at и держится столько секунд.
@export var black_sec: float = 0.45
@export var black_open_sec: float = 1.3
## Насколько тише дождь: перед срывом и оглушённому, дБ.
@export var hush_db: float = -16.0
@export var hush_return_sec: float = 2.2
## Узкая тёмная рамка и полная чернота для edge_start шейдера рамки.
@export var black_edges: Vector2 = Vector2(1.2, -6.0)

var is_over: bool = false

var _player: PlayerController
var _wounded: WoundedState
var _rain: AudioStreamPlayer
var _rain_db: float = 0.0
var _hold_height: float = 0.0
var _hold_tween: Tween
var _tween: Tween
var _eye_from: Transform3D

@onready var slab: DragSlab = $GraveSlab
@onready var _inspect_handle: TapHandle = $InspectHandle
@onready var _climb_handle: HoldHandle = $ClimbHandle
@onready var _climb_shape: CollisionShape3D = $ClimbHandle/Col
@onready var _zone: CollisionShape3D = $DragZone/Col
@onready var _place_spot: Marker3D = $SlabPlaceSpot
@onready var _aside_spot: Marker3D = $AsideSpot
@onready var _over_spot: Marker3D = $ClimbOverSpot
@onready var _slab_block: CollisionShape3D = $SlabBlock/Col
@onready var _eyes: Array[Node] = $Eyes.get_children()
@onready var _plinth_blood: Node3D = $Blood/Plinth
@onready var _pike_blood: Node3D = $Blood/Pikes
@onready var _drop_sound: AudioStreamPlayer3D = $SlabDrop
@onready var _pain_sound: AudioStreamPlayer = $ClimbPain
@onready var _fall_sound: AudioStreamPlayer = $MudFall
@onready var _black: ColorRect = $Blackout/Frame


func _ready() -> void:
	slab.place_requested.connect(_place_slab)
	_inspect_handle.struck.connect(inspected.emit)
	_climb_handle.strained.connect(_rise)
	_climb_handle.released.connect(_step_back)
	_climb_handle.finished.connect(_climb)
	_climb_shape.disabled = true
	_plinth_blood.hide()
	_pike_blood.hide()
	_black.hide()


## is_needed — арка заперта, и выйти можно только здесь.
func setup(player: PlayerController, wounded: WoundedState, ground: VisibleGround, rain: AudioStreamPlayer, is_needed: bool) -> void:
	_player = player
	_wounded = wounded
	_rain = rain
	slab.is_useless = not is_needed
	slab.setup(player, wounded, ground, _zone, _place_spot.global_position)
	_inspect_handle.prompt = prompt_inspect if is_needed else ""


## Герой отступает вбок, поднимает край плиты и роняет его на цоколь.
func _place_slab() -> void:
	scene_started.emit()
	_inspect_handle.prompt = ""
	var from := slab.global_transform
	var to := _place_spot.global_transform
	# Любым концом вперёд: поворачивать плиту на месте герой не станет
	if to.basis.x.dot(from.basis.x) < 0.0:
		to = to * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var above := to
	above.origin.y += place_clearance
	var aside := _aside_spot.global_position
	aside.y = _player.global_position.y
	_player.steer_look(_place_spot.global_position, place_lift_sec)
	_wounded.effort = 1.0
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(_player, "global_position", aside, place_lift_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_method(_carry_slab.bind(from, above), 0.0, 1.0, place_lift_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_carry_slab.bind(above, to), 0.0, 1.0, place_fall_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_land_slab)
	_tween.tween_interval(place_rest_sec)
	_tween.tween_callback(scene_ended.emit)


func _carry_slab(ratio: float, from: Transform3D, to: Transform3D) -> void:
	slab.global_transform = from.interpolate_with(to, ratio)


func _land_slab() -> void:
	slab.fix()
	_slab_block.disabled = false
	_climb_shape.disabled = false
	_wounded.effort = 0.0
	_drop_sound.play()
	_player.add_camera_shake(place_shake)


## E держат: герой ставит ногу на плиту.
func _rise(ratio: float) -> void:
	_kill(_hold_tween)
	if _hold_height == 0.0:
		_hold_height = _player.head.position.y
	_player.head.position.y = _hold_height + hold_rise * smoothstep(0.0, 1.0, ratio)
	_wounded.effort = ratio


func _step_back() -> void:
	if _hold_height == 0.0 or is_over:
		return
	_wounded.effort = 0.0
	_hold_tween = create_tween()
	_hold_tween.tween_property(_player.head, "position:y", _hold_height, 0.3).set_trans(Tween.TRANS_SINE)
	# Исходная высота забывается только внизу: иначе частые нажатия поднимали бы голову всё выше
	_hold_tween.tween_property(self, "_hold_height", 0.0, 0.0)


## Перевалиться через пики, сорваться, упасть в грязь и подняться. Позы головы — маркеры Eyes.
func _climb() -> void:
	is_over = true
	_climb_handle.is_done = true
	scene_started.emit()
	_eye_from = _player.camera.global_transform
	_rain_db = _rain.volume_db
	_wounded.effort = 1.0
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_move_eyes, 0.0, eye_times[-1], eye_times[-1])
	_tween.parallel().tween_callback(_drop_sound.play).set_delay(slab_knock_at)
	_tween.parallel().tween_property(_rain, "volume_db", _rain_db + hush_db, pain_at - hush_at).set_delay(hush_at)
	_tween.parallel().tween_callback(_tear_hands).set_delay(pain_at)
	_tween.parallel().tween_callback(_pike_blood.show).set_delay(pike_blood_at)
	_tween.parallel().tween_callback(_hit_mud).set_delay(fall_at)
	_tween.parallel().tween_method(_close_eyes, 0.0, 1.0, 0.12).set_delay(fall_at)
	_tween.parallel().tween_method(_close_eyes, 1.0, 0.0, black_open_sec).set_delay(fall_at + black_sec).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_rain, "volume_db", _rain_db, hush_return_sec).set_delay(fall_at + black_sec)
	_tween.tween_callback(_stand_up)


## Дождь, рамка и поза зависят только от времени сцены: сколько бы ни длился кадр, порядок не собьётся.
func _move_eyes(time: float) -> void:
	var from := _eye_from
	var began := 0.0
	for i: int in eye_times.size():
		var to := (_eyes[i] as Marker3D).global_transform
		if time <= eye_times[i] or i == eye_times.size() - 1:
			var ratio := smoothstep(0.0, 1.0, clampf((time - began) / maxf(eye_times[i] - began, 0.001), 0.0, 1.0))
			_set_eyes(from.interpolate_with(to, ratio))
			return
		from = to
		began = eye_times[i]


## Глаза в точке: тело под ними, поворот — у тела, наклон и крен — у головы.
func _set_eyes(eyes: Transform3D) -> void:
	var turn := eyes.basis.get_euler()
	_player.global_position = Vector3(eyes.origin.x, _over_spot.global_position.y, eyes.origin.z)
	_player.rotation = Vector3(0.0, turn.y, 0.0)
	_player.set_head_pose(eyes.origin.y - _over_spot.global_position.y, turn.x, turn.z)


func _tear_hands() -> void:
	_plinth_blood.show()
	_pain_sound.play()
	_wounded.pain = 1.0
	_player.add_camera_shake(pain_shake)


func _hit_mud() -> void:
	_fall_sound.play()
	_wounded.pain = 1.0
	_player.add_camera_shake(fall_shake)


func _close_eyes(amount: float) -> void:
	_black.visible = amount > 0.0
	(_black.material as ShaderMaterial).set_shader_parameter(&"edge_start", lerpf(black_edges.x, black_edges.y, amount * amount))


func _stand_up() -> void:
	_wounded.effort = 0.0
	_player.velocity = Vector3.ZERO
	scene_ended.emit()
	climbed.emit()


func _kill(tween: Tween) -> void:
	if tween != null:
		tween.kill()
