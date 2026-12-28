extends Node
## Ход игры между актами: текущий акт, контрольная точка, переходы, фоновая загрузка и автосохранение.
## Сохраняется только вход в новый акт: внутри акта точек нет, и перезагрузкой удачу не поймать.
## Единственное место, откуда меняются алый канал и цвет рассвета.

signal act_change_started(from_act: Acts.Id, to_act: Acts.Id)
signal act_changed(act: Acts.Id)
## Сцена акта не загрузилась: игрок остался в прежнем акте.
signal act_change_failed(act: Acts.Id)
signal checkpoint_saved(act: Acts.Id, marker_path: NodePath)
signal respawned
signal accents_changed(red_accent: float, dawn_tint: float, dawn_amber: float)

## Судьба Послушника из Ниши Южной эмпоры. От неё зависят Акты IV–V.
enum NoviceFate { UNDECIDED, SAVED, ABANDONED }
## Откуда панель отладки начинает акт: с начала, в Акте IV ещё со звонницы или с открытой двери на крышу, в Акте V — с дороги перед рассветом.
enum DebugSpot { START, BELFRY, ROOF, DAWN }

const SHELL_SCENE: String = "res://scenes/Game.tscn"
const SAVE_PATH: String = "user://savegame.cfg"
const SAVE_SECTION: String = "progress"
## Запуск сразу с нужного акта, только в отладочной сборке: godot --path game -- --act=3
const ACT_ARGUMENT: String = "--act="
## Сборка для Steam Demo: тег demo в export_presets.cfg. В отладочной сборке демо включает аргумент: godot --path game -- --demo
const DEMO_FEATURE: String = "demo"
const DEMO_ARGUMENT: String = "--demo"
## На этом акте демо заканчивается.
const DEMO_LAST_ACT: Acts.Id = Acts.Id.NAVE
## Панорама рассвета гаснет не спеша.
const FINAL_COVER_SEC: float = 2.6

var current_act: Acts.Id = Acts.Id.NONE
var is_changing_act: bool = false
## Игра идёт как демо: дальше DEMO_LAST_ACT акты закрыты.
var is_demo: bool = false
## Решается в Акте II и живёт до новой игры.
var novice_fate: NoviceFate = NoviceFate.UNDECIDED
## Записи паломника взяты. Флаг живёт до новой игры; сами улики и заметки хранит сам JournalOverlay, и только в пределах акта.
var has_journal: bool = false
## Герой ранен на звоннице: хромает до конца игры. Акт V начинается уже с раной.
var player_wounded: bool = false
## Звонарь упал в колодец вместе с колоколом.
var bellringer_defeated: bool = false
## Послушник погиб, пока игрок уходил в эту дверь: на затемнении, загрузке или в темноте. Не сохраняется: после «Продолжить» и смерти Звонарь ходит как обычно.
var is_novice_just_lost: bool = false
## Сколько раз Звонарь поймал игрока с начала этой игры. −1 — неизвестно: запуск отдельного акта или сохранение, сделанное до появления счётчика.
var deaths: int = -1
## Отладочный запуск акта (F9, F6, --act): прогресс не пишется, сохранение игрока цело. Снимает его выход в главное меню.
var is_debug_launch: bool = false
## Отладка: Звонарь не видит игрока и не ловит. Снимает выход в главное меню.
var is_player_ghost: bool = false
## Отладка: место, с которого начнётся акт. Акт забирает его один раз.
var debug_spot: DebugSpot = DebugSpot.START
## Искусственная задержка загрузки акта, с. Только для проверок: так виден переход на медленном диске.
var debug_load_delay: float = 0.0

## Алый канал крови. До Акта IV всегда 0.0, что бы ни запросил вызывающий код.
var red_accent_intensity: float = 0.0:
	set(value):
		var limit := 1.0 if current_act >= Acts.Id.BELLTOWER else 0.0
		red_accent_intensity = clampf(value, 0.0, limit)
		accents_changed.emit(red_accent_intensity, dawn_tint_intensity, dawn_amber_intensity)

## Оттенок рассвета. До Акта V всегда 0.0.
var dawn_tint_intensity: float = 0.0:
	set(value):
		var limit := 1.0 if current_act >= Acts.Id.COURTYARD else 0.0
		dawn_tint_intensity = clampf(value, 0.0, limit)
		accents_changed.emit(red_accent_intensity, dawn_tint_intensity, dawn_amber_intensity)

