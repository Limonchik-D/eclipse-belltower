class_name GameHud
extends CanvasLayer

signal start_requested
signal resume_requested
signal restart_requested
signal retry_requested

@onready var hud_root: MarginContainer = $HudRoot
@onready var seal_counter_panel: PanelContainer = $HudRoot/TopLeft/SealCounterPanel
@onready var seal_counter_label: Label = $HudRoot/TopLeft/SealCounterPanel/SealCounterLabel
@onready var lantern_label: Label = $HudRoot/BottomLeft/LanternPanel/LanternVBox/LanternStatusLabel
@onready var lantern_hint_label: Label = $HudRoot/BottomLeft/LanternPanel/LanternVBox/LanternHintLabel
@onready var controls_label: Label = $HudRoot/TopRight/ControlsPanel/ControlsLabel
@onready var reticle_dot: ColorRect = $HudRoot/CenterGroup/ReticleCenter/ReticleDot
@onready var prompt_panel: PanelContainer = $HudRoot/CenterGroup/PromptPanel
@onready var prompt_label: Label = $HudRoot/CenterGroup/PromptPanel/PromptLabel
@onready var stamina_line: ColorRect = $HudRoot/BottomCenter/StaminaLine
@onready var stamina_fill: ColorRect = $HudRoot/BottomCenter/StaminaLine/Fill
@onready var subtitle_panel: PanelContainer = $HudRoot/BottomCenter/SubtitlePanel
@onready var subtitle_label: Label = $HudRoot/BottomCenter/SubtitlePanel/SubtitleLabel

@onready var act_title_overlay: Control = $ActTitleOverlay
@onready var act_title_label: Label = $ActTitleOverlay/CenterBox/ActTitlePanel/VBox/ActTitleLabel

@onready var caught_overlay: Control = $CaughtOverlay
@onready var caught_flash: ColorRect = $CaughtOverlay/MangaFlashRect
@onready var caught_dim: ColorRect = $CaughtOverlay/DimRect
@onready var caught_content: VBoxContainer = $CaughtOverlay/CenterBox/CaughtVBox
@onready var retry_act_two_button: Button = $CaughtOverlay/CenterBox/CaughtVBox/RetryActTwoButton

@onready var title_overlay: Control = $TitleOverlay
@onready var start_button: Button = $TitleOverlay/CenterBox/TitleVBox/StartButton
@onready var pause_overlay: Control = $PauseOverlay
@onready var resume_button: Button = $PauseOverlay/CenterBox/PausePanel/VBox/ResumeButton
@onready var pause_restart_button: Button = $PauseOverlay/CenterBox/PausePanel/VBox/RestartButton
@onready var end_overlay: Control = $EndOverlay
@onready var end_fade: ColorRect = $EndOverlay/FadeRect
@onready var end_panel: PanelContainer = $EndOverlay/CenterBox/EndPanel
@onready var replay_button: Button = $EndOverlay/CenterBox/EndPanel/VBox/ReplayButton

var _stamina_tween: Tween = null
var _subtitle_tween: Tween = null
var _act_title_tween: Tween = null
var _caught_tween: Tween = null
var _caught_input_ready: bool = false


func _ready() -> void:
	start_button.pressed.connect(func(): emit_signal("start_requested"))
	resume_button.pressed.connect(func(): emit_signal("resume_requested"))
	pause_restart_button.pressed.connect(func(): emit_signal("restart_requested"))
	replay_button.pressed.connect(func(): emit_signal("restart_requested"))
	retry_act_two_button.pressed.connect(func(): emit_signal("retry_requested"))

	seal_counter_panel.visible = false
	prompt_panel.visible = false
	reticle_dot.visible = false
	stamina_line.visible = false
	subtitle_label.text = ""
	subtitle_panel.visible = false
	subtitle_panel.modulate.a = 0.0
	act_title_overlay.visible = false
	act_title_overlay.modulate.a = 0.0
	caught_overlay.visible = false
	_caught_input_ready = false
	show_title_screen()


func _input(event: InputEvent) -> void:
	if caught_overlay != null and caught_overlay.visible and _caught_input_ready:
		if event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo and (ke.keycode == KEY_R or ke.physical_keycode == KEY_R or ke.keycode == KEY_SPACE or ke.physical_keycode == KEY_SPACE):
				emit_signal("retry_requested")
				get_viewport().set_input_as_handled()


func show_title_screen() -> void:
	hud_root.visible = false
	title_overlay.visible = true
	pause_overlay.visible = false
	end_overlay.visible = false
	caught_overlay.visible = false
	_caught_input_ready = false
	start_button.grab_focus()


func show_gameplay_hud() -> void:
	hud_root.visible = true
	title_overlay.visible = false
	pause_overlay.visible = false
	end_overlay.visible = false
	caught_overlay.visible = false
	_caught_input_ready = false


func hide_for_kill_sequence() -> void:
	hud_root.visible = false
	title_overlay.visible = false
	pause_overlay.visible = false
	end_overlay.visible = false
	act_title_overlay.visible = false
	caught_overlay.visible = false
	_caught_input_ready = false


func show_pause_menu() -> void:
	hud_root.visible = true
	title_overlay.visible = false
	pause_overlay.visible = true
	end_overlay.visible = false
	caught_overlay.visible = false
	_caught_input_ready = false
	resume_button.grab_focus()


