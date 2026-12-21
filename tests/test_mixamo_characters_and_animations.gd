extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
	_world_env = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	_world_env.environment = env
	_fixture_root.add_child(_world_env)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_world_env = null


func _spawn_player(profile_path: String, active: bool) -> PlayerCharacter:
	var p: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	_fixture_root.add_child(p)
	p.apply_profile(load(profile_path) as CharacterProfile, _world_env)
	p.set_active(active)
	return p


func _spawn_guard(variant: int = 0) -> GuardAI:
	var g: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	g.outfit_variant = variant
	g.patrol_speed = 0.0
	g.combat_enabled = false
	_fixture_root.add_child(g)
	return g


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(c)
		if found != null:
			return found
	return null


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.name != "ColdCalcColorProxy":
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out)


func test_character_models_replace_capsules_aligned_and_oriented_minus_z() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, false)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	var guard: GuardAI = _spawn_guard(0)
	await wait_process_frames(2)

	for pair: Array[Variant] in [
		["Victor", victor.get_visual_root()],
		["Dan", dan.get_visual_root()],
		["Guard", guard.get_visual_root()],
	]:
		var label: String = str(pair[0])
		var vr: Node3D = pair[1] as Node3D
		assert_not_null(vr)
		assert_eq(vr.get_node_or_null("BodyMesh"), null, "%s must not contain old capsule BodyMesh." % label)
		assert_eq(vr.get_node_or_null("VisorMesh"), null, "%s must not contain old VisorMesh." % label)
		assert_eq(vr.get_node_or_null("FacingArrowMesh"), null, "%s must not contain old FacingArrowMesh." % label)

		var model: Node3D = vr.get_node_or_null("CharacterModel") as Node3D
		assert_not_null(model, "%s must mount CharacterModel inside VisualRoot." % label)
		assert_not_null(_find_skeleton(model), "%s model must contain Skeleton3D." % label)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(model, meshes)
		assert_gt(float(meshes.size()), 0.0, "%s model must contain skinned MeshInstance3D." % label)

		var bounds: AABB = CharacterModelSetup.get_model_bounds_in_root(vr)
		assert_true(bounds.size.y >= 1.65 and bounds.size.y <= 1.90, "%s height must be ~1.75-1.80m, got %.3f." % [label, bounds.size.y])
		assert_approx(bounds.position.y, 0.0, 0.08, "%s feet must rest on Y = 0." % label)
		assert_approx(wrapf(model.rotation.y - PI, -PI, PI), 0.0, 0.05, "%s model must rotate 180 deg to face -Z." % label)


func test_fps_body_visibility_hidden_when_active_and_shown_for_partner_or_cutscene() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, true)
	assert_false(victor.is_visual_body_visible(), "Active FPS operative body must be hidden.")

	victor.set_force_show_body(true)
	assert_true(victor.is_visual_body_visible(), "Cutscene mode must show active operative body.")
	victor.set_force_show_body(false)
	assert_false(victor.is_visual_body_visible())

	victor.set_active(false)
	assert_true(victor.is_visual_body_visible(), "Inactive partner body must be visible.")


