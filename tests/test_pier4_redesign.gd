extends TestCase

const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if get_tree() != null:
		get_tree().paused = false
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn_chapter() -> Chapter1Pier4:
	var chapter: Chapter1Pier4 = (load(CHAPTER_1_SCENE_PATH) as PackedScene).instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	for _i: int in range(40):
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			break
	await wait_physics_frames(4)
	assert_true(chapter.is_navigation_ready())
	for g: GuardAI in chapter.get_guards():
		g.combat_enabled = false
		g.patrol_speed = 0.0
	return chapter


func _find_all(node: Node, predicate: Callable, out_list: Array[Node]) -> void:
	if predicate.call(node):
		out_list.append(node)
	for child: Node in node.get_children():
		_find_all(child, predicate, out_list)


func _path_end(nav_map: RID, from: Vector3, to: Vector3) -> Vector3:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, from, to, true)
	return path[path.size() - 1] if not path.is_empty() else Vector3.INF


func test_key_coordinates_and_five_containers_match_paper_map() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var expected: Dictionary = {
		"Operatives/OperativeOne": Vector3(-12.0, 0.0, 11.5),
		"Interactables/ElectricPanel": Vector3(-21.3, 4.9, -14.0),
		"Interactables/SecurityCamera": Vector3(-4.0, 3.1, 8.3),
		"Interactables/JammedDoor": Vector3(11.65, 0.0, -10.0),
		"Interactables/TargetCase": Vector3(-11.0, 4.65, -17.5),
		"Interactables/BonusSafe": Vector3(16.5, 0.0, -16.5),
		"ExtractionZone": Vector3(-11.0, 0.0, 16.5),
	}
	for path: Variant in expected.keys():
		var node: Node3D = chapter.get_node_or_null(str(path)) as Node3D
		assert_not_null(node, "Missing %s." % str(path))
		if node != null:
			var flat_error: Vector3 = node.global_position - (expected[path] as Vector3)
			flat_error.y = 0.0 if str(path).begins_with("Operatives") else flat_error.y
			assert_lt(flat_error.length(), 0.05, "%s moved to %s." % [str(path), str(node.global_position)])

	var containers: Array[Node] = []
	_find_all(chapter, func(n: Node) -> bool: return n is ShippingContainer, containers)
	assert_eq(containers.size(), 5, "Pier 4 must have the 5 containers of the paper map.")
	var footprints: Array[Vector2] = [
		Vector2(-7.5, 2.5), Vector2(-2.0, -1.5), Vector2(12.0, 3.2), Vector2(-14.5, -7.5), Vector2(5.0, -7.5),
	]
	for spot: Vector2 in footprints:
		var found: bool = false
		for c: Node in containers:
			var pos: Vector3 = (c as Node3D).global_position
			found = found or Vector2(pos.x, pos.z).distance_to(spot) < 0.6
		assert_true(found, "No container at map spot %s." % str(spot))


func test_navmesh_covers_all_mission_routes() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var start: Vector3 = Vector3(4.0, 0.0, 13.5)
	var goals: Array[Vector3] = [
		Vector3(-11.0, 0.0, 16.5),
		Vector3(-20.3, 3.6, -14.0),
		Vector3(-11.0, 3.6, -16.2),
		Vector3(1.5, 3.6, -11.2),
		Vector3(8.5, 3.6, -11.2),
		Vector3(-14.0, 0.0, 12.0),
	]
	for point: Dictionary in chapter.get_tactical_points():
		goals.append(point["position"] as Vector3)
	for marker: Node in chapter.get_node("PatrolWaypoints").get_children():
		goals.append((marker as Node3D).global_position)
	for goal: Vector3 in goals:
		var end: Vector3 = _path_end(nav_map, start, goal)
		var gap: float = Vector2(end.x - goal.x, end.z - goal.z).length()
		assert_true(gap < 0.6 and absf(end.y - goal.y) < 0.6, "Goal %s unreachable, path ends at %s." % [str(goal), str(end)])

	# Both staircases are walkable on their own.
	for foot: Vector3 in [Vector3(-14.5, 0.0, 1.4), Vector3(5.0, 0.0, 1.4)]:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, foot, Vector3(foot.x, 3.6, -10.4), true)
		var length: float = 0.0
		for i: int in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		assert_true(length > 10.0 and length < 15.0, "Staircase at x=%.1f must be a direct route, got %.1f m." % [foot.x, length])


func test_vault_is_closed_from_the_second_floor() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var space: PhysicsDirectSpaceState3D = chapter.get_world_3d().direct_space_state
	for x: float in [10.6, 13.0, 16.5, 21.0]:
		for z: float in [-21.0, -16.5, -11.0]:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 7.0, z), Vector3(x, 0.5, z))
			var hit: Dictionary = space.intersect_ray(query)
			assert_true(not hit.is_empty() and (hit["position"] as Vector3).y > 3.3, "Vault is open from above at (%.1f, %.1f)." % [x, z])


func test_player_walks_up_both_stairs_without_getting_stuck() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	for stair_x: float in [5.0, -14.5]:
		await _walk_up_stairs(chapter, stair_x)


