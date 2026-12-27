class_name BelfryDuel
extends Node3D
## Схватка на звоннице. Топор вырван из столба — Звонарь прибегает на грохот и ранит. Ранив, он спускается на настил под колокол звонить: пока он там,
## можно выбить главный штифт, если клин уже вышел. Не успел — он спускается и гонится насмерть, потом звонит снова.
## Круг не кончается, поэтому упустить победу нельзя. Уронить колокол мимо Звонаря тоже: вне окна штифт не поддаётся.

## Топор взят: теперь Звонарём управляет схватка.
signal started
## Ранение: сигнал для акта, Акт V увидит флаг в ChapterManager.
signal player_wounded
signal bellringer_fallen
## Грохот на всю башню: акт передаёт его слуху Звонаря.
signal noise_made(place: Vector3, radius: float)

enum Phase { WAITING, SUMMONED, HUNT, LUNGE, STAGGER, TO_ROPE, MOUNTING, RINGING, DISMOUNTING, CHASE, COLLAPSE, OVER }

@export var bell: GreatBell
@export var bellringer: FacelessBellringer
@export var roof_door: RoofDoor
@export var sky: StormSky
@export_group("Приход Звонаря")
## Сколько секунд от взятия топора до выхода Звонаря на последний марш и когда звучат два его колокольчика.
@export var summon_sec: float = 4.5
@export var summon_chimes_sec: Vector2 = Vector2(0.8, 2.6)
## Если он уже на звоннице или гонится сюда, ждать его не надо.
@export var near_height: float = 3.0
@export_group("Ранение")
## С какого расстояния он бросается, сколько длится замах и докуда достаёт крюк. Рывком в сторону можно увернуться.
@export var lunge_distance: float = 2.2
@export var lunge_windup_sec: float = 0.45
@export var lunge_reach: float = 2.9
@export var shove_speed: float = 6.5
@export var wound_shake: float = 0.9
@export var wound_flash: Texture2D
@export var accent_rise_sec: float = 0.8
@export var breath_delay_sec: float = 0.45
@export var wound_thought: String = "Больно. Значит, я ещё здесь."
## Сколько секунд от конца кадра-вспышки до мысли.
@export var wound_thought_delay_sec: float = 0.8
## После удара он стоит: игрок успевает отбежать.
@export var stagger_sec: float = 2.5
@export var vignette_sec: float = 2.5
@export var vignette_pulses: int = 3
@export_group("Кровь")
@export var blood_scene: PackedScene
## Через сколько метров пути падает капля и сколько их всего.
@export var blood_step: float = 1.3
@export var blood_count: int = 36
@export var blood_first_size: float = 1.7
@export var blood_drop_size: Vector2 = Vector2(0.5, 1.0)
@export var blood_side: float = 0.22
@export_group("Верёвка")
@export var rope_speed: float = 3.6
## Шаг через цепь и спуск по скобам на край настила, затем проход к его центру.
@export var mount_sec: float = 0.9
@export var mount_hop: float = 0.5
@export var deck_walk_sec: float = 0.9
## Доски скрипнули, верёвка натянулась, и только потом открывается окно. Равно RING_TOLL_AT в build_bellringer_library.gd.
@export var telegraph_sec: float = 1.2
@export var window_sec: float = 8.0
@export var toll_interval: float = 2.7
## За сколько до удара колокола он тянет верёвку.
@export var toll_windup_sec: float = 0.65
@export var chase_sec: float = 8.0
@export_group("Топор")
@export var axe_swing_sec: float = 0.34
## Доля взмаха, на которой приходится удар, и доли удержания, на которых топор бьёт по клину.
@export var axe_hit_ratio: float = 0.66
@export var wedge_hits: Array[float] = [0.3, 0.68, 0.98]
@export var hit_shake: float = 0.28
@export_group("Обрушение")
@export var collapse_shake: float = 0.7
@export var impact_shake: float = 1.0
## Замедление начинается за столько игровых секунд до того, как губа колокола коснётся настила.
@export var slow_lead_sec: float = 0.09
## Взгляд сам доворачивается к колоколу, пока игрок не двинул мышью.
@export var look_steer_sec: float = 0.6
@export_group("Подсказки")
@export var prompt_wedge: String = "{interact} — выбить клин"
@export var prompt_wedge_no_axe: String = "Забит намертво. Нужен топор."
@export var prompt_pin: String = "{interact} — выбить главный штифт!"
@export var prompt_pin_no_axe: String = "Высоко. Рукой не достать."
@export var prompt_pin_wedged: String = "Раму ещё держит клин."
@export var prompt_pin_early: String = "Рано. Пусть возьмётся за верёвку."
@export var line_wedge_out: String = "Рама пошла. Остался главный штифт."