func test_noir_material_grading_and_guard_outfit_variants() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, false)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	var g0: GuardAI = _spawn_guard(0)
	var g1: GuardAI = _spawn_guard(1)
	var g2: GuardAI = _spawn_guard(2)
	await wait_process_frames(2)

	# Victor suit darkened & matte
	var v_suit: MeshInstance3D = victor.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch33_Suit") as MeshInstance3D
	assert_not_null(v_suit, "Victor must contain Ch33_Suit mesh.")
	var v_mat: StandardMaterial3D = v_suit.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(v_mat, "Victor suit must use an independent surface_override_material.")
	assert_true(v_mat.roughness >= 0.75, "Victor suit must be matte (roughness >= 0.75).")
	assert_lt(v_mat.albedo_color.get_luminance(), 0.85, "Victor suit must be darkened for noir lighting.")

	# Dan hoodie darkened so it doesn't glow white
	var d_hoodie: MeshInstance3D = dan.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch08_Hoodie") as MeshInstance3D
	assert_not_null(d_hoodie, "Dan must contain Ch08_Hoodie mesh.")
	var d_mat: StandardMaterial3D = d_hoodie.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(d_mat, "Dan hoodie must use an independent surface_override_material.")
	assert_true(d_mat.roughness >= 0.75, "Dan hoodie must be matte (roughness >= 0.75).")
	assert_true(d_mat.albedo_color.get_luminance() <= 0.55, "Dan hoodie must be darkened (lum <= 0.55), got %.3f." % d_mat.albedo_color.get_luminance())

	# Guards outfit_variant 0/1/2 distinct independent materials
	var g0_mesh: MeshInstance3D = g0.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D
	var g1_mesh: MeshInstance3D = g1.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D
	var g2_mesh: MeshInstance3D = g2.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D
	assert_not_null(g0_mesh)
	assert_not_null(g1_mesh)
	assert_not_null(g2_mesh)
	var gm0: StandardMaterial3D = g0_mesh.get_surface_override_material(0) as StandardMaterial3D
	var gm1: StandardMaterial3D = g1_mesh.get_surface_override_material(0) as StandardMaterial3D
	var gm2: StandardMaterial3D = g2_mesh.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(gm0)
	assert_not_null(gm1)
	assert_not_null(gm2)
	assert_eq(gm0.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)
	assert_approx(gm0.albedo_color.a, 1.0, 0.001)
	assert_ne(gm0.albedo_color, gm1.albedo_color)
	assert_ne(gm1.albedo_color, gm2.albedo_color)
	assert_ne(gm0.albedo_color, gm2.albedo_color)
	assert_true(gm0.albedo_color.is_equal_approx(Color(0.85, 0.85, 0.90, 1.0)), "Variant 0 (graphite) expected (0.85, 0.85, 0.90), got %s." % str(gm0.albedo_color))
	assert_true(gm1.albedo_color.is_equal_approx(Color(0.60, 0.75, 1.0, 1.0)), "Variant 1 (port blue) expected (0.60, 0.75, 1.0), got %s." % str(gm1.albedo_color))
	assert_true(gm2.albedo_color.is_equal_approx(Color(0.78, 0.85, 0.68, 1.0)), "Variant 2 (olive/khaki) expected (0.78, 0.85, 0.68), got %s." % str(gm2.albedo_color))
	assert_gt(gm1.albedo_color.b, gm1.albedo_color.r, "Variant 1 (port blue) must lean blue.")
	assert_gt(gm2.albedo_color.g, gm2.albedo_color.b, "Variant 2 (dark olive) must lean olive.")
	for gm: StandardMaterial3D in [gm0, gm1, gm2]:
		assert_true(gm.roughness >= 0.55 and gm.roughness <= 0.65, "Guard uniform roughness must be in [0.55, 0.65], got %.3f." % gm.roughness)
		assert_true(gm.rim_enabled, "Guard materials must enable rim lighting.")
		assert_approx(gm.rim, 0.3, 0.01, "Guard rim strength must be ~0.3.")
		assert_approx(gm.rim_tint, 0.4, 0.01, "Guard rim tint must be ~0.4.")

	# Chapter 1 assigns distinct outfit variants to its 3 guards
	var chapter: Chapter1Pier4 = (load(CHAPTER_1_SCENE_PATH) as PackedScene).instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	var guards: Array[GuardAI] = chapter.get_guards()
	assert_eq(guards.size(), 3)
	var variants: Array[int] = [guards[0].outfit_variant, guards[1].outfit_variant, guards[2].outfit_variant]
	assert_true(variants.has(0) and variants.has(1) and variants.has(2), "Chapter 1 guards must use outfit variants 0, 1 and 2.")


