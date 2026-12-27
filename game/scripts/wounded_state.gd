class_name WoundedState
extends Node
## Рана со звонницы Акта IV до конца игры: алые края кадра в такт хромоте, сбитое дыхание, хрип вместо бега.
## В схватке герой ещё подвижен (severity 0), на крыше и в башенке рана берёт своё, во двор Акта V он выходит обессиленным (severity 1).

@export_group("Алые края кадра")
## Сила штриховки в схватке, в покое у обессиленного и прибавка на шаг раненой ногой.
@export_range(0.0, 1.0) var fight_strength: float = 0.18
@export_range(0.0, 1.0) var rest_strength: float = 0.20
@export_range(0.0, 1.0) var limp_strength: float = 0.10
## Сила на полной боли: ранение, срыв лома, пики ограды. Выше неё края не поднимаются.
@export_range(0.0, 1.0) var pain_peak: float = 0.74
@export var pulse_response: float = 5.0
## За сколько секунд отпускает приступ боли.
@export var pain_fade_sec: float = 2.0
@export_group("Дыхание")
## Насколько тише дыхание, пока герой ещё держится.
@export var breath_fight_db: float = -9.0
@export var breath_rest_db: float = -17.0
@export var breath_walk_db: float = -11.0
@export var breath_effort_db: float = -4.0
@export var breath_response: float = 1.6
## Дышит неровно: насколько гуляет темп и сколько раз в секунду.
@export var breath_unevenness: float = 0.09
@export var breath_drift_hz: Vector2 = Vector2(0.17, 0.41)
@export var breath_effort_pitch: float = 0.16
## На рассвете прерывистое дыхание стихает до этого и уступает место ровному выдоху.
@export var calm_breath_db: float = -40.0
@export_group("Попытка бежать")
@export var gasp_event: StringName = &"TiredGasp"
@export var gasp_cooldown_sec: float = 2.5

## Насколько рана взяла своё: 0 — после удара, 1 — еле идёт. Меняет акт.
var severity: float = 0.0:
	set(value):
		severity = clampf(value, 0.0, 1.0)
		if _player != null:
			_player.weakness = severity
## Как тяжело герою: 0 — идёт сам, 1 — тянет плиту.
var effort: float = 0.0
## Приступ боли: 1 сразу после удара, дальше гаснет сам.
var pain: float = 0.0
var gasp_count: int = 0

var _player: PlayerController
var _pulse: float = 0.0
var _time: float = 0.0
var _gasp_left: float = 0.0
## 1 — боль отпустила.
var _calm: float = 0.0

@onready var _layer: CanvasLayer = $Vignette
@onready var _vignette: ShaderMaterial = ($Vignette/Frame as ColorRect).material
@onready var _breath: AudioStreamPlayer = $Breath


func _ready() -> void:
	set_process(false)


func setup(player: PlayerController, start_severity: float = 1.0) -> void:
	_player = player
	_player.set_lantern_bloody(true)
	_player.sprint_refused.connect(_gasp)
	severity = start_severity
	_player.is_weak = severity >= 1.0
	_calm = 0.0
	_breath.volume_db = breath_rest_db + lerpf(breath_fight_db, 0.0, severity)
	_breath.play()
	_layer.show()
	set_process(true)


## Бежать больше не выйдет.
func exhaust() -> void:
	if _player != null:
		_player.is_weak = true


## Рассвет: боль отступает, края кадра и дыхание успокаиваются. Хромать герой не перестаёт.
func soothe(seconds: float) -> void:
	create_tween().tween_property(self, "_calm", 1.0, seconds).set_trans(Tween.TRANS_SINE)


## Герой уходит из акта или снова цел: рука чиста, шаг обычный.
func release() -> void:
	if _player == null:
		return
	_player.sprint_refused.disconnect(_gasp)
	_player.clear_act_state()
	_player = null
	_breath.stop()
	_layer.hide()
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	_gasp_left = maxf(0.0, _gasp_left - delta)
	pain = maxf(0.0, pain - delta / pain_fade_sec)
	_pulse = lerpf(_pulse, _player.limp, 1.0 - exp(-pulse_response * delta))
	var ache := lerpf(fight_strength, rest_strength, severity) + limp_strength * severity * _pulse
	ache = lerpf(ache, pain_peak, pain)
	_vignette.set_shader_parameter(&"strength", clampf(ache * (1.0 - _calm), 0.0, 1.0))

	var is_walking := Vector2(_player.velocity.x, _player.velocity.z).length() > 0.3
	var strain := maxf(effort, pain)
	var volume := lerpf(breath_walk_db if is_walking else breath_rest_db, breath_effort_db, strain)
	volume += lerpf(breath_fight_db, 0.0, severity) + calm_breath_db * _calm
	_breath.volume_db = lerpf(_breath.volume_db, volume, 1.0 - exp(-breath_response * delta))
	var drift := 0.6 * sin(TAU * breath_drift_hz.x * _time) + 0.4 * sin(TAU * breath_drift_hz.y * _time + 1.0)
	_breath.pitch_scale = 1.0 + breath_unevenness * drift + breath_effort_pitch * strain


func _gasp() -> void:
	if _gasp_left > 0.0:
		return
	_gasp_left = gasp_cooldown_sec
	gasp_count += 1
	AudioManager.play(gasp_event)