var phase: Phase = Phase.WAITING

var _player: PlayerController
var _hud: GameHud
var _lightning: LightningController
var _phase_time: float = 0.0
var _chimes: int = 0
var _tolls: int = 0
var _pulls: int = 0
var _hits: int = 0
var _is_dragged: bool = false
var _blood_left: int = 0
var _blood_from: Vector3
var _wound_tween: Tween
var _mount_tween: Tween
var _swing_tween: Tween
var _rng := RandomNumberGenerator.new()

@onready var _axe: StuckAxe = $WedgeAxe
@onready var _axe_swing: Node3D = $AxeSwing
@onready var _axe_raised: Marker3D = $AxeRaised
@onready var _axe_struck: Marker3D = $AxeStruck
@onready var _collapse_look: Marker3D = $CollapseLook
@onready var _flight_foot: Marker3D = $FlightFoot
@onready var _deck_entry: Marker3D = $DeckEntry
@onready var _deck_edge: Marker3D = $DeckEdge
@onready var _deck_stand: Marker3D = $DeckStand
@onready var _seal: EclipseSeal = $EclipseSeal
@onready var _slow_motion: SlowMotion = $SlowMotion
@onready var _blood: Node3D = $Blood
@onready var _hook_blood: Node3D = $HookBlood
@onready var _flash: PanicFlashOverlay = $WoundFlash
@onready var _vignette_layer: CanvasLayer = $WoundVignette
@onready var _vignette: ShaderMaterial = ($WoundVignette/Frame as ColorRect).material
@onready var _scrape_sfx: AudioStreamPlayer3D = $ScrapeSfx


func _ready() -> void:
	_rng.randomize()
	_axe.wrenched.connect(noise_made.emit)
	_axe.taken.connect(_on_axe_taken)
	bell.wedge_handle.strained.connect(_on_wedge_strained)
	bell.wedge_handle.released.connect(_on_wedge_released)
	bell.wedge_handle.finished.connect(_on_wedge_finished)
	bell.pin_handle.struck.connect(_on_pin_struck)
	bell.deck_broken.connect(func() -> void: _is_dragged = true)
	bell.door_hit.connect(_on_door_hit)
	bell.landed.connect(_on_bell_landed)
	bellringer.player_caught.connect(_on_player_caught)
	set_physics_process(false)


func setup(player: PlayerController, hud: GameHud, lightning: LightningController) -> void:
	_player = player
	_hud = hud
	_lightning = lightning
	_seal.setup(sky, player.manga_post)
	_refresh_prompts()
	set_physics_process(true)


func has_axe() -> bool:
	return _axe.is_taken


## Возрождение у входа на звонницу: схватка с самого начала, топор снова в столбе.
func reset() -> void:
	for tween: Tween in [_wound_tween, _mount_tween, _swing_tween]:
		if tween != null:
			tween.kill()
	_slow_motion.cancel()
	_flash.cancel()
	_vignette_layer.hide()
	_axe_swing.hide()
	for drop: Node in _blood.get_children():
		drop.queue_free()
	_blood_left = 0
	_hook_blood.hide()
	ChapterManager.player_wounded = false
	ChapterManager.red_accent_intensity = 0.0
	_axe.put_back()
	roof_door.is_axe_tried = false
	bell.reset()
	_seal.reset()
	_set_phase(Phase.WAITING)
	set_physics_process(true)


## Панель отладки: колокол упал, Звонарь повержен, герой ранен.
func lie_finished() -> void:
	ChapterManager.player_wounded = true
	ChapterManager.red_accent_intensity = 1.0
	_hook_blood.show()
	_axe.is_taken = true
	_axe.hide()
	bell.lie_fallen()
	_finish_bellringer()


