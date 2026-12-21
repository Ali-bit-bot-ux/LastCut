extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const CLUE_SCENE_PATH: String = "res://scenes/clue_object.tscn"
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


func test_color_subviewport_layer20_proxies_camera_sync_and_cleanup() -> void:
	var p_scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var victor: PlayerCharacter = p_scene.instantiate() as PlayerCharacter
	victor.position = Vector3(0.0, 0.0, 4.0)
	_fixture_root.add_child(victor)
	victor.apply_profile(load(PROFILE_1_PATH) as CharacterProfile, _world_env)

	var dan: PlayerCharacter = p_scene.instantiate() as PlayerCharacter
	dan.position = Vector3(4.0, 0.0, 4.0)
	_fixture_root.add_child(dan)
	dan.apply_profile(load(PROFILE_2_PATH) as CharacterProfile, _world_env)

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [victor, dan]
	switcher.setup(roster, 0)

	var main_cam: Camera3D = switcher.get_camera()
	assert_not_null(main_cam)
	assert_eq(
		main_cam.cull_mask & ColdCalculationAbility.HIGHLIGHT_LAYER_MASK,
		0,
		"Main SharedCamera must exclude Layer 20 so color proxies render only in overlay SubViewport."
	)

	var guard: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	guard.position = Vector3(0.0, 0.0, -4.0)
	_fixture_root.add_child(guard)

	var clue_keep: Node3D = (load(CLUE_SCENE_PATH) as PackedScene).instantiate() as Node3D
	clue_keep.position = Vector3(-3.0, 0.5, 0.0)
	_fixture_root.add_child(clue_keep)

	var clue_drop: Node3D = (load(CLUE_SCENE_PATH) as PackedScene).instantiate() as Node3D
	clue_drop.position = Vector3(3.0, 0.5, 0.0)
	_fixture_root.add_child(clue_drop)

	var ability: ColdCalculationAbility = victor.get_ability() as ColdCalculationAbility
	assert_not_null(ability)
	ability.transition_duration = 0.08
	ability.trigger()
	await wait_process_frames(2)

	var layer: CanvasLayer = ability.get_overlay_layer()
	var vp: SubViewport = ability.get_overlay_viewport()
	var ov_cam: Camera3D = ability.get_overlay_camera()
	assert_not_null(layer, "ColdCalculationAbility must create overlay CanvasLayer.")
	assert_not_null(vp, "ColdCalculationAbility must create overlay SubViewport.")
	assert_not_null(ov_cam, "ColdCalculationAbility must create overlay Camera3D.")

	assert_eq(layer.layer, 0, "Color overlay CanvasLayer must sit at layer 0 behind GameHUD.")
	assert_true(layer.visible, "Color overlay CanvasLayer must be visible while active.")
	assert_true(vp.transparent_bg, "Overlay SubViewport must have transparent background.")
	assert_false(vp.own_world_3d, "Overlay SubViewport must share main World3D.")
	assert_eq(vp.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	assert_eq(ov_cam.cull_mask, ColdCalculationAbility.HIGHLIGHT_LAYER_MASK)
	assert_not_null(ov_cam.environment)
	assert_false(ov_cam.environment.adjustment_enabled, "Overlay Camera3D Environment must NOT desaturate highlights.")
	assert_gt(float(ability.get_active_proxy_count()), 2.0, "Clues, guard, and teammate must spawn Layer-20 proxy meshes.")

	# Overlay camera tracks main camera transform & fov
	victor.apply_look_delta(Vector2(180.0, -40.0))
	await wait_process_frames(2)
	assert_approx(ov_cam.global_position.distance_to(main_cam.global_position), 0.0, 0.05)
	assert_approx(ov_cam.fov, main_cam.fov, 0.1)

	# Neutralizing a guard while Cold Calculation is active removes its red proxy & overlay immediately
	var proxies_before_ko: int = ability.get_active_proxy_count()
	guard.neutralize_silently(victor)
	await wait_process_frames(2)
	assert_lt(float(ability.get_active_proxy_count()), float(proxies_before_ko), "Neutralized guard proxies must be removed immediately while active.")
	var guard_meshes: Array[MeshInstance3D] = []
	_collect_meshes(guard.get_visual_root(), guard_meshes)
	for gm: MeshInstance3D in guard_meshes:
		assert_eq(gm.material_overlay, null, "Neutralized guard material_overlay must clear immediately while active.")

	# Freeing a clue mid-ability cleans up safely without crashing
	clue_drop.free()
	await wait_process_frames(1)

	# Deactivate -> disables SubViewport, hides CanvasLayer, frees all proxies
	ability.deactivate(true)
	assert_false(layer.visible, "Color overlay CanvasLayer must hide on deactivate.")
	assert_eq(vp.render_target_update_mode, SubViewport.UPDATE_DISABLED, "Overlay SubViewport must disable updates when idle.")
	assert_eq(ability.get_active_proxy_count(), 0, "All Layer-20 proxies must be freed on deactivate.")


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.name != "ColdCalcColorProxy":
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)

