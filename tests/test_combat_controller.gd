extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	_fixture_root.add_child(floor_body)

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
	_world_env = null


func _spawn_operative(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	op.apply_profile(profile, _world_env)
	op.set_active(true)
	return op


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	guard.patrol_speed = 0.0
	guard.combat_enabled = false
	_fixture_root.add_child(guard)
	return guard


func test_input_actions_register_combat_bindings() -> void:
	InputActions.ensure_registered()
	InputActions.ensure_registered()
	assert_true(InputMap.has_action(InputActions.FIRE_WEAPON))
	assert_true(InputMap.has_action(InputActions.RELOAD_WEAPON))
	assert_true(InputMap.has_action(InputActions.MELEE_ATTACK))

	var has_lmb: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.FIRE_WEAPON):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			has_lmb = true
			assert_eq(ev.device, -1, "FIRE_WEAPON must listen on all devices (-1).")
	assert_true(has_lmb, "FIRE_WEAPON must bind MOUSE_BUTTON_LEFT.")

	var has_r: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.RELOAD_WEAPON):
		if ev is InputEventKey and ((ev as InputEventKey).keycode == KEY_R or (ev as InputEventKey).physical_keycode == KEY_R):
			has_r = true
			assert_eq(ev.device, -1, "RELOAD_WEAPON must listen on all devices (-1).")
	assert_true(has_r, "RELOAD_WEAPON must bind R.")

	var has_v: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.MELEE_ATTACK):
		if ev is InputEventKey and ((ev as InputEventKey).keycode == KEY_V or (ev as InputEventKey).physical_keycode == KEY_V):
			has_v = true
			assert_eq(ev.device, -1, "MELEE_ATTACK must listen on all devices (-1).")
	assert_true(has_v, "MELEE_ATTACK must bind V.")


func test_firearm_spread_differs_by_aim_stability_and_aim_assist_hits_guard() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(-10.0, 0.0, 0.0))

	var vc: CombatController = victor.get_combat()
	var dc: CombatController = dan.get_combat()
	assert_not_null(vc, "PlayerCharacter must have CombatController.")
	assert_not_null(dc, "PlayerCharacter must have CombatController.")

	assert_lt(vc.get_current_spread_deg(), dc.get_current_spread_deg() * 0.3, "Victor must have much tighter spread than Dan.")

	# Guard ~4 degrees off-center at 8m (x = 8 * tan(4 deg) ~= 0.56m) within 6 deg Aim Assist cone
	var target_guard: GuardAI = _spawn_guard(Vector3(0.56, 0.0, -8.0))
	var noise_guard: GuardAI = _spawn_guard(Vector3(10.0, 0.0, 0.0))
	vc.fire_cooldown = 0.01
	vc.max_spread_deg = 0.0 # isolate aim assist check cleanly
	await wait_physics_frames(2)

	assert_true(victor.try_fire_weapon(), "Victor shot must succeed.")
	assert_lt(target_guard.get_health().get_current_health(), 100.0, "Aim assist within 6 deg must hit off-center guard.")
	assert_eq(noise_guard.get_state(), GuardAI.State.ALERT, "Unsuppressed gunshot must alert nearby guard.")


func test_ammo_consumption_and_reload_cycle() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var vc: CombatController = victor.get_combat()
	vc.fire_cooldown = 0.0
	vc.reload_duration = 0.12

	var reload_events: Array[int] = []
	var dry_fire_count: Array[int] = []
	vc.reload_completed.connect(func(mag: int, _res: int) -> void: reload_events.append(mag))
	vc.dry_fire_attempted.connect(func() -> void: dry_fire_count.append(1))

	var cap: int = vc.mag_capacity
	var start_reserve: int = vc.get_reserve_ammo()
	for _i: int in range(cap):
		assert_true(victor.try_fire_weapon(), "Shot within magazine must succeed.")
	assert_eq(vc.get_mag_ammo(), 0)
	assert_false(victor.try_fire_weapon(), "Firing on empty magazine must return false.")
	assert_eq(dry_fire_count.size(), 1, "Empty trigger pull must emit dry_fire_attempted.")

	var hud_scene: PackedScene = load("res://scenes/hud.tscn") as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)
	hud.flash_crosshair(true)
	hud.flash_crosshair(false)

	assert_true(victor.try_reload_weapon(), "Reload must start when magazine is empty.")
	assert_true(vc.is_reloading())
	await wait_seconds(0.22)
	assert_false(vc.is_reloading())
	assert_eq(vc.get_mag_ammo(), cap, "Reload must refill magazine.")
	assert_eq(vc.get_reserve_ammo(), start_reserve - cap, "Reserve must decrease by refilled bullets.")
	assert_eq(reload_events.size(), 1)


