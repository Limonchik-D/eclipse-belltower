extends Node
## Ход игры между актами: текущий акт, контрольная точка, переходы и фоновая загрузка.
## Единственное место, откуда меняются алый канал и оттенок рассвета.

signal act_change_started(from_act: Acts.Id, to_act: Acts.Id)
signal act_changed(act: Acts.Id)
## Сцена акта не загрузилась: игрок остался в прежнем акте.
signal act_change_failed(act: Acts.Id)
signal checkpoint_saved(act: Acts.Id, marker_path: NodePath)
signal respawned
signal accents_changed(red_accent: float, dawn_tint: float)

## Судьба Послушника из Ниши Южной эмпоры. От неё зависят Акты IV–V.
enum NoviceFate { UNDECIDED, SAVED, ABANDONED }

const SHELL_SCENE: String = "res://scenes/Game.tscn"

var current_act: Acts.Id = Acts.Id.NONE
var is_changing_act: bool = false
## Решается в Акте II и живёт до новой игры.
var novice_fate: NoviceFate = NoviceFate.UNDECIDED
## Искусственная задержка загрузки акта, с. Только для проверок: так виден переход на медленном диске.
var debug_load_delay: float = 0.0

## Алый канал крови. До Акта IV всегда 0.0, что бы ни запросил вызывающий код.
var red_accent_intensity: float = 0.0:
	set(value):
		var limit := 1.0 if current_act >= Acts.Id.BELLTOWER else 0.0
		red_accent_intensity = clampf(value, 0.0, limit)
		accents_changed.emit(red_accent_intensity, dawn_tint_intensity)

## Оттенок рассвета. До Акта V всегда 0.0.
var dawn_tint_intensity: float = 0.0:
	set(value):
		var limit := 1.0 if current_act >= Acts.Id.COURTYARD else 0.0
		dawn_tint_intensity = clampf(value, 0.0, limit)
		accents_changed.emit(red_accent_intensity, dawn_tint_intensity)

var _shell: GameShell
## Акт, с которого оболочка начнёт сразу, без титула.
var _direct_act: Acts.Id = Acts.Id.NONE
var _checkpoint_marker: NodePath


## Оболочка готова: ставим первый акт. После «Начать заново» и запуска акта через F6 титул пропускаем.
func begin(shell: GameShell) -> void:
	_shell = shell
	is_changing_act = false
	var skip_title := _direct_act != Acts.Id.NONE
	var first_act: Acts.Id = _direct_act if skip_title else Acts.FIRST
	_direct_act = Acts.Id.NONE
	_mount(first_act, load(Acts.SCENES[first_act]) as PackedScene)
	if skip_title:
		_shell.start_play_from_black()
	else:
		_shell.show_title()


## Акт запущен отдельной сценой: переходим в оболочку и начинаем с него.
func launch_standalone(act: Acts.Id) -> void:
	if not Acts.SCENES.has(act):
		push_error("ChapterManager: у акта %d нет сцены в Acts.SCENES" % act)
		return
	_direct_act = act
	novice_fate = NoviceFate.UNDECIDED
	get_tree().change_scene_to_file(SHELL_SCENE)


## Начать заново: сразу Акт I, без главного меню.
func start_new_game() -> void:
	_direct_act = Acts.FIRST
	_reload_shell()


func return_to_title() -> void:
	_reload_shell()


func _reload_shell() -> void:
	get_tree().paused = false
	AudioManager.reset()
	novice_fate = NoviceFate.UNDECIDED
	get_tree().change_scene_to_file(SHELL_SCENE)


## Начать загрузку акта в фоне заранее. Повторный вызов безопасен.
func preload_act(act: Acts.Id) -> void:
	if not Acts.SCENES.has(act):
		return
	var path := Acts.SCENES[act]
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


## Плавный переход: затемнение, смена сцены акта, выход из затемнения.
func change_act(act: Acts.Id) -> void:
	if is_changing_act or _shell == null:
		return
	if not Acts.SCENES.has(act):
		push_warning("ChapterManager: сцены акта %d ещё нет" % act)
		return
	is_changing_act = true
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

	var lantern_open := _shell.player.lantern_open
	await _shell.unmount_act()
	_mount(act, scene)
	_shell.player.set_lantern_open(lantern_open)
	# Новый акт рисует первые кадры, пока экран ещё чёрный
	await get_tree().process_frame
	await get_tree().process_frame
	_shell.start_act()
	await _shell.uncover()
	is_changing_act = false
	act_changed.emit(act)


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
