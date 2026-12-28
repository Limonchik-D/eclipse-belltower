class_name NoviceAbandonment
extends Node3D
## Ветка Б: игрок слышал мольбу и ушёл. Когда Врата открыты и он давно внизу, Звонарь поднимается к нише.
## Всё слышно издалека, смотреть не заставляют. Удар прозвучит, только если Звонарь всё это время рядом с нишей: отвлёкся на игрока — Послушник пока жив.

## Послушник услышал, что Врата открылись, и зовёт. Один раз за игру.
signal called_out

enum Step { WAITING, CALLING, DYING }

@export_group("Когда")
## Сколько секунд Врата уже открыты и сколько секунд подряд игрок внизу.
@export var gates_open_sec: float = 1.5
@export var player_below_sec: float = 8.0
@export var player_below_height: float = 5.0
@export_group("Звонарь идёт")
## Лязг цепи из ниши зовёт Звонаря и повторяется раз в столько секунд, от и до.
@export var rattle_interval: Vector2 = Vector2(2.0, 3.0)
@export var rattle_noise_radius: float = 60.0
## Не раньше стольких секунд и не дальше стольких метров его пути — крик.
@export var plea_min_sec: float = 5.0
## Когда раздаётся зов, секунды от первого лязга: Звонарь ещё бежит наверх, а игрок успевает обернуться.
@export var call_out_sec: float = 3.6
## После зова цепь молчит столько секунд: слова должны быть слышны.
@export var call_out_quiet_sec: float = 1.2
@export var plea_path_distance: float = 12.0
## Звонарь отошёл от ниши дальше этого — развязка откладывается.
@export var strike_distance: float = 16.0
@export_group("Развязка")
## Секунды от мольбы: срыв решётки, тревожный звон, оборванный крик, удар.
@export var grille_time: float = 2.9
@export var alert_time: float = 4.1
@export var cry_time: float = 5.2
@export var strike_time: float = 6.5
@export_group("Развязка в темноте")
## Игрок ушёл в Акт III раньше развязки. Она звучит за спиной, пока экран чёрный: лязг, через столько секунд зов.
@export var dark_call_delay: float = 0.7
## Во сколько раз быстрее обычной идёт развязка.
@export var dark_speed: float = 1.25
## Сколько ещё темно после удара: его хвост звучит 1.9 с, потом тишина.
@export var dark_silence_sec: float = 2.6

var step: Step = Step.WAITING

var _niche: NoviceNiche
var _player: PlayerController
var _bellringer: FacelessBellringer
var _are_gates_open: bool = false
var _gates_time: float = 0.0
var _below_time: float = 0.0
var _calling_time: float = 0.0
var _rattle_left: float = 0.0
var _tween: Tween
var _has_called_out: bool = false

@onready var _call_out_sfx: AudioStreamPlayer3D = $CallOutSfx
@onready var _rattle_sfx: AudioStreamPlayer3D = $RattleSfx
@onready var _plea_sfx: AudioStreamPlayer3D = $PleaSfx
@onready var _grille_sfx: AudioStreamPlayer3D = $GrilleSfx
@onready var _cry_sfx: AudioStreamPlayer3D = $CrySfx
@onready var _strike_sfx: AudioStreamPlayer3D = $StrikeSfx


func _ready() -> void:
	set_physics_process(false)


func begin(niche: NoviceNiche, player: PlayerController, bellringer: FacelessBellringer) -> void:
	_niche = niche
	_player = player
	_bellringer = bellringer
	set_physics_process(true)


func on_gates_opening() -> void:
	_are_gates_open = true


