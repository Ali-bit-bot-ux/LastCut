extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const CLUE_SCENE_PATH: String = "res://scenes/clue_object.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"
const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _create_floor(parent: Node3D) -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	parent.add_child(floor_body)


func _create_world_env(parent: Node3D) -> WorldEnvironment:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	world_env.environment = env
	parent.add_child(world_env)
	return world_env


func _spawn_player(parent: Node3D, profile_path: String, pos: Vector3, world_env: WorldEnvironment) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var player: PlayerCharacter = scene.instantiate() as PlayerCharacter
	player.position = pos
	parent.add_child(player)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	player.apply_profile(profile, world_env)
	return player


func _find_first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_first_mesh(child)
		if found != null:
			return found
	return null


func test_short_range_direct_switch_locks_input_and_swaps_camera() -> void:
	_create_floor(_fixture_root)
	var world_env: WorldEnvironment = _create_world_env(_fixture_root)
	var p1: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), world_env)
	var p2: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_2_PATH, Vector3(5.0, 0.0, 0.0), world_env)

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [p1, p2]
	switcher.setup(roster, 0)

	assert_true(p1.is_active(), "Character 1 should start active.")
	assert_false(p2.is_active(), "Character 2 should start inactive.")
	assert_false(p1.is_visual_body_visible())
	assert_true(p2.is_visual_body_visible())

	var started: bool = switcher.switch_to_next()
	assert_true(started, "switch_to_next must succeed when idle.")
	assert_true(switcher.is_transitioning(), "Switcher must enter transitioning state.")
	assert_eq(switcher.get_last_transition_mode(), CharacterSwitcher.TransitionMode.DIRECT_SHORT)
	assert_false(p1.is_active(), "Outgoing character must be locked mid-flight.")
	assert_false(p2.is_active(), "Incoming character must be locked mid-flight.")
	assert_true(p1.is_visual_body_visible(), "Outgoing character body must be visible immediately.")

	var duplicate: bool = switcher.switch_to_next()
	assert_false(duplicate, "Duplicate switch_to_next during flight must be ignored.")

	await wait_seconds(0.50)

	assert_false(switcher.is_transitioning(), "Short switch must finish within ~0.50s.")
	assert_false(p1.is_active())
	assert_true(p2.is_active())
	assert_true(p1.is_visual_body_visible())
	assert_false(p2.is_visual_body_visible())
	assert_approx(switcher.get_camera().global_position.distance_to(p2.get_camera_mount().global_position), 0.0, 0.05)


func test_long_range_gta_switch_rises_overhead_and_disables_cold_calculation() -> void:
	_create_floor(_fixture_root)
	var world_env: WorldEnvironment = _create_world_env(_fixture_root)
	var clue_scene: PackedScene = load(CLUE_SCENE_PATH) as PackedScene
	var clue: Node3D = clue_scene.instantiate() as Node3D
	clue.position = Vector3(2.0, 0.5, -2.0)
	_fixture_root.add_child(clue)
	var clue_mesh: MeshInstance3D = _find_first_mesh(clue)

	var p1: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), world_env)
	var p2: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_2_PATH, Vector3(12.0, 0.0, 0.0), world_env)

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [p1, p2]
	switcher.setup(roster, 0)

	var start_cam_y: float = switcher.get_camera().global_position.y
	p1.trigger_ability()
	assert_true(p1.get_ability().is_active, "Cold Calculation must be active before switch.")
	assert_not_null(clue_mesh.material_overlay, "Clue must be highlighted before switch.")

	var started: bool = switcher.switch_to_next()
	assert_true(started)
	assert_eq(switcher.get_last_transition_mode(), CharacterSwitcher.TransitionMode.OVERHEAD_GTA)
	assert_false(p1.get_ability().is_active, "Cold Calculation must turn off immediately on switch.")
	assert_eq(clue_mesh.material_overlay, null, "Clue overlay must clear immediately on switch.")

	# Mid-flight overhead altitude check
	await wait_seconds(0.42)
	assert_true(switcher.is_transitioning(), "Long GTA switch must still be flying at 0.42s.")
	assert_gt(switcher.get_camera().global_position.y, start_cam_y + 4.0, "Overhead camera must ascend high above characters.")

	# Wait for completion
	await wait_seconds(0.60)
	assert_false(switcher.is_transitioning(), "Long GTA switch must finish.")
	assert_true(p2.is_active())
	assert_approx(switcher.get_camera().global_position.distance_to(p2.get_camera_mount().global_position), 0.0, 0.05)
	assert_approx(world_env.environment.adjustment_saturation, 1.0, 0.05, "WorldEnvironment saturation must restore to 1.0.")


