class_name GameShell
extends Node
## Игровая оболочка: игрок, HUD, постобработка, гроза. Общий звук — в AudioManager. Сцены актов сменяются внутри ActSlot.
## Порядком актов управляет ChapterManager, оболочка выполняет его команды.

enum State { TITLE, PLAYING, PAUSED, TRANSITION, CAUGHT }

@export var fade_out_duration: float = 0.7
@export var fade_in_duration: float = 0.9
## Книжка открывается на столько метров дальше от Звонаря, чем захлопывается, иначе он мигал бы на границе.
@export var journal_reopen_margin: float = 1.0

var state: State = State.TITLE
var act_level: ActLevel

var _fade_tween: Tween

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $HUD
@onready var lightning: LightningController = $LightningController
@onready var _journal: JournalOverlay = $JournalOverlay
@onready var _manga_post: MangaPostProcess = $Player/Head/Camera3D/MangaPostProcess
@onready var _act_slot: Node3D = $ActSlot
@onready var _kill_sequence: KillSequence = $KillSequence
@onready var _main_menu: InteractiveMenu = $MenuLayer/InteractiveMenu
@onready var _pause_menu: PauseMenu = $MenuLayer/PauseMenu
@onready var _credits: CreditsScreen = $MenuLayer/CreditsScreen
@onready var _demo_end: DemoEndScreen = $MenuLayer/DemoEndScreen
@onready var _fade_rect: ColorRect = $TransitionLayer/FadeRect


func _ready() -> void:
	_main_menu.continue_requested.connect(_on_continue_requested)
	_main_menu.start_requested.connect(_on_start_requested)
	_main_menu.quit_requested.connect(get_tree().quit)
	_pause_menu.resume_requested.connect(_resume)
	_pause_menu.main_menu_requested.connect(ChapterManager.return_to_title)
	_pause_menu.quit_requested.connect(get_tree().quit)
	hud.retry_requested.connect(_on_retry_requested)
	_journal.closed.connect(_on_journal_closed)
	player.lantern_toggled.connect(AudioManager.set_lantern_open)
	player.interact_prompt_changed.connect(hud.set_interact_prompt)
	player.hold_progress_changed.connect(hud.set_hold_progress)
	player.stamina_changed.connect(hud.set_stamina)
	lightning.intensity_changed.connect(_manga_post.set_lightning_flash)
	lightning.intensity_changed.connect(_main_menu.backdrop.set_lightning_intensity)
	lightning.flashed.connect(AudioManager.thunder.play_after_flash)
	_kill_sequence.struck.connect(_on_kill_struck)
	ChapterManager.begin(self)


## Индикатор ждёт, пока экран свободен: под карточкой, в заставке и при гибели его нет. На паузе скрыт весь HUD.
func _process(_delta: float) -> void:
	hud.set_new_clue_shown(
		_journal.has_new_entry()
		and state == State.PLAYING
		and ChapterManager.has_journal
		and player.controls_enabled
		and not player.is_reading
	)


## Книжка не останавливает мир, поэтому захлопнуть её может и Звонарь.
func _physics_process(_delta: float) -> void:
	if _journal.is_open and act_level.is_journal_threatened():
		_journal.close_by_threat()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("journal") and _can_open_journal():
		get_viewport().set_input_as_handled()
		player.set_reading(true)
		hud.hold_lines(true)
		_journal.open()
		return
	if not event.is_action_pressed("pause_game"):
		return
	if state == State.PLAYING:
		_pause()
		get_viewport().set_input_as_handled()
	elif state == State.PAUSED:
		_resume()
		get_viewport().set_input_as_handled()


func mount_act(level: ActLevel) -> void:
	act_level = level
	_journal.clear()
	level.clue_read.connect(_journal.record)
	_act_slot.add_child(level)
	level.setup(player, hud, lightning)
	level.player_caught.connect(_on_player_caught)
	player.place_at(level.entry_point.global_transform)


func unmount_act() -> void:
	hud.clear()
	act_level.queue_free()
	act_level = null
	await get_tree().process_frame


