class_name GameHud
extends CanvasLayer
## Экран во время игры: прицел, панель действия, стамина, мысли героя, чужая речь, титр акта и экран смерти.
## Постоянного текста на экране нет.

signal retry_requested

@export_group("Счётчик печатей и противовесов")
## Сколько секунд счётчик виден, прежде чем погаснуть.
@export var seal_counter_duration: float = 3.5
@export var seal_counter_fade: float = 0.4
@export_group("Взятый предмет")
@export var item_notice_duration: float = 3.5
@export_group("Новая запись")
## Пульсация индикатора: от и до какой непрозрачности и за сколько секунд туда и обратно.
@export_range(0.0, 1.0) var clue_pulse_min: float = 0.3
@export_range(0.0, 1.0) var clue_pulse_max: float = 0.9
@export var clue_pulse_period: float = 1.4
@export_group("Мысли и речь")
## Сколько секунд строка держится на экране, самое меньшее.
@export var line_duration: float = 4.5
## Длинной строке — время на чтение: секунд на знак.
@export var line_seconds_per_char: float = 0.055
@export var line_fade_in: float = 0.35
@export var line_fade_out: float = 0.6
## На сколько пикселей строка всплывает, пока появляется.
@export var line_rise: float = 10.0
## Чем обрамлена мысль. Чужая речь идёт без ромбов.
@export var thought_format: String = "◇  %s  ◇"
## Тихий выдох под мыслью: узел в AudioManager.tscn, громкость — на нём.
@export var thought_accent: StringName = &"ThoughtAccent"
@export_group("Титр")
@export var act_title_duration: float = 3.0

var _prompt_text: String = ""
var _hint_text: String = ""
var _is_caught_input_ready: bool = false
var _are_lines_held: bool = false
var _stamina_tween: Tween
var _counter_tween: Tween
var _item_tween: Tween
var _clue_tween: Tween
var _line_tween: Tween
var _act_title_tween: Tween
var _caught_tween: Tween

@onready var hud_root: Control = $HudRoot
@onready var seal_counter: PanelContainer = $HudRoot/SealCounter
@onready var seal_counter_label: Label = $HudRoot/SealCounter/Label
@onready var item_notice: PanelContainer = $HudRoot/ItemNotice
@onready var item_icon: TextureRect = $HudRoot/ItemNotice/Row/Icon
@onready var item_label: Label = $HudRoot/ItemNotice/Row/Label
@onready var new_clue_indicator: HBoxContainer = $HudRoot/NewClueIndicator
@onready var new_clue_label: Label = $HudRoot/NewClueIndicator/Label
## Текст с местом для клавиши, как он записан в сцене.
@onready var _new_clue_text: String = new_clue_label.text
@onready var reticle_dot: ColorRect = $HudRoot/ReticleDot
@onready var hold_ring: HoldRing = $HudRoot/HoldRing
@onready var prompt_panel: PanelContainer = $HudRoot/PromptPanel
@onready var prompt_label: Label = $HudRoot/PromptPanel/Label
@onready var stamina_line: ColorRect = $HudRoot/StaminaLine
@onready var stamina_fill: ColorRect = $HudRoot/StaminaLine/Fill
@onready var line_panel: Control = $HudRoot/LinePanel
@onready var line_label: Label = $HudRoot/LinePanel/Content/Label
## Панель стоит на якорях, всплывает её содержимое.
@onready var _line_content: Control = $HudRoot/LinePanel/Content
@onready var act_title: Control = $ActTitle
@onready var act_title_label: Label = %ActTitleLabel
@onready var caught_overlay: Control = $CaughtOverlay
@onready var caught_flash: ColorRect = $CaughtOverlay/MangaFlashRect
@onready var caught_dim: ColorRect = $CaughtOverlay/DimRect
@onready var caught_content: Control = $CaughtOverlay/CenterBox/CaughtVBox
@onready var retry_button: Button = %RetryButton


func _ready() -> void:
	retry_button.pressed.connect(retry_requested.emit)
	GameSettings.keys_changed.connect(_update_key_names)
	_update_key_names()
	hud_root.hide()
	new_clue_indicator.hide()
	clear()


