class_name WatchLodge
extends Node3D
## Сторожка слева от дренажной арки. Заходить необязательно. Послушник спасён — здесь его повязка, а скоба для лома пуста.
## Иначе дверь закрыта, внутри запись сторожа и лом, который никто не забрал.

signal line_ready(text: String)
signal reading_changed(is_reading: bool)
signal crowbar_taken(crowbar: PickupItem)

@export_group("Дверь")
@export var door_prompt: String = "{interact} — открыть дверь"
## На сколько градусов створка уходит внутрь.
@export var door_open_deg: float = -148.0
@export var door_open_sec: float = 1.3
@export_group("Повязка")
@export var blindfold_prompt: String = "{interact} — осмотреть повязку"
@export_multiline var blindfold_line: String = "Повязка с его глаз. Больше он её не наденет."

var is_door_open: bool = false

@onready var record: Engraving = $StateUntouched/Record
@onready var crowbar: PickupItem = $StateUntouched/Crowbar
@onready var _door: AnimatableBody3D = $Door
@onready var _door_handle: TapHandle = $DoorHandle
@onready var _door_sound: AudioStreamPlayer3D = $DoorSound
@onready var _blindfold: TapHandle = $StateSaved/Blindfold
@onready var _state_saved: Node3D = $StateSaved
@onready var _state_untouched: Node3D = $StateUntouched


func _ready() -> void:
	_door_handle.struck.connect(_open_door)
	_blindfold.struck.connect(func() -> void: line_ready.emit(blindfold_line))
	record.reading_changed.connect(reading_changed.emit)
	crowbar.taken.connect(func() -> void: crowbar_taken.emit(crowbar))


func setup(is_saved: bool) -> void:
	_show_state(_state_saved, is_saved)
	_show_state(_state_untouched, not is_saved)
	is_door_open = is_saved
	_door.rotation_degrees.y = door_open_deg if is_saved else 0.0
	_door_handle.prompt = "" if is_saved else door_prompt
	_blindfold.prompt = blindfold_prompt


## Невидимое состояние не должно отзываться на E.
func _show_state(state: Node3D, is_shown: bool) -> void:
	state.visible = is_shown
	for shape: CollisionShape3D in state.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = not is_shown


func _open_door() -> void:
	is_door_open = true
	_door_handle.prompt = ""
	_door_sound.play()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(_door, "rotation_degrees:y", door_open_deg, door_open_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
