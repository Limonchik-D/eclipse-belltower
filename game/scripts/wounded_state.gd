class_name WoundedState
extends Node
## Рана в Акте V: герой еле идёт, края кадра пульсируют в такт хромоте, дыхание сбито. Бежать он не может, только хрипло выдыхает.

@export_group("Алые края кадра")
## Сила штриховки в покое, прибавка на шаг раненой ногой и на полную боль.
@export_range(0.0, 1.0) var rest_strength: float = 0.05
@export_range(0.0, 1.0) var limp_strength: float = 0.13
@export_range(0.0, 1.0) var pain_strength: float = 0.70
@export var pulse_response: float = 5.0
## За сколько секунд отпускает приступ боли.
@export var pain_fade_sec: float = 3.0
@export_group("Дыхание")
@export var breath_rest_db: float = -17.0
@export var breath_walk_db: float = -11.0
@export var breath_effort_db: float = -4.0
@export var breath_response: float = 1.6
## Дышит неровно: насколько гуляет темп и сколько раз в секунду.
@export var breath_unevenness: float = 0.09
@export var breath_drift_hz: Vector2 = Vector2(0.17, 0.41)
@export var breath_effort_pitch: float = 0.16
@export_group("Попытка бежать")
@export var gasp_event: StringName = &"TiredGasp"
@export var gasp_cooldown_sec: float = 2.5

## Как тяжело герою: 0 — идёт сам, 1 — тянет плиту.
var effort: float = 0.0
## Приступ боли: 1 сразу после удара, дальше гаснет сам.
var pain: float = 0.0
var gasp_count: int = 0

var _player: PlayerController
var _pulse: float = 0.0
var _time: float = 0.0
var _gasp_left: float = 0.0

@onready var _vignette: ShaderMaterial = ($Vignette/Frame as ColorRect).material
@onready var _breath: AudioStreamPlayer = $Breath


func _ready() -> void:
	set_process(false)


func setup(player: PlayerController) -> void:
	_player = player
	_player.set_weak(true)
	_player.sprint_refused.connect(_gasp)
	_breath.volume_db = breath_rest_db
	_breath.play()
	set_process(true)


## Герой уходит из акта: рука чиста, шаг обычный.
func release() -> void:
	if _player != null:
		_player.sprint_refused.disconnect(_gasp)
		_player.clear_act_state()


func _process(delta: float) -> void:
	_time += delta
	_gasp_left = maxf(0.0, _gasp_left - delta)
	pain = maxf(0.0, pain - delta / pain_fade_sec)
	_pulse = lerpf(_pulse, _player.limp, 1.0 - exp(-pulse_response * delta))
	_vignette.set_shader_parameter(&"strength", clampf(rest_strength + limp_strength * _pulse + pain_strength * pain, 0.0, 1.0))

	var is_walking := Vector2(_player.velocity.x, _player.velocity.z).length() > 0.3
	var strain := maxf(effort, pain)
	var volume := lerpf(breath_walk_db if is_walking else breath_rest_db, breath_effort_db, strain)
	_breath.volume_db = lerpf(_breath.volume_db, volume, 1.0 - exp(-breath_response * delta))
	var drift := 0.6 * sin(TAU * breath_drift_hz.x * _time) + 0.4 * sin(TAU * breath_drift_hz.y * _time + 1.0)
	_breath.pitch_scale = 1.0 + breath_unevenness * drift + breath_effort_pitch * strain


func _gasp() -> void:
	if _gasp_left > 0.0:
		return
	_gasp_left = gasp_cooldown_sec
	gasp_count += 1
	AudioManager.play(gasp_event)