func _input(event: InputEvent) -> void:
	if not _is_caught_input_ready or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode in [KEY_R, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		retry_requested.emit()


func show_gameplay_hud() -> void:
	hud_root.show()
	_hide_caught_overlay()


## Убрать всё временное: счётчик, подсказку, реплику и титр. Вызывается и при смене акта, и при смерти.
func clear() -> void:
	for tween: Tween in [_counter_tween, _item_tween, _line_tween, _act_title_tween]:
		if tween != null:
			tween.kill()
	seal_counter.hide()
	item_notice.hide()
	line_panel.hide()
	act_title.hide()
	stamina_line.visible = stamina_fill.scale.x < 1.0
	set_hold_progress(0.0)
	_hint_text = ""
	set_interact_prompt("")


func hide_for_kill_sequence() -> void:
	clear()
	hud_root.hide()


func set_interact_prompt(text: String) -> void:
	_prompt_text = text
	reticle_dot.visible = not text.is_empty()
	_update_prompt_panel()


## Обучающая подсказка, клавиши в ней — «{interact}». Живёт в панели действия и уступает место действию под прицелом.
func show_hint(text: String) -> void:
	_hint_text = text
	_update_prompt_panel()


## Убирает подсказку, только если на экране всё ещё она, а не следующая.
func hide_hint(text: String) -> void:
	if _hint_text == text:
		_hint_text = ""
		_update_prompt_panel()


func set_hold_progress(ratio: float) -> void:
	hold_ring.progress = ratio
	hold_ring.visible = ratio > 0.0


## Тонкая линия видна, только пока запас сил неполный.
func set_stamina(ratio: float) -> void:
	stamina_fill.scale.x = ratio
	var should_show := ratio < 1.0
	if should_show == stamina_line.visible and (_stamina_tween == null or not _stamina_tween.is_valid()):
		return
	if _stamina_tween != null and _stamina_tween.is_valid():
		_stamina_tween.kill()
	if should_show:
		stamina_line.visible = true
		stamina_line.modulate.a = 1.0
	else:
		_stamina_tween = create_tween()
		_stamina_tween.tween_property(stamina_line, "modulate:a", 0.0, 0.35)
		_stamina_tween.tween_callback(stamina_line.hide)


## Счётчик плавно появляется, держится seal_counter_duration секунд и гаснет.
func show_seal_counter(broken: int, total: int) -> void:
	_show_counter("Печати: %d / %d" % [broken, total])


## Опущенные рычаги капелл, на том же месте.
func show_lever_counter(pulled: int, total: int) -> void:
	_show_counter("Противовесы: %d / %d" % [pulled, total])


func hide_counter() -> void:
	if _counter_tween != null:
		_counter_tween.kill()
	seal_counter.hide()


## Взятый предмет: иконка и название под счётчиком печатей. Инвентаря в игре нет, это только весть.
func show_item(text: String, icon: Texture2D) -> void:
	item_label.text = GameSettings.fill_keys(text)
	item_icon.texture = icon
	_item_tween = _show_for(item_notice, _item_tween, seal_counter_fade, item_notice_duration)


## Предмета в руках больше нет: плашка не висит до конца своего срока.
func hide_item() -> void:
	if _item_tween != null:
		_item_tween.kill()
	item_notice.hide()


## Индикатор непрочитанной улики. Пока он виден, непрозрачность плавно ходит по синусоиде.
func set_new_clue_shown(is_shown: bool) -> void:
	if is_shown == new_clue_indicator.visible:
		return
	new_clue_indicator.visible = is_shown
	if _clue_tween != null:
		_clue_tween.kill()
	if not is_shown:
		return
	new_clue_indicator.modulate.a = clue_pulse_min
	_clue_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_clue_tween.tween_property(new_clue_indicator, "modulate:a", clue_pulse_max, clue_pulse_period * 0.5)
	_clue_tween.tween_property(new_clue_indicator, "modulate:a", clue_pulse_min, clue_pulse_period * 0.5)


## Мысль героя.
func show_thought(text: String) -> void:
	_show_line(thought_format % text, get_line_time(text))
	AudioManager.play(thought_accent)


## Слышная речь другого персонажа.
func show_speech(text: String) -> void:
	_show_line(text, get_line_time(text))


func is_line_shown() -> bool:
	return line_panel.visible


## Открыты «Записи паломника»: строки и титр акта под ним не видны, поэтому ждут, пока их закроют.
func hold_lines(is_held: bool) -> void:
	_are_lines_held = is_held
	for tween: Tween in [_line_tween, _act_title_tween]:
		if tween == null or not tween.is_valid():
			continue
		if is_held:
			tween.pause()
		else:
			tween.play()


## Сколько секунд строка стоит на экране, не считая появления и угасания.
func get_line_time(text: String) -> float:
	return maxf(line_duration, text.length() * line_seconds_per_char)


func _show_line(text: String, duration: float) -> void:
	if _line_tween != null:
		_line_tween.kill()
	line_label.text = text
	line_panel.modulate.a = 0.0
	_line_content.position.y = line_rise
	line_panel.show()
	# Сам HUD живёт и на паузе, а строка должна её переждать
	_line_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_line_tween.tween_property(line_panel, "modulate:a", 1.0, line_fade_in)
	_line_tween.parallel().tween_property(_line_content, "position:y", 0.0, line_fade_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_line_tween.tween_interval(duration)
	_line_tween.tween_property(line_panel, "modulate:a", 0.0, line_fade_out)
	_line_tween.tween_callback(line_panel.hide)
	if _are_lines_held:
		_line_tween.pause()


func show_act_title(text: String) -> void:
	act_title_label.text = text
	_act_title_tween = _show_for(act_title, _act_title_tween, 0.7, act_title_duration)
	if _are_lines_held:
		_act_title_tween.pause()


func show_caught_overlay() -> void:
	_hide_caught_overlay()
	caught_overlay.visible = true

	# Удар: белый кадр, чёрный кадр, белая вспышка, затем чёрная вуаль с текстом
	caught_flash.color = Color.WHITE
	caught_flash.modulate.a = 1.0
	caught_dim.modulate.a = 0.0
	caught_content.modulate.a = 0.0
	_caught_tween = create_tween()
	_caught_tween.tween_interval(0.07)
	_caught_tween.tween_callback(caught_flash.set_color.bind(Color.BLACK))
	_caught_tween.tween_interval(0.06)
	_caught_tween.tween_callback(func() -> void:
		caught_flash.color = Color.WHITE
		caught_flash.modulate.a = 0.72
	)
	_caught_tween.tween_property(caught_flash, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_caught_tween.parallel().tween_property(caught_dim, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_caught_tween.parallel().tween_property(caught_content, "modulate:a", 1.0, 0.34).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_caught_tween.tween_callback(func() -> void:
		_is_caught_input_ready = true
		retry_button.grab_focus()
	)


func _hide_caught_overlay() -> void:
	if _caught_tween != null:
		_caught_tween.kill()
	_is_caught_input_ready = false
	caught_overlay.hide()


func _update_prompt_panel() -> void:
	prompt_label.text = GameSettings.fill_keys(_hint_text) if _prompt_text.is_empty() else _prompt_text
	prompt_panel.visible = not prompt_label.text.is_empty()


## Игрок сменил клавиши в настройках.
func _update_key_names() -> void:
	new_clue_label.text = GameSettings.fill_keys(_new_clue_text)
	_update_prompt_panel()


func _show_counter(text: String) -> void:
	seal_counter_label.text = text
	_counter_tween = _show_for(seal_counter, _counter_tween, seal_counter_fade, seal_counter_duration)


## Плавно показать, подержать и погасить. Если элемент уже виден, он не мигает, а отсчёт начинается заново.
func _show_for(item: Control, old_tween: Tween, fade: float, duration: float) -> Tween:
	if old_tween != null:
		old_tween.kill()
	if not item.visible:
		item.modulate.a = 0.0
		item.show()
	# Сам HUD живёт и на паузе, а отсчёт должен её переждать
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tween.tween_property(item, "modulate:a", 1.0, fade)
	tween.tween_interval(duration)
	tween.tween_property(item, "modulate:a", 0.0, fade * 2.0)
	tween.tween_callback(item.hide)
	return tween
