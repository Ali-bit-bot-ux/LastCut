extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _geometry_root: Node3D
var _nav_region: NavigationRegion3D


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
	NavMeshBuilder.bake_region_from_colliders(_nav_region, _geometry_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_geometry_root = null
	_nav_region = null


func _spawn_operative(profile_path: String, pos: Vector3, active: bool) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	op.apply_profile(profile, null)
	op.set_active(active)
	return op


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	guard.patrol_speed = 0.0
	guard.chase_speed = 0.0
	guard.combat_enabled = false
	_fixture_root.add_child(guard)
	return guard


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


func test_partner_ignores_non_alert_and_occluded_guards() -> void:
	var _dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(-5.0, 0.0, 0.0), true)
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), false)
	var victor_ai: PartnerAI = victor.get_partner_ai()
	var shots: Array[int] = [0]
	victor_ai.assist_fired.connect(func(_t: GuardAI, _hit: bool, _dmg: float) -> void:
		shots[0] += 1
	)

	# 1. PATROL guard at 6m — must NOT trigger combat assist
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -6.0))
	await wait_seconds(0.45)
	assert_ne(victor_ai.get_runtime_state(), PartnerAI.RuntimeState.COMBAT_ASSIST, "PATROL guard must not trigger COMBAT_ASSIST.")
	assert_eq(shots[0], 0)

	# 2. ALERT guard at 6m behind solid wall — must NOT shoot through wall
	var wall: StaticBody3D = _add_wall(Vector3(0.0, 1.5, -3.0), Vector3(6.0, 3.0, 0.5))
	await wait_physics_frames(2)
	guard.hear_noise(Vector3(0.0, 0.0, 0.0), victor)
	assert_eq(guard.get_state(), GuardAI.State.ALERT)
	await wait_seconds(0.45)
	assert_ne(victor_ai.get_runtime_state(), PartnerAI.RuntimeState.COMBAT_ASSIST, "Occluded ALERT guard must not trigger COMBAT_ASSIST.")
	assert_eq(shots[0], 0)

	# 3. ALERT guard beyond 14m without wall — must NOT shoot
	guard.global_position = Vector3(0.0, 0.0, -18.0)
	wall.queue_free()
	await wait_physics_frames(2)
	await wait_seconds(0.45)
	assert_ne(victor_ai.get_runtime_state(), PartnerAI.RuntimeState.COMBAT_ASSIST, "ALERT guard beyond 14m must not trigger COMBAT_ASSIST.")
	assert_eq(shots[0], 0)


func test_inactive_victor_fires_accurately_with_softened_damage_and_holds_distance() -> void:
	var _dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(-12.0, 0.0, 0.0), true)
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), false)
	var victor_ai: PartnerAI = victor.get_partner_ai()
	victor_ai.victor_spread_deg = 0.0
	var mag_before: int = victor.get_combat().get_mag_ammo()
	var victor_start: Vector3 = victor.global_position

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -8.0))
	var hp_before: float = guard.get_health().get_current_health()
	guard.hear_noise(Vector3(0.0, 0.0, 0.0), victor)

	var fired_data: Array[float] = [0.0, 0.0]
	victor_ai.assist_fired.connect(func(_t: GuardAI, hit: bool, dmg: float) -> void:
		fired_data[0] += 1.0
		if hit:
			fired_data[1] += dmg
	)

	await wait_seconds(0.55)
	assert_eq(victor_ai.get_runtime_state(), PartnerAI.RuntimeState.COMBAT_ASSIST)
	assert_eq(victor_ai.get_hud_status_text(), "Напарник: В бою")
	assert_gt(fired_data[0], 0.5, "Inactive Victor must fire at visible ALERT guard.")
	var expected_dmg: float = victor.get_combat().fire_damage * 0.6
	assert_approx(hp_before - guard.get_health().get_current_health(), expected_dmg, 0.5, "Victor assist shot must deal ~60% player damage.")
	assert_approx(fired_data[1], expected_dmg, 0.5)
	assert_eq(victor.get_combat().get_mag_ammo(), mag_before, "Partner assist fire must not consume player magazine.")
	assert_lt(victor.global_position.distance_to(victor_start), 0.15, "Inactive Victor must hold distance during combat assist.")


