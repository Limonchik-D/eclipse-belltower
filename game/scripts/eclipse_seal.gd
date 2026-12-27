class_name EclipseSeal
extends Node
## Печать Затмения. Её держит звон Погребального колокола: клин выбит — тьма слабеет, и Звонарь бросает погоню, чтобы ударить снова.
## Каждый его удар сгущает тьму и глушит просвет. Ведёт небо и постобработку одним числом.

@export_group("Печать поддалась")
## Насколько отступает тьма, когда выбит клин, и сколько просвета остаётся потом, пока колокол молчит.
@export_range(0.0, 1.0) var crack_peak: float = 0.85
@export_range(0.0, 1.0) var crack_left: float = 0.3
@export var crack_rise_sec: float = 0.35
@export var crack_hold_sec: float = 1.6
@export var crack_fade_sec: float = 1.6
@export_group("Удар колокола")
@export_range(0.0, 1.0) var toll_peak: float = 0.62
@export var toll_rise_sec: float = 0.12
@export var toll_hold_sec: float = 0.3
@export var toll_fade_sec: float = 1.1

## От -1 (просвет) до 1 (тьма).
var dread: float = 0.0
var is_cracked: bool = false

var _sky: StormSky
var _post: MangaPostProcess
var _tween: Tween


func _exit_tree() -> void:
	if is_instance_valid(_post):
		_post.dread = 0.0


func setup(sky: StormSky, post: MangaPostProcess) -> void:
	_sky = sky
	_post = post
	reset()


func reset() -> void:
	is_cracked = false
	if _tween != null:
		_tween.kill()
	_apply(0.0)


## Клин вылетел: на несколько мгновений за арками светлеет.
func crack() -> void:
	is_cracked = true
	_run(-crack_peak, crack_rise_sec, crack_hold_sec, crack_fade_sec)


func toll() -> void:
	_run(toll_peak, toll_rise_sec, toll_hold_sec, toll_fade_sec)


## Колокол упал: держать печать больше некому. Просвет гаснет сам, Затмение остаётся.
func release() -> void:
	is_cracked = false
	_run(-crack_peak, crack_rise_sec, crack_hold_sec, crack_fade_sec)


func _run(peak: float, rise: float, hold: float, fade: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_apply, dread, peak, rise)
	_tween.tween_interval(hold)
	_tween.tween_method(_apply, peak, -crack_left if is_cracked else 0.0, fade)


func _apply(value: float) -> void:
	dread = value
	_sky.set_dread(value)
	_post.dread = value
