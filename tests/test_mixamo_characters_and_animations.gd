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
	var gm0: StandardMaterial3D = (g0.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	var gm1: StandardMaterial3D = (g1.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	var gm2: StandardMaterial3D = (g2.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(gm0)
	assert_not_null(gm1)
	assert_not_null(gm2)
	assert_ne(gm0.albedo_color, gm1.albedo_color)
	assert_ne(gm1.albedo_color, gm2.albedo_color)
	assert_ne(gm0.albedo_color, gm2.albedo_color)
	assert_gt(gm1.albedo_color.b, gm1.albedo_color.r, "Variant 1 (port navy) must lean blue.")
	assert_gt(gm2.albedo_color.g, gm2.albedo_color.b, "Variant 2 (dark olive) must lean olive.")

	# Chapter 1 assigns distinct outfit variants to its 3 guards
	var chapter: Chapter1Pier4 = (load(CHAPTER_1_SCENE_PATH) as PackedScene).instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	var guards: Array[GuardAI] = chapter.get_guards()
	assert_eq(guards.size(), 3)
	var variants: Array[int] = [guards[0].outfit_variant, guards[1].outfit_variant, guards[2].outfit_variant]
	assert_true(variants.has(0) and variants.has(1) and variants.has(2), "Chapter 1 guards must use outfit variants 0, 1 and 2.")