func _physics_process(delta: float) -> void:
	_phase_time += delta
	_drip()
	if phase in [Phase.MOUNTING, Phase.RINGING, Phase.DISMOUNTING]:
		bellringer.update_threat(bellringer.global_position.distance_to(_player.global_position))
	match phase:
		Phase.SUMMONED:
			_wait_for_bellringer()
		Phase.HUNT:
			if _is_in_reach(lunge_distance):
				_start_lunge()
		Phase.LUNGE:
			if _phase_time >= lunge_windup_sec:
				_finish_lunge()
		Phase.STAGGER:
			if _phase_time >= stagger_sec:
				_go_to_rope()
		Phase.TO_ROPE:
			if bellringer.is_errand_done():
				_mount_deck()
		Phase.RINGING:
			_ring(delta)
		Phase.CHASE:
			if _phase_time >= chase_sec:
				_go_to_rope()
		Phase.COLLAPSE:
			# Колокол накрыл его и несёт с собой вниз
			if _is_dragged:
				bellringer.global_position.y = minf(bellringer.global_position.y, bell.get_lip_height())


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0
	_refresh_prompts()


## Окно открыто: Звонарь на настиле под колоколом и держит верёвку.
func is_window_open() -> bool:
	return phase == Phase.RINGING and _phase_time >= telegraph_sec


func _refresh_prompts() -> void:
	bell.wedge_handle.prompt = prompt_wedge
	bell.wedge_handle.prompt_blocked = prompt_wedge_no_axe
	bell.wedge_handle.is_blocked = not has_axe()
	if phase in [Phase.COLLAPSE, Phase.OVER]:
		bell.pin_handle.prompt = ""
	elif not has_axe():
		bell.pin_handle.prompt = prompt_pin_no_axe
	elif not bell.is_wedge_out:
		bell.pin_handle.prompt = prompt_pin_wedged
	else:
		bell.pin_handle.prompt = prompt_pin if is_window_open() else prompt_pin_early


# --- Приход и ранение ---

func _on_axe_taken() -> void:
	_hud.show_item(_axe.item_name, _axe.icon)
	roof_door.is_axe_tried = true
	started.emit()
	var is_near := absf(bellringer.global_position.y - _player.global_position.y) < near_height
	if bellringer.visible and (is_near or bellringer.ai_state == FacelessBellringer.AIState.CHASE):
		_start_hunt()
		return
	bellringer.set_active(false)
	_chimes = 0
	_set_phase(Phase.SUMMONED)


func _wait_for_bellringer() -> void:
	if (_chimes == 0 and _phase_time >= summon_chimes_sec.x) or (_chimes == 1 and _phase_time >= summon_chimes_sec.y):
		_chimes += 1
		bellringer.chime_from_afar(_flight_foot.global_position)
	if _phase_time >= summon_sec:
		bellringer.emerge_at(_flight_foot.global_transform)
		_start_hunt()


## Он знает, где игрок: на звоннице прятаться негде. До ранения он не убивает.
func _start_hunt() -> void:
	bellringer.is_relentless = true
	bellringer.can_catch = false
	_set_phase(Phase.HUNT)


func _is_in_reach(reach: float) -> bool:
	var offset := _player.global_position - bellringer.global_position
	return (
		_player.controls_enabled
		and Vector2(offset.x, offset.z).length() <= reach
		and absf(offset.y) < bellringer.catch_height
		and bellringer.perception.has_line_of_sight()
	)


func _start_lunge() -> void:
	bellringer.start_errand(bellringer.global_position, 0.0, _player)
	bellringer.visual.play_kill_strike()
	_scrape_sfx.global_position = bellringer.global_position + Vector3.UP * 1.4
	_scrape_sfx.play()
	_set_phase(Phase.LUNGE)


func _finish_lunge() -> void:
	if not _is_in_reach(lunge_reach):
		bellringer.end_errand()
		_set_phase(Phase.HUNT)
		return
	_wound_player()
	_set_phase(Phase.STAGGER)


## Удар ранит, а не убивает: управление остаётся у игрока. Невидимость из панели отладки от него не спасает, иначе схватку не пройти.
func _wound_player() -> void:
	ChapterManager.player_wounded = true
	var away := _player.global_position - bellringer.global_position
	away.y = 0.0
	_player.shove(away.normalized() * shove_speed)
	_player.add_camera_shake(wound_shake)
	_flash.flash(wound_flash)
	_blood_left = blood_count
	_hook_blood.show()
	_spill(_player.global_position, blood_first_size)
	_wound_tween = create_tween().set_parallel()
	_wound_tween.tween_property(ChapterManager, "red_accent_intensity", 1.0, accent_rise_sec)
	_wound_tween.tween_callback(AudioManager.play.bind(&"WakeBreath")).set_delay(breath_delay_sec)
	_wound_tween.tween_callback(_hud.show_thought.bind(wound_thought)).set_delay(_flash.duration + wound_thought_delay_sec)
	_vignette_layer.show()
	_wound_tween.tween_method(_pulse_vignette, 0.0, 1.0, vignette_sec)
	_wound_tween.chain().tween_callback(_vignette_layer.hide)
	player_wounded.emit()