func test_inactive_dan_melee_under_3m_and_suppressive_fire_beyond_3m() -> void:
	# Case A: Dan melee attack when ALERT guard is < 3.0m away
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-12.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	dan_ai.dan_spread_deg = 0.0

	var close_guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -2.2))
	var close_hp_before: float = close_guard.get_health().get_current_health()
	close_guard.hear_noise(Vector3(0.0, 0.0, 0.0), dan)

	var melee_hits: Array[float] = [0.0, 0.0]
	var ranged_hits: Array[float] = [0.0]
	dan_ai.assist_melee_performed.connect(func(_t: GuardAI, dmg: float) -> void:
		melee_hits[0] += 1.0
		melee_hits[1] += dmg
	)
	dan_ai.assist_fired.connect(func(_t: GuardAI, _hit: bool, _dmg: float) -> void:
		ranged_hits[0] += 1.0
	)

	await wait_seconds(0.5)
	assert_gt(melee_hits[0], 0.5, "Inactive Dan must melee ALERT guard closer than 3m.")
	assert_approx(close_hp_before - close_guard.get_health().get_current_health(), dan.profile.melee_damage, 0.5)
	assert_eq(int(ranged_hits[0]), 0, "Dan must prefer melee over shooting when closer than 3m.")

	close_guard.neutralize_silently(null)
	await wait_physics_frames(2)

	# Case B: Dan suppressive fire when ALERT guard is >= 3.0m away
	var far_guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -7.5))
	far_guard.max_health = 100.0
	far_guard.get_health().configure(100.0, false, 0.1)
	far_guard.hear_noise(Vector3(0.0, 0.0, 0.0), dan)

	var far_shots: Array[float] = [0.0]
	dan_ai.assist_fired.connect(func(_t: GuardAI, _hit: bool, _dmg: float) -> void:
		far_shots[0] += 1.0
	)

	await wait_seconds(2.1)
	assert_gt(far_shots[0], 1.5, "Dan must fire suppressively at ~0.9s cadence beyond 3m.")
	var expected_min_dmg: float = dan.get_combat().fire_damage * 0.6 * 1.5
	assert_lt(far_guard.get_health().get_current_health(), 100.0 - expected_min_dmg * 0.5, "Dan suppressive fire must damage ALERT guard.")


func test_downed_partner_does_not_assist_in_combat() -> void:
	var _dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(-12.0, 0.0, 0.0), true)
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), false)
	var victor_ai: PartnerAI = victor.get_partner_ai()
	victor_ai.victor_spread_deg = 0.0

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -6.0))
	guard.hear_noise(Vector3(0.0, 0.0, 0.0), victor)
	victor.take_damage(500.0, null)
	assert_true(victor.is_downed())

	var shots: Array[int] = [0]
	victor_ai.assist_fired.connect(func(_t: GuardAI, _hit: bool, _dmg: float) -> void:
		shots[0] += 1
	)

	await wait_seconds(0.6)
	assert_eq(shots[0], 0, "DOWNED partner must never fire.")
	assert_eq(victor_ai.get_runtime_state(), PartnerAI.RuntimeState.DISABLED)


func test_dan_does_not_melee_guard_on_upper_floor() -> void:
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-12.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	dan_ai.dan_spread_deg = 0.0

	# Guard directly above/close horizontally (2.0m horiz, 3.6m vertical gap like Pier4 balcony)
	var upper_guard: GuardAI = _spawn_guard(Vector3(0.0, 3.6, -2.0))
	upper_guard.hear_noise(Vector3(0.0, 0.0, 0.0), dan)

	var melee_count: Array[int] = [0]
	var shot_count: Array[int] = [0]
	dan_ai.assist_melee_performed.connect(func(_t: GuardAI, _dmg: float) -> void:
		melee_count[0] += 1
	)
	dan_ai.assist_fired.connect(func(_t: GuardAI, _hit: bool, _dmg: float) -> void:
		shot_count[0] += 1
	)

	await wait_seconds(0.55)
	assert_eq(melee_count[0], 0, "Dan must not melee an ALERT guard 3.6m vertically above him.")
	assert_gt(shot_count[0], 0.5, "Dan must shoot instead of melee when vertical gap exceeds 1.8m.")