func test_arena_scene_end_to_end_integration() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	assert_not_null(arena_scene, "test_arena.tscn must exist.")
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)

	var clues: Array[Node] = get_tree().get_nodes_in_group(&"clue")
	assert_gt(float(clues.size()), 2.0, "TestArena must contain at least 3 clue objects.")

	var hud: GameHUD = arena.get_hud()
	var switcher: CharacterSwitcher = arena.get_switcher()
	var world_env: WorldEnvironment = arena.get_world_environment()
	var active_1: PlayerCharacter = switcher.get_active_character()
	assert_not_null(active_1)
	assert_true(hud.get_character_name_text().contains(active_1.profile.display_name))

	# Activate Character 1 ability via HUD signal
	hud.ability_requested.emit()
	assert_true(active_1.get_ability().is_active)
	var first_clue_mesh: MeshInstance3D = _find_first_mesh(clues[0])
	assert_not_null(first_clue_mesh)
	var overlay: StandardMaterial3D = first_clue_mesh.material_overlay as StandardMaterial3D
	assert_not_null(overlay)
	if overlay != null:
		assert_true(overlay.no_depth_test)

	# Switch via HUD signal -> locks HUD, disables Cold Calculation, flies overhead (>8m), binds Character 2
	hud.switch_requested.emit()
	assert_true(hud.get_switch_button().disabled, "Switch button must be locked mid-flight.")
	assert_false(active_1.get_ability().is_active, "Ability must deactivate when switching.")

	await wait_seconds(1.05)
	assert_false(switcher.is_transitioning())
	assert_false(hud.get_switch_button().disabled, "Switch button must unlock after flight.")
	var active_2: PlayerCharacter = switcher.get_active_character()
	assert_ne(active_1, active_2)
	assert_true(hud.get_character_name_text().contains(active_2.profile.display_name))

	# Trigger Character 2 Bluff ability via HUD
	hud.ability_requested.emit()
	assert_true(hud.get_feedback_text().contains("Блеф"), "Character 2 Bluff must update HUD feedback.")
	assert_approx(world_env.environment.adjustment_saturation, 1.0, 0.05)


func test_exact_eight_meter_boundary_uses_overhead_gta() -> void:
	_create_floor(_fixture_root)
	var world_env: WorldEnvironment = _create_world_env(_fixture_root)
	var p1: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), world_env)
	var p2: PlayerCharacter = _spawn_player(_fixture_root, PROFILE_2_PATH, Vector3(8.0, 0.0, 0.0), world_env)

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [p1, p2]
	switcher.setup(roster, 0)

	var started: bool = switcher.switch_to_next()
	assert_true(started)
	assert_eq(switcher.get_last_transition_mode(), CharacterSwitcher.TransitionMode.OVERHEAD_GTA, "Exactly 8.0m must use OVERHEAD_GTA.")
	await wait_seconds(0.95)
	assert_false(switcher.is_transitioning())
	assert_true(p2.is_active())


func _wait_for_switch(switcher: CharacterSwitcher, max_wait: float = 2.5) -> void:
	var start_ms: int = Time.get_ticks_msec()
	var max_ms: int = int(max_wait * 1000.0)
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < max_ms:
		await wait_process_frames(1)
	assert_false(switcher.is_transitioning(), "CharacterSwitcher transition should finish within %.1fs." % max_wait)


func _wait_for_navigation(arena: TestArena, max_frames: int = 30) -> void:
	for _i: int in range(max_frames):
		await wait_process_frames(1)
		await wait_physics_frames(1)
		if arena.is_navigation_ready():
			await wait_physics_frames(4)
			return
	assert_true(arena.is_navigation_ready(), "Arena NavMesh must finish baking within %d frames." % max_frames)


