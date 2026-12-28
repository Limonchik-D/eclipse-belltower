class_name NoviceNiche
extends Node3D
## Камера Искалеченного Послушника за решёткой. Игрок сам решает, сбивать ли замок сквозь прутья: ни меток, ни сопровождения.
## Ветка А здесь: замок сбит, Послушник встаёт и уходит в лаз, решётка остаётся заклиненной. Ветка Б — в дочернем узле Abandonment: решётка выломана.
## Оси ниши: X — вправо, если стоять к ней лицом, Z — из ниши к игроку.

## Лязг сорванной цепи. Радиус в метрах.
signal noise_made(world_position: Vector3, radius: float)

## UNMET — игрок к нему не подходил, MET — был рядом, LEFT — ушёл от него, FREED — освободил, DEAD — Послушника забрал Звонарь.
enum State { UNMET, MET, LEFT, FREED, DEAD }

@export_group("Реплики")
@export_multiline var cold_thought: String = ""
@export_multiline var plea_line: String = ""
@export_multiline var lock_thought: String = ""
## Замок под рукой, а прута нет.
@export_multiline var no_tool_thought: String = ""
@export_multiline var whisper_line: String = ""
@export_multiline var parting_line: String = ""
## То же, если Звонарь к этому времени уже на эмпорах.
@export_multiline var parting_line_close: String = ""
## Ветка Б: крик сверху, когда Врата открылись без него.
@export_multiline var call_out_line: String = ""
@export_group("Встреча")
## Ближе этого Послушник слышит шаги и начинает молить.
@export var notice_distance: float = 7.0
## Столько секунд рядом — и встреча состоялась, даже если игрок прошёл мимо не останавливаясь.
@export var meet_sec: float = 1.5
## Дальше этого и дольше стольких секунд — игрок ушёл.
@export var leave_distance: float = 10.0
@export var leave_sec: float = 1.5
@export_group("Освобождение")
@export var break_noise_radius: float = 60.0
@export var break_shake: float = 0.5
@export var strain_shake: float = 0.45
@export var chain_fall_duration: float = 0.35
@export var beam_slide_duration: float = 0.8
## Пауза между срывом замка и первым движением Послушника.
@export var rise_delay: float = 0.6
## Момент клипа rise, когда рука срывает повязку.
@export var unbind_time: float = 0.95
@export var parting_line_delay: float = 1.2
@export var rise_duration: float = 4.1
## Скорость, при которой стопы клипов limp_walk и stoop_walk не скользят.
@export var limp_speed: float = 0.48
@export var limp_turn_speed: float = 2.6

var state: State = State.UNMET

var _player: PlayerController
var _hud: GameHud
var _bellringer: FacelessBellringer
var _tween: Tween
var _line_left: float = 0.0
var _near_time: float = 0.0
var _away_time: float = 0.0
var _has_thought_of_cold: bool = false
var _has_pleaded: bool = false
var _has_whispered: bool = false
var _has_thought_of_lock: bool = false
var _has_thought_of_tool: bool = false
var _is_looking_at_lock: bool = false
## Игрок нажал E у замка без прута и ждёт ответа.
var _is_lock_tried: bool = false
var _is_grille_broken: bool = false
var _exit_index: int = -1

@onready var lock: RustyLock = $Lock
@onready var abandonment: NoviceAbandonment = $Abandonment
@onready var _novice: NoviceVisual = $Novice
@onready var _beam: Node3D = $FallenBeam
@onready var _beam_fallen: Marker3D = $BeamFallenPoint
@onready var _chain: ChainRun = $Chain
@onready var _chain_fallen: Path3D = $ChainFallen
## Окова, из которой Послушника вырвали. Видна только в ветке Б.
@onready var _empty_shackle: Node3D = $EmptyShackle
## У первой точки он начинает сгибаться: лаз ниже его роста.
@onready var _exit_path: Array[Marker3D] = [$ExitTurn, $ExitStoop, $ExitHole]
@onready var _whole_parts: Array[Node3D] = [$Grille/GrilleLeaf, $Grille/Wedge]
@onready var _broken_parts: Array[Node3D] = [$Grille/GrilleLeafTorn, $Grille/WedgePushed]
@onready var _closed_shapes: Array[CollisionShape3D] = [$GrilleBody/ColClosed, $GrilleBody/ColWedge]
## Навигация внутри камеры: Звонарь входит туда, только когда решётка выломана.
@onready var _cell_region: NavigationRegion3D = $CellRegion
@onready var _breath_sfx: AudioStreamPlayer3D = $BreathSfx
@onready var _beam_sfx: AudioStreamPlayer3D = $BeamSfx
## Короткий всхлип под каждой репликой: слышно, откуда она.
@onready var _speech_sfx: AudioStreamPlayer3D = $SpeechSfx


