extends SceneTree
## Проверка готовой сборки: сам .pck, а не проект. Экспорт умеет молча терять значения, поэтому списки настроек читаем оттуда же, откуда игра.
## Запуск из корня репозитория, из папки вне проекта тоже можно:
## godot --headless --main-pack build/windows_steam/EclipseBelltower.pck -s game/tools/check_export.gd
## Для демо в конце добавить: -- demo. Для снимка вкладок — запустить с окном и добавить: -- shot=папка. Код выхода 1, если есть провал.

const LANGUAGES: Array[String] = ["ru", "en", "zh_CN", "ja"]
const SELECTORS: Array[String] = ["%WindowOption", "%ResolutionOption", "%VsyncOption", "%InvertOption", "%SwayOption", "%SubtitleOption"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900)]
## Панель настроек не подходит к краю экрана ближе, в точках холста 1280×720.
const MIN_MARGIN: float = 24.0

var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var is_demo := "demo" in OS.get_cmdline_user_args()
	_check("Запущен .pck, а не проект", not FileAccess.file_exists("res://export_presets.cfg"))
	_check("В сборке нет tools/, tests/, docs/ и marketing/", ["tools", "tests", "docs", "marketing"].all(func(folder: String) -> bool: return not DirAccess.dir_exists_absolute("res://" + folder)))
	_check("Лицензии внутри", FileAccess.file_exists("res://LICENSES.txt") and FileAccess.file_exists("res://LICENSES_GODOT.txt"))
	_check("Акт V: в полной версии есть, в демо нет", ResourceLoader.exists("res://scenes/acts/Act5_Courtyard_Dawn.tscn") != is_demo)
	_check("Заставка чёрная, без картинки", ProjectSettings.get_setting("application/boot_splash/show_image") == false and ProjectSettings.get_setting("application/boot_splash/bg_color") == Color.BLACK)
	_check("Физическая интерполяция включена", ProjectSettings.get_setting("physics/common/physics_interpolation") == true and physics_interpolation)
	_check("Достижения на месте", root.has_node("AchievementManager"))
	await _check_settings()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _check_settings() -> void:
	var settings := root.get_node("GameSettings")
	var shot_folder := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("shot="):
			shot_folder = argument.trim_prefix("shot=")
	for size: Vector2i in SIZES:
		root.size = size
		change_scene_to_file("res://scenes/Game.tscn")
		await _frames(40)
		var menu: Control = current_scene.get_node("MenuLayer/InteractiveMenu")
		menu.get_node("%SettingsButton").pressed.emit()
		var panel: Control = menu.get_node("SettingsPanel")
		var frame: Control = panel.get_node("CenterBox/Panel")
		for language: String in LANGUAGES:
			settings.language = language
			var margin := INF
			for tab: int in 3:
				panel.show_tab(tab)
				await _frames(4)
				var rect := frame.get_global_rect()
				margin = minf(margin, minf(minf(rect.position.x, rect.position.y), minf(panel.size.x - rect.end.x, panel.size.y - rect.end.y)))
				if not shot_folder.is_empty():
					root.get_texture().get_image().save_png("%s/settings_%s_%d_%d.png" % [shot_folder, language, size.y, tab])
			_check("Настройки %s, %d×%d: до края экрана не меньше %d" % [language, size.x, size.y, MIN_MARGIN], margin >= MIN_MARGIN, "%.0f" % margin)
			if size == SIZES[0]:
				_check_selectors(panel, language)


## Каждое значение каждого списка — непустая подпись, а не ключ перевода.
func _check_selectors(panel: Control, language: String) -> void:
	for path: String in SELECTORS:
		var selector: Button = panel.get_node(path)
		var options: PackedStringArray = selector.options
		var texts := Array(options).map(func(option: String) -> String: return selector.tr(option))
		var has_words := texts.all(func(text: String) -> bool: return not text.strip_edges().is_empty() and not text.begins_with("SETTINGS_"))
		var shown := selector.tr(selector.text)
		_check("%s, список %s" % [language, selector.name], options.size() >= 2 and has_words and shown in texts, "«%s» из %s" % [shown, texts])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
