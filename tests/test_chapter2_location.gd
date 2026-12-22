extends TestCase

const CHAPTER_2_SCENE_PATH: String = "res://scenes/chapter_2_motel_north.tscn"
const FLOOR_2_Y: float = 3.6

var _fixture_root: Node3D


func before_each() -> void:
	StoryState.get_instance(get_tree()).reset_campaign()
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _instantiate() -> Chapter2MotelNorth:
	return (load(CHAPTER_2_SCENE_PATH) as PackedScene).instantiate() as Chapter2MotelNorth


func _spawn_chapter() -> Chapter2MotelNorth:
	var chapter: Chapter2MotelNorth = _instantiate()
	chapter.auto_change_scene = false
	_fixture_root.add_child(chapter)
	for _i: int in range(60):
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			break
	await wait_physics_frames(4)
	assert_true(chapter.is_navigation_ready())
	for g: GuardAI in chapter.get_guards():
		g.combat_enabled = false
		g.perception_enabled = false
		g.patrol_speed = 0.0
	return chapter


func _find_all(node: Node, predicate: Callable, out_list: Array[Node]) -> void:
	if predicate.call(node):
		out_list.append(node)
	for child: Node in node.get_children():
		_find_all(child, predicate, out_list)


func _count(root: Node, predicate: Callable) -> int:
	var found: Array[Node] = []
	_find_all(root, predicate, found)
	return found.size()


func _assert_reachable(nav_map: RID, from: Vector3, goal: Vector3) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, from, goal, true)
	var end: Vector3 = path[path.size() - 1] if not path.is_empty() else Vector3.INF
	var gap: float = Vector2(end.x - goal.x, end.z - goal.z).length()
	assert_true(gap < 0.7 and absf(end.y - goal.y) < 0.6, "Goal %s unreachable, path ends at %s." % [str(goal), str(end)])


func test_location_has_the_required_parts_and_mobile_budget() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	assert_eq(chapter.get_guards().size(), 4)
	assert_not_null(chapter.get_commander())
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is CommanderGuard), 1)
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is SteelStaircase), 2)
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is BlackSedan and (n as BlackSedan).headlights_on), 2)
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is MotelSign), 1)
	assert_gt(float(_count(chapter, func(n: Node) -> bool: return n is MotelFacadeUnit)), 6.0)
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is MotelFacadeUnit and (n as MotelFacadeUnit).is_open), 3)
	assert_gt(float(_count(chapter, func(n: Node) -> bool: return n is Puddle)), 5.0)
	assert_eq(_count(chapter, func(n: Node) -> bool: return n is ChainFence), 4)
	assert_true((chapter.get_node("NightRain") as GPUParticles3D).emitting)

	var omnis: int = _count(chapter, func(n: Node) -> bool: return n is OmniLight3D and (n as Node3D).is_visible_in_tree())
	var spots: int = _count(chapter, func(n: Node) -> bool: return n is SpotLight3D and (n as Node3D).is_visible_in_tree())
	# One omni is reserved for the glow of the dropped phone.
	assert_true(omnis <= 6, "Omni budget exceeded: %d." % omnis)
	assert_true(spots <= 8, "Spot budget exceeded: %d." % spots)

	var csg: Array[Node] = []
	_find_all(chapter.get_node("CSGArena"), func(n: Node) -> bool: return n is CSGBox3D, csg)
	assert_gt(float(csg.size()), 25.0)
	for box: Node in csg:
		var mat: Material = (box as CSGBox3D).material
		assert_true(mat != null and mat.resource_path.begins_with("res://resources/materials/"), "%s needs a PBR material." % box.name)

	# The cash sits in the headlights: nothing between the second car and the trunk.
	var lamp: SpotLight3D = chapter.get_node("Cars/CleanerCarLight/Headlights") as SpotLight3D
	var trunk: Vector3 = chapter.get_bonus_safe().get_focus_position()
	var to_trunk: Vector3 = trunk - lamp.global_position
	assert_lt(to_trunk.length(), lamp.spot_range)
	assert_lt(rad_to_deg((-lamp.global_transform.basis.z).angle_to(to_trunk)), lamp.spot_angle * 0.6)