func _ready() -> void:
	set_physics_process(false)
	_empty_shackle.hide()
	_set_grille_broken(false)
	lock.broken.connect(_on_lock_broken)


func begin(player: PlayerController, hud: GameHud, bellringer: FacelessBellringer) -> void:
	_player = player
	_hud = hud
	_bellringer = bellringer
	_player.look_target_changed.connect(func(target: Node) -> void: _is_looking_at_lock = target == lock)
	lock.tool_missing.connect(_on_tool_missing)
	lock.strained.connect(_player.add_camera_shake.bind(strain_shake))
	abandonment.called_out.connect(func() -> void: _hud.show_speech(call_out_line))
	abandonment.begin(self, player, bellringer)
	set_physics_process(true)


## Возрождение игрока. Встреча, уход и смерть Послушника остаются в силе: их не переиграть.
func reset_to_checkpoint() -> void:
	abandonment.reset()
	_line_left = 0.0
	_away_time = 0.0
	_is_lock_tried = false
	if state == State.MET:
		# Возрождение у входа — не уход: шептать вслед некому
		state = State.LEFT
	elif state == State.FREED:
		_finish_escape()


func _physics_process(delta: float) -> void:
	_line_left = maxf(0.0, _line_left - delta)
	if state == State.FREED:
		_limp_away(delta)
		return
	# Пойманному игроку никто ничего не говорит
	if state == State.DEAD or not _player.controls_enabled:
		return
	var distance := _player.global_position.distance_to(global_position)
	if distance <= notice_distance:
		_novice.pose(&"praying")
		_talk_to_player(delta)
	elif distance > leave_distance:
		_novice.pose(&"kneeling_idle")
		_watch_leaving(delta)


## Каждая строка ждёт, пока погаснет прежняя. Только мысль о звоне не ждёт: она должна успеть до срыва замка.
func _talk_to_player(delta: float) -> void:
	_away_time = 0.0
	_near_time += delta
	if _near_time >= meet_sec:
		state = State.MET
	if _is_looking_at_lock and lock.has_prybar and not _has_thought_of_lock:
		_has_thought_of_lock = true
		_think(lock_thought)
	# Отвернулся, не дождавшись ответа, — отвечать уже не на что
	_is_lock_tried = _is_lock_tried and _is_looking_at_lock
	if _line_left > 0.0 or _hud.is_line_shown():
		return
	if _is_lock_tried and not lock.has_prybar:
		_think_of_tool()
	elif not _has_thought_of_cold:
		_has_thought_of_cold = true
		_think(cold_thought)
	elif not _has_pleaded:
		_has_pleaded = true
		_say(plea_line)
	elif _is_looking_at_lock and not lock.has_prybar and not _has_thought_of_tool:
		_think_of_tool()


## Повторное E, пока ответ ещё на экране, второго ответа не просит.
func _on_tool_missing() -> void:
	_is_lock_tried = not (_hud.is_line_shown() and _hud.line_label.text.contains(tr(no_tool_thought)))


## Сама приходит один раз, после мольбы. На E отвечает всегда.
func _think_of_tool() -> void:
	_has_thought_of_tool = true
	_is_lock_tried = false
	_think(no_tool_thought)


func _watch_leaving(delta: float) -> void:
	if state != State.MET:
		return
	_away_time += delta
	if _away_time < leave_sec or _line_left > 0.0 or _hud.is_line_shown():
		return
	state = State.LEFT
	if not _has_whispered:
		_has_whispered = true
		_say(whisper_line)


func _think(text: String) -> void:
	_hud.show_thought(text)
	_line_left = _hud.line_fade_in + _hud.get_line_time(text) + _hud.line_fade_out


func _say(text: String) -> void:
	_hud.show_speech(text)
	_speech_sfx.play()
	_line_left = _hud.line_fade_in + _hud.get_line_time(text) + _hud.line_fade_out


func _say_goodbye() -> void:
	if not _player.controls_enabled:
		return
	var is_close := absf(_bellringer.global_position.y - global_position.y) < _bellringer.catch_height
	_say(parting_line_close if is_close else parting_line)


