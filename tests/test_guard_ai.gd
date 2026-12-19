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


func test_smooth_suspicion_meter_fill_decay_resume_and_indicator() -> void:
	_bake_nav()
	var fresh_guard: GuardAI = _spawn_guard(Vector3(10.0, 0.0, 10.0))
	assert_true(
		fresh_guard.suspicion_to_alert_time >= 2.2 and fresh_guard.suspicion_to_alert_time <= 2.5,
		"Default suspicion_to_alert_time must be in [2.2, 2.5] seconds."
	)
	assert_approx(fresh_guard.get_suspicion(), 0.0, 0.001, "Initial suspicion must be 0.0.")
	fresh_guard.queue_free()

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.patrol_speed = 0.0
	guard.suspicion_to_alert_time = 1.0
	guard.suspicion_decay_time = 1.0
	guard.vision_range = 8.0

	var emitted_values: Array[float] = []
	guard.suspicion_changed.connect(func(value: float) -> void: emitted_values.append(value))

	var bar_fill: MeshInstance3D = guard.get_node_or_null("StateIndicator/SuspicionBarFill") as MeshInstance3D
	var bar_bg: MeshInstance3D = guard.get_node_or_null("StateIndicator/SuspicionBarBg") as MeshInstance3D
	assert_not_null(bar_fill, "Guard StateIndicator must have SuspicionBarFill mesh.")
	assert_not_null(bar_bg, "Guard StateIndicator must have SuspicionBarBg mesh.")
	if bar_fill != null:
		assert_false(bar_fill.visible, "SuspicionBarFill must be hidden in PATROL.")

	var op: PlayerCharacter = _spawn_operative(Vector3(0.0, 0.0, -4.0))
	await wait_seconds(0.42)

	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Guard must stay SUSPICIOUS mid-fill, not instant ALERT.")
	var mid_suspicion: float = guard.get_suspicion()
	assert_gt(mid_suspicion, 0.2, "Suspicion must rise smoothly above 0.2.")
	assert_lt(mid_suspicion, 0.85, "Suspicion must remain below 0.85 mid-detection.")
	assert_gt(float(emitted_values.size()), 0.0, "suspicion_changed signal must emit during detection.")

	var text: String = guard.get_state_indicator_text()
	assert_true(text.contains("%") and text.contains("["), "SUSPICIOUS indicator text must show progress bar and percentage: " + text)
	if bar_fill != null:
		assert_true(bar_fill.visible, "SuspicionBarFill must be visible while SUSPICIOUS.")
		assert_gt(bar_fill.scale.x, 0.2, "SuspicionBarFill width must scale with suspicion.")

	# Lose sight briefly -> decays smoothly, does NOT reset instantly
	op.global_position = Vector3(0.0, 0.0, 5.0)
	await wait_seconds(0.22)
	var decayed_suspicion: float = guard.get_suspicion()
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Brief loss of sight must stay SUSPICIOUS.")
	assert_gt(decayed_suspicion, 0.05, "Suspicion must not reset instantaneously.")
	assert_lt(decayed_suspicion, mid_suspicion, "Suspicion must decay smoothly when sight is lost.")

	# Re-enter vision cone -> resumes rising toward 1.0 and ALERT
	op.global_position = Vector3(0.0, 0.0, -4.0)
	await wait_seconds(0.95)
	assert_eq(guard.get_state(), GuardAI.State.ALERT, "Resumed sight must finish filling suspicion to ALERT.")
	assert_approx(guard.get_suspicion(), 1.0, 0.001, "ALERT suspicion must be clamped at 1.0.")

	# Full decay check on another guard
	var guard2: GuardAI = _spawn_guard(Vector3(-8.0, 0.0, 0.0))
	guard2.patrol_speed = 0.0
	guard2.suspicion_to_alert_time = 1.0
	guard2.suspicion_decay_time = 0.2
	op.global_position = Vector3(-8.0, 0.0, -4.0)
	await wait_seconds(0.25)
	assert_eq(guard2.get_state(), GuardAI.State.SUSPICIOUS)
	op.global_position = Vector3(-8.0, 0.0, 6.0)
	await wait_seconds(0.35)
	assert_eq(guard2.get_state(), GuardAI.State.PATROL)
	assert_approx(guard2.get_suspicion(), 0.0, 0.001)
	var bar_fill2: MeshInstance3D = guard2.get_node_or_null("StateIndicator/SuspicionBarFill") as MeshInstance3D
	if bar_fill2 != null:
		assert_false(bar_fill2.visible, "SuspicionBarFill must hide after returning to PATROL.")

