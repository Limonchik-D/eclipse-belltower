extends SceneTree
## Автопроверка перевода: русский, английский, упрощённый китайский, японский. Запуск из корня репозитория:
## godot --headless --path game --fixed-fps 60 -s res://tools/check_localization.gd
## Код выхода 1, если есть провал. Части можно гонять порознь и одновременно: -- table, -- fonts, -- puzzles, -- textures, -- switch, -- layout и -- large (крупные субтитры) в конце команды.
## Цвет кадра headless не рисует: часть color гоняют с окном, той же командой без --headless.

const TABLE: String = "res://assets/localization/translations.csv"
const LANGUAGES: Array[String] = ["ru", "en", "zh_CN", "ja"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900)]
const FIRST_GLYPH: int = 0x2E80
## Строки, которые во всех языках пишут одинаково.
const SAME_IN_ENGLISH: Array[String] = ["SETTINGS_VSYNC", "MENU_DEMO"]
## Подписи, которые не переводят: названия клавиш и кнопок, подпись автора, лицензии, язык на самом себе.
const PLAIN_TEXT: String = "^([0-9 %/.+…×]*|V-Sync|[A-Z]|Esc|Back|Start|Shift|Limonchik.*|D\\.M\\..*|Godot Engine.*|3D Assets|Created with Hi3D|Thunder Audio|«Thunder-FP33.*|Fonts|Spectral.*|ECLIPSE BELLTOWER|DEMO|I|II|III|IV|V|WASD|Русский|English|简体中文|日本語)$"
const TEXTURES: Array[String] = ["stair_door_scratches", "clue_guard_scratches", "crypt_plinth_scratches", "crypt_epitaph_scratches", "statue_epitaph_scratches", "tower_plaque_scratches", "tower_plaque_card", "novice_note", "lodge_record"]
## Действующие лица и знаки Розы по языкам — основы слов: по-русски они склоняются.
const ROLES: Dictionary[String, Array] = {"ru": ["Страж", "Судь", "Свидетел"], "en": ["Guard", "Judge", "Witness"], "zh_CN": ["守卫", "审判者", "见证者"], "ja": ["番人", "裁き人", "証人"]}
const BELL_AND_SHACKLES: Dictionary[String, Array] = {"ru": ["звон", "оков"], "en": ["bell", "shackles"], "zh_CN": ["钟", "镣铐"], "ja": ["鐘", "枷"]}
const OPPOSITE: Dictionary[String, String] = {"ru": "прямо напротив", "en": "directly opposite", "zh_CN": "正对面", "ja": "真向かい"}
const AXIS: Dictionary[String, String] = {"ru": "одной оси", "en": "one axis", "zh_CN": "同在一条轴线", "ja": "同じ軸"}
const NO_REPEATS: Dictionary[String, String] = {"ru": "не повторяется", "en": "No sign repeats", "zh_CN": "无一重复", "ja": "二つとない"}
## Обет: один и тот же глагол в эпитафии Конрада и на табличке у засова.
const SEALED: Dictionary[String, String] = {"ru": "скрепил обет Вечной Ночи", "en": "the vow of Eternal Night", "zh_CN": "缔结永夜之誓", "ja": "永夜の誓いを結"}
const SEALED_VERB: Dictionary[String, String] = {"ru": "скрепил", "en": "seal", "zh_CN": "缔结", "ja": "結"}
const NOT_SEALED: Dictionary[String, String] = {"ru": "НЕ скрепил", "en": "did NOT seal", "zh_CN": "不曾缔结", "ja": "結ばず"}
const REJECTED: Dictionary[String, String] = {"ru": "отверг обет", "en": "rejected the vow", "zh_CN": "拒绝了誓约", "ja": "誓いを拒み"}
const BURNED: Dictionary[String, Array] = {"ru": ["сжигал чужие фонари", "сжёг чужой фонарь"], "en": ["burned others' lanterns", "burn another's lantern"], "zh_CN": ["焚毁他人提灯", "焚毁他人的提灯"], "ja": ["他人の灯を焼い", "他人の灯を焼か"]}
const EARLY_TO_LATE: Dictionary[String, String] = {"ru": "от самого раннего года к позднему", "en": "earliest year to latest", "zh_CN": "从最早的年份到最晚", "ja": "最も早い年から遅い年へ"}
const LATER: Dictionary[String, String] = {"ru": "на 23 года позже", "en": "23 years later", "zh_CN": "23 年后", "ja": "その23年後"}
const EARLIER: Dictionary[String, String] = {"ru": "на 13 лет раньше Ансельма", "en": "13 years before Anselm", "zh_CN": "比安瑟伦早 13 年", "ja": "アンセルムの13年前"}
## Короче этого последняя строка иероглифов смотрится обрывком.
const MIN_LAST_LINE: int = 5
const DOCUMENT_WORDS: int = 25
## Иероглифов в записке: столько же, сколько в 25 русских словах по времени чтения.
const DOCUMENT_GLYPHS: int = 80

