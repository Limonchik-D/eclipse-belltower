extends Node3D

signal door_opening
signal door_opened

@export var open_angle_deg: float = 104.0
@export var open_duration: float = 3.6

@onready var frame_root: Node3D = $DoorFrame
@onready var left_pivot: Node3D = $LeftDoorPivot
@onready var right_pivot: Node3D = $RightDoorPivot
@onready var left_body: StaticBody3D = $LeftDoorPivot/LeftDoorBody
@onready var right_body: StaticBody3D = $RightDoorPivot/RightDoorBody
@onready var chains_container: Node3D = $SealChains
@onready var grind_sfx: AudioStreamPlayer3D = $DoorGrindSfx
@onready var door_dust: GPUParticles3D = $DoorDustParticles

var is_unlocked: bool = false
var is_open: bool = false
var seals_remaining: int = 3
var _chain_initial_transforms: Dictionary = {}
var _door_tween: Tween = null
var _chain_tweens: Array[Tween] = []


func _ready() -> void:
	MangaStyle.apply_smart_manga_materials(frame_root)
	MangaStyle.apply_smart_manga_materials(left_pivot)
	MangaStyle.apply_smart_manga_materials(right_pivot)
	MangaStyle.apply_smart_manga_materials(chains_container)
	if chains_container != null:
		for child in chains_container.get_children():
			if child is Node3D:
				_chain_initial_transforms[child.name] = (child as Node3D).transform


func get_interact_prompt() -> String:
	if is_open or is_unlocked:
		return ""
	return "Врата запечатаны — осталось печатей: %d" % seals_remaining


func interact() -> void:
	# Door only opens once all 3 Iron Seals are broken
	pass


func release_chain(broken_count: int) -> void:
	seals_remaining = maxi(0, 3 - broken_count)
	var chain_node := chains_container.get_node_or_null("SealChain%d" % broken_count) as Node3D
	if chain_node != null and chain_node.visible:
		var tw := create_tween()
		_chain_tweens.append(tw)
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(chain_node, "position:y", chain_node.position.y - 2.6, 0.45)
		tw.tween_property(chain_node, "rotation:z", chain_node.rotation.z + 0.35, 0.45)
		tw.chain().tween_callback(func():
			if is_instance_valid(chain_node):
				chain_node.visible = false
		)


func unlock_and_open() -> void:
	if is_open:
		return
	is_unlocked = true
	is_open = true
	seals_remaining = 0

	# Ensure any remaining chains drop away
	for child in chains_container.get_children():
		if child is Node3D:
			(child as Node3D).visible = false

	emit_signal("door_opening")

	if grind_sfx != null and is_inside_tree():
		grind_sfx.play()
	if door_dust != null:
		door_dust.emitting = true

	var rad := deg_to_rad(open_angle_deg)
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.set_parallel(true)
	_door_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Swing both heavy iron leaves inward (into -Z passage)
	_door_tween.tween_property(left_pivot, "rotation:y", -rad, open_duration)
	_door_tween.tween_property(right_pivot, "rotation:y", rad, open_duration)
	_door_tween.chain().tween_callback(_on_door_finished)


func reset_door() -> void:
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	for tw in _chain_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_chain_tweens.clear()

	is_unlocked = false
	is_open = false
	seals_remaining = 3

	if left_pivot != null:
		left_pivot.rotation.y = 0.0
	if right_pivot != null:
		right_pivot.rotation.y = 0.0
	if door_dust != null:
		door_dust.emitting = false
	if grind_sfx != null and grind_sfx.playing:
		grind_sfx.stop()

	if chains_container != null:
		for child in chains_container.get_children():
			if child is Node3D:
				var n := child as Node3D
				if _chain_initial_transforms.has(n.name):
					n.transform = _chain_initial_transforms[n.name]
				n.visible = true


func _on_door_finished() -> void:
	if not is_inside_tree():
		return
	emit_signal("door_opened")
