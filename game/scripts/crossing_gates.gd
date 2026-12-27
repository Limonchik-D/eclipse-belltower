class_name CrossingGates
extends Node3D
## Врата Средокрестия в конце нефа. Их держат три цепи печатей и кодовый засов, порядок любой.
## Когда открывать, решает акт: Врата знают только про свой засов.

signal gates_opening
## Игрок подошёл к засову или отошёл от него: на это время акт останавливает его шаг.
signal reading_changed(is_reading: bool)
## Код верный, брус ушёл из скобы.
signal bolt_drawn
## Игрок снова осматривает засов, который уже отодвинут.
signal drawn_bolt_inspected
## Лязг заклинившего засова, который могут услышать враги. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)

@export var prompt_lock: String = "{interact} — осмотреть засов"
@export var open_angle_deg: float = 94.0
@export var open_duration: float = 3.6
@export_group("Засов")
## Знаки плит на трёх дисках, от 1 до 6. Акт берёт их из головоломки Розы.
@export var code: Array[int] = [3, 6, 1]
@export var jam_noise_radius: float = 8.0
@export var disc_turn_duration: float = 0.16
## На сколько метров брус уходит из скобы и за сколько секунд.
@export var bolt_travel: float = 0.42
@export var bolt_duration: float = 0.55

var is_open: bool = false
var is_bolt_drawn: bool = false

var _chain_initial_transforms: Dictionary[Node3D, Transform3D] = {}
var _door_tween: Tween
var _chain_tweens: Array[Tween] = []
var _disc_steps: Array[int] = [0, 0, 0]

@onready var left_pivot: Node3D = $LeftDoorPivot
@onready var right_pivot: Node3D = $RightDoorPivot
@onready var left_body: StaticBody3D = $LeftDoorPivot/LeftDoorBody
@onready var right_body: StaticBody3D = $RightDoorPivot/RightDoorBody
@onready var chains_container: Node3D = $SealChains
@onready var grind_sfx: AudioStreamPlayer3D = $DoorGrindSfx
@onready var door_dust: GPUParticles3D = $DoorDustParticles
@onready var code_lock: GateCodeLock = $GateCodeLock
@onready var _lock_model: Node3D = $RightDoorPivot/RightDoorBody/CodeLock
@onready var _bolt: Node3D = $RightDoorPivot/RightDoorBody/CodeLock/Bolt
@onready var _jam_sfx: AudioStreamPlayer3D = $LockJamSfx
@onready var _open_sfx: AudioStreamPlayer3D = $LockOpenSfx


func _ready() -> void:
	for chain: Node3D in chains_container.get_children():
		_chain_initial_transforms[chain] = chain.transform
	code_lock.dial_turned.connect(_on_dial_turned)
	code_lock.code_tried.connect(_on_code_tried)
	code_lock.closed.connect(reading_changed.emit.bind(false))


func get_interact_prompt() -> String:
	return "" if is_open else prompt_lock


func interact() -> void:
	if is_open:
		return
	if is_bolt_drawn:
		drawn_bolt_inspected.emit()
		return
	reading_changed.emit(true)
	code_lock.open()


func release_chain(broken_count: int) -> void:
	var chain := chains_container.get_node_or_null("SealChain%d" % broken_count) as Node3D
	if chain == null or not chain.visible:
		return
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_chain_tweens.append(tween)
	tween.tween_property(chain, "position:y", chain.position.y - 2.6, 0.45)
	tween.tween_property(chain, "rotation:z", chain.rotation.z + 0.35, 0.45)
	tween.chain().tween_callback(chain.hide)


func unlock_and_open() -> void:
	if is_open:
		return
	_mark_open()
	gates_opening.emit()
	grind_sfx.play()
	door_dust.emitting = true

	var angle := deg_to_rad(open_angle_deg)
	_door_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Створки уходят внутрь, в проход (-Z): в неф им не дают открыться откосы портала
	_door_tween.tween_property(left_pivot, "rotation:y", angle, open_duration)
	_door_tween.tween_property(right_pivot, "rotation:y", -angle, open_duration)


## Створки сразу распахнуты, без грохота и молнии: так Врата встречают игрока, который умер уже после их открытия.
func open_silently() -> void:
	_mark_open()
	left_pivot.rotation.y = deg_to_rad(open_angle_deg)
	right_pivot.rotation.y = -deg_to_rad(open_angle_deg)


func _mark_open() -> void:
	is_open = true
	code_lock.close()
	for chain: Node3D in _chain_initial_transforms:
		chain.hide()


## Возвращаются цепи всех печатей, кроме закреплённых: их released_count, и они уже упали. Отодвинутый засов остаётся отодвинутым: код игрок уже знает.
func reset_gates(released_count: int = 0) -> void:
	if _door_tween != null:
		_door_tween.kill()
	for tween: Tween in _chain_tweens:
		tween.kill()
	_chain_tweens.clear()
	is_open = false
	left_pivot.rotation.y = 0.0
	right_pivot.rotation.y = 0.0
	door_dust.emitting = false
	grind_sfx.stop()
	for chain: Node3D in _chain_initial_transforms:
		chain.transform = _chain_initial_transforms[chain]
		chain.show()
	for index: int in range(1, released_count + 1):
		(chains_container.get_node("SealChain%d" % index) as Node3D).hide()


## Диск на створке крутится вместе с диском в окне.
func _on_dial_turned(dial: int, direction: int) -> void:
	_disc_steps[dial] += direction
	var disc := _lock_model.get_node("Disc%d" % (dial + 1)) as Node3D
	create_tween().tween_property(disc, "rotation:z", _disc_steps[dial] * TAU / 6.0, disc_turn_duration)


func _on_code_tried(tried: Array[int]) -> void:
	if tried != code:
		_jam_sfx.play()
		code_lock.show_jammed()
		noise_made.emit(_lock_model.global_position, jam_noise_radius)
		return
	is_bolt_drawn = true
	_open_sfx.play()
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(_bolt, "position:x", _bolt.position.x + bolt_travel, bolt_duration)
	code_lock.show_accepted()
	bolt_drawn.emit()
