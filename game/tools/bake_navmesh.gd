extends SceneTree
## Перезапекает навмеш нефа после изменения геометрии Акта II. Запуск из корня репозитория:
## godot --headless --path game -s res://tools/bake_navmesh.gd
## Настройки запекания хранятся в самом ресурсе и видны в редакторе на узле NavigationRegion3D.

const ACT: String = "res://scenes/acts/Act2_Nave_Emporia.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var act: Node = (load(ACT) as PackedScene).instantiate()
	# Скрипт акта поднял бы всю игру: для запекания нужна только геометрия
	act.set_script(null)
	root.add_child(act)
	await physics_frame
	var region := act.get_node("NavigationRegion3D") as NavigationRegion3D
	var before := region.navigation_mesh.get_polygon_count()
	region.bake_navigation_mesh(false)
	var error := ResourceSaver.save(region.navigation_mesh)
	print("Навмеш: было %d многоугольников, стало %d, сохранение: %s" % [before, region.navigation_mesh.get_polygon_count(), error_string(error)])
	quit(0 if error == OK else 1)
