class_name InteractiveMenu
extends Control
## Главное меню. Фон — живая 3D-сцена MenuBackdrop3D: Звонарь следит за курсором или стиком, фонарь на цепи можно толкнуть и потянуть мышью.
## Щелчки по пунктам забирают сами кнопки, сюда доходит только то, что мимо них.

signal continue_requested
signal start_requested
signal quit_requested

## Курсоры рисует GameSettings.CURSORS: эти две формы отданы фонарю.
const HOVER_SHAPE: Control.CursorShape = Control.CURSOR_MOVE
const GRAB_SHAPE: Control.CursorShape = Control.CURSOR_DRAG

@export_range(0.0, 1.0) var stick_deadzone: float = 0.15
## Скрип цепи: событие AudioManager и громкость слабого скрипа относительно сильного.
@export var creak_event: StringName = &"MenuChain"
@export var creak_quiet_db: float = -10.0
## Первый пункт, когда есть сохранение. %s — номер акта.
@export var continue_text: String = "MENU_CONTINUE"

var _saved_act: Acts.Id = Acts.Id.NONE
## Где курсор: по нему решается, на фонаре ли он.
var _mouse_point: Vector2 = Vector2.INF
## Когда мышь двигалась в прошлый раз, мс: из этого считается скорость взмаха.
var _last_motion_msec: int = 0

@onready var backdrop: MenuBackdrop = $MenuBackdrop3D
@onready var _menu: Control = $Menu
@onready var _continue_button: Button = %ContinueButton
@onready var _start_button: Button = %StartButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: SettingsPanel = $SettingsPanel


func _ready() -> void:
	_continue_button.pressed.connect(continue_requested.emit)
	_start_button.pressed.connect(start_requested.emit)
	_settings_button.pressed.connect(_open_settings)
	(%QuitButton as Button).pressed.connect(quit_requested.emit)
	(%DemoLabel as Label).visible = ChapterManager.is_demo
	_settings.closed.connect(_on_settings_closed)
	backdrop.lantern.creaked.connect(_on_lantern_creaked)
	GameSettings.language_changed.connect(_update_continue_text)
	set_process(false)


## Взгляд ведёт любое движение мыши, даже над кнопками.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_mouse_point = (event as InputEventMouseMotion).position
		backdrop.look_at_screen(_mouse_point / size * 2.0 - Vector2.ONE)
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X:
			var value := motion.axis_value if absf(motion.axis_value) > stick_deadzone else 0.0
			backdrop.look_at_screen(Vector2(value, 0.0))


## Мимо кнопок: щелчок, удержание и взмах достаются фонарю, если курсор на нём.
func _gui_input(event: InputEvent) -> void:
	var lantern := backdrop.lantern
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_last_motion_msec = Time.get_ticks_msec()
		if button.pressed and lantern.is_under(backdrop.camera, button.position):
			lantern.grab(backdrop.camera, button.position)
			accept_event()
		elif not button.pressed and lantern.is_held:
			lantern.release()
			accept_event()
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	var now := Time.get_ticks_msec()
	var seconds := (now - _last_motion_msec) / 1000.0
	_last_motion_msec = now
	if lantern.is_held:
		lantern.drag(backdrop.camera, motion.position, seconds)
	elif motion.button_mask & MOUSE_BUTTON_MASK_LEFT and lantern.is_under(backdrop.camera, motion.position) and not lantern.is_under(backdrop.camera, motion.position - motion.relative):
		lantern.swipe(lantern.get_hand_speed(backdrop.camera, motion.position - motion.relative, motion.position, seconds))


## Фонарь качается и сам уходит из-под курсора, поэтому форма курсора проверяется каждый кадр.
func _process(_delta: float) -> void:
	var lantern := backdrop.lantern
	if lantern.is_held:
		mouse_default_cursor_shape = GRAB_SHAPE
	elif _menu.visible and _mouse_point.is_finite() and lantern.is_under(backdrop.camera, _mouse_point):
		mouse_default_cursor_shape = HOVER_SHAPE
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


## saved_act — акт из сохранения. NONE — его нет, и пункта «Продолжить» тоже.
func open(saved_act: Acts.Id) -> void:
	show()
	set_process(true)
	backdrop.set_active(true)
	_menu.show()
	_continue_button.visible = saved_act != Acts.Id.NONE
	_saved_act = saved_act
	_update_continue_text()
	(_continue_button if _continue_button.visible else _start_button).grab_focus()


func close() -> void:
	hide()
	set_process(false)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	backdrop.set_active(false)


func _update_continue_text() -> void:
	_continue_button.text = tr(continue_text) % Acts.NUMERALS[_saved_act]


func _on_lantern_creaked(strength: float) -> void:
	AudioManager.play(creak_event, lerpf(creak_quiet_db, 0.0, strength))


func _open_settings() -> void:
	_menu.hide()
	_settings.open()


func _on_settings_closed() -> void:
	_menu.show()
	_settings_button.grab_focus()