## Ветка А. Управление у игрока не забирают: Звонарь уже бежит наверх.
func _on_lock_broken() -> void:
	state = State.FREED
	abandonment.reset()
	ChapterManager.novice_fate = ChapterManager.NoviceFate.SAVED
	AchievementManager.unlock(AchievementManager.Id.MERCY)
	_player.add_camera_shake(break_shake)
	_breath_sfx.stop()
	_drop_beam_and_chain(beam_slide_duration)
	noise_made.emit(lock.global_position, break_noise_radius)
	_tween = create_tween()
	_tween.tween_interval(rise_delay)
	_tween.tween_callback(_novice.pose.bind(&"rise"))
	_tween.tween_interval(unbind_time)
	_tween.tween_callback(_novice.set_blindfolded.bind(false))
	_tween.tween_interval(parting_line_delay - unbind_time)
	_tween.tween_callback(_say_goodbye)
	_tween.tween_interval(rise_duration - parting_line_delay)
	_tween.tween_callback(func() -> void:
		_novice.pose(&"limp_walk")
		_exit_index = 0
	)


## Послушника забрали. Крови нет: выломанная решётка, раскрытая цепь, пустая окова, тишина.
func take_novice() -> void:
	state = State.DEAD
	ChapterManager.novice_fate = ChapterManager.NoviceFate.ABANDONED
	ChapterManager.is_novice_just_lost = ChapterManager.is_changing_act
	_breath_sfx.stop()
	lock.drop()
	_drop_beam_and_chain(0.0)
	_novice.hide()
	_empty_shackle.show()
	break_grille()


## Звонарь срывает створку. Обратно она не встаёт, даже если он отвлёкся и Послушник ещё жив.
func break_grille() -> void:
	if not _is_grille_broken:
		_is_grille_broken = true
		_set_grille_broken(true)


func is_grille_broken() -> bool:
	return _is_grille_broken


## Выломанная решётка открывает камеру обоим: и игроку, и Звонарю.
func _set_grille_broken(is_broken: bool) -> void:
	for part: Node3D in _whole_parts:
		part.visible = not is_broken
	for part: Node3D in _broken_parts:
		part.visible = is_broken
	for shape: CollisionShape3D in _closed_shapes:
		shape.set_deferred(&"disabled", is_broken)
	_cell_region.enabled = is_broken


func _drop_beam_and_chain(slide_duration: float) -> void:
	var taut: Array[Vector3] = []
	for i: int in _chain.curve.point_count:
		taut.append(_chain.curve.get_point_position(i))
	var drop := create_tween().set_parallel()
	drop.tween_method(_set_chain_fall.bind(taut), 0.0, 1.0, chain_fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if slide_duration <= 0.0:
		_beam.transform = _beam_fallen.transform
		return
	drop.tween_property(_beam, "transform", _beam_fallen.transform, slide_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.chain().tween_callback(_beam_sfx.play)


## Точки натянутой и упавшей цепи соответствуют друг другу по порядку.
func _set_chain_fall(ratio: float, taut: Array[Vector3]) -> void:
	for i: int in taut.size():
		_chain.curve.set_point_position(i, taut[i].lerp(_chain_fallen.curve.get_point_position(i), ratio))


## Хромает вглубь камеры, сгибается перед лазом и уходит в темноту.
func _limp_away(delta: float) -> void:
	if _exit_index < 0:
		return
	var offset := _exit_path[_exit_index].position - _novice.position
	offset.y = 0.0
	if offset.length() < 0.1:
		_exit_index += 1
		if _exit_index >= _exit_path.size():
			_finish_escape()
		else:
			_novice.pose(&"stoop_walk")
		return
	var yaw := atan2(offset.x, offset.z)
	_novice.rotation.y = rotate_toward(_novice.rotation.y, yaw, limp_turn_speed * delta)
	# Пока не повернулся, переступает на месте
	var facing := maxf(0.25, cos(angle_difference(_novice.rotation.y, yaw)))
	_novice.position += offset.normalized() * minf(limp_speed * facing * delta, offset.length())


func _finish_escape() -> void:
	if _tween != null:
		_tween.kill()
	_exit_index = -1
	set_physics_process(false)
	_novice.hide()
	_novice.process_mode = Node.PROCESS_MODE_DISABLED
