class_name StuckAxe
extends PickupItem
## Топор, вбитый в дубовый столб: его выдирают коротким удержанием E. Дуб скрипит, лезвие выходит с треском и звоном на всю башню.

## Шум на всю башню: место и радиус, м. Дальше его передаёт хозяин.
signal wrenched(place: Vector3, noise_radius: float)

@export var hold_duration: float = 0.9
## Насколько далеко слышно, как лезвие вырвалось из дуба.
@export var noise_radius: float = 60.0
## На сколько топор подаётся, пока его раскачивают, м, и как сильно ходит рукоять, град.
@export var pull_out: float = 0.07
@export var rock_deg: float = 5.0
@export var rock_count: float = 2.5

var _hold_time: float = 0.0

@onready var _model_rest: Transform3D = _model.transform
@onready var _strain_sfx: AudioStreamPlayer3D = $StrainSfx


func _ready() -> void:
	set_physics_process(false)


## Работает, только пока игрок держит E.
func _physics_process(delta: float) -> void:
	_hold_time += delta
	_rock(clampf(_hold_time / hold_duration, 0.0, 1.0))


func can_hold() -> bool:
	return not is_taken


func begin_hold() -> void:
	_hold_time = 0.0
	_strain_sfx.play()
	set_physics_process(true)


func cancel_hold() -> void:
	set_physics_process(false)
	_strain_sfx.stop()
	_model.transform = _model_rest


func interact() -> void:
	if is_taken:
		return
	cancel_hold()
	super()
	wrenched.emit(global_position, noise_radius)


## Лезвие смотрит в столб по +Z, рукоять ходит вокруг X.
func _rock(ratio: float) -> void:
	_model.transform = _model_rest
	_model.translate_object_local(Vector3.FORWARD * pull_out * ratio)
	_model.rotate_object_local(Vector3.RIGHT, deg_to_rad(rock_deg) * sin(TAU * rock_count * ratio) * ratio)