func test_melee_frontal_damage_vs_silent_backstab_one_hit() -> void:
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	var bystander: GuardAI = _spawn_guard(Vector3(5.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, -1.6))
	dan.rotation.y = PI # face +Z toward guard
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-12.0, 0.0, 0.0))
	victor.set_active(false)

	dan.get_combat().melee_cooldown = 0.01
	victor.get_combat().melee_cooldown = 0.01

	# Alert guard -> frontal melee uses normal melee_damage (Dan: 55 -> 2 hits to KO 100 HP)
	guard.hear_noise(dan.global_position, dan)
	await wait_physics_frames(2)

	assert_true(dan.try_melee_attack(), "Dan frontal melee hit 1 must connect.")
	assert_false(guard.is_neutralized(), "Frontal hit 1 (55 dmg) must leave guard at 45 HP.")
	assert_approx(guard.get_health().get_current_health(), 45.0, 0.1)

	await wait_seconds(0.05)
	assert_true(dan.try_melee_attack(), "Dan frontal melee hit 2 must KO guard.")
	assert_true(guard.is_neutralized())

	# Frontal hit by Victor on ALERT guard deals 25 dmg (weak, does NOT 1-shot)
	var guard_v: GuardAI = _spawn_guard(Vector3(-12.0, 0.0, -1.6))
	guard_v.hear_noise(victor.global_position, victor)
	victor.set_active(true)
	victor.rotation.y = 0.0 # face -Z toward guard_v (PartnerAI may have turned toward guard)
	dan.set_active(false)
	await wait_physics_frames(2)
	assert_true(victor.try_melee_attack())
	assert_false(guard_v.is_neutralized())
	assert_approx(guard_v.get_health().get_current_health(), 75.0, 0.1)

	# Silent backstab from behind (+Z behind guard facing -Z) on non-ALERT guard -> 1-hit KO for BOTH Victor and Dan!
	var stealth_guard: GuardAI = _spawn_guard(Vector3(20.0, 0.0, 0.0))
	var quiet_bystander: GuardAI = _spawn_guard(Vector3(25.0, 0.0, 0.0))
	victor.global_position = Vector3(20.0, 0.0, 1.5) # behind guard's back (+Z)
	victor.rotation.y = 0.0 # look -Z toward guard's back
	await wait_seconds(0.05)
	await wait_physics_frames(2)
	assert_true(victor.try_melee_attack(), "Victor silent backstab must succeed.")
	assert_true(stealth_guard.is_neutralized(), "Silent backstab must KO non-ALERT guard in 1 hit even for Victor.")
	assert_eq(quiet_bystander.get_state(), GuardAI.State.PATROL, "Silent backstab must NOT alert nearby guard.")

	var stealth_guard_2: GuardAI = _spawn_guard(Vector3(30.0, 0.0, 0.0))
	victor.set_active(false)
	dan.set_active(true)
	dan.global_position = Vector3(30.0, 0.0, 1.5)
	dan.rotation.y = 0.0
	await wait_physics_frames(2)
	assert_true(dan.try_melee_attack(), "Dan silent backstab must succeed.")
	assert_true(stealth_guard_2.is_neutralized(), "Silent backstab must KO non-ALERT guard in 1 hit for Dan.")
	assert_eq(bystander.get_state(), GuardAI.State.PATROL, "Melee combat must stay quiet relative to bystanders.")
