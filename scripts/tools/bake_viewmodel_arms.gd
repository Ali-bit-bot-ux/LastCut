extends SceneTree
## Cuts the arms out of the hero models in the aiming pose and saves them as plain meshes, so the first
## person view costs no skeleton. Coordinates are relative to the pistol. Run after changing a hero model,
## the aiming animation or the place of the pistol in the hand:
## godot --headless --path . --script res://scripts/tools/bake_viewmodel_arms.gd

const POSE_TIME: float = 0.25
## The free hand is moved under the grip: in the animation it hangs a little to the left.
const SUPPORT_HAND_SHIFT: Vector3 = Vector3(0.052, 0.006, 0.012)
const ARM_BONES: Array[String] = ["Arm", "ForeArm", "Hand"]
const MIN_ARM_WEIGHT: float = 0.5
const HEROES: Dictionary = {
	&"victor": CharacterModelSetup.VICTOR_MODEL_PATH,
	&"dan": CharacterModelSetup.DAN_MODEL_PATH,
}

var _bones: Array[Transform3D] = []
## -1.0 for a bone of the left arm, 1.0 for the right one, 0.0 for the rest of the body.
var _sides: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for hero: StringName in HEROES:
		await _bake(hero, HEROES[hero] as String)
	quit()


func _bake(hero: StringName, model_path: String) -> void:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var model: Node3D = CharacterModelSetup.install_model(holder, model_path, CharacterModelSetup.VICTOR_HEIGHT, hero)
	var animator: CharacterAnimator = CharacterAnimator.new()
	holder.add_child(animator)
	animator.bind_to_model(model, hero == &"victor")
	animator.play_state(CharacterAnimator.ANIM_PISTOL, 0.0)
	animator.get_animation_player().advance(POSE_TIME)
	animator.set_paused(true)
	await process_frame
	var skeleton: Skeleton3D = animator.get_skeleton()
	var to_pistol: Transform3D = animator.get_hand_weapon().global_transform.affine_inverse() * skeleton.global_transform
	var arms: ArrayMesh = ArrayMesh.new()
	for node: Node in skeleton.find_children("*", "MeshInstance3D", false, false):
		_append_arms(arms, node as MeshInstance3D, skeleton, to_pistol)
	var path: String = CharacterModelSetup.get_arms_path(hero)
	var err: Error = ResourceSaver.save(arms, path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d surfaces, bounds %s, %s" % [path, arms.get_surface_count(), str(arms.get_aabb()), error_string(err)])
	holder.queue_free()


func _append_arms(arms: ArrayMesh, source: MeshInstance3D, skeleton: Skeleton3D, to_pistol: Transform3D) -> void:
	if source.skin == null:
		return
	_read_bones(source.skin, skeleton)
	for surface: int in range(source.mesh.get_surface_count()):
		var arrays: Array = source.mesh.surface_get_arrays(surface)
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var remap: Dictionary = {}
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		for t: int in range(0, indices.size(), 3):
			if _is_arm(arrays, indices[t]) and _is_arm(arrays, indices[t + 1]) and _is_arm(arrays, indices[t + 2]):
				for corner: int in range(3):
					tool.add_index(_get_vertex(tool, arrays, indices[t + corner], remap, to_pistol))
		if remap.is_empty():
			continue
		tool.commit(arms)
		arms.surface_set_name(arms.get_surface_count() - 1, source.name)
		print("  %s: %d vertices" % [source.name, remap.size()])


func _read_bones(skin: Skin, skeleton: Skeleton3D) -> void:
	_bones.clear()
	_sides.clear()
	for bind: int in range(skin.get_bind_count()):
		var bone: int = skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		_bones.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
		var bone_name: String = CharacterAnimator.strip_mixamo_prefix(skeleton.get_bone_name(bone))
		var side: float = 0.0
		for part: String in ARM_BONES:
			if bone_name.begins_with("Left" + part):
				side = -1.0
			elif bone_name.begins_with("Right" + part):
				side = 1.0
		_sides.append(side)


func _get_side_weight(arrays: Array, vertex: int) -> float:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var per_vertex: int = int(float(bones.size()) / float((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	var total: float = 0.0
	for i: int in range(vertex * per_vertex, (vertex + 1) * per_vertex):
		total += _sides[bones[i]] * weights[i]
	return total


func _is_arm(arrays: Array, vertex: int) -> bool:
	return absf(_get_side_weight(arrays, vertex)) >= MIN_ARM_WEIGHT


func _get_vertex(tool: SurfaceTool, arrays: Array, vertex: int, remap: Dictionary, to_pistol: Transform3D) -> int:
	if remap.has(vertex):
		return remap[vertex] as int
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var per_vertex: int = int(float(bones.size()) / float(points.size()))
	var pose: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	for i: int in range(vertex * per_vertex, (vertex + 1) * per_vertex):
		if weights[i] > 0.0:
			var bone: Transform3D = _bones[bones[i]]
			pose.basis.x += bone.basis.x * weights[i]
			pose.basis.y += bone.basis.y * weights[i]
			pose.basis.z += bone.basis.z * weights[i]
			pose.origin += bone.origin * weights[i]
	pose = to_pistol * pose
	var shift: Vector3 = SUPPORT_HAND_SHIFT if _get_side_weight(arrays, vertex) < 0.0 else Vector3.ZERO
	tool.set_normal((pose.basis * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[vertex]).normalized())
	tool.set_uv((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[vertex])
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
	if not tangents.is_empty():
		var tangent: Vector3 = (pose.basis * Vector3(tangents[vertex * 4], tangents[vertex * 4 + 1], tangents[vertex * 4 + 2])).normalized()
		tool.set_tangent(Plane(tangent, tangents[vertex * 4 + 3]))
	tool.add_vertex(pose * points[vertex] + shift)
	remap[vertex] = remap.size()
	return remap[vertex] as int