## Янтарная полоса рассвета в небе. До Акта V всегда 0.0.
var dawn_amber_intensity: float = 0.0:
	set(value):
		var limit := 1.0 if current_act >= Acts.Id.COURTYARD else 0.0
		dawn_amber_intensity = clampf(value, 0.0, limit)
		accents_changed.emit(red_accent_intensity, dawn_tint_intensity, dawn_amber_intensity)

## Акт, с которого можно продолжить. NONE — сохранения нет. Новая игра его не стирает: оно сменится при входе в Акт II.
var saved_act: Acts.Id = Acts.Id.NONE
var _saved_fate: NoviceFate = NoviceFate.UNDECIDED
var _saved_has_journal: bool = false
var _saved_deaths: int = -1
## Сохранение из полной версии ушло дальше демо: демо его не перезаписывает.
var _is_save_beyond_demo: bool = false
var _save_path: String = SAVE_PATH
var _is_test_run: bool = false

var _shell: GameShell
## Акт, с которого оболочка начнёт сразу, без титула.
var _direct_act: Acts.Id = Acts.Id.NONE
var _checkpoint_marker: NodePath


func _ready() -> void:
	# Автотесты запускают через «-s скрипт». У каждого прогона свой файл, сохранение игрока они не трогают
	_is_test_run = get_tree().get_script() != null
	if _is_test_run:
		_save_path = "user://savegame_test_%d.cfg" % OS.get_process_id()
	is_demo = OS.has_feature(DEMO_FEATURE) or (OS.is_debug_build() and DEMO_ARGUMENT in OS.get_cmdline_args() + OS.get_cmdline_user_args())
	_read_save()
	_direct_act = _read_act_argument()
	is_debug_launch = _direct_act != Acts.Id.NONE
	has_journal = _direct_act >= Acts.Id.BELLTOWER


func _exit_tree() -> void:
	if _is_test_run and FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))


## Оболочка готова: ставим первый акт. После «Продолжить» и запуска акта через F6 титул пропускаем.
func begin(shell: GameShell) -> void:
	_shell = shell
	is_changing_act = false
	is_novice_just_lost = false
	var skip_title := _direct_act != Acts.Id.NONE
	var first_act: Acts.Id = _direct_act if skip_title else Acts.FIRST
	_direct_act = Acts.Id.NONE
	if not skip_title:
		deaths = 0
	# Рана получена в Акте IV: с него всё начинается заново, а Акт V её помнит
	current_act = first_act
	player_wounded = first_act >= Acts.Id.COURTYARD
	bellringer_defeated = player_wounded
	red_accent_intensity = 1.0 if player_wounded else 0.0
	_mount(first_act, load(Acts.SCENES[first_act]) as PackedScene)
	if skip_title:
		_shell.start_play_from_black()
	else:
		_shell.show_title()


## Акт запущен отдельной сценой: переходим в оболочку и начинаем с него. Прогресс не пишется, кроме автотестов: у них свой файл.
func launch_standalone(act: Acts.Id) -> void:
	if not Acts.SCENES.has(act):
		push_error("ChapterManager: у акта %d нет сцены в Acts.SCENES" % act)
		return
	_direct_act = act
	is_debug_launch = not _is_test_run
	novice_fate = NoviceFate.UNDECIDED
	deaths = -1
	has_journal = act >= Acts.Id.BELLTOWER
	get_tree().change_scene_to_file(SHELL_SCENE)


## Акт из панели отладки: сразу с начала, с выбранной судьбой Послушника, без записи на диск.
## В Акт III игрок приходит с записями паломника, как после обычного прохождения. Без них — запуск Акта III через F6 или --act=3: там книжку можно подобрать. В Акте IV подбирать негде, записи выдаёт любой запуск.
func launch_debug(act: Acts.Id, fate: NoviceFate, spot: DebugSpot = DebugSpot.START) -> void:
	get_tree().paused = false
	AudioManager.reset()
	is_debug_launch = true
	_direct_act = act
	novice_fate = fate
	deaths = -1
	has_journal = act >= Acts.Id.TRANSEPT
	debug_spot = spot
	get_tree().change_scene_to_file(SHELL_SCENE)


## Продолжить с начала сохранённого акта. Акт загружается, пока экран темнеет.
func continue_game() -> void:
	preload_act(saved_act)
	await _shell.cover()
	var scene := await _finish_loading(saved_act)
	if scene == null:
		push_error("ChapterManager: не удалось загрузить %s" % Acts.SCENES[saved_act])
		return_to_title()
		return
	_direct_act = saved_act
	novice_fate = _saved_fate
	has_journal = _saved_has_journal
	deaths = _saved_deaths
	get_tree().change_scene_to_file(SHELL_SCENE)
	# Пока scene жива, begin() возьмёт акт из памяти, а не с диска
	await get_tree().scene_changed