func test_pier4_full_duo_tactical_loop() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await _wait_for_navigation(arena)

	var nav_region: NavigationRegion3D = arena.get_navigation_region()
	assert_not_null(nav_region, "Pier 4 arena must contain NavigationRegion3D.")
	if nav_region != null:
		assert_not_null(nav_region.navigation_mesh, "NavigationMesh must be baked.")
		if nav_region.navigation_mesh != null:
			assert_gt(float(nav_region.navigation_mesh.get_polygon_count()), 0.0, "NavigationMesh must contain polygons.")

	var nav_map: RID = nav_region.get_navigation_map()
	var closed_path: PackedVector3Array = NavigationServer3D.map_get_path(
		nav_map, Vector3(4.5, 0.0, -6.5), Vector3(4.5, 0.0, -10.5), true
	)
	var closed_end_z: float = closed_path[closed_path.size() - 1].z if not closed_path.is_empty() else 0.0
	assert_gt(closed_end_z, -9.2, "NavMesh path must be blocked while JammedDoor is closed.")

	var guard: GuardAI = arena.get_guard()
	var panel: ElectricPanelInteractable = arena.get_electric_panel()
	var sec_cam: SecurityCameraProp = arena.get_security_camera()
	var door: JammedDoorInteractable = arena.get_jammed_door()
	var target_case: TargetCaseInteractable = arena.get_target_case()
	var switcher: CharacterSwitcher = arena.get_switcher()
	var hud: GameHUD = arena.get_hud()

	assert_not_null(guard)
	assert_not_null(panel)
	assert_not_null(sec_cam)
	assert_not_null(door)
	assert_not_null(target_case)
	if guard == null or panel == null or sec_cam == null or door == null or target_case == null:
		return

	# 1. Switch to Dan, distract the corridor guard with Bluff
	var victor: PlayerCharacter = switcher.get_active_character()
	hud.switch_requested.emit()
	await _wait_for_switch(switcher)
	var dan: PlayerCharacter = switcher.get_active_character()
	assert_eq(dan.get_character_id(), &"dan")

	dan.global_position = guard.global_position + Vector3(2.2, 0.0, 0.0)
	await wait_physics_frames(2)
	hud.ability_requested.emit()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Dan Bluff must distract Pier 4 guard.")

	# 2. Switch back to Victor — guard MUST stay distracted!
	hud.switch_requested.emit()
	await _wait_for_switch(switcher)
	assert_eq(switcher.get_active_character(), victor)
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Guard must remain DISTRACTED after switching to Victor.")

	# Victor disables ElectricPanel -> cuts SecurityCamera power
	victor.global_position = panel.global_position + Vector3(0.0, -panel.global_position.y, 1.5)
	victor.rotation.y = 0.0
	await wait_physics_frames(2)
	hud.interact_requested.emit()
	assert_true(panel.is_power_cut(), "Victor must cut power on ElectricPanel.")
	assert_false(sec_cam.is_powered, "SecurityCameraProp must power down.")

	# 3. Victor tries JammedDoor -> denied
	victor.global_position = door.global_position + Vector3(-0.35, -door.global_position.y, 1.6)
	victor.rotation.y = 0.0
	await wait_physics_frames(2)
	hud.interact_requested.emit()
	assert_false(door.is_open(), "Victor must not open JammedDoor.")
	assert_true(hud.get_feedback_text().contains("Дэн"), "HUD must indicate Dan is required.")

	# Move Victor away BEFORE switching so PhysicsServer3D settles before Dan approaches
	victor.global_position = Vector3(1.5, 0.0, -6.5)

	# 4. Switch to Dan -> open JammedDoor
	hud.switch_requested.emit()
	await _wait_for_switch(switcher)
	assert_eq(switcher.get_active_character(), dan, "Active operative must be Dan before opening door.")
	dan.global_position = door.global_position + Vector3(0.35, -door.global_position.y, 1.6)
	dan.rotation.y = 0.0
	await wait_physics_frames(2)
	assert_eq(dan.find_focused_interactable(), door, "Dan must focus JammedDoor.")
	hud.interact_requested.emit()
	assert_true(door.is_open(), "Dan must open JammedDoor.")

	# Wait for deferred NavMesh re-bake after JammedDoor opens and verify vault path connects
	await _wait_for_navigation(arena)
	var open_path: PackedVector3Array = NavigationServer3D.map_get_path(
		nav_map, Vector3(4.5, 0.0, -6.5), Vector3(4.5, 0.0, -10.5), true
	)
	var open_end_z: float = open_path[open_path.size() - 1].z if not open_path.is_empty() else 0.0
	assert_lt(open_end_z, -10.0, "NavMesh path must connect into vault after JammedDoor opens.")

	# 5. Secure TargetCase inside vault
	dan.global_position = target_case.global_position + Vector3(0.0, -target_case.global_position.y, 1.5)
	dan.rotation.y = 0.0
	await wait_physics_frames(2)
	var focused_case: Interactable = dan.find_focused_interactable()
	assert_eq(focused_case, target_case, "Dan must focus TargetCase.")
	hud.interact_requested.emit()
	assert_true(target_case.is_secured(), "TargetCase must be secured to complete duo loop.")

