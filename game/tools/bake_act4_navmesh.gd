extends SceneTree
## Перезапекает навмеш башни Акта IV после изменения геометрии: две карты, с поднятым трапом и с лежащим. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/bake_act4_navmesh.gd
## Настройки запекания хранятся в самих ресурсах. Крыши в навмеше нет: Звонарь туда не ходит.

const ACT: String = "res://scenes/acts/Act4_Belltower_Roof.tscn"
const RAISED: String = "res://scenes/acts/act4_belltower_navmesh_raised.tres"
const LOWERED: String = "res://scenes/acts/act4_belltower_navmesh.tres"
const START: NodePath = ^"SpawnPoints/BellringerPorch"
const GOAL_TOLERANCE: float = 0.35


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act: Node = (load(ACT) as PackedScene).instantiate()
	# Скрипт акта поднял бы всю игру: для запекания нужна только геометрия
	act.set_script(null)
	act.get_node("Atmosphere").free()
	root.add_child(act)
	act.get_node("Tower/TowerClockwork/DropBarrier").free()
	var trap := act.get_node("Tower/TowerClockwork/Trap") as Node3D
	var lowered_angle: float = act.get_node("Tower/TowerClockwork").get("lowered_angle_deg")
	var region := act.get_node("NavigationRegion3D") as NavigationRegion3D
	var lower: Array[Node] = act.get_node("PatrolRoute").get_children()
	var upper: Array[Node] = act.get_node("UpperPatrolRoute").get_children()
	upper.append(act.get_node("SpawnPoints/BelfryDuelBellringer"))
	upper.append(act.get_node("SpawnPoints/BelfryDuelPlayer"))
	# С поднятым трапом на ярус 3 пути нет, с лежащим он есть до самой звонницы
	var is_right := await _bake(act, region, RAISED, lower, upper.slice(3))
	trap.rotation.z = -deg_to_rad(lowered_angle)
	is_right = await _bake(act, region, LOWERED, lower + upper, []) and is_right
	quit(0 if is_right else 1)


func _bake(act: Node, region: NavigationRegion3D, path: String, reachable: Array[Node], unreachable: Array[Node]) -> bool:
	await physics_frame
	await physics_frame
	region.navigation_mesh = load(path) as NavigationMesh
	region.bake_navigation_mesh(false)
	var error := ResourceSaver.save(region.navigation_mesh, path)
	print("%s: %d многоугольников, сохранение: %s" % [path.get_file(), region.navigation_mesh.get_polygon_count(), error_string(error)])
	# Карта навигации обновляется в фоне
	await create_timer(1.0).timeout
	var is_right := error == OK
	for goal: Node3D in reachable:
		is_right = _check(act, region, goal, true) and is_right
	for goal: Node3D in unreachable:
		is_right = _check(act, region, goal, false) and is_right
	return is_right


func _check(act: Node, region: NavigationRegion3D, goal: Node3D, is_wanted: bool) -> bool:
	var from := (act.get_node(START) as Node3D).global_position
	var route := NavigationServer3D.map_get_path(region.get_navigation_map(), from, goal.global_position, true)
	var miss := goal.global_position.distance_to(route[-1]) if not route.is_empty() else INF
	var is_right := (miss <= GOAL_TOLERANCE) == is_wanted
	print("%s  %s к %s: не дошёл %.2f м" % ["ОК    " if is_right else "ОШИБКА", "путь" if is_wanted else "нет пути", goal.name, miss])
	return is_right
