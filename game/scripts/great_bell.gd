class_name GreatBell
extends Node3D
## Погребальный колокол на раме над колодцем. Держат его двое: клин на северо-западном столбе тянет тягу к скобе на оси,
## главный штифт сквозь серьгу держит маховик. Клин выбит — колокол качается в прорези серьги. Штифт выбит — всё падает в колодец.
## Когда и что можно бить, решает BelfryDuel.

## Губа колокола проломила настил под звонарём.
signal deck_broken
## Обломок рамы долетел до двери на крышу.
signal door_hit
signal landed

@export_group("Качание")
## Размах на ветру: пока держит клин, без него и пока звонят, град.
@export var sway_wedged_deg: float = 0.0
@export var sway_loose_deg: float = 1.5
@export var sway_ringing_deg: float = 3.8
## Звонят, а клин ещё держит раму: колокол едва ходит.
@export var sway_ringing_wedged_deg: float = 0.7
@export var sway_period: float = 2.7
@export var sway_damping: float = 1.6
@export_group("Клин")
## На сколько клин выходит за время удержания и насколько тяга подпрыгивает, когда он вылетел.
@export var wedge_pull: float = 0.14
@export var wedge_drop_duration: float = 0.5
@export var tie_jump: float = 0.11
@export_group("Верёвка")
## На сколько звонарь тянет верёвку вниз, за сколько секунд и за сколько она возвращается. Те же числа в клипе ring_bell.
@export var rope_pull: float = 0.3
@export var rope_pull_sec: Vector2 = Vector2(0.65, 1.15)
@export_group("Штифт поддаётся")
## Белый отблеск на металле, пока звонарь под колоколом: период пульса и он же, когда окно вот-вот закроется.
@export var glint_period: float = 1.35
@export var glint_last_period: float = 0.68
@export var glint_last_sec: float = 2.7
@export var glint_range: Vector2 = Vector2(0.25, 1.0)
## Дрожь штифта, м, и сколько раз в секунду он вздрагивает.
@export var pin_tremble: float = 0.003
@export var pin_tremble_rate: float = 11.0
@export_group("Обрушение")
@export var pin_flight_duration: float = 0.55
## Насколько штифт выскакивает из проушины, прежде чем упасть.
@export var pin_kick: float = 0.7
## Штифт вылетел, а маховик ещё цепляется.
@export var fall_delay: float = 0.15
@export var fall_duration: float = 1.8
## Доля пути колокола, которую пролетают гири на цепях.
@export var weight_drop_ratio: float = 0.5
## Насколько маховик отстаёт от колокола и заваливается.
@export var wheel_lag: float = 0.9
@export var wheel_tilt_deg: float = 16.0
## Через столько после начала падения срывается обломок рамы.
@export var chunk_delay: float = 0.5
@export var chunk_flight_duration: float = 0.7
@export var chunk_drop_duration: float = 0.45
@export_group("Щепа настила")
## Губа колокола проломила настил: скорость кусков вниз, м/с. x — у тех, что под губой: их гонит сам колокол; y — у краевых, они опрокидываются следом.
@export var plank_down_speed: Vector2 = Vector2(9.5, 0.6)
## Куски, чья середина ближе этого к оси, лежат под губой, м.
@export var lip_radius: float = 1.25
## Скорость от центра, м/с, и момент, который опрокидывает куски изломом вниз.
@export var plank_out_speed: float = 0.2
@export var plank_spin: float = 26.0
## Разброс от куска к куску, доля.
@export_range(0.0, 1.0) var plank_scatter: float = 0.35
## Через столько секунд обломки замирают навсегда: физика больше ничего не стоит.
@export var debris_freeze_sec: float = 3.8
## Слои, о которые бьются обломки: только камень и полы. Игроку и колоколу они не мешают.
@export_flags_3d_physics var debris_mask: int = 1

var is_wedge_out: bool = false
var is_ringing: bool = false
var is_fallen: bool = false

