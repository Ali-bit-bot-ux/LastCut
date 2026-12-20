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
	guard.combat_enabled = false
	_fixture_root.add_child(guard)
	return guard


func test_heist_plan_data_defaults_and_sanitize() -> void:
	var plan: HeistPlanData = HeistPlanData.new()
	assert_eq(plan.starting_character_id, &"victor")
	assert_eq(plan.partner_instruction, HeistPlanData.PartnerInstruction.FOLLOW)
	assert_eq(plan.approach, HeistPlanData.Approach.SILENT)
	assert_eq(plan.get_partner_character_id(), &"dan")
	assert_true(plan.is_auto_bluff_allowed(), "AUTO_BLUFF must be allowed when Dan is partner.")

	# Switching starter to Dan means partner is Victor -> AUTO_BLUFF invalid
	plan.starting_character_id = &"dan"
	plan.partner_instruction = HeistPlanData.PartnerInstruction.AUTO_BLUFF
	assert_eq(plan.get_partner_character_id(), &"victor")
	assert_false(plan.is_auto_bluff_allowed(), "AUTO_BLUFF must be disallowed when Victor is partner.")
	plan.sanitize()
	assert_eq(plan.partner_instruction, HeistPlanData.PartnerInstruction.FOLLOW, "sanitize() must reset invalid AUTO_BLUFF to FOLLOW.")


func test_move_to_point_navigates_switches_to_hold_and_emits_arrival() -> void:
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 2.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	var target: Vector3 = Vector3(7.0, 0.0, 2.0)

	var arrivals: Array[String] = []
	dan_ai.tactical_point_reached.connect(func(_ch: PlayerCharacter, label: String) -> void:
		arrivals.append(label)
	)

	dan_ai.assign_move_to_point(target, "Дверь хранилища")
	await wait_physics_frames(4)
	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.MOVING_TO_POINT)
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: Идет к точке")

	for _i: int in range(180):
		await wait_physics_frames(1)
		if dan_ai.has_reached_tactical_point():
			break

	assert_true(dan_ai.has_reached_tactical_point(), "Partner must reach tactical point via NavMesh.")
	assert_lt(dan.global_position.distance_to(target), 1.35)
	assert_eq(arrivals.size(), 1)
	assert_eq(arrivals[0], "Дверь хранилища")
	assert_eq(dan_ai.get_order(), PartnerAI.Order.HOLD)
	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.HOLDING)
	assert_lt(Vector2(dan.velocity.x, dan.velocity.z).length(), 0.1)


func test_auto_bluff_moves_waits_for_patrol_and_triggers_bluff() -> void:
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-8.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 4.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	var guard: GuardAI = _spawn_guard(Vector3(6.0, 0.0, -10.0))

	var bluffs: Array[GuardAI] = []
	dan_ai.auto_bluff_triggered.connect(func(_ch: PlayerCharacter, g: GuardAI) -> void:
		bluffs.append(g)
	)

	var bluff_pt: Vector3 = Vector3(6.0, 0.0, 0.0)
	dan_ai.assign_auto_bluff(bluff_pt, "Патруль (Блеф)")
	for _i: int in range(200):
		await wait_physics_frames(1)
		if dan_ai.has_reached_tactical_point():
			break

	assert_true(dan_ai.has_reached_tactical_point(), "Dan must reach AUTO_BLUFF point.")
	await wait_physics_frames(3)
	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.WAITING_FOR_BLUFF)
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: Ждет патруль")
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Guard > 7m away must not be bluffed yet.")
	assert_eq(bluffs.size(), 0)

	# Move guard within 7m patrol radius
	guard.global_position = Vector3(6.0, 0.0, -4.5)
	await wait_physics_frames(6)
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Dan must auto-apply Bluff once guard enters 7m.")
	assert_true(dan_ai.is_bluff_hold_active())
	assert_eq(dan_ai.get_order(), PartnerAI.Order.HOLD)
	assert_eq(bluffs.size(), 1)
	assert_eq(bluffs[0], guard)


func test_player_g_override_and_switch_cancel_tactical_plan() -> void:
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 2.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()

	dan_ai.assign_move_to_point(Vector3(10.0, 0.0, 2.0), "Точка")
	await wait_physics_frames(3)
	assert_eq(dan_ai.get_order(), PartnerAI.Order.MOVE_TO_POINT)

	# G override cancels tactical point -> FOLLOW
	var next_order: PartnerAI.Order = dan_ai.toggle_order()
	assert_eq(next_order, PartnerAI.Order.FOLLOW)
	assert_eq(dan_ai.get_tactical_target(), Vector3.INF)

	# Switching control onto Dan cancels any active tactical plan
	dan_ai.assign_move_to_point(Vector3(10.0, 0.0, 2.0), "Точка")
	dan.set_active(true)
	assert_eq(dan_ai.get_order(), PartnerAI.Order.FOLLOW)
	assert_eq(dan_ai.get_tactical_target(), Vector3.INF)

	# DOWNED clears tactical plan cleanly so revive returns to FOLLOW
	dan.set_active(false)
	dan_ai.assign_move_to_point(Vector3(10.0, 0.0, 2.0), "Точка")
	dan.take_damage(500.0, null)
	assert_eq(dan_ai.get_order(), PartnerAI.Order.FOLLOW)
	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.DISABLED)

	# assign_auto_bluff on Victor falls back safely to MOVE_TO_POINT
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-2.0, 0.0, 0.0), false)
	victor.get_partner_ai().assign_auto_bluff(Vector3(4.0, 0.0, 0.0), "Точка")
	assert_eq(victor.get_partner_ai().get_order(), PartnerAI.Order.MOVE_TO_POINT)


func test_combat_loadout_modifiers_silent_vs_loud() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), true)
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 10.0))
	await wait_physics_frames(2)

	# SILENT: -30% reserve ammo (24 * 0.7 = 17), quiet 4.5m noise radius
	var cc: CombatController = victor.get_combat()
	cc.apply_loadout_modifiers(0.7, 4.5)
	assert_eq(cc.get_reserve_ammo(), 17)
	assert_approx(cc.gunshot_noise_radius, 4.5, 0.01)
	assert_true(cc.try_fire())
	await wait_physics_frames(3)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Silent shot (4.5m) must not alert guard at 10m.")

	# LOUD: +30% reserve ammo (24 * 1.3 = 31), loud 18.0m noise radius
	cc.apply_loadout_modifiers(1.3, 18.0)
	assert_eq(cc.get_reserve_ammo(), 31)
	assert_approx(cc.gunshot_noise_radius, 18.0, 0.01)
	await wait_seconds(0.3)
	assert_true(cc.try_fire())
	await wait_physics_frames(3)
	assert_eq(guard.get_state(), GuardAI.State.ALERT, "Loud shot (18m) must alert guard at 10m.")

