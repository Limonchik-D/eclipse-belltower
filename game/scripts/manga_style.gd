class_name MangaStyle
extends RefCounted

const MAT_STONE_PATH := "res://assets/shaders/mat_stone.tres"
const MAT_CARVED_PATH := "res://assets/shaders/mat_carved_stone.tres"
const MAT_IRON_PATH := "res://assets/shaders/mat_iron.tres"
const MAT_EMISSIVE_PATH := "res://assets/shaders/mat_emissive_white.tres"
const MAT_COBWEB_PATH := "res://assets/shaders/mat_cobweb.tres"
const MAT_BONE_PATH := "res://assets/shaders/mat_bone.tres"


static func apply_material_recursive(root: Node, mat: Material, exclude_names: PackedStringArray = PackedStringArray()) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		if not exclude_names.has(root.name):
			var mi := root as MeshInstance3D
			mi.material_override = mat
	for child in root.get_children():
		apply_material_recursive(child, mat, exclude_names)


static func apply_smart_manga_materials(root: Node) -> void:
	var mat_stone: Material = load(MAT_STONE_PATH)
	var mat_carved: Material = load(MAT_CARVED_PATH)
	var mat_iron: Material = load(MAT_IRON_PATH)
	var mat_emissive: Material = load(MAT_EMISSIVE_PATH)
	var mat_cobweb: Material = load(MAT_COBWEB_PATH)
	var mat_bone: Material = load(MAT_BONE_PATH)
	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_walk_smart(root, mat_stone, mat_carved, mat_iron, mat_emissive, mat_cobweb, mat_bone, mat_void)


static func _walk_smart(
	node: Node,
	mat_stone: Material,
	mat_carved: Material,
	mat_iron: Material,
	mat_emissive: Material,
	mat_cobweb: Material,
	mat_bone: Material,
	mat_void: Material
) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override == null:
			var lname := mi.name.to_lower()
			if lname.contains("void"):
				mi.material_override = mat_void
			elif lname.contains("cobweb"):
				mi.material_override = mat_cobweb
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif lname.contains("skeleton") or lname.contains("bone") or lname.contains("skull"):
				mi.material_override = mat_bone
			elif lname.contains("core") or lname.contains("windowpane") or lname.contains("lightning"):
				mi.material_override = mat_emissive
			elif lname.contains("iron") or lname.contains("chain") or lname.contains("gate") or lname.contains("portcullis") or lname.contains("lever") or lname.contains("winchmech") or lname.contains("shutter") or lname.contains("lantern") or lname.contains("bell") or lname.contains("grate") or lname.contains("arm"):
				mi.material_override = mat_iron
			elif lname.contains("column") or lname.contains("tomb") or lname.contains("wax") or lname.contains("debris") or lname.contains("pedestal") or lname.contains("arch") or lname.contains("rib"):
				mi.material_override = mat_carved
			else:
				mi.material_override = mat_stone
	for child in node.get_children():
		_walk_smart(child, mat_stone, mat_carved, mat_iron, mat_emissive, mat_cobweb, mat_bone, mat_void)
