extends ActLevel
## Акт I: крипта, рычаг, решётка и лестница к нефу.

@onready var _winch_lever: StaticBody3D = $Interactables/WinchLever
@onready var _portcullis_gate: StaticBody3D = $Interactables/PortcullisGate
@onready var _exit_trigger: Area3D = $Interactables/ExitTrigger
@onready var _gate_dust: GPUParticles3D = $Atmosphere/GateDustParticles


func _ready() -> void:
	super()
	_winch_lever.connect(&"lever_pulled", _on_lever_pulled)
	_portcullis_gate.connect(&"gate_opening", _on_gate_opening)
	_portcullis_gate.connect(&"gate_opened", _on_gate_opened)
	_exit_trigger.body_entered.connect(_on_exit_entered)


func start() -> void:
	super()
	hud.show_ephemeral_notice("Подземная крипта — найдите рычаг, чтобы поднять решётку ворот", 4.0)


func _on_lever_pulled() -> void:
	hud.show_ephemeral_notice("Цепи пришли в движение... Тяжёлые ворота поднимаются", 3.6)
	_portcullis_gate.call(&"open_gate")


func _on_gate_opening() -> void:
	player.add_camera_shake(0.55)
	_gate_dust.emitting = true
	# Пока игрок идёт к лестнице, Акт II успевает загрузиться в фоне.
	ChapterManager.preload_act(Acts.Id.NAVE)


func _on_gate_opened() -> void:
	hud.show_ephemeral_notice("Путь в каменный коридор к нефу собора открыт", 3.8)


func _on_exit_entered(body: Node3D) -> void:
	if body == player:
		ChapterManager.change_act(Acts.Id.NAVE)