func show_title() -> void:
	state = State.TITLE
	player.set_controls_enabled(false)
	player.set_lantern_viewmodel_visible(false)
	# После титров 3D выключено. Фон меню стоит в том же мире, что и акт, но далеко над ним
	get_viewport().disable_3d = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_main_menu.open(ChapterManager.saved_act)


## Начало игры с текущего акта: с титула или после запуска акта через F6.
func start_play() -> void:
	_main_menu.close()
	get_viewport().disable_3d = false
	player.set_lantern_viewmodel_visible(true)
	player.camera.make_current()
	player.activate_audio_listener()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	start_act()


func start_act() -> void:
	resume_after_cover()
	act_level.start()


func resume_after_cover() -> void:
	state = State.PLAYING
	hud.show_gameplay_hud()
	player.set_controls_enabled(not act_level.is_intro_playing)


## Затемнение. Игрок идёт дальше, пока экран не станет чёрным: переход без рывка.
func cover(duration: float = fade_out_duration) -> void:
	state = State.TRANSITION
	_journal.close()
	_fade_rect.visible = true
	await _fade_to(1.0, duration)
	player.set_controls_enabled(false)


func uncover() -> void:
	await _fade_to(0.0, fade_in_duration)
	_fade_rect.visible = false


## Конец демо: прощальный экран на 4 языках. Дождётся, пока игрок нажмёт «В главное меню».
func show_demo_end() -> void:
	await unmount_act()
	hud.hud_root.hide()
	player.set_lantern_viewmodel_visible(false)
	get_viewport().disable_3d = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_demo_end.open()
	# Без await: игрок может уйти в меню, пока экран ещё проявляется
	uncover()
	await _demo_end.menu_requested
	await cover()


## Конец игры на чёрном экране: финальный текст, титры, последнее слово. Мир под ними больше не нужен. Ветер и дыхание доигрывает AudioManager.
func show_credits() -> void:
	await unmount_act()
	hud.hud_root.hide()
	player.set_lantern_viewmodel_visible(false)
	get_viewport().disable_3d = true
	_credits.play()
	_fade_rect.visible = false
	await _credits.finished


func _fade_to(alpha: float, duration: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "modulate:a", alpha, duration)
	await _fade_tween.finished


func _on_continue_requested() -> void:
	if state == State.TITLE:
		ChapterManager.continue_game()


func _on_start_requested() -> void:
	if state != State.TITLE:
		return
	await cover()
	start_play_from_black()


## Начало игры с чёрного экрана. Акт рисует первые кадры, пока он ещё чёрный.
func start_play_from_black() -> void:
	_fade_rect.modulate.a = 1.0
	_fade_rect.visible = true
	start_play()
	await get_tree().process_frame
	await get_tree().process_frame
	await uncover()


## Открытая карточка или окно засова держат player.is_reading: книжка поверх них не открывается.
func _can_open_journal() -> bool:
	return (
		state == State.PLAYING
		and not get_tree().paused
		and ChapterManager.has_journal
		and player.controls_enabled
		and not player.is_reading
		and not act_level.is_journal_threatened(journal_reopen_margin)
	)


func _on_journal_closed() -> void:
	player.set_reading(false)
	hud.hold_lines(false)


func _pause() -> void:
	state = State.PAUSED
	player.set_controls_enabled(false)
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Титры и подсказки не должны просвечивать сквозь подложку меню
	hud.hide()
	AudioManager.set_pause_muffled(true)
	_pause_menu.open()


func _resume() -> void:
	if state != State.PAUSED:
		return
	_pause_menu.close()
	AudioManager.set_pause_muffled(false)
	hud.show()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	resume_after_cover()


func _on_player_caught(killer: FacelessBellringer) -> void:
	if state != State.PLAYING:
		return
	state = State.CAUGHT
	ChapterManager.count_death()
	_journal.close_by_threat()
	AudioManager.reset_effects()
	hud.hide_for_kill_sequence()
	_kill_sequence.play(player, killer)


func _on_kill_struck() -> void:
	AudioManager.play(&"BellringerCatch")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_caught_overlay(act_level.act)


func _on_retry_requested() -> void:
	if state != State.CAUGHT:
		return
	_kill_sequence.stop()
	ChapterManager.respawn()
	player.activate_audio_listener()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	resume_after_cover()
