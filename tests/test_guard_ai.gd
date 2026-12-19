extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"

var _fixture_root: Node3D
var _nav_region: NavigationRegion3D
var _geometry_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	_geometry_root = Node3D.new()
	_fixture_root.add_child(_geometry_root)

	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	_geometry_root.add_child(floor_body)

	_nav_region = NavigationRegion3D.new()
	_fixture_root.add_child(_nav_region)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_nav_region = null
	_geometry_root = null


func _bake_nav() -> void:
	NavMeshBuilder.bake_region_from_colliders(_nav_region, _geometry_root)


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	assert_not_null(scene, "guard.tscn must exist.")
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	_fixture_root.add_child(guard)
	return guard


func _spawn_operative(pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(PROFILE_1_PATH) as CharacterProfile
	op.apply_profile(profile, null)
	return op


func _add_wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.position = pos
	wall.add_child(shape)
	_geometry_root.add_child(wall)
	return wall


func test_guard_visual_root_indicator_and_patrol_navigation() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.set_patrol_points([Vector3(0.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0)])

	assert_true(guard.has_node("VisualRoot"), "Guard must have VisualRoot slot.")
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_true(guard.get_state_indicator_text().contains("PATROL"))

	await wait_physics_frames(2)
	var start_x: float = guard.global_position.x
	await wait_physics_frames(35)
	assert_gt(guard.global_position.x - start_x, 0.5, "Guard must patrol toward +X via NavigationAgent3D.")


func test_guard_patrol_to_suspicious_to_alert_in_vision_cone() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.patrol_speed = 0.0
	guard.suspicion_to_alert_time = 0.22
	guard.vision_range = 8.0

	# Operative directly in front (-Z) of guard
	var _op: PlayerCharacter = _spawn_operative(Vector3(0.0, 0.0, -4.0))
	await wait_physics_frames(4)

	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Unobstructed operative in cone must trigger SUSPICIOUS.")
	assert_true(guard.get_state_indicator_text().contains("SUSPICIOUS"))

	await wait_seconds(0.32)
	assert_eq(guard.get_state(), GuardAI.State.ALERT, "Sustained sight must escalate to ALERT.")
	assert_true(guard.get_state_indicator_text().contains("ALERT"))


func test_wall_occlusion_blocks_guard_vision_cone() -> void:
	_add_wall(Vector3(0.0, 1.5, -2.0), Vector3(4.0, 3.0, 0.5))
	_bake_nav()

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.patrol_speed = 0.0
	guard.suspicion_to_alert_time = 0.2

	var _op: PlayerCharacter = _spawn_operative(Vector3(0.0, 0.0, -4.0))
	await wait_seconds(0.35)

	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Wall between guard and operative must block sight.")


func test_suspicious_decays_back_to_patrol_when_sight_lost() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.patrol_speed = 0.0
	guard.suspicion_to_alert_time = 1.5
	guard.suspicion_decay_time = 0.25

	var op: PlayerCharacter = _spawn_operative(Vector3(0.0, 0.0, -4.0))
	await wait_physics_frames(4)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS)

	# Move behind guard out of vision cone
	op.global_position = Vector3(0.0, 0.0, 5.0)
	await wait_seconds(0.38)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Guard must decay from SUSPICIOUS back to PATROL.")


func test_guard_visual_root_swap_safety() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	var visual_root: Node3D = guard.get_visual_root()
	assert_not_null(visual_root)
	for child: Node in visual_root.get_children():
		child.free()
	await wait_process_frames(1)

	guard.set_patrol_points([Vector3(0.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.0)])
	await wait_physics_frames(10)
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_true(guard.get_state_indicator_text().contains("PATROL"), "StateIndicator must stay intact outside VisualRoot.")

