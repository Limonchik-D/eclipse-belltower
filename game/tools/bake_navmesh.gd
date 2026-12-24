extends SceneTree
## Перезапекает навмеш нефа после изменения геометрии Акта II. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/bake_navmesh.gd
## Настройки запекания хранятся в самом ресурсе и видны в редакторе на узле NavigationRegion3D.

const ACT: String = "res://scenes/acts/Act2_Nave_Emporia.tscn"
## Откуда и куда обязан быть путь и через какую башню. Второй этаж замкнут в кольцо, поэтому разрыв
## на одной лестнице не делает цель недостижимой, а только уводит путь в другую башню.
const START: NodePath = ^"PatrolRoute/NaveBay1"
const NORTH_TOWER: NodePath = ^"CathedralNave/Towers/StairNorth"
const SOUTH_TOWER: NodePath = ^"CathedralNave/Towers/StairSouth"
const GOALS: Dictionary[NodePath, NodePath] = {
	^"SecondFloorPoints/Clue_Kneeling_N1": NORTH_TOWER,
	^"SecondFloorPoints/Clue_Crawling_N5": NORTH_TOWER,
	^"NoviceNiche": SOUTH_TOWER,
	^"SecondFloorPoints/Clue_Relief_S5": SOUTH_TOWER,
}
## Внутренний радиус шахты.
const TOWER_RADIUS: float = 3.1
## Цели стоят в нишах и у стен, поэтому допуск — ширина ниши.
const GOAL_TOLERANCE: float = 2.6


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act: Node = (load(ACT) as PackedScene).instantiate()
	# Скрипт акта поднял бы всю игру: для запекания нужна только геометрия
	act.set_script(null)
	root.add_child(act)
	await physics_frame
	var siege := act.get_node("TriforiumSiege/Region") as NavigationRegion3D
	siege.bake_navigation_mesh(false)
	print("Навмеш трифория: %d многоугольников, сохранение: %s" % [siege.navigation_mesh.get_polygon_count(), error_string(ResourceSaver.save(siege.navigation_mesh))])
	var region := act.get_node("NavigationRegion3D") as NavigationRegion3D
	var before := region.navigation_mesh.get_polygon_count()
	region.bake_navigation_mesh(false)
	var error := ResourceSaver.save(region.navigation_mesh)
	print("Навмеш: было %d многоугольников, стало %d, сохранение: %s" % [before, region.navigation_mesh.get_polygon_count(), error_string(error)])
	# Карта навигации обновляется в фоне
	await create_timer(1.0).timeout
	var map := region.get_navigation_map()
	var broken := 0
	for goal: NodePath in GOALS:
		var target := (act.get_node(goal) as Node3D).global_position
		var path := NavigationServer3D.map_get_path(map, (act.get_node(START) as Marker3D).global_position, target, true)
		var length := 0.0
		for i: int in path.size() - 1:
			length += path[i].distance_to(path[i + 1])
		var miss := INF if path.is_empty() else path[-1].distance_to(target)
		var is_whole := miss <= GOAL_TOLERANCE and _climbs(path, act.get_node(GOALS[goal]) as Node3D)
		broken += int(not is_whole)
		print("%s  путь к %s через %s: %.0f м, не дошёл %.2f м" % ["ОК    " if is_whole else "РАЗРЫВ", goal, GOALS[goal].get_name(2), length, miss])
	quit(0 if error == OK and broken == 0 else 1)


## Проходит ли путь через шахту этой башни на половине высоты.
func _climbs(path: PackedVector3Array, tower: Node3D) -> bool:
	for point: Vector3 in path:
		var offset := point - tower.global_position
		if Vector2(offset.x, offset.z).length() < TOWER_RADIUS and offset.y > 3.0 and offset.y < 9.0:
			return true
	return false