## Главное меню. Прогресс внутри акта пропадает, «Начать путь» оттуда — полностью новая игра.
func return_to_title() -> void:
	get_tree().paused = false
	AudioManager.reset()
	is_debug_launch = false
	is_player_ghost = false
	novice_fate = NoviceFate.UNDECIDED
	has_journal = false
	get_tree().change_scene_to_file(SHELL_SCENE)


## Начать загрузку акта в фоне заранее. Повторный вызов безопасен.
func preload_act(act: Acts.Id) -> void:
	if not is_act_open(act):
		return
	var path := Acts.SCENES[act]
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


## Есть ли этот акт в игре. В демо закрыты акты после DEMO_LAST_ACT.
func is_act_open(act: Acts.Id) -> bool:
	return Acts.SCENES.has(act) and not (is_demo and act > DEMO_LAST_ACT)


## Плавный переход: затемнение, смена сцены акта, выход из затемнения. В демо дверь за последним актом ведёт на прощальный экран.
func change_act(act: Acts.Id) -> void:
	if is_changing_act or _shell == null:
		return
	if is_demo and act > DEMO_LAST_ACT:
		_finish_demo()
		return
	if not Acts.SCENES.has(act):
		push_warning("ChapterManager: сцены акта %d ещё нет" % act)
		return
	is_changing_act = true
	is_novice_just_lost = false
	act_change_started.emit(current_act, act)
	preload_act(act)
	await _shell.cover()

	var scene := await _finish_loading(act)
	if scene == null:
		push_error("ChapterManager: не удалось загрузить %s" % Acts.SCENES[act])
		_shell.resume_after_cover()
		is_changing_act = false
		act_change_failed.emit(act)
		await _shell.uncover()
		return

	await _shell.act_level.finish_in_darkness()
	var lantern_open := _shell.player.lantern_open
	await _shell.unmount_act()
	var completed := current_act
	_mount(act, scene)
	_write_save(completed)
	_shell.player.set_lantern_open(lantern_open)
	# Новый акт рисует первые кадры, пока экран ещё чёрный
	await get_tree().process_frame
	await get_tree().process_frame
	_shell.start_act()
	await _shell.uncover()
	is_changing_act = false
	if completed == Acts.Id.CRYPT:
		AchievementManager.unlock(AchievementManager.Id.ACT1_CRYPT)
	act_changed.emit(act)


## Последний акт пройден: медленное затемнение, отметка в сохранении, финальный текст с титрами и главное меню.
## После этого «Продолжить» ведёт в начало последнего акта, а «Начать путь», как всегда, начинает игру заново.
func complete_act() -> void:
	if is_changing_act or _shell == null:
		return
	is_changing_act = true
	_unlock_ending()
	await _shell.cover(FINAL_COVER_SEC)
	await _shell.act_level.finish_in_darkness()
	_write_save(current_act)
	await _shell.show_credits()
	return_to_title()


func _unlock_ending() -> void:
	AchievementManager.unlock(AchievementManager.Id.ACT5_DAWN)
	if novice_fate != NoviceFate.SAVED:
		AchievementManager.unlock(AchievementManager.Id.ALONE)
	if deaths == 0:
		AchievementManager.unlock(AchievementManager.Id.UNTOUCHED)


## Демо пройдено. Запись такая же, как после последнего готового акта: полная версия по ней продолжит со следующего.
func _finish_demo() -> void:
	is_changing_act = true
	await _shell.cover()
	await _shell.act_level.finish_in_darkness()
	_write_save(current_act)
	_read_save()
	await _shell.show_demo_end()
	return_to_title()


## Звонарь поймал игрока. Счёт сразу уходит в сохранение: выйти и продолжить, чтобы смерть забылась, нельзя.
func count_death() -> void:
	if deaths < 0:
		return
	deaths += 1
	# В Акте I своего сохранения у этой игры ещё нет, а в файле может лежать прежняя
	if saved_act != current_act or is_debug_launch or _is_save_beyond_demo:
		return
	_saved_deaths = deaths
	var file := ConfigFile.new()
	if file.load(_save_path) == OK:
		file.set_value(SAVE_SECTION, "deaths", deaths)
		file.save(_save_path)


## Запомнить точку возрождения в текущем акте.
func save_checkpoint(marker: Marker3D) -> void:
	_checkpoint_marker = _shell.act_level.get_path_to(marker)
	checkpoint_saved.emit(current_act, _checkpoint_marker)