var _sway_deg: float = 0.0
var _phase: float = 0.0
var _wedge_rest: Transform3D
var _tie_rest: Vector3
var _rope_rest: Vector3
var _rope_tween: Tween
var _pin_rest: Vector3
var _glint_phase: float = 0.0
var _is_pin_ready: bool = false
var _rng := RandomNumberGenerator.new()

@onready var wedge_handle: HoldHandle = $WedgeHandle
@onready var pin_handle: TapHandle = $PinHandle
@onready var _swing: Node3D = $Swing
@onready var _flywheel: Node3D = $Swing/Flywheel
@onready var _bell: Node3D = $Swing/Bell
@onready var _pin: Node3D = $Pin
@onready var _pin_meshes: Array[MeshInstance3D] = [$Pin/Iron, $Pin/Steel]
@onready var _wedge: Node3D = $Wedge
@onready var _tie: Node3D = $Tie/Rod
@onready var _rope: Node3D = $Rope
@onready var _weights: Array[Node3D] = [$WeightEast, $WeightWest]
@onready var _deck: Node3D = $Deck
## Куски настила: Seg01–Seg12 из act4_ringer_deck.glb. Где они лежат на дне в отладочном запуске — маркеры DebrisRest.
@onready var _segments: Array[Node] = $Deck.find_children("Seg*", "RigidBody3D")
@onready var _debris_rest: Node3D = $DebrisRest
@onready var _chunk: Node3D = $Chunk
@onready var _wreck: Marker3D = $Wreck
@onready var _wreck_shape: CollisionShape3D = $WreckBody/Col
@onready var _pin_floor: Marker3D = $PinFloor
@onready var _wedge_floor: Marker3D = $WedgeFloor
@onready var _chunk_peak: Marker3D = $ChunkPeak
@onready var _chunk_hit: Marker3D = $ChunkHit
@onready var _chunk_floor: Marker3D = $ChunkFloor
@onready var _sparks: GPUParticles3D = $PinHandle/Sparks
@onready var _dust: GPUParticles3D = $Deck/Dust
@onready var _creak_sfx: AudioStreamPlayer3D = $CreakSfx
@onready var _wedge_sfx: AudioStreamPlayer3D = $WedgeHandle/HitSfx
@onready var _pin_sfx: AudioStreamPlayer3D = $PinHandle/HitSfx
@onready var _snap_sfx: AudioStreamPlayer3D = $SnapSfx
@onready var _rope_sfx: AudioStreamPlayer3D = $Rope/PullSfx
@onready var _toll_sfx: AudioStreamPlayer3D = $Swing/TollSfx
@onready var _fall_sfx: AudioStreamPlayer3D = $Swing/FallSfx
@onready var _break_sfx: AudioStreamPlayer3D = $Deck/BreakSfx
@onready var _impact_sfx: AudioStreamPlayer3D = $Wreck/ImpactSfx


func _ready() -> void:
	_wedge_rest = _wedge.transform
	_tie_rest = _tie.position
	_rope_rest = _rope.position
	_pin_rest = _pin.position
	_rng.randomize()
	hide_pin_ready()


func _process(delta: float) -> void:
	_phase += delta * TAU / sway_period
	_sway_deg = lerpf(_sway_deg, _get_sway_target(), 1.0 - exp(-sway_damping * delta))
	_swing.rotation.x = deg_to_rad(_sway_deg) * sin(_phase)


## Перед новой попыткой схватки. После обрушения возвращать нечего: погибнуть уже не от кого.
func reset() -> void:
	is_wedge_out = false
	is_ringing = false
	_sway_deg = 0.0
	_wedge.transform = _wedge_rest
	_tie.position = _tie_rest
	_rope.position = _rope_rest
	hide_pin_ready()
	wedge_handle.is_done = false