func test_heroes_start_upstairs_with_two_exits_and_navmesh_covers_everything() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var victor: Vector3 = chapter.get_switcher().get_active_character().global_position
	for path: String in ["Operatives/OperativeOne", "Operatives/OperativeTwo"]:
		assert_gt((chapter.get_node(path) as Node3D).global_position.y, FLOOR_2_Y - 0.1)

	var goals: Array[Vector3] = [
		chapter.get_extraction_zone().global_position,
		chapter.get_bonus_safe().to_global(Vector3(0.0, 0.0, 1.6)),
		Vector3(-9.0, FLOOR_2_Y, -8.9), Vector3(8.0, FLOOR_2_Y, -8.9), Vector3(-10.8, FLOOR_2_Y, 6.0),
		Vector3(3.0, 0.0, -12.0),
	]
	for point: Dictionary in chapter.get_tactical_points():
		goals.append(point["position"] as Vector3)
	for marker: Node in chapter.get_node("PatrolWaypoints").get_children():
		goals.append((marker as Node3D).global_position)
	for goal: Vector3 in goals:
		_assert_reachable(nav_map, victor, goal)

	# Exit 1 leads straight to the north balcony; exit 2 goes through the rooms to the west one.
	var through_rooms: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, victor, Vector3(-14.5, FLOOR_2_Y, -7.0), true)
	for p: Vector3 in through_rooms:
		assert_lt(p.x, -9.5, "The second exit must not use the front door, went to %s." % str(p))
	_assert_reachable(nav_map, Vector3(-14.5, FLOOR_2_Y, -7.0), Vector3(-10.8, FLOOR_2_Y, -5.0))

	# Every staircase works on its own.
	for ends: Array in [
		[Vector3(10.4, 0.0, 0.0), Vector3(10.4, FLOOR_2_Y, -8.8)],
		[Vector3(-10.8, 0.0, 15.6), Vector3(-10.8, FLOOR_2_Y, 7.0)],
	]:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, ends[0] as Vector3, ends[1] as Vector3, true)
		var length: float = 0.0
		for i: int in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		assert_true(length > 7.0 and length < 13.0, "Staircase %s must be direct, got %.1f m." % [str(ends[0]), length])


func test_player_walks_out_of_the_room_and_up_both_stairs() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var op: PlayerCharacter = chapter.get_switcher().get_active_character()
	for x_z: Vector2 in [Vector2(10.4, 0.0), Vector2(-10.8, 15.6)]:
		op.global_position = Vector3(x_z.x, 0.05, x_z.y)
		op.rotation.y = 0.0
		await wait_physics_frames(3)
		op.set_touch_move_input(Vector2(0.0, -1.0))
		for _i: int in range(150):
			await wait_physics_frames(1)
			if op.global_position.z < x_z.y - 8.0:
				break
		op.set_touch_move_input(Vector2.ZERO)
		assert_gt(op.global_position.y, FLOOR_2_Y - 0.1, "Stuck on the stairs at %s." % str(op.global_position))
	# Through the doorway, whose centre is at x = -10.55.
	op.global_position = Vector3(-10.55, FLOOR_2_Y + 0.05, -12.0)
	op.rotation.y = PI
	op.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(45)
	op.set_touch_move_input(Vector2.ZERO)
	assert_gt(op.global_position.z, -9.8, "The front door must be passable.")


func test_cleaners_patrol_and_do_not_notice_the_heroes_in_their_room() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var starts: Array[Vector3] = []
	for g: GuardAI in chapter.get_guards():
		g.patrol_speed = 2.4
		g.perception_enabled = true
		starts.append(g.global_position)
	await wait_physics_frames(240)
	for i: int in range(starts.size()):
		var guard: GuardAI = chapter.get_guards()[i]
		assert_gt(guard.global_position.distance_to(starts[i]), 2.5, "%s does not patrol." % guard.name)
		assert_eq(guard.get_state(), GuardAI.State.PATROL, "%s must not detect the room." % guard.name)
	assert_false(chapter.is_loud())


func test_nobody_gets_stuck_at_the_foot_of_the_stairs() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	# Start and goal pairs force a turn around the lower corners of both staircases.
	var routes: Array[Array] = [
		[Vector3(-10.8, 3.65, 6.0), Vector3(-7.6, 0.0, 9.0)],
		[Vector3(-7.6, 0.05, 9.0), Vector3(-10.8, 3.6, 6.0)],
		[Vector3(10.4, 3.65, -8.8), Vector3(7.6, 0.0, -5.0)],
		[Vector3(13.4, 0.05, -5.0), Vector3(10.4, 3.6, -8.8)],
	]
	for i: int in range(routes.size()):
		var guard: GuardAI = chapter.get_guards()[i]
		guard.global_position = routes[i][0] as Vector3
		# Guards share the stairs here; the test is about the scenery, not about traffic.
		guard.collision_layer = 0
		guard.patrol_speed = 4.0
		guard.patrol_wait_time = 60.0
		guard.set_patrol_points([routes[i][1] as Vector3])
	await wait_physics_frames(420)
	for i: int in range(routes.size()):
		var gap: float = chapter.get_guards()[i].global_position.distance_to(routes[i][1] as Vector3)
		assert_lt(gap, 1.2, "Route %d stops at %s." % [i, str(chapter.get_guards()[i].global_position)])