func _pulse_vignette(ratio: float) -> void:
	_vignette.set_shader_parameter(&"strength", (1.0 - ratio) * (0.65 + 0.35 * cos(TAU * vignette_pulses * ratio)))


# --- Верёвка ---

func _go_to_rope() -> void:
	bellringer.is_relentless = false
	bellringer.can_catch = false
	bellringer.start_errand(_deck_entry.global_position, rope_speed)
	# После удара он в том же состоянии ИИ: шаг надо вернуть самим
	bellringer.visual.set_state(BellringerVisual.State.CHASE)
	_set_phase(Phase.TO_ROPE)


func _mount_deck() -> void:
	_set_phase(Phase.MOUNTING)
	bell.strain_rope()
	bellringer.set_physics_process(false)
	_mount_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_step(bellringer.global_transform, _deck_edge.global_transform, mount_sec, mount_hop)
	_step(_deck_edge.global_transform, _deck_stand.global_transform, deck_walk_sec, 0.0)
	_mount_tween.tween_callback(_start_ringing)


## Один переход в _mount_tween. Навигации на настиле нет: через цепь, вниз по скобам и обратно Звонаря ведёт сама схватка.
func _step(from: Transform3D, to: Transform3D, seconds: float, hop: float) -> void:
	var speed := from.origin.distance_to(to.origin) / seconds
	_mount_tween.tween_method(func(ratio: float) -> void:
		var spot := from.origin.lerp(to.origin, ratio)
		spot.y += hop * 4.0 * ratio * (1.0 - ratio)
		bellringer.global_position = spot
		bellringer.rotation.y = lerp_angle(from.basis.get_euler().y, to.basis.get_euler().y, ratio)
		bellringer.visual.animate(get_physics_process_delta_time(), speed, 0.0)
	, 0.0, 1.0, seconds)


## Он в центре настила, ровно под колоколом: руки уходят вверх, к верёвке.
func _start_ringing() -> void:
	bellringer.visual.animate(0.0, 0.0, 0.0)
	bellringer.visual.set_state(BellringerVisual.State.RING)
	_tolls = 0
	_pulls = 0
	bell.is_ringing = true
	_set_phase(Phase.RINGING)


## Рывки верёвки через равные промежутки: первый удар — вместе с окном. Каждый удар сгущает тьму: ради этого Звонарь и бросает погоню. Клип ring_bell идёт в том же ритме сам.
func _ring(delta: float) -> void:
	var time := _phase_time - telegraph_sec
	if time >= window_sec:
		_leave_deck()
		return
	if time >= _pulls * toll_interval - toll_windup_sec and _pulls * toll_interval < window_sec:
		_pulls += 1
		bell.pull_rope()
	if time >= _tolls * toll_interval and _tolls < _pulls:
		_tolls += 1
		bell.toll()
		_seal.toll()
		_player.add_camera_shake(hit_shake)
		if _tolls == 1:
			_refresh_prompts()
	if bell.is_wedge_out and time >= 0.0:
		bell.show_pin_ready(delta, window_sec - time)


func _leave_deck() -> void:
	bell.is_ringing = false
	bell.hide_pin_ready()
	bellringer.visual.set_state(BellringerVisual.State.CHASE)
	_set_phase(Phase.DISMOUNTING)
	_mount_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_step(_deck_stand.global_transform, _deck_edge.global_transform, deck_walk_sec, 0.0)
	_step(_deck_edge.global_transform, _deck_entry.global_transform, mount_sec, mount_hop)
	_mount_tween.tween_callback(_start_chase)


## Теперь он гонится насмерть.
func _start_chase() -> void:
	bellringer.end_errand()
	bellringer.is_relentless = true
	bellringer.can_catch = true
	bellringer.set_physics_process(true)
	_set_phase(Phase.CHASE)