func _walk_up_stairs(chapter: Chapter1Pier4, stair_x: float) -> void:
	var op: PlayerCharacter = chapter.get_switcher().get_active_character()
	op.global_position = Vector3(stair_x, 0.02, 1.6)
	op.rotation.y = 0.0
	await wait_physics_frames(3)
	op.set_touch_move_input(Vector2(0.0, -1.0))
	var last_z: float = op.global_position.z
	var worst_step: float = INF
	for i: int in range(200):
		await wait_physics_frames(1)
		if i > 5 and op.global_position.z > -9.5:
			worst_step = minf(worst_step, last_z - op.global_position.z)
		last_z = op.global_position.z
		if op.global_position.z < -10.5:
			break
	op.set_touch_move_input(Vector2.ZERO)
	assert_gt(op.global_position.y, 3.5, "Player must reach floor 2, stopped at %s." % str(op.global_position))
	assert_gt(worst_step, 0.02, "Movement on the stairs must never stall.")


func test_cable_links_panel_to_camera_and_glows_in_cold_calculation() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var cable: PowerCable = chapter.get_node_or_null("PanelCameraCable") as PowerCable
	assert_not_null(cable)
	if cable == null:
		return
	assert_true(cable.is_in_group(&"clue"))
	assert_lt(cable.to_global(cable.get_start_point()).distance_to(chapter.get_electric_panel().global_position), 0.9)
	assert_lt(cable.to_global(cable.get_end_point()).distance_to(chapter.get_security_camera().global_position), 0.5)

	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_eq(victor.get_character_id(), &"victor")
	victor.trigger_ability()
	var cable_mesh: MeshInstance3D = cable.get_child(0) as MeshInstance3D
	assert_not_null(cable_mesh.material_overlay, "Cold Calculation must highlight the cable.")
	victor.deactivate_ability(true)
	assert_true(cable_mesh.material_overlay == null)

	var cam: SecurityCamera = chapter.get_security_camera() as SecurityCamera
	assert_not_null(cam, "Pier 4 must use the new SecurityCamera.")
	chapter.get_electric_panel().try_interact(victor)
	assert_eq(cam.get_state(), SecurityCamera.State.OFFLINE)


func test_camera_alarm_breaks_silent_run_and_updates_hud() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var cam: SecurityCamera = chapter.get_security_camera() as SecurityCamera
	assert_not_null(cam)
	if cam == null:
		return
	# Without guards only the camera itself can break the silent run.
	for g: GuardAI in chapter.get_guards():
		g.neutralize_silently()
	assert_false(chapter.is_loud())
	cam.sweep_half_angle_deg = 0.0
	cam.suspicion_to_alert_time = 0.3
	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	victor.global_position = Vector3(-4.0, 0.02, 3.0)
	for _i: int in range(90):
		await wait_physics_frames(1)
		if cam.get_state() == SecurityCamera.State.ALERT:
			break
	assert_eq(cam.get_state(), SecurityCamera.State.ALERT)
	assert_true(chapter.is_loud(), "Camera alarm must break a silent run.")
	await wait_process_frames(2)
	assert_true(chapter.get_hud().get_alert_status_text().contains("ТРЕВОГА"))
	assert_true(chapter.get_hud().get_feedback_text().contains("КАМЕРА"))


func test_roof_backdrop_puddles_and_mobile_light_budget() -> void:
	var chapter: Chapter1Pier4 = await _spawn_chapter()
	var roof: HangarRoof = chapter.get_node_or_null("HangarRoof") as HangarRoof
	assert_not_null(roof)
	if roof != null:
		assert_true(roof.get_skylight_count() in [2, 3])
	assert_not_null(chapter.get_node_or_null("GlassOffice"))
	assert_not_null(chapter.get_node_or_null("OfficeDeskLamp"))

	var backdrop: Node = chapter.get_node_or_null("PortBackdrop")
	assert_not_null(backdrop)
	if backdrop != null:
		var colliders: Array[Node] = []
		_find_all(backdrop, func(n: Node) -> bool: return n is CollisionObject3D or n is CollisionShape3D, colliders)
		assert_eq(colliders.size(), 0, "Backdrop must be pure decor.")

	var puddles: Array[Node] = []
	_find_all(chapter, func(n: Node) -> bool: return n is Puddle, puddles)
	assert_gt(float(puddles.size()), 3.0)
	for p: Node in puddles:
		var mat: ShaderMaterial = (p as Puddle).get_water_material()
		assert_true(mat != null and mat.shader != null, "Puddles must use the water shader.")
		var is_outside: bool = (p as Node3D).global_position.z > 9.4
		assert_eq((p as Puddle).is_rained_on, is_outside, "Only puddles in the yard are rained on.")

	# Mobile renderer lights each mesh with at most 8 omni + 8 spot lights.
	var omnis: Array[Node] = []
	_find_all(chapter, func(n: Node) -> bool: return n is OmniLight3D and (n as Node3D).is_visible_in_tree(), omnis)
	var spots: Array[Node] = []
	_find_all(chapter, func(n: Node) -> bool: return n is SpotLight3D and (n as Node3D).is_visible_in_tree(), spots)
	assert_true(omnis.size() <= 7, "Omni budget exceeded: %d." % omnis.size())
	assert_true(spots.size() <= 8, "Spot budget exceeded: %d." % spots.size())

	# Rain must stay outside the roofed hangar (z < 9).
	var rain: GPUParticles3D = chapter.get_node("NightRain") as GPUParticles3D
	var extents: Vector3 = (rain.process_material as ParticleProcessMaterial).emission_box_extents
	assert_gt(rain.position.z - extents.z, 8.5, "Rain must not fall through the roof.")
