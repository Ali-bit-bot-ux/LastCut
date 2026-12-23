class_name CharacterModelSetup
extends RefCounted

const VICTOR_MODEL_PATH: String = "res://assets/models/characters/Victor.fbx"
const DAN_MODEL_PATH: String = "res://assets/models/characters/Dan.fbx"
const GUARD_MODEL_PATH: String = "res://assets/models/characters/Security.fbx"

const MODEL_NODE_NAME: String = "CharacterModel"

const VICTOR_HEIGHT: float = 1.78
const DAN_HEIGHT: float = 1.80
const GUARD_HEIGHT: float = 1.78

const VICTOR_CLOTHING_MESHES: Array[String] = [
	"Ch33_Suit",
	"Ch33_Pants",
	"Ch33_Shirt",
	"Ch33_Tie",
	"Ch33_Belt",
	"Ch33_Shoes",
]

const DAN_DARK_CLOTHING_MESHES: Array[String] = [
	"Ch08_Pants",
	"Ch08_Sneakers",
]

const SKIN_FACE_KEYWORDS: Array[String] = [
	"body",
	"skin",
	"head",
	"face",
	"eye",
	"hair",
]

## Kept for the whole session: without it every next guard would read the same file from the disk again.
static var _scenes: Dictionary = {}

const GUARD_RIM_STRENGTH: float = 0.3
const GUARD_RIM_TINT: float = 0.4
const GUARD_UNIFORM_ROUGHNESS: float = 0.60
const GUARD_SKIN_ROUGHNESS: float = 0.65


static func clear_cache() -> void:
	_scenes.clear()


static func install_model(
	visual_root: Node3D,
	model_path: String,
	target_height: float,
	character_kind: StringName,
	outfit_variant: int = 0
) -> Node3D:
	if visual_root == null:
		return null

	var existing_children: Array[Node] = visual_root.get_children()
	for child: Node in existing_children:
		visual_root.remove_child(child)
		child.queue_free()

	var scene_res: PackedScene = _scenes.get(model_path) as PackedScene
	if scene_res == null:
		scene_res = load(model_path) as PackedScene
		if scene_res == null:
			push_warning("CharacterModelSetup: failed to load '%s'." % model_path)
			return null
		_scenes[model_path] = scene_res

	var model_root: Node3D = scene_res.instantiate() as Node3D
	if model_root == null:
		return null

	model_root.name = MODEL_NODE_NAME
	var local_bounds: AABB = _compute_combined_aabb(model_root)
	var scale_factor: float = 1.0
	if local_bounds.size.y > 0.01:
		scale_factor = target_height / local_bounds.size.y
	model_root.scale = Vector3.ONE * scale_factor
	model_root.position = Vector3(0.0, -local_bounds.position.y * scale_factor, 0.0)
	# Mixamo characters face +Z; rotate 180 deg around Y to face -Z forward.
	model_root.rotation = Vector3(0.0, PI, 0.0)

	visual_root.add_child(model_root)
	apply_noir_materials(model_root, character_kind, outfit_variant)
	return model_root


static func apply_noir_materials(model_root: Node3D, character_kind: StringName, outfit_variant: int = 0) -> void:
	if model_root == null or not is_instance_valid(model_root):
		return

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)

	var has_separate_clothing: bool = false
	if character_kind == &"guard":
		for mi_check: MeshInstance3D in meshes:
			if mi_check.mesh == null:
				continue
			var check_mesh_name: String = mi_check.name
			for surf_i: int in range(mi_check.mesh.get_surface_count()):
				var check_mat: Material = mi_check.mesh.surface_get_material(surf_i)
				var check_mat_name: String = check_mat.resource_name if check_mat != null else ""
				if not _is_skin_or_face_surface(check_mesh_name, check_mat_name):
					has_separate_clothing = true
					break
			if has_separate_clothing:
				break

	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var m_name: String = mi.name
		for surf_idx: int in range(mi.mesh.get_surface_count()):
			var base_mat: Material = mi.mesh.surface_get_material(surf_idx)
			var override_mat: StandardMaterial3D = _build_graded_material(
				base_mat,
				m_name,
				character_kind,
				outfit_variant,
				has_separate_clothing
			)
			if override_mat != null:
				mi.set_surface_override_material(surf_idx, override_mat)


