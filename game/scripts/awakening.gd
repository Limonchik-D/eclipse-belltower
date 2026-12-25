class_name Awakening
extends Node
## Пробуждение в Крипте: темнота, вдох, три кадра памяти — дорога, двор, врата, — далёкий колокол.
## Кадры здесь дольше вспышек паники: их длительность и наезд заданы на узле PanicFlashOverlay этой сцены. Веки расходятся, герой встаёт с пола.
## Управление всё это время выключено: его возвращает акт по сигналу finished. На паузе сцена ждёт вместе с игрой.

signal finished

@export var road_frame: Texture2D
@export var courtyard_frame: Texture2D
@export var gates_frame: Texture2D
@export_group("Монтаж, секунды от начала")
@export var inhale_time: float = 1.2
@export var road_time: float = 2.1
@export var bell_time: float = 3.55
@export var courtyard_time: float = 4.3
@export var gates_time: float = 6.4
@export var pulse_time: float = 8.2
@export var sight_time: float = 8.7
@export var rise_time: float = 11.5
@export_group("Длительность, секунды")
## За сколько расходятся веки.
@export var sight_duration: float = 1.8
## За сколько герой встаёт.
@export var rise_duration: float = 2.4
@export_group("Поза")
## Глаза над полом, пока герой лежит.
@export var lying_height: float = 0.3
@export var lying_roll_deg: float = 18.0
@export var lying_pitch_deg: float = -2.0
## Куда смотрит герой, встав: вниз, на тлеющий фонарь.
@export var standing_pitch_deg: float = -16.0
## Как сильно его качает, пока он встаёт.
@export var sway_deg: float = 5.0

var is_playing: bool = false

var _player: PlayerController
var _standing_height: float = 0.0
var _tween: Tween

@onready var _sight: CanvasLayer = $Sight
@onready var _eyelids: ShaderMaterial = ($Sight/Eyelids as ColorRect).material
@onready var _flash: PanicFlashOverlay = $PanicFlashOverlay


func _ready() -> void:
	_sight.hide()


func play(player: PlayerController) -> void:
	is_playing = true
	_player = player
	_standing_height = player.head.position.y
	_set_openness(0.0)
	_set_rise(0.0)
	_sight.show()
	_tween = create_tween().set_parallel()
	_tween.tween_callback(AudioManager.play.bind(&"WakeBreath")).set_delay(inhale_time)
	_tween.tween_callback(_flash.flash.bind(road_frame)).set_delay(road_time)
	_tween.tween_callback(AudioManager.play.bind(&"FuneralBellFar")).set_delay(bell_time)
	_tween.tween_callback(_flash.flash.bind(courtyard_frame)).set_delay(courtyard_time)
	_tween.tween_callback(_flash.flash.bind(gates_frame, &"GateSlam")).set_delay(gates_time)
	_tween.tween_callback(AudioManager.play.bind(&"FlashPulse")).set_delay(pulse_time)
	_tween.tween_callback(AudioManager.play.bind(&"ThoughtAccent")).set_delay(sight_time)
	_tween.tween_method(_set_openness, 0.0, 1.0, sight_duration).set_delay(sight_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_rise, 0.0, 1.0, rise_duration).set_delay(rise_time)
	_tween.chain().tween_callback(_finish)


## Встать сразу, без сцены. Только для проверок.
func skip() -> void:
	if not is_playing:
		return
	_tween.kill()
	_flash.cancel()
	_set_rise(1.0)
	_finish()


func _finish() -> void:
	is_playing = false
	_sight.hide()
	finished.emit()


func _set_openness(value: float) -> void:
	_eyelids.set_shader_parameter(&"openness", value)


## 0 — лежит щекой на полу, 1 — стоит. Посередине замирает на колене, качка к концу стихает.
func _set_rise(ratio: float) -> void:
	var lift := smoothstep(0.0, 1.0, ratio) - 0.06 * sin(ratio * TAU)
	var sway := sin(ratio * TAU * 1.25) * (1.0 - ratio) * deg_to_rad(sway_deg)
	_player.set_head_pose(
		lerpf(lying_height, _standing_height, lift),
		lerpf(deg_to_rad(lying_pitch_deg), deg_to_rad(standing_pitch_deg), ratio) - absf(sway),
		lerpf(deg_to_rad(lying_roll_deg), 0.0, smoothstep(0.0, 0.8, ratio)) + sway
	)