## Дальше идёт сцена смерти: схватка ждёт возрождения и не трогает ни позу Звонаря, ни колокол.
func _on_player_caught() -> void:
	# Поймали ещё до топора, на нижних ярусах: останавливать нечего
	if phase != Phase.WAITING:
		set_physics_process(false)


# --- Топор, клин и штифт ---

func _on_wedge_strained(ratio: float) -> void:
	bell.loosen_wedge(ratio)
	if _hits < wedge_hits.size() and ratio >= wedge_hits[_hits]:
		_hits += 1
		_strike(bell.play_wedge_hit)


func _on_wedge_released() -> void:
	_hits = 0
	bell.loosen_wedge(0.0)


func _on_wedge_finished() -> void:
	_hits = 0
	bell.knock_wedge_out()
	_seal.crack()
	_player.add_camera_shake(hit_shake)
	_hud.show_thought(line_wedge_out)
	_refresh_prompts()


func _on_pin_struck() -> void:
	if not (has_axe() and bell.is_wedge_out and is_window_open()):
		return
	# С этого мига Звонарь обречён: ни окно, ни погоня уже не идут
	_set_phase(Phase.COLLAPSE)
	_strike(_collapse)


## Штифт вылетел, цепи лопаются: взгляд идёт к колоколу, и на самом изломе настила время замедляется.
func _collapse() -> void:
	bell.collapse()
	_seal.release()
	_player.add_camera_shake(collapse_shake)
	_player.steer_look(_collapse_look.global_position, look_steer_sec)
	create_tween().tween_callback(_slow_motion.play).set_delay(bell.get_break_delay() - slow_lead_sec)


## Топор взлетает перед глазами и бьёт.
func _strike(on_hit: Callable) -> void:
	if _swing_tween != null:
		_swing_tween.kill()
	_axe_swing.show()
	_swing_tween = create_tween()
	_swing_tween.tween_method(_pose_axe, 0.0, 1.0, axe_swing_sec)
	_swing_tween.parallel().tween_callback(func() -> void:
		_player.add_camera_shake(hit_shake)
		on_hit.call()
	).set_delay(axe_swing_sec * axe_hit_ratio)
	_swing_tween.tween_callback(_axe_swing.hide)


func _pose_axe(ratio: float) -> void:
	var blow := smoothstep(0.15, axe_hit_ratio, ratio) - 0.25 * smoothstep(0.70, 1.0, ratio)
	var hand := _axe_raised.transform.interpolate_with(_axe_struck.transform, blow)
	_axe_swing.global_transform = _player.camera.global_transform * hand


# --- Обрушение ---

func _finish_bellringer() -> void:
	_is_dragged = false
	bellringer.chime_3d.stop()
	bellringer.set_active(false)
	ChapterManager.bellringer_defeated = true
	_set_phase(Phase.OVER)
	bellringer_fallen.emit()


func _on_door_hit() -> void:
	roof_door.burst_open()
	_player.add_camera_shake(collapse_shake)


## Колокол на дне, Звонарь под ним.
func _on_bell_landed() -> void:
	_finish_bellringer()
	_player.add_camera_shake(impact_shake)


# --- Кровь ---

## Раненый роняет каплю через каждые несколько шагов, пока они не кончатся.
func _drip() -> void:
	if _blood_left <= 0 or not _player.is_on_floor():
		return
	var spot := _player.global_position
	if Vector2(spot.x - _blood_from.x, spot.z - _blood_from.z).length() >= blood_step:
		var side := _player.global_basis.x * _rng.randf_range(-blood_side, blood_side)
		_spill(spot + side, _rng.randf_range(blood_drop_size.x, blood_drop_size.y))


## Пятно ложится только на ровный пол. На ступенях и у края капля пропадает: висеть в воздухе ей нельзя.
func _spill(spot: Vector3, size: float) -> void:
	_blood_from = _player.global_position
	var mask := bellringer.perception.sight_blockers
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 1.0, mask))
	if hit.is_empty():
		return
	var splash := blood_scene.instantiate() as BloodSplash
	# У края большое пятно не помещается, а маленькое ещё может лечь
	while size > blood_drop_size.x and not splash.is_floor_flat(space, hit.position, size, mask):
		size = maxf(size * 0.6, blood_drop_size.x)
	if not splash.is_floor_flat(space, hit.position, size, mask):
		splash.free()
		return
	_blood_left -= 1
	_blood.add_child(splash)
	splash.lay(hit.position, hit.normal, size, _rng.randf_range(0.0, 100.0), _blood_left)
