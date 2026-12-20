extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _nav_region: NavigationRegion3D
var _geometry_root: Node3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	_geometry_root = Node3D.new()
	_fixture_root.add_child(_geometry_root)

	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	_geometry_root.add_child(floor_body)

	_nav_region = NavigationRegion3D.new()
	_fixture_root.add_child(_nav_region)
	NavMeshBuilder.bake_region_from_colliders(_nav_region, _geometry_root)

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
	_nav_region = null
	_geometry_root = null
	_world_env = null


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	guard.patrol_speed = 0.0
	_fixture_root.add_child(guard)
	return guard


func _spawn_player(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var player: PlayerCharacter = scene.instantiate() as PlayerCharacter
	player.position = pos
	_fixture_root.add_child(player)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	player.apply_profile(profile, _world_env)
	return player


func test_bluff_out_of_range_and_alert_guard_rejected() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, 7.8))
	dan.set_active(true)
	var bluff: BluffAbility = dan.get_ability() as BluffAbility
	assert_approx(bluff.bluff_radius, 7.0, 0.001, "Default Bluff radius must be 7.0m.")

	# Too far (> 7.0m)
	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Bluff beyond 7m must not distract guard.")

	# 5.8m (formerly out of 4m range) must succeed at 7.0m radius
	dan.global_position = Vector3(0.0, 0.0, 5.8)
	await wait_physics_frames(2)
	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Bluff at 5.8m must succeed with 7m radius.")

	# Fresh guard in ALERT must reject Bluff
	var alert_guard: GuardAI = _spawn_guard(Vector3(12.0, 0.0, 0.0))
	alert_guard.suspicion_to_alert_time = 0.15
	dan.global_position = Vector3(12.0, 0.0, -2.5)
	await wait_seconds(0.28)
	assert_eq(alert_guard.get_state(), GuardAI.State.ALERT)

	# Bluff must fail against ALERT guard
	dan.trigger_ability()
	assert_eq(alert_guard.get_state(), GuardAI.State.ALERT, "Bluff must fail against ALERT guard.")


func test_bluff_works_in_suspicious_state_and_resets_suspicion() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.suspicion_to_alert_time = 1.2
	guard.vision_range = 9.0
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, -5.5))
	dan.set_active(true)

	await wait_seconds(0.45)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Guard must be SUSPICIOUS before Bluff.")
	assert_gt(guard.get_suspicion(), 0.25, "Guard suspicion must have accumulated.")

	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Bluff must distract a SUSPICIOUS guard.")
	assert_approx(guard.get_suspicion(), 0.0, 0.001, "Bluff must reset suspicion to 0.0 immediately.")
	assert_gt(guard.get_distraction_time_left(), 14.0, "Bluff must distract for 15 seconds.")


func test_bluff_availability_detection_and_hud_highlight() -> void:
	var hud_scene: PackedScene = load("res://scenes/hud.tscn") as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)

	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.suspicion_to_alert_time = 1.2
	guard.vision_range = 9.0
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, 8.5))
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(-12.0, 0.0, 12.0))
	dan.set_active(true)
	var bluff: BluffAbility = dan.get_ability() as BluffAbility
	hud.bind_character(dan.profile, bluff)

	# Out of range (8.5m > 7.0m)
	await wait_process_frames(2)
	assert_false(bluff.is_target_available(), "Bluff must not be available at 8.5m.")
	assert_false(hud.is_ability_highlighted(), "HUD button must not be highlighted out of range.")

	# Inside range (6.2m <= 7.0m) against PATROL guard
	dan.global_position = Vector3(0.0, 0.0, 6.2)
	await wait_process_frames(2)
	assert_true(bluff.is_target_available(), "Bluff must be available at 6.2m against PATROL guard.")
	assert_true(hud.is_ability_highlighted(), "HUD button must highlight when Bluff is available.")
	assert_true(hud.get_ability_hint_text().contains("Блеф доступен"), "HUD hint must say 'Блеф доступен'.")
	assert_true(hud.get_ability_button().text.contains("Блеф доступен"), "Ability button text must show 'Блеф доступен'.")

	# Inside range against SUSPICIOUS guard -> still available
	dan.global_position = Vector3(0.0, 0.0, -5.5)
	await wait_seconds(0.25)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS)
	assert_true(bluff.is_target_available(), "Bluff must stay available while guard is SUSPICIOUS.")
	assert_true(hud.is_ability_highlighted())

	# Trigger Bluff -> guard becomes DISTRACTED -> no longer newly bluffable
	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED)
	assert_false(bluff.is_target_available(), "Already DISTRACTED guard must not keep Bluff prompt highlighted.")
	assert_false(hud.is_ability_highlighted(), "HUD highlight must clear once guard is DISTRACTED.")

	# ALERT guard must not highlight Bluff
	var guard2: GuardAI = _spawn_guard(Vector3(12.0, 0.0, 0.0))
	guard2.suspicion_to_alert_time = 0.12
	dan.global_position = Vector3(12.0, 0.0, -3.0)
	await wait_seconds(0.25)
	assert_eq(guard2.get_state(), GuardAI.State.ALERT)
	assert_false(bluff.is_target_available(), "ALERT guard must not highlight Bluff.")
	assert_false(hud.is_ability_highlighted())

	# Rebinding HUD to Victor clears highlight cleanly even if Dan stands near a PATROL guard
	var guard3: GuardAI = _spawn_guard(Vector3(-12.0, 0.0, 0.0))
	dan.global_position = Vector3(-12.0, 0.0, 4.0)
	await wait_process_frames(2)
	assert_true(bluff.is_target_available())
	assert_true(hud.is_ability_highlighted())

	hud.bind_character(victor.profile, victor.get_ability())
	assert_false(hud.is_ability_highlighted(), "Rebinding HUD to Victor must clear Bluff highlight.")
	assert_eq(bluff.availability_changed.get_connections().size(), 0, "Old ability availability_changed must disconnect.")
	assert_eq(guard3.get_state(), GuardAI.State.PATROL)