static func get_model_bounds_in_root(visual_root: Node3D) -> AABB:
	if visual_root == null or not is_instance_valid(visual_root):
		return AABB()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual_root, meshes)
	var combined: AABB = AABB()
	var has_any: bool = false
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var rel: Transform3D = _get_relative_transform(visual_root, mi)
		var box: AABB = rel * mi.mesh.get_aabb()
		if not has_any:
			combined = box
			has_any = true
		else:
			combined = combined.merge(box)
	return combined


static func _is_skin_or_face_surface(mesh_name: String, mat_name: String) -> bool:
	var lower_mesh: String = mesh_name.to_lower()
	var lower_mat: String = mat_name.to_lower()
	for kw: String in SKIN_FACE_KEYWORDS:
		if lower_mesh.contains(kw) or lower_mat.contains(kw):
			return true
	return false


static func _build_graded_material(
	base_mat: Material,
	mesh_name: String,
	character_kind: StringName,
	outfit_variant: int,
	has_separate_clothing: bool = false
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = null
	if base_mat is StandardMaterial3D:
		mat = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	elif base_mat is ORMMaterial3D:
		var orm: ORMMaterial3D = base_mat as ORMMaterial3D
		mat = StandardMaterial3D.new()
		mat.albedo_texture = orm.albedo_texture
		mat.normal_texture = orm.normal_texture
	else:
		mat = StandardMaterial3D.new()

	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED

	match character_kind:
		&"victor":
			if VICTOR_CLOTHING_MESHES.has(mesh_name):
				mat.albedo_color = Color(0.56, 0.56, 0.60, 1.0)
				mat.roughness = 0.82
				mat.metallic = 0.05
			elif mesh_name == "Ch33_Body":
				mat.albedo_color = Color(0.92, 0.90, 0.88, 1.0)
				mat.roughness = 0.72
			else:
				mat.albedo_color = Color(0.75, 0.75, 0.75, 1.0)
				mat.roughness = 0.85
		&"dan":
			if mesh_name == "Ch08_Hoodie":
				# Darken bright Mixamo hoodie to muted dark olive-slate so it won't glow in night warehouse.
				mat.albedo_color = Color(0.32, 0.34, 0.29, 1.0)
				mat.roughness = 0.84
				mat.metallic = 0.0
			elif DAN_DARK_CLOTHING_MESHES.has(mesh_name):
				mat.albedo_color = Color(0.46, 0.46, 0.45, 1.0)
				mat.roughness = 0.82
				mat.metallic = 0.0
			elif mesh_name == "Ch08_Body":
				mat.albedo_color = Color(0.92, 0.90, 0.88, 1.0)
				mat.roughness = 0.72
			else:
				mat.albedo_color = Color(0.72, 0.72, 0.72, 1.0)
				mat.roughness = 0.85
		&"guard":
			mat.rim_enabled = true
			mat.rim = GUARD_RIM_STRENGTH
			mat.rim_tint = GUARD_RIM_TINT
			var base_mat_name: String = base_mat.resource_name if base_mat != null else ""
			if has_separate_clothing and _is_skin_or_face_surface(mesh_name, base_mat_name):
				mat.albedo_color = Color.WHITE
				mat.roughness = GUARD_SKIN_ROUGHNESS
				mat.metallic = 0.0
			else:
				var clamped_variant: int = posmod(outfit_variant, 3)
				match clamped_variant:
					1:
						# Port blue
						mat.albedo_color = Color(0.60, 0.75, 1.0, 1.0)
					2:
						# Olive / khaki
						mat.albedo_color = Color(0.78, 0.85, 0.68, 1.0)
					_:
						# Graphite
						mat.albedo_color = Color(0.85, 0.85, 0.90, 1.0)
				mat.roughness = GUARD_UNIFORM_ROUGHNESS
				mat.metallic = 0.08
		&"broker":
			# Always staged against the light: a tailored silhouette, never a readable face.
			mat.albedo_color = Color(0.13, 0.13, 0.15, 1.0) if VICTOR_CLOTHING_MESHES.has(mesh_name) else Color(0.34, 0.31, 0.29, 1.0)
			mat.roughness = 0.7
			mat.metallic = 0.0
			mat.rim_enabled = true
			mat.rim = 0.55
			mat.rim_tint = 0.2
		_:
			mat.albedo_color = Color(0.6, 0.6, 0.6, 1.0)
			mat.roughness = 0.82

	return mat


static func _compute_combined_aabb(root_node: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	var combined: AABB = AABB()
	var has_any: bool = false
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var rel: Transform3D = _get_relative_transform(root_node, mi)
		var box: AABB = rel * mi.mesh.get_aabb()
		if not has_any:
			combined = box
			has_any = true
		else:
			combined = combined.merge(box)
	return combined


static func build_hand_pistol(has_suppressor: bool) -> Node3D:
	var pistol: Node3D = Node3D.new()
	pistol.name = "HandPistol"

	var dark_metal: StandardMaterial3D = StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.11, 0.12, 0.14, 1.0)
	dark_metal.metallic = 0.72
	dark_metal.roughness = 0.34

	var grip_mat: StandardMaterial3D = StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.07, 0.07, 0.08, 1.0)
	grip_mat.roughness = 0.85

	var frame_mat: StandardMaterial3D = StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.17, 0.19, 0.21, 1.0) if has_suppressor else Color(0.22, 0.20, 0.19, 1.0)
	frame_mat.metallic = 0.58
	frame_mat.roughness = 0.42

	var frame_size: Vector3 = Vector3(0.036, 0.038, 0.165) if has_suppressor else Vector3(0.044, 0.046, 0.18)
	_add_pistol_box(pistol, "FrameMesh", frame_size, Vector3(0.0, 0.0, -0.035), frame_mat)

	var grip_size: Vector3 = Vector3(0.032, 0.095, 0.046) if has_suppressor else Vector3(0.038, 0.105, 0.054)
	var grip: MeshInstance3D = _add_pistol_box(pistol, "GripMesh", grip_size, Vector3(0.0, -0.055, 0.03), grip_mat)
	grip.rotation.x = deg_to_rad(14.0)

	var slide_size: Vector3 = Vector3(0.038, 0.032, 0.16) if has_suppressor else Vector3(0.046, 0.038, 0.175)
	_add_pistol_box(pistol, "SlideMesh", slide_size, Vector3(0.0, 0.028, -0.035), dark_metal)

	var sight_mat: StandardMaterial3D = StandardMaterial3D.new()
	sight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sight_mat.albedo_color = Color(0.75, 0.88, 0.92, 0.9) if has_suppressor else Color(1.0, 0.72, 0.35, 0.9)
	_add_pistol_box(pistol, "FrontSightMesh", Vector3(0.007, 0.009, 0.011), Vector3(0.0, 0.048, -0.105), sight_mat)

	if has_suppressor:
		var sup_mesh: CylinderMesh = CylinderMesh.new()
		sup_mesh.top_radius = 0.017
		sup_mesh.bottom_radius = 0.017
		sup_mesh.height = 0.16
		var sup: MeshInstance3D = MeshInstance3D.new()
		sup.name = "SuppressorMesh"
		sup.mesh = sup_mesh
		sup.material_override = dark_metal
		sup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sup.position = Vector3(0.0, 0.026, -0.19)
		sup.rotation.x = PI * 0.5
		pistol.add_child(sup)
	else:
		_add_pistol_box(pistol, "BarrelShroudMesh", Vector3(0.042, 0.034, 0.075), Vector3(0.0, 0.020, -0.145), dark_metal)

	return pistol


static func _add_pistol_box(parent: Node3D, node_name: String, box_size: Vector3, local_pos: Vector3, mat: Material) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = local_pos
	parent.add_child(mi)
	return mi


static func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is BoneAttachment3D:
		return
	if node is MeshInstance3D and not node.name.begins_with("ColdCalcColorProxy"):
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)


static func _get_relative_transform(ancestor: Node3D, descendant: Node3D) -> Transform3D:
	var xform: Transform3D = Transform3D.IDENTITY
	var cur: Node = descendant
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform

