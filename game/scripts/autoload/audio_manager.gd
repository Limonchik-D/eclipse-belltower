extends Node
## Общий 2D-звук и шины. Каждое событие — узел в AudioManager.tscn, имя узла и есть имя события.
## Звуки с местом в пространстве (колокольчик, решётка, печати) остаются узлами в сценах своих объектов.

const SILENT_DB: float = -60.0
const OPEN_CUTOFF_HZ: float = 20500.0
## Шины игры, которые глохнут на паузе. BellringerSteps идёт через Bellringer. Rain от фонаря, темноты и колокольчика не зависит: ливень глушат только место игрока, пауза и ложное чудо. UI сюда не входит: меню звучит чисто.
const PAUSED_BUSES: Array[StringName] = [&"Ambience", &"Footsteps", &"SFX", &"Bellringer", &"Rain"]
const PAUSE_EFFECT_NAME: String = "PauseMuffle"
## Каким ползунком настроек слушается шина. BellringerSteps идёт через Bellringer.
const VOLUME_SETTINGS: Dictionary[StringName, StringName] = {
	&"Footsteps": &"sfx_volume", &"SFX": &"sfx_volume", &"Bellringer": &"sfx_volume", &"UI": &"sfx_volume",
	&"Ambience": &"ambience_volume", &"Rain": &"ambience_volume",
}
## Ползунок на нуле: шина молчит.
const OFF_DB: float = -80.0

@export_group("Смена эмбиента")
@export var ambience_fade_duration: float = 1.5
@export_group("Фонарь закрыт")
## За сколько секунд окружение глохнет и возвращается.
@export var muffle_duration: float = 0.4
@export var muffle_cutoff_hz: float = 400.0
@export var muffle_volume_db: float = -6.0
@export_group("Буря стихла")
## Разрыв туч на крыше Акта IV: ветер уходит, но не до полной тишины. Ливень стихает сам, в rain_sound.gd.
@export var hush_cutoff_hz: float = 900.0
@export var hush_volume_db: float = -16.0
@export_group("Меню паузы")
## За сколько секунд игра уходит «под воду» и возвращается.
@export var pause_duration: float = 0.25
@export var pause_cutoff_hz: float = 600.0
## Складывается с приглушением от закрытого фонаря.
@export var pause_volume_db: float = -12.0
@export_group("Шаги Звонаря за камнем")
## Низкая: почти весь звук тяжёлого шага лежит ниже 150 Гц.
@export var steps_behind_stone_cutoff_hz: float = 180.0
@export_group("Пульс")
@export var heartbeat_volume_range_db: Vector2 = Vector2(-40.0, -3.0)
@export var heartbeat_pitch_range: Vector2 = Vector2(0.92, 1.42)
## Чем больше, тем быстрее пульс следует за опасностью.
@export var heartbeat_response: float = 4.5
@export_group("Дыхание")
## Ближе этого расстояния до Звонаря при закрытом фонаре слышно дыхание.
@export var breath_start_distance: float = 9.0
## Ближе этого расстояния герой задерживает дыхание.
@export var breath_hold_distance: float = 3.5
## Дальше этого расстояния снова дышит. Больше порога задержки, чтобы звук не дёргался на границе.
@export var breath_resume_distance: float = 4.5
@export var breath_fade_in: float = 0.8
@export var breath_fade_out: float = 0.5
@export var breath_hold_fade: float = 0.05
## С какой секунды петли начинать: в её начале пауза между вдохами.
@export var breath_loop_start: float = 0.7

var is_breathing: bool = false

var _events: Dictionary[StringName, AudioStreamPlayer] = {}
var _base_volumes: Dictionary[StringName, float] = {}
var _current_ambience: StringName = &""
var _ambience_tween: Tween
var _muffle_tween: Tween
var _breath_tween: Tween
var _pause_tween: Tween
var _muffle_amount: float = 0.0
var _hush_amount: float = 0.0
var _pause_amount: float = 0.0
## Громкость шин без приглушений и настроек игрока, как в default_bus_layout.tres.
var _bus_volumes: Dictionary[StringName, float] = {}
var _lantern_open: bool = true
var _has_threat: bool = false
var _threat_distance: float = 0.0
var _tension: float = 0.0
var _is_breath_held: bool = false