var _failed: int = 0
var _table: Dictionary[String, PackedStringArray] = {}
var _settings: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("GameSettings")
	_read_table()
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "table" in parts:
		_check_table()
		_check_sources()
	if parts.is_empty() or "fonts" in parts:
		_check_fonts()
	if parts.is_empty() or "puzzles" in parts:
		await _check_rose()
		await _check_chapels()
	if parts.is_empty() or "textures" in parts:
		_check_textures()
	if parts.is_empty() or "switch" in parts:
		_check_first_launch()
		await _check_switch()
		await _check_masks()
	if parts.is_empty() or "layout" in parts:
		await _check_layout()
	if parts.is_empty() or "large" in parts:
		await _check_large_text()
	if "color" in parts:
		await _check_color()
	print("ИТОГ: %s" % ("все проверки пройдены" if _failed == 0 else "провалов: %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(title: String, ok: bool, details: String = "") -> void:
	if not ok:
		_failed += 1
	print("%s  %s  %s" % ["OK    " if ok else "ПРОВАЛ", title, details])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


## Перевод ключа, как его выдаёт сама игра.
func _say(key: String) -> String:
	return str(TranslationServer.translate(key))


func _read_table() -> void:
	var file := FileAccess.open(TABLE, FileAccess.READ)
	var header := file.get_csv_line()
	_check("Таблица: колонки keys, ru, en, zh_CN, ja", Array(header) == ["keys"] + LANGUAGES, str(header))
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == LANGUAGES.size() + 1:
			_table[line[0]] = line.slice(1)


func _find(text: String, pattern: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for hit: RegExMatch in RegEx.create_from_string(pattern).search_all(text):
		found.append(hit.get_string())
	return found


func _has_glyphs(text: String) -> bool:
	return Array(text.split("")).any(func(character: String) -> bool: return character.unicode_at(0) >= FIRST_GLYPH)


func _check_table() -> void:
	var empty: Array[String] = []
	var raw: Array[String] = []
	var cyrillic: Array[String] = []
	var same: Array[String] = []
	var no_glyphs: Array[String] = []
	var places: Array[String] = []
	for key: String in _table:
		var texts := _table[key]
		for i: int in LANGUAGES.size():
			_settings.language = LANGUAGES[i]
			var said := _say(key)
			if texts[i].strip_edges().is_empty():
				empty.append(key + "/" + LANGUAGES[i])
			if said == key or said != texts[i].c_unescape():
				raw.append(key + "/" + LANGUAGES[i])
			if i > 0 and not _find(said, "[А-Яа-яЁё]").is_empty():
				cyrillic.append(key + "/" + LANGUAGES[i])
			if i > 1 and not _has_glyphs(said) and key != "MENU_DEMO":
				no_glyphs.append(key + "/" + LANGUAGES[i])
			# Порядок %s и %d важен, порядок клавиш — нет
			var keys_here := Array(_find(said, "\\{\\w+\\}"))
			var keys_there := Array(_find(texts[0], "\\{\\w+\\}"))
			keys_here.sort()
			keys_there.sort()
			if keys_here != keys_there or _find(said, "%[sd]") != _find(texts[0], "%[sd]"):
				places.append(key + "/" + LANGUAGES[i])
		if texts[1] == texts[0] and not key in SAME_IN_ENGLISH:
			same.append(key)
	_settings.language = "ru"
	_check("Таблица: %d ключей, пустых строк нет" % _table.size(), empty.is_empty() and _table.size() > 200, str(empty))
	_check("Таблица: игра переводит каждый ключ на 4 языка", raw.is_empty(), str(raw))
	_check("Таблица: кириллицы в en, zh_CN и ja нет", cyrillic.is_empty(), str(cyrillic))
	_check("Таблица: английский не повторяет русский", same.is_empty(), str(same))
	_check("Таблица: в zh_CN и ja везде своё письмо", no_glyphs.is_empty(), str(no_glyphs))
	_check("Таблица: {клавиши}, %s и %d на месте", places.is_empty(), str(places))


func _list_files(folder: String, extension: String) -> Array[String]:
	var found: Array[String] = []
	for name: String in DirAccess.get_files_at(folder):
		if name.ends_with(extension):
			found.append(folder.path_join(name))
	for name: String in DirAccess.get_directories_at(folder):
		found.append_array(_list_files(folder.path_join(name), extension))
	return found


## Русского текста в сценах и скриптах не осталось, а каждый ключ таблицы где-то нужен. Панель F9 — для разработки, в релизе её нет.
func _check_sources() -> void:
	var left: Array[String] = []
	var used: Dictionary[String, bool] = {}
	var unknown: Array[String] = []
	var files := _list_files("res://scenes", ".tscn") + _list_files("res://scripts", ".gd") + _list_files("res://assets/ui", ".tres")
	for path: String in files:
		if path.contains("DevPanel") or path.contains("dev_panel"):
			continue
		var is_script := path.ends_with(".gd")
		var source := FileAccess.get_file_as_string(path)
		if not is_script:
			source = RegEx.create_from_string("(?m)^(editor_description|value_label) = \"[^\"]*\"").sub(source, "", true)
		for line: String in source.split("\n"):
			var is_hidden := is_script and (line.strip_edges().begins_with("#") or line.contains("@export_group") or line.contains("@export_enum") or line.contains("push_"))
			if is_hidden:
				continue
			for quoted: String in _find(line, "\"[^\"]*\""):
				var text := quoted.trim_prefix("\"").trim_suffix("\"")
				if not _find(text, "[А-Яа-яЁё]").is_empty() and text != "Русский":
					left.append("%s: %s" % [path.get_file(), text])
				if _table.has(text):
					used[text] = true
				elif not is_script and not _find(text, "^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+$").is_empty():
					unknown.append("%s: %s" % [path.get_file(), text])
	var idle: Array[String] = []
	for key: String in _table:
		if not used.has(key):
			idle.append(key)
	_check("Код и сцены: русских строк мимо таблицы нет", left.is_empty(), str(left))
	_check("Сцены: незнакомых ключей нет", unknown.is_empty(), str(unknown))
	_check("Таблица: лишних ключей нет", idle.is_empty(), str(idle))


## Каждый знак есть в шрифтах игры, а иероглифы берутся из шрифта своего языка: у китайского и японского рисунок разный.
func _check_fonts() -> void:
	var server := TextServerManager.get_primary_interface()
	for path: String in ["res://assets/fonts/gothic_regular.tres", "res://assets/fonts/gothic_bold.tres"]:
		var font := load(path) as Font
		for i: int in LANGUAGES.size():
			_settings.language = LANGUAGES[i]
			var missing: Dictionary[String, bool] = {}
			var names: Dictionary[String, bool] = {}
			for key: String in _table:
				var line := TextLine.new()
				line.add_string(_table[key][i].c_unescape().replace("\n", " "), font, 20, LANGUAGES[i])
				var text := _table[key][i].c_unescape().replace("\n", " ")
				for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
					var character := text.substr(glyph["start"], 1)
					if glyph["font_rid"] == RID() or glyph["index"] == 0:
						if character != " ":
							missing[character] = true
					elif character.unicode_at(0) >= FIRST_GLYPH:
						names[server.font_get_name(glyph["font_rid"])] = true
			var own: Array = {"zh_CN": ["Noto Serif SC"], "ja": ["Noto Serif JP"]}.get(LANGUAGES[i], [])
			_check("Шрифт %s, %s: все знаки есть, иероглифы — %s" % [path.get_file(), LANGUAGES[i], own], missing.is_empty() and names.keys() == own, "%s %s" % [missing.keys(), names.keys()])
	_settings.language = "ru"
	_check("Экспорт: данные для переноса китайских и японских строк включены", ProjectSettings.get_setting("internationalization/locale/include_text_server_data"))


## Ответ выводим из улик на каждом языке, как игрок, и сравниваем с тем, что откроет Розу.
func _check_rose() -> void:
	var act := (load("res://scenes/acts/Act2_Nave_Emporia.tscn") as PackedScene).instantiate()
	var wheels: Array[Node] = [act.get_node("SecondFloorPoints/RoseWheel_1"), act.get_node("SecondFloorPoints/RoseWheel_2"), act.get_node("SecondFloorPoints/RoseWheel_3")]
	var targets: Array[int] = []
	for wheel: Node in wheels:
		targets.append(wheel.target_sign)
	var signs: Array = wheels[0].SIGN_NAMES
	var shrine := (load("res://scenes/clues/ClueKneeling.tscn") as PackedScene).instantiate()
	var step := (load("res://scenes/clues/ClueCrawling.tscn") as PackedScene).instantiate()
	for language: String in LANGUAGES:
		_settings.language = language
		var names: Array = signs.map(func(key: String) -> String: return _say(key))
		var roles := ROLES[language]
		var tablet := _say("CLUE_TABLET")
		var is_order_clear: bool = tablet.find(roles[0]) >= 0 and tablet.find(roles[0]) < tablet.find(roles[1]) and tablet.find(roles[1]) < tablet.find(roles[2])
		var is_named := true
		for i: int in 3:
			is_named = is_named and _say(wheels[i].prompt_turn).contains(roles[i]) and _say(wheels[i].prompt_locked).contains(roles[i])
		_check("Роза, %s: шесть разных знаков, роли на стойках те же, что на табличке" % language, names.size() == 6 and _is_unique(names) and is_order_clear and is_named and tablet.contains(NO_REPEATS[language]), str(names))
		# Страж смотрит на знак, к которому тянется скелет; Судья — напротив знака «Покорных»
		var guard := names.find(_sign_in(_say(step.get_node("StepMedallion").prompt), names))
		var meek := names.find(_sign_in(_say(shrine.prompt), names))
		var judge := (meek + 3) % 6
		var judge_text := _say("CLUE_JUDGE")
		var witness_text := _say("CLUE_WITNESS").to_lower()
		var is_judge_clear: bool = judge_text.contains(OPPOSITE[language]) and judge_text.contains(roles[1])
		var is_witness_clear: bool = witness_text.contains(BELL_AND_SHACKLES[language][0]) and witness_text.contains(BELL_AND_SHACKLES[language][1]) and witness_text.contains(AXIS[language]) and witness_text.contains(str(roles[1]).to_lower())
		var free: Array = range(6).filter(func(index: int) -> bool: return not index in [1, 2, guard, judge, meek])
		_check("Роза, %s: улики дают один ответ, и он верный" % language, _say("CLUE_GUARD").contains(roles[0]) and is_judge_clear and is_witness_clear and free.size() == 1 and [guard, judge, free[0]] == targets,
			"%s, %s, %s" % [names[guard], names[judge], names[free[0]] if free.size() == 1 else "?"])
	_settings.language = "ru"
	for node: Node in [act, shrine, step]:
		node.free()
	await _frames(1)


func _is_unique(names: Array) -> bool:
	return names.all(func(name: String) -> bool: return names.count(name) == 1 and not name.is_empty())


func _sign_in(text: String, names: Array) -> String:
	var found := names.filter(func(name: String) -> bool: return text.contains(name))
	return found[0] if found.size() == 1 else ""


## Порядок рычагов считаем по числам из эпитафий.
func _check_chapels() -> void:
	var puzzle_order: Array[int] = []
	var act := (load("res://scenes/acts/Act3_Transept_Chapels.tscn") as PackedScene).instantiate()
	for node: Node in act.find_children("*", "", true, false):
		if node.name == "ChapelPuzzle":
			puzzle_order = node.get("correct_order")
	act.free()
	for language: String in LANGUAGES:
		_settings.language = language
		var texts: Array[String] = [""]
		var years: Array[int] = [0, 0, 0, 0, 0, 0]
		var numbers: Array[PackedStringArray] = [[]]
		for chapel: int in range(1, 6):
			texts.append(_say("EPITAPH%d" % chapel))
			numbers.append(_find(texts[chapel], "\\d+"))
			_check("Капелла %d, %s: номер в заголовке" % [chapel, language], (" " + _say("EPITAPH%d_TITLE" % chapel) + " ").contains(" %s " % Acts.NUMERALS[chapel]), _say("EPITAPH%d_TITLE" % chapel))
		var plaque := _say("PLAQUE")
		var is_counted: bool = Array(numbers[1]) == ["1355", "23"] and Array(numbers[2]) == ["13"] and Array(numbers[3]) == ["1374"] and numbers[4].is_empty() and Array(numbers[5]) == ["1369"]
		_check("Капеллы, %s: числа цифрами, 23 позже, 13 раньше" % language, is_counted and texts[1].contains(LATER[language]) and texts[2].contains(EARLIER[language]), str(numbers.slice(1)))
		if not is_counted:
			continue
		years[1] = int(numbers[1][0])
		years[2] = years[1] + int(numbers[1][1])
		years[4] = years[2] - int(numbers[2][0])
		years[3] = int(numbers[3][0])
		years[5] = int(numbers[5][0])
		var is_vow_clear: bool = texts[1].contains(SEALED[language]) and texts[1].contains(SEALED_VERB[language]) and plaque.contains(NOT_SEALED[language]) and texts[4].contains(REJECTED[language])
		var is_fire_clear: bool = texts[3].contains(BURNED[language][0]) and plaque.contains(BURNED[language][1])
		_check("Капеллы, %s: обет и чужие фонари названы одними словами" % language, is_vow_clear and is_fire_clear, plaque)
		var worthy: Array = [2, 3, 4]
		worthy.sort_custom(func(a: int, b: int) -> bool: return years[a] < years[b])
		_check("Капеллы, %s: порядок IV → III → II" % language, plaque.contains(EARLY_TO_LATE[language]) and worthy == Array(puzzle_order) and worthy == [4, 3, 2], str(years.slice(1)))
		var long: Array[String] = []
		for key: String in _table:
			if key == "CREDITS_NOTE" or not _table.has(key + "_TITLE") and not key in ["CRYPT_ENGRAVING", "CRYPT_PLINTH", "CRYPT_EPITAPH"]:
				continue
			var text := _say(key)
			var is_long := _count_glyphs(text) > DOCUMENT_GLYPHS if language in ["zh_CN", "ja"] else _find(text, "[\\p{L}\\d’']+").size() > DOCUMENT_WORDS
			if is_long:
				long.append("%s %d" % [key, _find(text, "[\\p{L}\\d’']+").size()])
		_check("Записки, %s: не длиннее 25 слов" % language, long.is_empty(), str(long))
	_settings.language = "ru"
	await _frames(1)


func _count_glyphs(text: String) -> int:
	return Array(text.split("")).filter(func(character: String) -> bool: return character.unicode_at(0) >= FIRST_GLYPH).size()


## Файлы на диске и то, во что их превратил импорт.
func _check_textures() -> void:
	for name: String in TEXTURES:
		var source := load("res://assets/textures/%s.png" % name) as Texture2D
		var seen: Array[int] = [hash(source.get_image().get_data())]
		var is_clean := source.get_image().get_format() == Image.FORMAT_L8
		for language: String in LANGUAGES.slice(1):
			var path := "res://assets/textures/%s_%s.png" % [name, language]
			if not ResourceLoader.exists(path):
				is_clean = false
				continue
			_settings.language = language
			var texture: Texture2D = _settings.get_localized_texture(source)
			var image := texture.get_image()
			var file := Image.load_from_file(ProjectSettings.globalize_path(path))
			is_clean = is_clean and texture.resource_path == path and image.get_format() == Image.FORMAT_L8 and file.get_format() == Image.FORMAT_L8 and texture.get_size() == source.get_size()
			seen.append(hash(image.get_data()))
		_check("Текстура %s: три перевода, L8 без сжатия, размер тот же" % name, is_clean and _is_unique(seen.map(func(value: int) -> String: return str(value))))
	_settings.language = "ja"
	var wordless := load("res://assets/textures/crypt_engraving.png") as Texture2D
	_check("Картинка без слов одна на все языки", _settings.get_localized_texture(wordless) == wordless)
	var mark := load("res://assets/textures/mason_mark_scratches.png") as Texture2D
	_check("Клеймо D.M. · MMXXVI не переводится", _settings.get_localized_texture(mark) == mark)
	_settings.language = "ru"


func _check_first_launch() -> void:
	var cases: Dictionary[String, String] = {"ru_RU": "ru", "ru": "ru", "zh_CN": "zh_CN", "zh_TW": "zh_CN", "zh_Hans_CN": "zh_CN", "ja_JP": "ja", "ja": "ja", "en_US": "en", "de_DE": "en", "uk_UA": "en", "": "en"}
	for locale: String in cases:
		_check("Первый запуск: система «%s» → %s" % [locale, cases[locale]], _settings.pick_language(locale) == cases[locale])


func _open_game() -> void:
	change_scene_to_file("res://scenes/Game.tscn")
	await create_timer(0.5).timeout


## Язык меняют кнопкой в настройках: всё на экране меняется сразу, файл запоминает выбор.
func _check_switch() -> void:
	await _open_game()
	var menu: Control = current_scene.get_node("MenuLayer/InteractiveMenu")
	menu.open(Acts.Id.TRANSEPT)
	menu.get_node("%SettingsButton").pressed.emit()
	var panel: Control = menu.get_node("SettingsPanel")
	var buttons := panel.get_node("%Languages").get_children()
	_check("Настройки: четыре языка, каждый назван по-своему", buttons.map(func(button: Button) -> String: return button.text) == ["Русский", "English", "简体中文", "日本語"])
	var hud: Node = current_scene.hud
	hud.show_thought("ROOF_THOUGHT")
	hud.show_seal_counter(2, 3)
	hud.show_item("JOURNAL_ITEM", null)
	hud.show_hint("HINT_SPRINT")
	for i: int in [1, 2, 3, 0]:
		(buttons[i] as Button).pressed.emit()
		var language := LANGUAGES[i]
		var say := func(key: String) -> String: return _table[key][i].c_unescape()
		_check("Смена, %s: язык стоит, кнопка отмечена" % language, _settings.language == language and TranslationServer.get_locale() == language and buttons.map(func(button: Button) -> bool: return button.button_pressed).find(true) == i)
		var title: Label = menu.get_node("Menu/Title")
		_check("Смена, %s: меню" % language, title.atr(title.text) == say.call("MENU_TITLE") and menu.get_node("%ContinueButton").text == say.call("MENU_CONTINUE") % "III", menu.get_node("%ContinueButton").text)
		_check("Смена, %s: названия клавиш" % language, _settings.get_key_name(KEY_SPACE) == say.call("KEY_SPACE") and _settings.get_key_refusal(&"interact", KEY_ESCAPE).begins_with(str(say.call("SETTINGS_KEY_RESERVED")).get_slice("%s", 0)), _settings.get_key_refusal(&"interact", KEY_ESCAPE))
		var is_hud_ready: bool = hud.line_label.text.contains(say.call("ROOF_THOUGHT")) and hud.seal_counter_label.text == say.call("HUD_SEALS") % [2, 3] and hud.item_label.text == say.call("JOURNAL_ITEM").format({"journal": "J"}) and hud.prompt_label.text == say.call("HINT_SPRINT").format({"sprint": "Shift"})
		_check("Смена, %s: мысль, счётчик, предмет и подсказка уже на экране" % language, is_hud_ready, "%s | %s | %s | %s" % [hud.line_label.text, hud.seal_counter_label.text, hud.item_label.text, hud.prompt_label.text])
		panel.close()
		var file := ConfigFile.new()
		file.load(_settings._path)
		_check("Смена, %s: записан в файл настроек" % language, file.get_value("settings", "language", "") == language)
		_settings.language = LANGUAGES[(i + 1) % 4]
		_settings.load_settings()
		_check("Смена, %s: прочитан после перезапуска" % language, _settings.language == language)
		menu.get_node("%SettingsButton").pressed.emit()
	var broken := ConfigFile.new()
	broken.set_value("settings", "language", "klingon")
	broken.save(_settings._path)
	_settings.load_settings()
	_check("Незнакомый язык в файле — английский", _settings.language == "en")
	_settings.language = "ru"
	_settings.save_settings()
	# Время чтения идёт по переводу, а не по ключу
	var times: Array[float] = []
	for language: String in LANGUAGES:
		_settings.language = language
		times.append(hud.get_line_time("CRYPT_EPITAPH"))
	_check("Строка держится на экране сравнимое время на всех языках", times.min() >= 4.4 and times.max() < 7.5, str(times))
	_settings.language = "ru"


## Царапины в самих сценах: материал получает маску нужного языка и возвращается к русской.
func _check_masks() -> void:
	for path: String in ["res://scenes/StairDoor.tscn", "res://scenes/CryptMemorial.tscn", "res://scenes/architecture/Columbarium.tscn", "res://scenes/clues/ClueCrawling.tscn", "res://scenes/StatueEpitaph.tscn", "res://scenes/TowerPlaque.tscn"]:
		_settings.language = "ru"
		var node := (load(path) as PackedScene).instantiate()
		root.add_child(node)
		var mask: Node = node.get_node("LocalizedMask") 
		var shown: Array[String] = []
		for language: String in ["en", "zh_CN", "ja", "ru"]:
			_settings.language = language
			shown.append((mask.material.get_shader_parameter(&"mask_tex") as Texture2D).resource_path.get_file())
		var base: String = mask.texture.resource_path.get_file().get_basename()
		var is_used := false
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			is_used = is_used or mesh.material_override == mask.material
			for surface: int in mesh.mesh.get_surface_count() if mesh.mesh != null else 0:
				is_used = is_used or mesh.get_active_material(surface) == mask.material
		_check("Надпись %s меняется на лету" % path.get_file(), is_used and shown == [base + "_en.png", base + "_zh_CN.png", base + "_ja.png", base + ".png"], str(shown))
		node.queue_free()
		await _frames(1)
	var note: Node = (load("res://scenes/ui/EngravingCard.tscn") as PackedScene).instantiate()
	note.texture = load("res://assets/textures/novice_note.png")
	root.add_child(note)
	_settings.language = "ja"
	_check("Карточка записки меняет картинку", (note.get_node("%Picture") as TextureRect).texture.resource_path.get_file() == "novice_note_ja.png")
	_settings.language = "ru"
	note.queue_free()


## Каждая подпись внутри frame: помещается сама в себя, в рамку и в экран, на экране не ключ и не чужой язык.
func _look(frame: Control, language: String) -> Array[String]:
	var troubles: Array[String] = []
	var area := frame.get_global_rect().grow(0.5)
	var screen := root.get_visible_rect().grow(0.5)
	if not screen.encloses(area):
		troubles.append("рамка %s вышла за экран %s" % [area, screen.size])
	var nodes := frame.find_children("*", "Control", true, false)
	nodes.append(frame)
	for node: Control in nodes:
		var text: String = node.atr(node.get("text")) if node is Label or node is Button else ""
		if text.is_empty() or not node.is_visible_in_tree():
			continue
		var is_plain := not _find(text.replace("\n", " "), PLAIN_TEXT).is_empty()
		if _table.has(text) or (language != "ru" and not is_plain and not _find(text, "[А-Яа-яЁё]").is_empty()) or (language in ["zh_CN", "ja"] and not is_plain and not _has_glyphs(text)):
			troubles.append("не переведено: %s" % text)
		var is_scrolled := frame.find_children("*", "ScrollContainer", true, false).any(func(scroll: Node) -> bool: return scroll.is_ancestor_of(node))
		if not is_scrolled and not area.encloses(node.get_global_rect()):
			troubles.append("вышло за рамку: %s %s" % [text, node.get_global_rect()])
		if not _fits(node, text):
			troubles.append("обрезано: %s" % text)
		if not is_scrolled and node is Label and _count_last_line(node, text) < MIN_LAST_LINE:
			troubles.append("висячая строка: %s" % text)
	return troubles


## Сколько знаков в самой короткой последней строке абзаца, который движок перенёс сам. Иероглифы он рвёт где угодно, и «た。» легко остаётся одно.
func _count_last_line(label: Label, text: String) -> int:
	var shortest := MIN_LAST_LINE
	var start := 0
	for paragraph: String in text.split("\n"):
		var last := start + paragraph.rstrip(" ◇").length() - 1
		if last > start and text.unicode_at(last) >= FIRST_GLYPH:
			var row := label.get_character_bounds(last).position.y
			var first := last
			while first > start and is_equal_approx(label.get_character_bounds(first - 1).position.y, row):
				first -= 1
			if first > start:
				shortest = mini(shortest, last - first + 1)
		start += paragraph.length() + 1
	return shortest


func _fits(node: Control, text: String) -> bool:
	var font := node.get_theme_font(&"font")
	var font_size := node.get_theme_font_size(&"font_size")
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		var label := node as Label
		var is_tall_enough := label.get_visible_line_count() == label.get_line_count() and label.get_line_count() * label.get_line_height() + (label.get_line_count() - 1) * label.get_theme_constant(&"line_spacing") <= label.size.y + 1.0
		return is_tall_enough and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, font_size).x <= label.size.x + 1.0
	var margins := node.get_theme_stylebox(&"normal").get_minimum_size().x if node is Button else 0.0
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + margins <= node.size.x + 1.0


func _report(title: String, language: String, troubles: Array[String]) -> void:
	_check("%s, %s, %d×%d" % [title, language, root.size.x, root.size.y], troubles.is_empty(), "; ".join(troubles).left(1500))


func _check_layout() -> void:
	for size: Vector2i in SIZES:
		root.size = size
		await _open_game()
		for language: String in LANGUAGES:
			_settings.language = language
			await _look_at_menus(language)
			await _look_at_hud(language)
			await _look_at_journal(language)
			await _look_at_cards(language)
			await _look_at_credits(language)
	_settings.language = "ru"


## Крупные субтитры: мысли, реплики и подписи всех карточек, на всех языках.
func _check_large_text() -> void:
	_settings.large_subtitles = true
	for size: Vector2i in SIZES:
		root.size = size
		await _open_game()
		for language: String in LANGUAGES:
			_settings.language = language
			await _look_at_hud(language)
			await _look_at_cards(language)
	_check("Крупные субтитры: в 1.3 раза больше обычных", current_scene.hud.line_label.get_theme_font_size(&"font_size") == 27)
	_settings.large_subtitles = false
	_check("Обычные субтитры возвращаются", current_scene.hud.line_label.get_theme_font_size(&"font_size") == 21)
	_settings.language = "ru"


func _look_at_menus(language: String) -> void:
	var menu: Control = current_scene.get_node("MenuLayer/InteractiveMenu")
	menu.open(Acts.Id.TRANSEPT)
	await _frames(3)
	var items: Control = menu.get_node("Menu")
	(menu.get_node("%DemoLabel") as Control).show()
	await _frames(1)
	_report("Главное меню с подписью DEMO", language, _look(items, language))
	(menu.get_node("%DemoLabel") as Control).hide()
	var farewell: Control = current_scene.get_node("MenuLayer/DemoEndScreen")
	farewell.open()
	await _frames(3)
	_report("Конец демо", language, _look(farewell.get_node("CenterBox/Panel"), language))
	farewell.hide()
	menu.get_node("%SettingsButton").pressed.emit()
	await _frames(3)
	var panel: Control = menu.get_node("SettingsPanel")
	var troubles: Array[String] = []
	for tab: int in 3:
		panel.show_tab(tab)
		await _frames(2)
		troubles.append_array(_look(panel.get_node("CenterBox/Panel"), language))
		for option: OptionSelector in panel.get_node("%Pages").get_child(tab).find_children("*", "OptionSelector"):
			for i: int in option.options.size():
				option.selected = i
				# По бокам от текста стоят стрелки
				if option.get_theme_font(&"font").get_string_size(option.atr(option.text), HORIZONTAL_ALIGNMENT_LEFT, -1, option.get_theme_font_size(&"font_size")).x > option.size.x - 56.0:
					troubles.append("текст под стрелками: %s" % option.atr(option.text))
				troubles.append_array(_look(option, language))
	_report("Настройки, три вкладки", language, troubles)
	panel.show_tab(1)
	await _frames(2)
	troubles = []
	var width := (panel.get_node("CenterBox/Panel") as Control).size.x
	# Самые длинные сообщения под клавишами не должны растолкать панель
	for button: Button in panel.get_node("%Controls").find_children("*", "KeyBindButton"):
		button.pressed.emit()
		(panel.get_node("%KeysMessage") as Label).text = _settings.get_key_refusal(&"interact", _settings.get_key(&"journal"))
		await _frames(1)
		troubles.append_array(_look(panel.get_node("CenterBox/Panel"), language))
		button.pressed.emit()
		await _frames(1)
		troubles.append_array(_look(panel.get_node("CenterBox/Panel"), language))
		panel._stop_waiting(panel.keys_note)
	_report("Настройки, сообщения о клавишах, ширина %d" % width, language, troubles)
	panel.close()
	menu.close()
	var pause: Control = current_scene.get_node("MenuLayer/PauseMenu")
	pause.open()
	await _frames(3)
	troubles = _look(pause.get_node("CenterBox/Panel"), language)
	for name: String in ["%MainMenuButton", "%QuitButton"]:
		pause.get_node(name).pressed.emit()
		await _frames(2)
		troubles.append_array(_look(pause.get_node("CenterBox/Panel"), language))
		pause.get_node("%StayButton").pressed.emit()
	_report("Пауза и «Уйти?»", language, troubles)
	pause.close()


func _look_at_hud(language: String) -> void:
	var hud: Node = current_scene.hud
	hud.show_gameplay_hud()
	var troubles: Array[String] = []
	for key: String in _table:
		var text := _table[key][LANGUAGES.find(language)]
		var is_line: bool = ["THOUGHT", "NOVICE_", "YARD_", "CRYPT_", "TOWER_", "ROOF_", "BELL_", "NICHE", "LODGE_", "STATUE", "FAREWELL"].any(func(part: String) -> bool: return key.contains(part))
		if text.contains("{interact}") or text.contains("{sprint}") or key.contains("NICHE") or key.contains("NO_") or key.begins_with("ROSE_") or key.begins_with("BELL_"):
			hud.set_interact_prompt((_settings.fill_keys(key) as String).replace("%s", _say("SIGN_SHACKLES")))
			await _frames(1)
			troubles.append_array(_look(hud.prompt_panel, language))
		elif is_line:
			hud.show_thought(key)
			await _frames(1)
			troubles.append_array(_look(hud.hud_root, language))
	hud.show_seal_counter(3, 3)
	hud.show_lever_counter(3, 3)
	await _frames(1)
	troubles.append_array(_look(hud.seal_counter, language))
	for key: String in ["JOURNAL_ITEM", "LANTERN", "PRYBAR", "AXE", "WINCH_PIN", "CROWBAR"]:
		hud.show_item(key, null)
		await _frames(1)
		troubles.append_array(_look(hud.item_notice, language))
	for act: int in range(1, 6):
		hud.show_act_title("ACT%d_TITLE" % act)
		await _frames(2)
		troubles.append_array(_look(hud.act_title.get_node("CenterBox/Panel"), language))
	hud.new_clue_indicator.show()
	await _frames(1)
	troubles.append_array(_look(hud.new_clue_indicator, language))
	hud.show_caught_overlay(Acts.Id.TRANSEPT)
	await _frames(2)
	troubles.append_array(_look(hud.caught_content, language))
	hud._hide_caught_overlay()
	hud.new_clue_indicator.hide()
	hud.clear()
	_report("HUD: строки, подсказки, титры, гибель", language, troubles)
	var lock: Node = (load("res://scenes/ui/GateCodeLock.tscn") as PackedScene).instantiate()
	root.add_child(lock)
	lock.open()
	troubles = []
	for key: String in [lock.text_idle, lock.text_jammed, lock.text_accepted]:
		(lock.get_node("%Status") as Label).text = key
		await _frames(1)
		troubles.append_array(_look(lock.get_node("%Panel"), language))
	_report("Засов Врат", language, troubles)
	lock.close()
	lock.queue_free()


func _look_at_journal(language: String) -> void:
	var journal: Node = current_scene.get_node("JournalOverlay")
	journal.clear()
	journal.open()
	await _frames(2)
	var troubles: Array[String] = _look(journal.get_node("Root/Panel"), language)
	for key: String in _table:
		if _table.has(key + "_TITLE") and key != "CREDITS_NOTE":
			journal.record(key + "_TITLE", key)
	journal.record("CLUE_SHRINE_TITLE", "SIGN_NAMED_ECLIPSE")
	await _frames(3)
	troubles.append_array(_look(journal.get_node("Root/Panel"), language))
	var notes: TextEdit = journal.get_node("%Notes")
	var mixed := "Страж — Step 23, 审判者对面, 裁き人の目、ひらがな"
	notes.text = mixed
	notes.text_changed.emit()
	if notes.text != mixed:
		troubles.append("заметка не легла на страницу: %s" % notes.text)
	notes.text = mixed + "🕯"
	notes.text_changed.emit()
	if notes.text != mixed:
		troubles.append("эмодзи легло на страницу")
	_report("Записи паломника, %d записей" % journal.get_node("%Entries").get_child_count(), language, troubles)
	journal.clear()


func _look_at_cards(language: String) -> void:
	var card: Node = (load("res://scenes/ui/EngravingCard.tscn") as PackedScene).instantiate()
	card.texture = load("res://assets/textures/clue_step.png")
	root.add_child(card)
	card.show()
	var troubles: Array[String] = []
	var count := 0
	for key: String in _table:
		var is_card := _table.has(key + "_TITLE") and not key in ["STATUE", "CREDITS_NOTE"]
		if not is_card and key != "CRYPT_ENGRAVING":
			continue
		count += 1
		card.title = key + "_TITLE" if is_card and key != "CLUE_TABLET" else ""
		card.caption = key
		await _frames(2)
		troubles.append_array(_look(card.get_node("%Card"), language))
	_report("Карточки, %d штук" % count, language, troubles)
	card.queue_free()


func _look_at_credits(language: String) -> void:
	var credits: Control = current_scene.get_node("MenuLayer/CreditsScreen")
	credits.show()
	var final_text: Control = credits.get_node("FinalText")
	await _frames(3)
	var paragraphs := final_text.get_node("Box").get_children()
	var troubles: Array[String] = _look(final_text.get_node("Box"), language)
	if not paragraphs.all(func(label: Label) -> bool: return label.text.count("\n") == 1):
		troubles.append("в абзацах финального текста не по две строки")
	var roll: Control = credits.get_node("Roll")
	roll.show()
	await _frames(3)
	# Прокрутка выше экрана: сверяем только ширину и строки
	for label: Label in roll.find_children("*", "Label", true, false):
		var text := label.atr(label.text)
		if label.visible and _count_last_line(label, text) < MIN_LAST_LINE:
			troubles.append("висячая строка: %s" % text)
		if label.uppercase:
			text = text.to_upper()
		if label.visible and (not _fits(label, text) or label.size.x > 1100.0 or _table.has(text)):
			troubles.append("титры: %s %s" % [text, label.size])
	var bodies := "\n".join(credits.content.sections.map(func(section: Resource) -> String: return section.body))
	for line: String in ["Created with Hi3D", "by Duophonic", "CC BY 4.0", "Limonchik\nD.M. · MMXXVI", "Noto Serif SC (SIL OFL 1.1)", "Noto Serif JP (SIL OFL 1.1)", "Spectral (SIL OFL 1.1)"]:
		if not bodies.contains(line) or _say(line) != line:
			troubles.append("нет строки: %s" % line)
	var hint: Label = credits.get_node("Hint")
	if not _fits(hint, hint.atr(hint.text)):
		troubles.append("подсказка обрезана")
	var word: Label = credits.get_node("LastWord")
	if word.atr(word.text) != {"ru": "Живи.", "en": "Live.", "zh_CN": "活下去。", "ja": "生きろ。"}[language]:
		troubles.append("последнее слово: %s" % word.atr(word.text))
	_report("Финал и титры, заметка %d пикс. высотой" % (credits.get_node("%Note") as Control).size.y, language, troubles)
	if (credits.get_node("%Note") as Control).size.y > 700.0:
		_check("Заметка автора помещается на экран целиком, %s" % language, false)
	roll.hide()
	credits.hide()


## Нужно окно: ни одного цветного пикселя в меню, настройках, карточке и титрах на всех языках.
func _check_color() -> void:
	await _open_game()
	var menu: Control = current_scene.get_node("MenuLayer/InteractiveMenu")
	var credits: Control = current_scene.get_node("MenuLayer/CreditsScreen")
	var farewell: Control = current_scene.get_node("MenuLayer/DemoEndScreen")
	var card: Node = (load("res://scenes/ui/EngravingCard.tscn") as PackedScene).instantiate()
	card.texture = load("res://assets/textures/novice_note.png")
	card.title = "FAREWELL_TITLE"
	card.caption = "FAREWELL"
	root.add_child(card)
	for language: String in LANGUAGES:
		_settings.language = language
		menu.open(Acts.Id.NONE)
		var found: Array[int] = [await _count_colored()]
		menu.get_node("%SettingsButton").pressed.emit()
		var on_tabs := 0
		for tab: int in 3:
			menu.get_node("SettingsPanel").show_tab(tab)
			on_tabs += await _count_colored()
		found.append(on_tabs)
		(menu.get_node("SettingsPanel") as Control).close()
		card.show()
		found.append(await _count_colored())
		card.hide()
		credits.show()
		(credits.get_node("Roll") as Control).show()
		found.append(await _count_colored())
		credits.hide()
		farewell.open()
		found.append(await _count_colored())
		farewell.hide()
		_check("Цвет, %s: меню, настройки, записка, титры, конец демо — чужих пикселей 0" % language, found == [0, 0, 0, 0, 0], str(found))


func _count_colored() -> int:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	var count := 0
	for i: int in range(0, data.size(), 3):
		if absi(data[i] - data[i + 1]) > 3 or absi(data[i + 1] - data[i + 2]) > 3:
			count += 1
	return count
