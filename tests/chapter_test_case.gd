class_name ChapterTestCase
extends TestCase
## Shared fixture for campaign chapters: spawning, reachability and the Mobile renderer light budget.

const MAX_LIGHTS_PER_MESH: int = 8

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


func spawn_chapter(scene_path: String, passive_guards: bool = true) -> StoryChapter:
	var chapter: StoryChapter = (load(scene_path) as PackedScene).instantiate() as StoryChapter
	chapter.auto_change_scene = false
	_fixture_root.add_child(chapter)
	await wait_navigation(chapter)
	if passive_guards:
		pacify(chapter)
	return chapter


func wait_navigation(chapter: StoryChapter) -> void:
	for _i: int in range(90):
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			break
	await wait_physics_frames(4)
	assert_true(chapter.is_navigation_ready(), "The navmesh must be baked.")


## Lets physics notice a move and the chapter react to it. On a busy machine several physics frames fit
## into one process frame, so both kinds have to pass.
func settle() -> void:
	await wait_physics_frames(5)
	await wait_process_frames(3)


func pacify(chapter: StoryChapter) -> void:
	for guard: GuardAI in chapter.get_guards():
		guard.combat_enabled = false
		guard.perception_enabled = false
		guard.patrol_speed = 0.0


func find_all(node: Node, predicate: Callable, out_list: Array[Node]) -> void:
	if predicate.call(node):
		out_list.append(node)
	for child: Node in node.get_children():
		find_all(child, predicate, out_list)


func count(root: Node, predicate: Callable) -> int:
	var found: Array[Node] = []
	find_all(root, predicate, found)
	return found.size()


func get_path_end_gap(chapter: StoryChapter, from: Vector3, goal: Vector3) -> Vector2:
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, from, goal, true)
	if path.is_empty():
		return Vector2.INF
	var end: Vector3 = path[path.size() - 1]
	return Vector2(Vector2(end.x - goal.x, end.z - goal.z).length(), absf(end.y - goal.y))


func assert_reachable(chapter: StoryChapter, from: Vector3, goal: Vector3, label: String = "") -> void:
	var gap: Vector2 = get_path_end_gap(chapter, from, goal)
	assert_true(gap.x < 0.7 and gap.y < 0.6, "Goal %s %s is unreachable from %s (gap %s)." % [label, str(goal), str(from), str(gap)])


## Every patrol point and every planning point can be walked to.
func assert_route_points_reachable(chapter: StoryChapter, from: Vector3) -> void:
	for marker: Node in chapter.get_node("PatrolWaypoints").get_children():
		assert_reachable(chapter, from, (marker as Node3D).global_position, marker.name)
	for point: Dictionary in chapter.get_tactical_points():
		assert_reachable(chapter, from, point["position"] as Vector3, str(point["id"]))


## The Mobile renderer drops lights beyond 8 omni and 8 spot per mesh.
func assert_light_budget(chapter: StoryChapter) -> void:
	var omnis: Array[Node] = []
	var spots: Array[Node] = []
	var meshes: Array[Node] = []
	find_all(chapter, func(n: Node) -> bool: return n is OmniLight3D and (n as Node3D).is_visible_in_tree(), omnis)
	find_all(chapter, func(n: Node) -> bool: return n is SpotLight3D and (n as Node3D).is_visible_in_tree(), spots)
	find_all(chapter, func(n: Node) -> bool: return (n is MeshInstance3D or _is_root_csg(n)) and (n as Node3D).is_visible_in_tree(), meshes)
	assert_true(omnis.size() <= 12, "Too many omni lights: %d." % omnis.size())
	assert_true(spots.size() <= 10, "Too many spot lights: %d." % spots.size())
	var backdrop: Node = chapter.get_node_or_null("Backdrop")
	for node: Node in meshes:
		# The scenery around the map spans every lamp but none of them shines on it.
		if backdrop != null and backdrop.is_ancestor_of(node):
			continue
		var visual: VisualInstance3D = node as VisualInstance3D
		var box: AABB = visual.global_transform * visual.get_aabb()
		var touching: int = 0
		for light: Node in omnis:
			var omni: OmniLight3D = light as OmniLight3D
			var closest: Vector3 = omni.global_position.clamp(box.position, box.end)
			if closest.distance_to(omni.global_position) < omni.omni_range:
				touching += 1
		assert_true(touching <= MAX_LIGHTS_PER_MESH, "%s is lit by %d omni lights." % [node.name, touching])


func assert_csg_uses_project_materials(chapter: StoryChapter) -> void:
	var boxes: Array[Node] = []
	find_all(chapter.get_node("CSGArena"), func(n: Node) -> bool: return n is CSGBox3D, boxes)
	assert_gt(float(boxes.size()), 25.0, "The location must have real architecture.")
	for box: Node in boxes:
		var mat: Material = (box as CSGBox3D).material
		assert_true(mat != null and mat.resource_path.begins_with("res://resources/"), "%s needs a project material." % box.name)


func operative(chapter: StoryChapter, character_id: StringName) -> PlayerCharacter:
	return chapter.get_node("Operatives/OperativeOne" if character_id == &"victor" else "Operatives/OperativeTwo") as PlayerCharacter


func switch_to(chapter: StoryChapter, character_id: StringName) -> PlayerCharacter:
	var op: PlayerCharacter = operative(chapter, character_id)
	if chapter.get_switcher().get_active_character() != op:
		chapter.get_switcher().switch_to_index(0 if character_id == &"victor" else 1)
		await chapter.get_switcher().switch_completed
	return op


func walk(op: PlayerCharacter, from: Vector3, yaw_deg: float, frames: int, is_done: Callable) -> void:
	op.global_position = from
	op.rotation.y = deg_to_rad(yaw_deg)
	await wait_physics_frames(3)
	op.set_touch_move_input(Vector2(0.0, -1.0))
	for _i: int in range(frames):
		await wait_physics_frames(1)
		if is_done.call():
			break
	op.set_touch_move_input(Vector2.ZERO)


## Sends one guard along every [from, to] route and expects all of them to arrive.
func assert_guards_walk(chapter: StoryChapter, routes: Array[Array], max_frames: int) -> void:
	for i: int in range(routes.size()):
		var guard: GuardAI = chapter.get_guards()[i]
		guard.global_position = routes[i][0] as Vector3
		guard.patrol_speed = 4.0
		guard.patrol_wait_time = 60.0
		guard.set_patrol_points([routes[i][1] as Vector3])
	for _i: int in range(max_frames):
		await wait_physics_frames(1)
		var all_there: bool = true
		for i: int in range(routes.size()):
			all_there = all_there and chapter.get_guards()[i].global_position.distance_to(routes[i][1] as Vector3) < 1.2
		if all_there:
			return
	for i: int in range(routes.size()):
		var at: Vector3 = chapter.get_guards()[i].global_position
		assert_lt(at.distance_to(routes[i][1] as Vector3), 1.2, "Route %d stops at %s." % [i, str(at)])


func _is_root_csg(node: Node) -> bool:
	return node is CSGShape3D and (node as CSGShape3D).is_root_shape()