func test_bluff_persists_after_switch_to_victor_and_ignores_rear() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.turn_speed = 25.0
	# Dan stands behind guard initially (+Z) within 4m (3.0m)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, 3.0))
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(-8.0, 0.0, 6.0))

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [dan, victor]
	switcher.setup(roster, 0)

	# Activate Bluff as Dan
	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Bluff within 4m must set guard DISTRACTED.")
	assert_gt(guard.get_distraction_time_left(), 14.0, "Default Bluff duration must be 15 seconds.")
	assert_eq(guard.get_distraction_source(), dan)

	# Wait briefly so guard turns to face Dan (+Z)
	await wait_physics_frames(15)
	var forward_after_turn: Vector3 = -guard.global_transform.basis.z
	assert_gt(forward_after_turn.z, 0.8, "Guard must turn to face Dan (+Z).")

	# CRITICAL: Switch control from Dan -> Victor
	assert_true(switcher.switch_to_next())
	await wait_seconds(1.0)
	assert_true(victor.is_active())
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Guard must remain DISTRACTED after switching to Victor.")
	assert_eq(guard.get_distraction_source(), dan, "Guard must keep watching Dan.")

	# Move Victor directly BEHIND guard's back (-Z) while guard watches Dan (+Z)
	victor.global_position = Vector3(0.0, 0.0, -2.5)
	await wait_physics_frames(20)
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Distracted guard must ignore Victor behind its back.")

	# Move Victor straight into guard's narrow front gaze between guard and Dan
	victor.global_position = Vector3(0.0, 0.0, 1.5)
	await wait_physics_frames(6)
	assert_eq(guard.get_state(), GuardAI.State.ALERT, "Walking straight into guard's front gaze must trigger ALERT.")


func test_bluff_timer_expires_back_to_patrol() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.vision_range = 1.5
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, 2.5))
	assert_true(guard.apply_distraction(dan, 0.25))
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED)

	await wait_seconds(0.45)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Expired distraction must return guard to PATROL.")


func test_bluff_retrigger_out_of_range_keeps_active_state() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.0, 0.0, 2.5))
	dan.set_active(true)
	var bluff: BluffAbility = dan.get_ability() as BluffAbility

	var emitted_states: Array[bool] = []
	bluff.state_changed.connect(func(active: bool, _text: String) -> void: emitted_states.append(active))

	dan.trigger_ability()
	assert_true(bluff.is_active)
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED)

	# Move out of range and re-trigger Bluff while guard is still distracted
	emitted_states.clear()
	dan.global_position = Vector3(0.0, 0.0, 8.0)
	dan.trigger_ability()
	assert_true(bluff.is_active, "Active Bluff state must stay true when re-trigger fails out of range.")
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED)
	assert_gt(float(emitted_states.size()), 0.0)
	assert_true(emitted_states[emitted_states.size() - 1], "state_changed must not emit false while distraction is active.")
