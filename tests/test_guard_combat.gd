extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _geometry_root: Node3D
var _nav_region: NavigationRegion3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	_geometry_root = Node3D.new()
	_fixture_root.add_child(_geometry_root)

	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(50.0, 1.0, 50.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	_geometry_root.add_child(floor_body)

	_nav_region = NavigationRegion3D.new()
	_fixture_root.add_child(_nav_region)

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
	_geometry_root = null
	_nav_region = null
	_world_env = null


func _bake_nav() -> void:
	NavMeshBuilder.bake_region_from_colliders(_nav_region, _geometry_root)


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	_fixture_root.add_child(guard)
	return guard


func _spawn_operative(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	op.apply_profile(profile, _world_env)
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


func _find_first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_first_mesh(child)
		if found != null:
			return found
	return null


func test_guard_health_and_neutralized_disables_collision_vision_and_indicator() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, -3.0))
	var gh: HealthComponent = guard.get_health()
	assert_not_null(gh, "GuardAI must have HealthComponent.")
	assert_approx(gh.get_max_health(), 100.0, 0.01, "Guard must start with 100 HP.")

	var neutralized_events: Array[bool] = []
	guard.neutralized.connect(func(_g: GuardAI, silent: bool) -> void: neutralized_events.append(silent))

	guard.take_damage(100.0, victor)
	assert_true(guard.is_neutralized())
	assert_eq(guard.get_state(), GuardAI.State.NEUTRALIZED)
	assert_eq(neutralized_events.size(), 1)

	var col: CollisionShape3D = guard.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var ray: RayCast3D = guard.get_node_or_null("VisionRay") as RayCast3D
	var ind: Node3D = guard.get_node_or_null("StateIndicator") as Node3D
	assert_true(col.disabled, "NEUTRALIZED guard must disable CollisionShape3D.")
	assert_false(ray.enabled, "NEUTRALIZED guard must disable VisionRay.")
	assert_false(ind.visible, "NEUTRALIZED guard must hide StateIndicator.")
	assert_false(guard.apply_distraction(victor, 15.0), "NEUTRALIZED guard must reject Bluff.")

	await wait_physics_frames(6)
	assert_eq(guard.get_state(), GuardAI.State.NEUTRALIZED, "NEUTRALIZED guard must not detect operative.")

	# ColdCalculationAbility must NOT highlight NEUTRALIZED guard
	var cold: ColdCalculationAbility = victor.get_ability() as ColdCalculationAbility
	cold.transition_duration = 0.05
	cold.trigger()
	var g_mesh: MeshInstance3D = _find_first_mesh(guard.get_visual_root())
	assert_eq(g_mesh.material_overlay, null, "ColdCalculation must skip NEUTRALIZED guards.")
	cold.deactivate(true)


func test_noise_system_alerts_nearby_guards_only() -> void:
	_bake_nav()
	var near_guard: GuardAI = _spawn_guard(Vector3(12.0, 0.0, 0.0))
	var far_guard: GuardAI = _spawn_guard(Vector3(25.0, 0.0, 0.0))
	var ko_guard: GuardAI = _spawn_guard(Vector3(4.0, 0.0, 0.0))
	ko_guard.neutralize_silently()

	var alerted_count: int = NoiseSystem.emit_noise(get_tree(), Vector3(0.0, 0.0, 0.0), 18.0, null)
	assert_eq(alerted_count, 1, "Only the active guard within 18m must be alerted.")
	assert_eq(near_guard.get_state(), GuardAI.State.ALERT)
	assert_eq(far_guard.get_state(), GuardAI.State.PATROL)
	assert_eq(ko_guard.get_state(), GuardAI.State.NEUTRALIZED)


func test_alert_guard_chases_to_firing_range_and_shoots_operative() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.chase_speed = 5.0
	guard.preferred_fire_min_range = 6.0
	guard.preferred_fire_max_range = 10.0
	guard.fire_interval = 0.25
	guard.shot_spread_deg = 0.0
	guard.shot_damage = 18.0

	var op: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, -14.0))
	var shots: Array[float] = []
	guard.shot_fired.connect(func(_t: PlayerCharacter, hit: bool, dmg: float) -> void:
		if hit:
			shots.append(dmg)
	)

	guard.hear_noise(op.global_position, op)
	assert_eq(guard.get_state(), GuardAI.State.ALERT)

	await wait_physics_frames(2)
	await wait_seconds(1.2)

	var dist: float = guard.global_position.distance_to(op.global_position)
	assert_true(dist <= 10.8, "ALERT guard must chase operative into firing range (<= ~10m), got %.2fm." % dist)
	assert_gt(float(shots.size()), 0.0, "ALERT guard with clear LOS must shoot and hit operative.")
	assert_lt(op.get_health().get_current_health(), op.get_health().get_max_health(), "Operative HP must decrease from guard gunfire.")


func test_alert_guard_wall_blocks_shooting_and_retargets_standing_operative() -> void:
	_add_wall(Vector3(0.0, 1.5, -4.0), Vector3(6.0, 3.0, 0.6))
	_bake_nav()

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.fire_interval = 0.2
	guard.shot_spread_deg = 0.0
	guard.chase_speed = 0.0

	var op_a: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, -8.0))
	var shots_fired: Array[bool] = []
	guard.shot_fired.connect(func(_t: PlayerCharacter, _h: bool, _d: float) -> void: shots_fired.append(true))

	guard.hear_noise(op_a.global_position, op_a)
	await wait_seconds(0.45)
	assert_eq(shots_fired.size(), 0, "Wall must prevent guard from shooting through cover.")
	assert_approx(op_a.get_health().get_current_health(), op_a.get_health().get_max_health(), 0.01)

	# Remove wall obstruction by placing standing op_b in clear view, down op_a -> guard must retarget op_b
	var op_b: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(6.0, 0.0, 0.0))
	op_a.take_damage(100.0)
	assert_true(op_a.is_downed())
	await wait_seconds(0.55)
	assert_eq(guard.get_alert_target(), op_b, "Guard must retarget standing operative when previous target is DOWNED.")
	assert_gt(float(shots_fired.size()), 0.0, "Guard must shoot at the new standing target in clear LOS.")