func test_guard_multi_mesh_preserves_skin_and_face_white_with_rim() -> void:
	var root: Node3D = Node3D.new()
	_fixture_root.add_child(root)

	var skin_specs: Array[Array] = [
		["Head_Mesh", "head_mat"],
		["Skin_Hands", "hands_mat"],
		["Character_Face", "face_mat"],
		["Body_Base", "skin_mat"],
		["Eye_L", "eye_mat"],
		["Hair_Cap", "hair_mat"],
	]
	var cloth_specs: Array[Array] = [
		["Uniform_Jacket", "jacket_mat"],
		["Tactical_Pants", "pants_mat"],
	]

	var skin_meshes: Array[MeshInstance3D] = []
	for spec: Array in skin_specs:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = str(spec[0])
		var box: BoxMesh = BoxMesh.new()
		var base_mat: StandardMaterial3D = StandardMaterial3D.new()
		base_mat.resource_name = str(spec[1])
		box.material = base_mat
		mi.mesh = box
		root.add_child(mi)
		skin_meshes.append(mi)

	var cloth_meshes: Array[MeshInstance3D] = []
	for spec: Array in cloth_specs:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = str(spec[0])
		var box: BoxMesh = BoxMesh.new()
		var base_mat: StandardMaterial3D = StandardMaterial3D.new()
		base_mat.resource_name = str(spec[1])
		box.material = base_mat
		mi.mesh = box
		root.add_child(mi)
		cloth_meshes.append(mi)

	CharacterModelSetup.apply_noir_materials(root, &"guard", 1)

	for sm: MeshInstance3D in skin_meshes:
		var mat: StandardMaterial3D = sm.get_surface_override_material(0) as StandardMaterial3D
		assert_not_null(mat, "Skin/face mesh '%s' must have material override." % sm.name)
		assert_true(mat.albedo_color.is_equal_approx(Color.WHITE), "Skin/face mesh '%s' must stay Color.WHITE, got %s." % [sm.name, str(mat.albedo_color)])
		assert_true(mat.rim_enabled, "Skin/face mesh '%s' must enable rim lighting." % sm.name)
		assert_approx(mat.rim, 0.3, 0.01)
		assert_approx(mat.rim_tint, 0.4, 0.01)

	var expected_blue: Color = Color(0.60, 0.75, 1.0, 1.0)
	for cm: MeshInstance3D in cloth_meshes:
		var mat: StandardMaterial3D = cm.get_surface_override_material(0) as StandardMaterial3D
		assert_not_null(mat, "Clothing mesh '%s' must have material override." % cm.name)
		assert_true(mat.albedo_color.is_equal_approx(expected_blue), "Clothing mesh '%s' must get Variant 1 tint, got %s." % [cm.name, str(mat.albedo_color)])
		assert_true(mat.roughness >= 0.55 and mat.roughness <= 0.65, "Clothing mesh '%s' roughness must be in [0.55, 0.65], got %.3f." % [cm.name, mat.roughness])
		assert_true(mat.rim_enabled, "Clothing mesh '%s' must enable rim lighting." % cm.name)
		assert_approx(mat.rim, 0.3, 0.01)
		assert_approx(mat.rim_tint, 0.4, 0.01)


