class_name InteractiveMenu
extends Control
## Главное меню. Фон — ролик Veo с Звонарём, разобранный на кадры: положение курсора или стика по X поворачивает его
## голову. Кадры и маски неба готовит tools/build_menu_veo.py, живой дождь льёт menu_rain.gdshader.

signal continue_requested
signal start_requested
signal quit_requested

## Кадры поворота слева направо, на равных углах.
@export var frames: SpriteFrames
@export var animation: StringName = &"default"
## Чем больше, тем быстрее взгляд догоняет курсор.
@export var follow_response: float = 4.0
@export_range(0.0, 1.0) var stick_deadzone: float = 0.15

## Первый пункт, когда есть сохранение. %s — номер акта.
@export var continue_text: String = "MENU_CONTINUE"

## Куда смотрит герой: 0 — левый край, 1 — правый.
var look_position: float = 0.5
var frame_index: int = -1

var _look_target: float = 0.5
var _saved_act: Acts.Id = Acts.Id.NONE

@onready var _picture: TextureRect = $Picture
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
	_settings.closed.connect(_on_settings_closed)
	GameSettings.language_changed.connect(_update_continue_text)
	set_process(false)
	_show_frame()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_look_target = clampf((event as InputEventMouseMotion).position.x / size.x, 0.0, 1.0)
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X:
			var value := motion.axis_value if absf(motion.axis_value) > stick_deadzone else 0.0
			_look_target = (value + 1.0) * 0.5


func _process(delta: float) -> void:
	look_position = lerpf(look_position, _look_target, 1.0 - exp(-follow_response * delta))
	_show_frame()


## saved_act — акт из сохранения. NONE — его нет, и пункта «Продолжить» тоже.
func open(saved_act: Acts.Id) -> void:
	show()
	set_process(true)
	_menu.show()
	_continue_button.visible = saved_act != Acts.Id.NONE
	_saved_act = saved_act
	_update_continue_text()
	(_continue_button if _continue_button.visible else _start_button).grab_focus()


func close() -> void:
	hide()
	set_process(false)


func _update_continue_text() -> void:
	_continue_button.text = tr(continue_text) % Acts.NUMERALS[_saved_act]


func _show_frame() -> void:
	var index := roundi(look_position * (frames.get_frame_count(animation) - 1))
	if index == frame_index:
		return
	frame_index = index
	_picture.texture = frames.get_frame_texture(animation, index)
	(_picture.material as ShaderMaterial).set_shader_parameter(&"frame", index)


func _open_settings() -> void:
	_menu.hide()
	_settings.open()


func _on_settings_closed() -> void:
	_menu.show()
	_settings_button.grab_focus()