## Игрок уходит в Акт III. Если Послушник ещё ждёт его, история заканчивается сейчас; начатая развязка просто доигрывает.
func finish_in_darkness() -> void:
	set_physics_process(false)
	if not _niche.state in [NoviceNiche.State.MET, NoviceNiche.State.LEFT]:
		return
	if step != Step.DYING:
		if _call_out_sfx.playing:
			await _call_out_sfx.finished
		_bellringer.global_position = global_position
		_bellringer.reset_physics_interpolation()
		_rattle_sfx.play()
		await get_tree().create_timer(dark_call_delay, false).timeout
		(_plea_sfx if _has_called_out else _call_out_sfx).play()
		_play_ending(dark_speed)
	await _tween.finished
	await get_tree().create_timer(dark_silence_sec, false).timeout


## Всё начнётся заново, когда игрок снова пробудет внизу положенное время.
func _postpone() -> void:
	if _tween != null:
		_tween.kill()
	_call_out_sfx.stop()
	_plea_sfx.stop()
	_grille_sfx.stop()
	_cry_sfx.stop()
	step = Step.WAITING
	_below_time = 0.0


## Возрождение игрока. Если удар ещё не прозвучал, Послушник пока жив.
func reset() -> void:
	_postpone()
	_are_gates_open = false
	_gates_time = 0.0


func _physics_process(delta: float) -> void:
	# Игрок уже уходит в Акт III: начатую развязку не прерывать, новую не начинать
	if ChapterManager.is_changing_act:
		return
	if not _niche.state in [NoviceNiche.State.MET, NoviceNiche.State.LEFT]:
		if _niche.state in [NoviceNiche.State.FREED, NoviceNiche.State.DEAD]:
			set_physics_process(false)
		return
	_gates_time = _gates_time + delta if _are_gates_open else 0.0
	var is_below := _player.global_position.y <= player_below_height
	_below_time = _below_time + delta if is_below else 0.0
	# Погоня или пойманный игрок: Звонарю не до Послушника
	var is_busy := _bellringer.ai_state == FacelessBellringer.AIState.CHASE or not _player.controls_enabled
	match step:
		Step.WAITING:
			if _gates_time >= gates_open_sec and _below_time >= player_below_sec and not is_busy:
				step = Step.CALLING
				_calling_time = 0.0
				_rattle_left = 0.0
		Step.CALLING:
			if is_below and not is_busy:
				_call_bellringer(delta)
			else:
				_postpone()
		Step.DYING:
			if is_busy or _bellringer.global_position.distance_to(global_position) > strike_distance:
				_postpone()


func _call_bellringer(delta: float) -> void:
	_calling_time += delta
	if _calling_time >= call_out_sec and not _has_called_out:
		_has_called_out = true
		_rattle_left = maxf(_rattle_left, call_out_quiet_sec)
		_rattle_sfx.stop()
		_call_out_sfx.play()
		called_out.emit()
	if _calling_time >= plea_min_sec and _bellringer.get_path_length_to(global_position) <= plea_path_distance:
		_take_novice()
		return
	_rattle_left -= delta
	if _rattle_left <= 0.0:
		_rattle_left = randf_range(rattle_interval.x, rattle_interval.y)
		_rattle_sfx.play()
		_bellringer.perception.hear_noise(global_position, rattle_noise_radius)


## Створка вылетает в тот же миг, когда слышен срыв. Второй раз рвать уже нечего.
func _tear_grille() -> void:
	if _niche.is_grille_broken():
		return
	_grille_sfx.play()
	_niche.break_grille()


func _take_novice() -> void:
	_plea_sfx.play()
	_bellringer.perception.hear_noise(global_position, rattle_noise_radius)
	_play_ending(1.0)


func _play_ending(speed: float) -> void:
	step = Step.DYING
	_tween = create_tween().set_parallel().set_speed_scale(speed)
	_tween.tween_callback(_tear_grille).set_delay(grille_time)
	_tween.tween_callback(_bellringer.toll).set_delay(alert_time)
	_tween.tween_callback(_cry_sfx.play).set_delay(cry_time)
	_tween.tween_callback(func() -> void:
		_cry_sfx.stop()
		_strike_sfx.play()
		_niche.take_novice()
	).set_delay(strike_time)
