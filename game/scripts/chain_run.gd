@tool
class_name ChainRun
extends Path3D
## Кованая цепь вдоль кривой: звенья — MultiMesh, форму хода задают точки Path3D в редакторе.
## Когда меняется travel, звенья бегут по кривой, а на концах уходят в барабан и в кладку.

## Расстояние между центрами звеньев. Печатает tools/build_winch_rigging.py.
@export var pitch: float = 0.134:
	set(value):
		pitch = maxf(value, 0.01)
		_lay_out()
## Размер звена относительно меша chain_link.res. Вместе с ним меняют и pitch: у целого звена он 0.134.
@export var link_scale: float = 1.0:
	set(value):
		link_scale = value
		_lay_out()
## На сколько метров цепь ушла от начала кривой к её концу.
@export var travel: float = 0.0:
	set(value):
		travel = value
		_lay_out()

@onready var _links: MultiMesh = ($Links as MultiMeshInstance3D).multimesh


func _ready() -> void:
	curve_changed.connect(_lay_out)
	_lay_out()


func _lay_out() -> void:
	if not is_node_ready():
		return
	var length := curve.get_baked_length()
	# Соседние звенья повёрнуты на 90°, поэтому рисунок цепи повторяется через два шага
	var shift := fposmod(travel, pitch * 2.0)
	var count := ceili(length / pitch) + 2
	if _links.instance_count != count:
		_links.instance_count = count
	for i: int in count:
		var offset := (i - 2) * pitch + shift
		_links.set_instance_transform(i, _link_transform(clampf(offset, 0.0, length), i % 2 == 1))


## Ось Y звена — вдоль цепи. Ход лежит вдоль стены, поэтому касательная никогда не совпадает с осью Z.
func _link_transform(offset: float, is_turned: bool) -> Transform3D:
	var half := pitch * 0.5
	var along := (curve.sample_baked(offset + half) - curve.sample_baked(offset - half)).normalized()
	var side := along.cross(Vector3.BACK).normalized()
	var link_basis := Basis(side, along, side.cross(along))
	if is_turned:
		link_basis = link_basis.rotated(along, PI * 0.5)
	return Transform3D(link_basis.scaled(Vector3.ONE * link_scale), curve.sample_baked(offset))