@onready var thunder: ThunderPlayer = $Events/Thunder
@onready var _heartbeat: AudioStreamPlayer = $Events/Heartbeat
@onready var _breath: AudioStreamPlayer = $Events/PlayerBreath
@onready var _ambience_bus: int = AudioServer.get_bus_index(&"Ambience")
@onready var _steps_bus: int = AudioServer.get_bus_index(&"BellringerSteps")
@onready var _ambience_filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(_ambience_bus, 0)
@onready var _steps_filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(_steps_bus, 0)
@onready var _footstep_reverb: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Footsteps"), 0)


func _ready() -> void:
	for group: Node in [$Ambience, $Events]:
		for player: AudioStreamPlayer in group.get_children():
			_events[player.name] = player
			_base_volumes[player.name] = player.volume_db
	for bus: StringName in VOLUME_SETTINGS:
		_bus_volumes[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_update_heartbeat(delta)
	_update_breath()


## Проиграть событие. boost_db добавляется к громкости, заданной на узле.
func play(event: StringName, boost_db: float = 0.0) -> void:
	var player := _events[event]
	player.volume_db = _base_volumes[event] + boost_db
	player.play()


## Плавно сменить фоновую петлю. Повторный вызов с той же петлёй ничего не меняет.
func play_ambience(event: StringName, seconds: float = ambience_fade_duration) -> void:
	if event == _current_ambience:
		return
	var old_player: AudioStreamPlayer = _events.get(_current_ambience)
	var new_player := _events[event]
	_current_ambience = event
	_kill(_ambience_tween)
	_ambience_tween = create_tween().set_parallel()
	new_player.volume_db = SILENT_DB
	new_player.play()
	_ambience_tween.tween_property(new_player, "volume_db", _base_volumes[event], seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if old_player != null:
		_ambience_tween.tween_property(old_player, "volume_db", SILENT_DB, seconds)
		_ambience_tween.chain().tween_callback(old_player.stop)


## Петля появляется из тишины.
func fade_in(event: StringName, seconds: float) -> void:
	var player := _events[event]
	player.volume_db = SILENT_DB
	player.play()
	create_tween().tween_property(player, "volume_db", _base_volumes[event], seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Петля уходит в тишину и останавливается.
func fade_out(event: StringName, seconds: float) -> void:
	var player := _events[event]
	var tween := create_tween()
	tween.tween_property(player, "volume_db", SILENT_DB, seconds)
	tween.tween_callback(player.stop)


## Всё, что ещё звучит, стихает до полной тишины.
func fall_silent(seconds: float) -> void:
	_kill(_ambience_tween)
	_current_ambience = &""
	for event: StringName in _events:
		if _events[event].playing:
			fade_out(event, seconds)


func set_footstep_reverb(room_size: float, wet: float) -> void:
	_footstep_reverb.room_size = room_size
	_footstep_reverb.wet = wet


## Закрытый фонарь глушит окружение. Шина Bellringer не затрагивается: колокольчик слышен отчётливее.
func set_lantern_open(is_open: bool) -> void:
	_lantern_open = is_open
	_kill(_muffle_tween)
	_muffle_tween = create_tween()
	_muffle_tween.tween_method(_apply_muffle, _muffle_amount, 0.0 if is_open else 1.0, muffle_duration)


## Насколько стихла буря: 0 — обычный эмбиент, 1 — почти тишина. Плавность задаёт сцена.
func set_storm_hush(amount: float) -> void:
	_hush_amount = amount
	thunder.set_hush(amount)
	_update_ambience()


## Меню паузы уводит звук игры под воду. Твин живёт в автозагрузке: смена сцены и остановка игры его не прервут.
func set_pause_muffled(is_muffled: bool) -> void:
	_kill(_pause_tween)
	_pause_tween = create_tween().set_ignore_time_scale()
	_pause_tween.tween_method(_apply_pause_muffle, _pause_amount, 1.0 if is_muffled else 0.0, pause_duration)


## Вызывает Звонарь на каждом своём шаге: закрывает ли игрока камень.
func set_bellringer_behind_stone(is_behind: bool) -> void:
	_steps_filter.cutoff_hz = steps_behind_stone_cutoff_hz if is_behind else OPEN_CUTOFF_HZ


## Звонарь сообщает, насколько он близко (м) и насколько опасен (0–1). От этого зависят пульс и дыхание.
func set_threat(distance: float, tension: float) -> void:
	_has_threat = true
	_threat_distance = distance
	_tension = tension


func clear_threat() -> void:
	_has_threat = false
	_tension = 0.0


## Смерть игрока: пульс и дыхание смолкают, ещё не прозвучавший гром отменяется, фильтры открываются сразу.
func reset_effects() -> void:
	clear_threat()
	thunder.cancel()
	_heartbeat.stop()
	_kill(_breath_tween)
	_breath.stop()
	is_breathing = false
	_is_breath_held = false
	_lantern_open = true
	_kill(_muffle_tween)
	_hush_amount = 0.0
	thunder.set_hush(0.0)
	_apply_muffle(0.0)
	set_bellringer_behind_stone(false)


## Игрок двинул ползунок «Звуковые эффекты» или «Окружение и ветер».
func update_player_volumes() -> void:
	for bus: StringName in VOLUME_SETTINGS:
		_update_bus_volume(bus)


## Новая игра: AudioManager переживает смену сцены, поэтому возвращается к исходному состоянию сам.
func reset() -> void:
	reset_effects()
	set_pause_muffled(false)
	_kill(_ambience_tween)
	_current_ambience = &""
	for event: StringName in _events:
		_events[event].stop()
		_events[event].volume_db = _base_volumes[event]


func _apply_muffle(amount: float) -> void:
	_muffle_amount = amount
	_update_ambience()


## Частота меняется в логарифмической шкале: так слух воспринимает её равномерно. Из двух приглушений слышно более глухое.
func _update_ambience() -> void:
	var by_lantern := pow(muffle_cutoff_hz / OPEN_CUTOFF_HZ, _muffle_amount)
	var by_hush := pow(hush_cutoff_hz / OPEN_CUTOFF_HZ, _hush_amount)
	_ambience_filter.cutoff_hz = OPEN_CUTOFF_HZ * minf(by_lantern, by_hush)
	_update_bus_volume(&"Ambience")


func _apply_pause_muffle(amount: float) -> void:
	_pause_amount = amount
	for bus: StringName in PAUSED_BUSES:
		var index := AudioServer.get_bus_index(bus)
		for effect: int in AudioServer.get_bus_effect_count(index):
			var filter := AudioServer.get_bus_effect(index, effect) as AudioEffectLowPassFilter
			if filter != null and filter.resource_name == PAUSE_EFFECT_NAME:
				filter.cutoff_hz = OPEN_CUTOFF_HZ * pow(pause_cutoff_hz / OPEN_CUTOFF_HZ, amount)
				AudioServer.set_bus_effect_enabled(index, effect, amount > 0.0)
		_update_bus_volume(bus)


## Громкость шины — исходная, ползунок игрока и всё, что её сейчас глушит.
func _update_bus_volume(bus: StringName) -> void:
	var by_player: float = GameSettings.get(VOLUME_SETTINGS[bus])
	var volume := _bus_volumes[bus] + maxf(linear_to_db(by_player), OFF_DB)
	if bus in PAUSED_BUSES:
		volume += pause_volume_db * _pause_amount
	if bus == &"Ambience":
		volume += muffle_volume_db * _muffle_amount + hush_volume_db * _hush_amount
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), volume)


func _update_heartbeat(delta: float) -> void:
	if not _has_threat:
		_heartbeat.stop()
		return
	if not _heartbeat.playing:
		_heartbeat.volume_db = heartbeat_volume_range_db.x
		_heartbeat.play()
	var target_db := lerpf(heartbeat_volume_range_db.x, heartbeat_volume_range_db.y, pow(_tension, 1.2))
	var target_pitch := lerpf(heartbeat_pitch_range.x, heartbeat_pitch_range.y, _tension)
	var weight := 1.0 - exp(-heartbeat_response * delta)
	_heartbeat.volume_db = lerpf(_heartbeat.volume_db, target_db, weight)
	_heartbeat.pitch_scale = lerpf(_heartbeat.pitch_scale, target_pitch, weight)


func _update_breath() -> void:
	if _threat_distance < breath_hold_distance:
		_is_breath_held = true
	elif _threat_distance > breath_resume_distance:
		_is_breath_held = false
	var is_near := _has_threat and not _lantern_open and _threat_distance < breath_start_distance
	var should_breathe := is_near and not _is_breath_held
	if should_breathe == is_breathing:
		return
	is_breathing = should_breathe
	_kill(_breath_tween)
	_breath_tween = create_tween()
	if is_breathing:
		if not _breath.playing:
			_breath.volume_db = SILENT_DB
			_breath.play(breath_loop_start)
		_breath_tween.tween_property(_breath, "volume_db", _base_volumes[&"PlayerBreath"], breath_fade_in)
	else:
		_breath_tween.tween_property(_breath, "volume_db", SILENT_DB, breath_hold_fade if is_near else breath_fade_out)
		_breath_tween.tween_callback(_breath.stop)


func _kill(tween: Tween) -> void:
	if tween != null:
		tween.kill()