func test_character_animator_loads_all_six_animations_with_correct_loops_and_bone_tracks() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, false)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	var guard: GuardAI = _spawn_guard(0)
	await wait_process_frames(2)

	var expected_all: Array[StringName] = [
		CharacterAnimator.ANIM_IDLE,
		CharacterAnimator.ANIM_WALK,
		CharacterAnimator.ANIM_CROUCH_WALK,
		CharacterAnimator.ANIM_TALK,
		CharacterAnimator.ANIM_PISTOL,
		CharacterAnimator.ANIM_DIE,
	]

	for pair: Array[Variant] in [
		["Victor", victor.get_character_animator()],
		["Dan", dan.get_character_animator()],
		["Guard", guard.get_character_animator()],
	]:
		var label: String = str(pair[0])
		var animator: CharacterAnimator = pair[1] as CharacterAnimator
		assert_not_null(animator, "%s must have CharacterAnimator." % label)
		assert_approx(animator.blend_time, 0.18, 0.001, "%s blend_time must be 0.18s." % label)
		var skel: Skeleton3D = animator.get_skeleton()
		assert_not_null(skel, "%s animator must bind Skeleton3D." % label)
		for anim_name: StringName in expected_all:
			assert_true(animator.has_animation(anim_name), "%s missing animation '%s'." % [label, String(anim_name)])
			var anim: Animation = animator.get_animation(anim_name)
			assert_not_null(anim)
			var expected_loop: Animation.LoopMode = Animation.LOOP_NONE if anim_name == CharacterAnimator.ANIM_DIE else Animation.LOOP_LINEAR
			assert_eq(anim.loop_mode, expected_loop, "%s anim '%s' wrong loop_mode." % [label, String(anim_name)])
			assert_gt(float(anim.get_track_count()), 0.0, "%s anim '%s' must have retargeted tracks." % [label, String(anim_name)])
			for t: int in range(anim.get_track_count()):
				var tp: NodePath = anim.track_get_path(t)
				var bone_name: String = str(tp.get_subname(0))
				assert_true(skel.find_bone(bone_name) != -1, "%s anim '%s' has broken bone track '%s'." % [label, String(anim_name), bone_name])
				if (anim_name == CharacterAnimator.ANIM_WALK or anim_name == CharacterAnimator.ANIM_CROUCH_WALK) and bone_name.ends_with("Hips") and anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
					var kcount: int = anim.track_get_key_count(t)
					var p0: Vector3 = anim.track_get_key_value(t, 0) as Vector3
					var pn: Vector3 = anim.track_get_key_value(t, maxi(kcount - 1, 0)) as Vector3
					assert_lt(Vector2(pn.x - p0.x, pn.z - p0.z).length(), 0.001, "%s anim '%s' Hips XZ drift must be locked." % [label, String(anim_name)])


func test_guard_ai_switches_animations_by_fsm_state() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(30.0, 1.0, 30.0)
	floor_shape.shape = floor_box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_fixture_root.add_child(floor_body)
	var nav_region: NavigationRegion3D = NavigationRegion3D.new()
	_fixture_root.add_child(nav_region)
	NavMeshBuilder.bake_region_from_colliders(nav_region, floor_body)

	var guard: GuardAI = _spawn_guard(0)
	var animator: CharacterAnimator = guard.get_character_animator()
	assert_not_null(animator)
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_IDLE)

	guard.patrol_speed = 2.4
	guard.patrol_wait_time = 0.0
	guard.set_patrol_points([Vector3(10.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0)])
	await wait_physics_frames(12)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_WALK, "Patrolling moving guard must play walk.")

	var dummy: Node3D = Node3D.new()
	dummy.position = Vector3(2.0, 0.0, 0.0)
	_fixture_root.add_child(dummy)
	guard.apply_distraction(dummy, 5.0)
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_TALK, "DISTRACTED guard must play talk.")

	guard.hear_noise(dummy.global_position, null)
	guard.chase_speed = 0.0
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_PISTOL, "Stationary ALERT guard must play pistol.")

	guard.neutralize_silently(null)
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_DIE, "NEUTRALIZED guard must play die.")
	assert_approx(guard.get_visual_root().rotation.x, 0.0, 0.05, "Guard with die animation must not tip VisualRoot 85 deg.")


