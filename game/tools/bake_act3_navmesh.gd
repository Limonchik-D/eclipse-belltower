extends SceneTree
## Перезапекает навмеш Акта III после изменения геометрии. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/bake_act3_navmesh.gd
## Настройки запекания хранятся в самом ресурсе и видны в редакторе на узле NavigationRegion3D.

const ACT: String = "res://scenes/acts/Act3_Transept_Chapels.tscn"
const START: NodePath = ^"SpawnPoints/EntryPoint"
## Куда обязан быть путь от входа, кроме точек обхода.
const GOALS: Array[NodePath] = [
	^"Interactables/TowerDoor",
	^"Cathedral/Chapels/Passage_1_2",
	^"Cathedral/Chapels/Passage_3_4",
	^"Cathedral/Chapels/Passage_4_5",
]
## Свободное место перед каждой гробницей, в координатах капеллы.
const CHAPEL_FLOOR: Vector3 = Vector3(-2.2, 0.0, -0.3)
const GOAL_TOLERANCE: float = 0.35
## Засов портала выступает из стены, подойти можно только к нему.
const DOOR_TOLERANCE: float = 1.7


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act: Node = (load(ACT) as PackedScene).instantiate()
	# Скрипт акта поднял бы всю игру: для запекания нужна только геометрия
	act.set_script(null)
	root.add_child(act)
	await physics_frame
	var region := act.get_node("NavigationRegion3D") as NavigationRegion3D
	region.bake_navigation_mesh(false)
	var error := ResourceSaver.save(region.navigation_mesh)
	print("Навмеш: %d многоугольников, сохранение: %s" % [region.navigation_mesh.get_polygon_count(), error_string(error)])
	# Карта навигации обновляется в фоне
	await create_timer(1.0).timeout
	var map := region.get_navigation_map()
	var from := (act.get_node(START) as Node3D).global_position
	var broken := 0
	var goals: Array[Node] = act.get_node("PatrolRoute").get_children()
	for path: NodePath in GOALS:
		goals.append(act.get_node(path))
	for i: int in range(1, 6):
		var spot := Marker3D.new()
		spot.name = "Floor"
		spot.position = CHAPEL_FLOOR
		act.get_node("Cathedral/Chapels/Chapel_%d" % i).add_child(spot)
		goals.append(spot)
	for goal: Node3D in goals:
		var route := NavigationServer3D.map_get_path(map, from, goal.global_position, true)
		var offset := goal.global_position - route[-1] if not route.is_empty() else Vector3.INF
		var miss := Vector2(offset.x, offset.z).length()
		var is_whole := miss <= (DOOR_TOLERANCE if goal.name == &"TowerDoor" else GOAL_TOLERANCE)
		broken += int(not is_whole)
		print("%s  путь к %s: не дошёл %.2f м" % ["ОК    " if is_whole else "РАЗРЫВ", goal.get_parent().name + "/" + goal.name, miss])
	quit(0 if error == OK and broken == 0 else 1)