func respawn() -> void:
	var marker := _shell.act_level.get_node(_checkpoint_marker) as Marker3D
	_shell.act_level.reset_to_checkpoint()
	_shell.player.respawn_at(marker.global_transform)
	respawned.emit()


func _mount(act: Acts.Id, scene: PackedScene) -> void:
	current_act = act
	# Пересчитать цвет под ограничения нового акта
	red_accent_intensity = red_accent_intensity
	dawn_tint_intensity = dawn_tint_intensity
	dawn_amber_intensity = dawn_amber_intensity
	var level := scene.instantiate() as ActLevel
	_shell.mount_act(level)
	save_checkpoint(level.checkpoint_point)


func _finish_loading(act: Acts.Id) -> PackedScene:
	var path := Acts.SCENES[act]
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if debug_load_delay > 0.0:
		await get_tree().create_timer(debug_load_delay).timeout
	# После неудачи вернёт null и забудет запрос: следующая попытка загрузит сцену заново
	return ResourceLoader.load_threaded_get(path) as PackedScene


## completed_act — последний пройденный акт. Если он совпал с текущим, следующего акта ещё нет в игре: «Продолжить» перейдёт в него, когда он появится.
func _write_save(completed_act: Acts.Id) -> void:
	if is_debug_launch or _is_save_beyond_demo:
		return
	saved_act = current_act
	_saved_fate = novice_fate
	_saved_has_journal = has_journal
	_saved_deaths = deaths
	var file := ConfigFile.new()
	file.set_value(SAVE_SECTION, "current_act", saved_act)
	file.set_value(SAVE_SECTION, "novice_fate", _saved_fate)
	file.set_value(SAVE_SECTION, "has_journal", _saved_has_journal)
	file.set_value(SAVE_SECTION, "completed_act", completed_act)
	file.set_value(SAVE_SECTION, "deaths", _saved_deaths)
	var error := file.save(_save_path)
	if error != OK:
		push_error("ChapterManager: не удалось сохранить %s: %s" % [_save_path, error_string(error)])


## Нет файла, испорчен или акта ещё нет в игре — продолжать нечего.
func _read_save() -> void:
	saved_act = Acts.Id.NONE
	_saved_fate = NoviceFate.UNDECIDED
	_saved_has_journal = false
	_saved_deaths = -1
	_is_save_beyond_demo = false
	var file := ConfigFile.new()
	if file.load(_save_path) != OK:
		return
	var act: Variant = file.get_value(SAVE_SECTION, "current_act", Acts.Id.NONE)
	var fate: Variant = file.get_value(SAVE_SECTION, "novice_fate", NoviceFate.UNDECIDED)
	if not (act is int and fate is int and Acts.SCENES.has(act) and fate in NoviceFate.values()):
		push_warning("ChapterManager: сохранение %s не читается" % _save_path)
		return
	saved_act = act as Acts.Id
	_saved_fate = fate as NoviceFate
	# Рубеж акта записан, когда следующего ещё не было в игре. Теперь он есть: продолжаем с него
	if file.get_value(SAVE_SECTION, "completed_act", Acts.Id.NONE) == act and is_act_open(act + 1):
		saved_act = (act + 1) as Acts.Id
	# В сохранениях до фазы 4В.1 ключа нет: книжка ждёт у входа в Акт III, а дальше взять её негде, и она уже при игроке
	var journal: Variant = file.get_value(SAVE_SECTION, "has_journal", saved_act >= Acts.Id.BELLTOWER)
	_saved_has_journal = journal is bool and journal
	var death_count: Variant = file.get_value(SAVE_SECTION, "deaths", -1)
	_saved_deaths = death_count if death_count is int else -1
	if not is_act_open(saved_act):
		_is_save_beyond_demo = true
		saved_act = DEMO_LAST_ACT
	# Послушника встречают в Акте II, а демо всегда продолжает с начала акта: там его судьба ещё не решена
	if is_demo:
		_saved_fate = NoviceFate.UNDECIDED


func _read_act_argument() -> Acts.Id:
	if not OS.is_debug_build():
		return Acts.Id.NONE
	for argument: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if not argument.begins_with(ACT_ARGUMENT):
			continue
		var act := argument.trim_prefix(ACT_ARGUMENT).to_int()
		if Acts.SCENES.has(act):
			return act as Acts.Id
		push_warning("ChapterManager: %s — такого акта в игре нет" % argument)
	return Acts.Id.NONE