func test_player_character_switches_animations_for_partner_states() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, true)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	var guard: GuardAI = _spawn_guard(1)
	guard.position = Vector3(0.0, 0.0, -4.0)
	var animator: CharacterAnimator = dan.get_character_animator()
	assert_not_null(animator)
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_IDLE)

	# Walk and crouch_walk
	dan.velocity = Vector3(0.0, 0.0, -2.5)
	dan._update_character_animation()
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_WALK)
	dan.set_crouching(true, true)
	dan._update_character_animation()
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_CROUCH_WALK)
	dan.set_crouching(false, true)
	dan.velocity = Vector3.ZERO

	# Bluff -> talk
	guard.apply_distraction(dan, 5.0)
	dan._update_character_animation()
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_TALK)

	# Combat assist -> pistol
	guard.hear_noise(dan.global_position, victor)
	await wait_physics_frames(4)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_PISTOL)

	# Downed -> die (no fallback 75 deg tip-over), then neutralize threat & revive -> idle
	dan.take_damage(500.0, null)
	await wait_physics_frames(2)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_DIE)
	assert_approx(dan.get_visual_root().rotation.z, 0.0, 0.05, "Operative with die animation must not tip VisualRoot 75 deg.")
	guard.neutralize_silently(null)
	dan.revive()
	await wait_physics_frames(1)
	assert_eq(animator.get_current_state(), CharacterAnimator.ANIM_IDLE, "Revived operative must reset cleanly to idle.")


func test_cold_calculation_highlights_all_skinned_meshes_with_skeleton_bound_proxies_and_clears() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, true)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	dan.position = Vector3(4.0, 0.0, 0.0)
	var guard: GuardAI = _spawn_guard(0)
	guard.position = Vector3(0.0, 0.0, -4.0)
	await wait_process_frames(2)

	var dan_meshes: Array[MeshInstance3D] = []
	_collect_meshes(dan.get_visual_root(), dan_meshes)
	var guard_meshes: Array[MeshInstance3D] = []
	_collect_meshes(guard.get_visual_root(), guard_meshes)
	assert_gt(float(dan_meshes.size()), 1.0)
	assert_gt(float(guard_meshes.size()), 0.0)

	var ability: ColdCalculationAbility = victor.get_ability() as ColdCalculationAbility
	ability.transition_duration = 0.08
	ability.trigger()
	await wait_process_frames(2)

	for dm: MeshInstance3D in dan_meshes:
		assert_not_null(dm.material_overlay, "Dan mesh '%s' must receive ally overlay." % dm.name)
	for gm: MeshInstance3D in guard_meshes:
		assert_not_null(gm.material_overlay, "Guard mesh '%s' must receive guard overlay." % gm.name)

	var dan_proxies: Array[MeshInstance3D] = []
	var guard_proxies: Array[MeshInstance3D] = []
	_collect_proxies(dan.get_visual_root(), dan_proxies)
	_collect_proxies(guard.get_visual_root(), guard_proxies)
	assert_eq(dan_proxies.size(), dan_meshes.size(), "Every Dan mesh must spawn one ColdCalcColorProxy.")
	assert_eq(guard_proxies.size(), guard_meshes.size(), "Every Guard mesh must spawn one ColdCalcColorProxy.")
	for p: MeshInstance3D in dan_proxies:
		if p.skin != null:
			assert_true(p.get_node_or_null(p.skeleton) is Skeleton3D, "Dan skinned proxy must bind Skeleton3D.")
	for p: MeshInstance3D in guard_proxies:
		if p.skin != null:
			assert_true(p.get_node_or_null(p.skeleton) is Skeleton3D, "Guard skinned proxy must bind Skeleton3D.")

	ability.deactivate(true)
	await wait_process_frames(2)
	assert_eq(ability.get_active_proxy_count(), 0, "All skinned ColdCalc proxies must free on deactivate.")
	for dm: MeshInstance3D in dan_meshes:
		assert_eq(dm.material_overlay, null)
	for gm: MeshInstance3D in guard_meshes:
		assert_eq(gm.material_overlay, null)


func _collect_proxies(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.name.begins_with("ColdCalcColorProxy"):
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_proxies(c, out)

