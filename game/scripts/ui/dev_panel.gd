class_name DevPanel
extends CanvasLayer
## Панель разработчика на F9: запуск любого акта, судьба Послушника, невидимость для Звонаря. В релизной сборке её нет.
## Открывается в главном меню, на паузе и в игре. Акты отсюда идут с пометкой is_debug_launch: сохранение игрока не меняется.

const TOGGLE_KEY: Key = KEY_F9
const GHOST_TEXTS: Dictionary[bool, String] = {false: "Невидимость и неуязвимость: выключены", true: "Невидимость и неуязвимость: включены"}

var _has_paused_game: bool = false
## Что было до панели: режим мыши и выбранный пункт меню.
var _mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _focus_owner: Control

@onready var _shell: GameShell = owner
## Кнопки актов по порядку, начиная с Акта I.
@onready var _act_buttons: Array[Button] = [%ActIButton, %ActIIButton, %ActIIIButton, %ActIVButton, %ActVButton]
## По порядку NoviceFate.
@onready var _fate_buttons: Array[Button] = [%UndecidedButton, %SavedButton, %AbandonedButton]
@onready var _belfry_button: Button = %BelfryButton
@onready var _roof_button: Button = %RoofButton
@onready var _dawn_button: Button = %DawnButton
@onready var _ghost_button: Button = %GhostButton


func _ready() -> void:
	hide()
	if not OS.is_debug_build():
		queue_free()
		return
	for i: int in _act_buttons.size():
		_act_buttons[i].pressed.connect(_launch.bind(i + 1))
	_belfry_button.pressed.connect(_launch.bind(Acts.Id.BELLTOWER, ChapterManager.DebugSpot.BELFRY))
	_roof_button.pressed.connect(_launch.bind(Acts.Id.BELLTOWER, ChapterManager.DebugSpot.ROOF))
	_dawn_button.pressed.connect(_launch.bind(Acts.Id.COURTYARD, ChapterManager.DebugSpot.DAWN))
	_ghost_button.toggled.connect(_on_ghost_toggled)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var is_toggle := key != null and key.pressed and not key.echo and key.physical_keycode == TOGGLE_KEY
	if visible and (is_toggle or event.is_action_pressed("pause_game")):
		get_viewport().set_input_as_handled()
		close()
	elif is_toggle and _shell.state in [GameShell.State.TITLE, GameShell.State.PLAYING, GameShell.State.PAUSED]:
		get_viewport().set_input_as_handled()
		open()


func open() -> void:
	_has_paused_game = _shell.state == GameShell.State.PLAYING
	_mouse_mode = Input.get_mouse_mode()
	_focus_owner = get_viewport().gui_get_focus_owner()
	if _has_paused_game:
		get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_fate_buttons[ChapterManager.novice_fate].button_pressed = true
	_ghost_button.set_pressed_no_signal(ChapterManager.is_player_ghost)
	_ghost_button.text = GHOST_TEXTS[ChapterManager.is_player_ghost]
	show()
	_act_buttons[clampi(ChapterManager.current_act - 1, 0, _act_buttons.size() - 1)].grab_focus()


func close() -> void:
	hide()
	if _has_paused_game:
		get_tree().paused = false
	Input.set_mouse_mode(_mouse_mode)
	if is_instance_valid(_focus_owner):
		_focus_owner.grab_focus()


func _launch(act: int, spot: ChapterManager.DebugSpot = ChapterManager.DebugSpot.START) -> void:
	var fate := _fate_buttons.find_custom(func(button: Button) -> bool: return button.button_pressed)
	hide()
	ChapterManager.launch_debug(act as Acts.Id, fate as ChapterManager.NoviceFate, spot)


func _on_ghost_toggled(is_on: bool) -> void:
	ChapterManager.is_player_ghost = is_on
	_ghost_button.text = GHOST_TEXTS[is_on]
