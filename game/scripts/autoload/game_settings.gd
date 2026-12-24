extends Node
## Настройки игрока. Хранятся в user://settings.cfg и переживают перезапуск игры.

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"

## Множители к чувствительности, заданной в Player.tscn.
var mouse_look: float = 1.0
var stick_look: float = 1.0
## Общая громкость от 0 до 1.
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_linear(0, master_volume)
## Масштаб рендера 3D от 0.75 до 1: меньше пикселей — выше FPS на слабой видеокарте. Интерфейс остаётся чётким.
var render_scale: float = 1.0:
	set(value):
		render_scale = clampf(value, 0.75, 1.0)
		(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = render_scale


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var file := ConfigFile.new()
	# Файла нет при первом запуске: остаются значения по умолчанию
	if file.load(PATH) != OK:
		return
	mouse_look = file.get_value(SECTION, "mouse_look", mouse_look)
	stick_look = file.get_value(SECTION, "stick_look", stick_look)
	master_volume = file.get_value(SECTION, "master_volume", master_volume)
	render_scale = file.get_value(SECTION, "render_scale", render_scale)


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "mouse_look", mouse_look)
	file.set_value(SECTION, "stick_look", stick_look)
	file.set_value(SECTION, "master_volume", master_volume)
	file.set_value(SECTION, "render_scale", render_scale)
	var error := file.save(PATH)
	if error != OK:
		push_error("GameSettings: не удалось сохранить %s: %s" % [PATH, error_string(error)])