func show_caught_overlay() -> void:
	if _caught_tween != null and _caught_tween.is_valid():
		_caught_tween.kill()
	hud_root.visible = false
	title_overlay.visible = false
	pause_overlay.visible = false
	end_overlay.visible = false
	act_title_overlay.visible = false
	caught_overlay.visible = true
	_caught_input_ready = false

	# Stark white-to-black manga comic panel impact frame, then smooth fade into frameless death veil
	caught_flash.color = Color(1.0, 1.0, 1.0, 1.0)
	caught_flash.modulate.a = 1.0
	caught_dim.modulate.a = 0.0
	caught_content.modulate.a = 0.0

	_caught_tween = create_tween()
	# Hard comic-panel stark white impact frame (0.07s)
	_caught_tween.tween_interval(0.07)
	# Snap to stark pitch-black impact frame (0.06s)
	_caught_tween.tween_callback(func():
		if is_instance_valid(caught_flash):
			caught_flash.color = Color(0.0, 0.0, 0.0, 1.0)
	)
	_caught_tween.tween_interval(0.06)
	# Brief white after-flash, then fade smoothly into dark translucent veil + frameless Russian typography
	_caught_tween.tween_callback(func():
		if is_instance_valid(caught_flash):
			caught_flash.color = Color(1.0, 1.0, 1.0, 1.0)
			caught_flash.modulate.a = 0.72
	)
	_caught_tween.tween_property(caught_flash, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_caught_tween.parallel().tween_property(caught_dim, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_caught_tween.parallel().tween_property(caught_content, "modulate:a", 1.0, 0.34).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_caught_tween.tween_callback(func():
		_caught_input_ready = true
		if is_instance_valid(retry_act_two_button) and retry_act_two_button.is_inside_tree():
			retry_act_two_button.grab_focus()
	)


func hide_caught_overlay() -> void:
	if _caught_tween != null and _caught_tween.is_valid():
		_caught_tween.kill()
	_caught_input_ready = false
	caught_overlay.visible = false


func show_act_one_ending() -> void:
	hud_root.visible = false
	title_overlay.visible = false
	pause_overlay.visible = false
	caught_overlay.visible = false
	end_overlay.visible = true
	end_fade.modulate.a = 0.0
	end_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(end_fade, "modulate:a", 0.94, 2.2)
	tw.tween_property(end_panel, "modulate:a", 1.0, 1.4)
	tw.tween_callback(func():
		if is_instance_valid(replay_button) and replay_button.is_inside_tree():
			replay_button.grab_focus()
	)


func set_lantern_open(is_open: bool) -> void:
	if is_open:
		lantern_label.text = "Фонарь: ОТКРЫТ"
		lantern_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		lantern_label.text = "Фонарь: ЗАКРЫТ"
		lantern_label.modulate = Color(0.75, 0.75, 0.75, 0.9)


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


func set_interact_prompt(text: String) -> void:
	if text.is_empty():
		prompt_panel.visible = false
		reticle_dot.visible = false
	else:
		prompt_label.text = text
		prompt_panel.visible = true
		reticle_dot.visible = true


func show_seal_counter(broken: int, total: int = 3) -> void:
	seal_counter_label.text = "Печати: %d / %d" % [broken, total]
	seal_counter_panel.visible = true


func update_seal_counter(broken: int, total: int = 3) -> void:
	seal_counter_label.text = "Печати: %d / %d" % [broken, total]
	seal_counter_panel.visible = true
	var tw := create_tween()
	tw.tween_property(seal_counter_panel, "modulate", Color(1.4, 1.4, 1.4, 1.0), 0.12)
	tw.tween_property(seal_counter_panel, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.35)


func show_act_title(title_text: String, hold_duration: float = 3.0) -> void:
	if _act_title_tween != null and _act_title_tween.is_valid():
		_act_title_tween.kill()
	act_title_label.text = title_text
	act_title_overlay.visible = true
	act_title_overlay.modulate.a = 0.0
	_act_title_tween = create_tween()
	_act_title_tween.tween_property(act_title_overlay, "modulate:a", 1.0, 0.55)
	_act_title_tween.tween_interval(hold_duration)
	_act_title_tween.tween_property(act_title_overlay, "modulate:a", 0.0, 0.95)
	_act_title_tween.tween_callback(func():
		if is_instance_valid(act_title_overlay) and act_title_overlay.is_inside_tree():
			act_title_overlay.visible = false
	)


func show_ephemeral_notice(text: String, duration: float = 3.2) -> void:
	if _subtitle_tween != null and _subtitle_tween.is_valid():
		_subtitle_tween.kill()
	subtitle_label.text = text
	subtitle_panel.visible = true
	subtitle_panel.modulate.a = 0.0
	_subtitle_tween = create_tween()
	_subtitle_tween.tween_property(subtitle_panel, "modulate:a", 1.0, 0.35)
	_subtitle_tween.tween_interval(duration)
	_subtitle_tween.tween_property(subtitle_panel, "modulate:a", 0.0, 0.8)
	_subtitle_tween.tween_callback(func():
		if is_instance_valid(subtitle_panel) and subtitle_panel.is_inside_tree():
			subtitle_panel.visible = false
	)
