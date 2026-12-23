class_name WinchRigging
extends Node3D
## Связывает лебёдку и решётку: на сколько поднялась решётка, столько цепи прошло через шкивы и намоталось на барабан.

@export var gate: PortcullisGate
@export var winch: WinchLever
@export var chain: ChainRun
## Кронштейны, через шкивы которых идёт цепь.
@export var pulleys: Array[Node3D] = []
## Радиусы, по которым цепь лежит на барабане и на шкиве. Заданы в tools/build_winch_rigging.py.
@export var drum_radius: float = 0.13
@export var pulley_radius: float = 0.16


func _ready() -> void:
	gate.lift_changed.connect(_on_lift_changed)


func _on_lift_changed(height: float) -> void:
	# Кривая цепи начинается у барабана, а решётка тянет звенья к нему
	chain.travel = -height
	winch.turn_drum(height / drum_radius)
	for pulley: Node3D in pulleys:
		(pulley.get_node("Wheel") as Node3D).rotation.z = -height / pulley_radius