## Панель отладки: колокол уже на дне колодца среди обломков настила, брус лежит у двери.
func lie_fallen() -> void:
	is_fallen = true
	is_wedge_out = true
	set_process(false)
	pin_handle.prompt = ""
	wedge_handle.is_done = true
	_swing.transform = _wreck.transform
	_pin.transform = _pin_floor.transform
	_wedge.transform = _wedge_floor.transform
	_tie.position = _tie_rest + Vector3.UP * tie_jump
	_chunk.transform = _chunk_floor.transform
	_chunk.show()
	for i: int in _segments.size():
		var segment := _segments[i] as RigidBody3D
		segment.collision_layer = 0
		segment.global_transform = (_debris_rest.get_child(i) as Node3D).global_transform
	for part: Node3D in [_rope] + _weights:
		part.hide()
	_wreck_shape.set_deferred(&"disabled", false)


## Клин выходит рывками, пока по нему бьют.
func loosen_wedge(ratio: float) -> void:
	_wedge.position = _wedge_rest.origin + Vector3.RIGHT * wedge_pull * ratio


func play_wedge_hit() -> void:
	_wedge_sfx.play()


func knock_wedge_out() -> void:
	is_wedge_out = true
	wedge_handle.is_done = true
	_creak_sfx.play()
	_snap_sfx.play()
	var fall := create_tween().set_parallel()
	fall.tween_property(_wedge, "position", _wedge_floor.position, wedge_drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(_wedge, "rotation", _wedge_floor.rotation, wedge_drop_duration)
	fall.tween_property(_tie, "position", _tie_rest + Vector3.UP * tie_jump, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Верёвка натянулась: звонарь взялся за неё.
func strain_rope() -> void:
	_rope_sfx.play()
	_creak_sfx.play()


## Один рывок верёвки: в нижней точке бьёт колокол.
func pull_rope() -> void:
	_rope_sfx.play()
	if _rope_tween != null:
		_rope_tween.kill()
	_rope_tween = create_tween()
	_rope_tween.tween_property(_rope, "position", _rope_rest + Vector3.DOWN * rope_pull, rope_pull_sec.x).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_rope_tween.tween_property(_rope, "position", _rope_rest, rope_pull_sec.y).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func toll() -> void:
	_toll_sfx.play()


## Звонарь под колоколом, клина нет: по кромке штифта ходит белый отблеск, сам он мелко дрожит. Вызывают каждый кадр, пока окно открыто.
func show_pin_ready(delta: float, seconds_left: float) -> void:
	if not _is_pin_ready:
		_is_pin_ready = true
		_creak_sfx.play()
	_glint_phase += delta * TAU / (glint_last_period if seconds_left <= glint_last_sec else glint_period)
	var glint := lerpf(glint_range.x, glint_range.y, 0.5 - 0.5 * cos(_glint_phase))
	for mesh: MeshInstance3D in _pin_meshes:
		mesh.set_instance_shader_parameter(&"shown", glint)
	_pin.position = _pin_rest + Vector3(0.0, sin(_glint_phase * pin_tremble_rate), cos(_glint_phase * pin_tremble_rate * 1.3)) * pin_tremble


func hide_pin_ready() -> void:
	_is_pin_ready = false
	_glint_phase = 0.0
	_pin.position = _pin_rest
	for mesh: MeshInstance3D in _pin_meshes:
		mesh.set_instance_shader_parameter(&"shown", 0.0)


func is_pin_glinting() -> bool:
	return _is_pin_ready


## Высота губы колокола в мире.
func get_lip_height() -> float:
	return _bell.global_position.y


## Через сколько секунд после удара по штифту губа колокола коснётся настила. Падение — твин с квадратичным разгоном.
func get_break_delay() -> float:
	return fall_delay + fall_duration * sqrt((get_lip_height() - _deck.global_position.y) / (_swing.position.y - _wreck.position.y))


## Штифт выбит: маховик срывается, цепи лопаются, колокол уходит в колодец и проламывает настил.
func collapse() -> void:
	is_fallen = true
	set_process(false)
	pin_handle.prompt = ""
	hide_pin_ready()
	_sparks.restart()
	_pin_sfx.play()
	var pin_flight := create_tween()
	pin_flight.tween_property(_pin, "position", _pin.position + Vector3.RIGHT * pin_kick, pin_flight_duration * 0.3)
	pin_flight.tween_property(_pin, "position", _pin_floor.position, pin_flight_duration * 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	pin_flight.parallel().tween_property(_pin, "rotation", _pin_floor.rotation, pin_flight_duration * 0.7)

	if _rope_tween != null:
		_rope_tween.kill()
	var fall := create_tween().set_parallel()
	fall.tween_callback(_snap_sfx.play).set_delay(fall_delay * 0.6)
	fall.tween_callback(_fall_sfx.play).set_delay(fall_delay)
	var drop := _wreck.position - _swing.position
	_fall(fall, _swing, drop)
	_fall(fall, _rope, drop)
	for weight: Node3D in _weights:
		_fall(fall, weight, Vector3.DOWN * absf(drop.y) * weight_drop_ratio)
	fall.tween_property(_swing, "rotation", _wreck.rotation, fall_duration).set_delay(fall_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_flywheel, "position:y", wheel_lag, fall_duration * 0.4).set_delay(fall_delay)
	fall.tween_property(_flywheel, "rotation:z", deg_to_rad(wheel_tilt_deg), fall_duration * 0.4).set_delay(fall_delay)
	fall.tween_property(_flywheel, "position:y", 0.0, fall_duration * 0.2).set_delay(fall_delay + fall_duration * 0.8)
	fall.tween_callback(_break_deck).set_delay(get_break_delay())
	fall.tween_callback(_throw_chunk).set_delay(fall_delay + chunk_delay)
	fall.chain().tween_callback(_land)


func _fall(tween: Tween, part: Node3D, drop: Vector3) -> void:
	tween.tween_property(part, "position", part.position + drop, fall_duration).set_delay(fall_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Губа колокола коснулась досок: замороженные куски становятся телами и летят в колодец, изломом вниз.
func _break_deck() -> void:
	_break_sfx.play()
	_dust.restart()
	for segment: RigidBody3D in _segments:
		var out := segment.global_position - _deck.global_position
		out.y = 0.0
		var down := plank_down_speed.x if out.length() < lip_radius else plank_down_speed.y
		out = out.normalized()
		segment.collision_layer = 0
		segment.collision_mask = debris_mask
		segment.freeze = false
		segment.apply_central_impulse((Vector3.DOWN * down + out * plank_out_speed * _scatter()) * segment.mass)
		segment.apply_torque_impulse(out.cross(Vector3.UP).rotated(Vector3.UP, _rng.randf_range(-plank_scatter, plank_scatter)) * plank_spin * _scatter())
	create_tween().tween_callback(_freeze_debris).set_delay(debris_freeze_sec)
	deck_broken.emit()


func _scatter() -> float:
	return 1.0 + _rng.randf_range(-plank_scatter, plank_scatter)


func _freeze_debris() -> void:
	for segment: RigidBody3D in _segments:
		segment.freeze = true


## Обломок рамы летит дугой в засов двери на крышу.
func _throw_chunk() -> void:
	_chunk.show()
	var half := chunk_flight_duration * 0.5
	var flight := create_tween()
	flight.tween_property(_chunk, "position", _chunk_peak.position, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flight.parallel().tween_property(_chunk, "rotation", _chunk_hit.rotation, chunk_flight_duration)
	flight.tween_property(_chunk, "position", _chunk_hit.position, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(door_hit.emit)
	flight.tween_property(_chunk, "position", _chunk_floor.position, chunk_drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	flight.parallel().tween_property(_chunk, "rotation", _chunk_floor.rotation, chunk_drop_duration)


func _land() -> void:
	# Последний звук колокола — удар о дно: прежний звон под ним обрывается
	_toll_sfx.stop()
	_impact_sfx.play()
	# Верёвка и цепи легли грудой под обломками: сверху их не видно
	_rope.hide()
	for weight: Node3D in _weights:
		weight.hide()
	_wreck_shape.set_deferred(&"disabled", false)
	landed.emit()


func _get_sway_target() -> float:
	if is_ringing:
		return sway_ringing_deg if is_wedge_out else sway_ringing_wedged_deg
	return sway_loose_deg if is_wedge_out else sway_wedged_deg
