extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"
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


func test_headbob_footsteps_and_strafe_tilt() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var footsteps: Array[float] = []
	victor.footstep_triggered.connect(func(_ch: PlayerCharacter, noise: float) -> void: footsteps.append(noise))

	await wait_physics_frames(4)
	assert_approx(victor.get_camera_mount_offset().y, 0.0, 0.01, "Idle camera mount offset must sit at 0.")

	# Walk forward to accumulate headbob oscillation & footstep trough (time-based for headless FPS)
	victor.set_touch_move_input(Vector2(0.0, -1.0))
	var saw_nonzero_bob: bool = false
	var walk_start_ms: int = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - walk_start_ms) < 750:
		await wait_process_frames(1)
		if absf(victor.get_camera_mount_offset().y) > 0.01:
			saw_nonzero_bob = true
		if saw_nonzero_bob and not footsteps.is_empty():
			break
	assert_true(saw_nonzero_bob, "Walking on floor must produce headbob vertical oscillation.")
	assert_gt(float(footsteps.size()), 0.0, "Walking must emit at least one footstep_triggered signal.")

	# Strafe right vs left must tilt camera roll in opposite directions
	victor.set_touch_move_input(Vector2(1.0, 0.0))
	await wait_seconds(0.18)
	var right_tilt: float = victor.get_camera_mount_rotation_offset().z
	assert_true(absf(right_tilt) > 0.01, "Strafing right must apply camera roll tilt.")

	victor.set_touch_move_input(Vector2(-1.0, 0.0))
	await wait_seconds(0.28)
	var left_tilt: float = victor.get_camera_mount_rotation_offset().z
	assert_true(absf(left_tilt) > 0.01, "Strafing left must apply camera roll tilt.")
	assert_lt(right_tilt * left_tilt, 0.0, "Left and right strafe tilts must have opposite signs.")

	# Stop moving / deactivate -> offsets reset cleanly
	victor.set_touch_move_input(Vector2.ZERO)
	victor.set_active(false)
	assert_approx(victor.get_camera_mount_offset().length(), 0.0, 0.001, "Deactivating must reset camera mount offset.")
	assert_approx(victor.get_camera_mount_rotation_offset().length(), 0.0, 0.001, "Deactivating must reset camera mount rotation offset.")


func test_recoil_kick_muzzle_flash_light_and_decay() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(6.0, 0.0, 0.0))
	victor.get_combat().fire_cooldown = 0.01
	dan.get_combat().fire_cooldown = 0.01

	var muzzle_light: OmniLight3D = victor.get_muzzle_flash_light()
	assert_not_null(muzzle_light, "PlayerCharacter must have MuzzleFlashLight OmniLight3D.")
	assert_false(muzzle_light.visible, "MuzzleFlashLight must start hidden.")
	assert_false(muzzle_light.shadow_enabled, "MuzzleFlashLight must disable shadows for Mobile perf.")

	assert_true(victor.try_fire_weapon())
	var victor_kick: float = victor.get_recoil_pitch()
	assert_gt(victor_kick, 0.01, "Firing must apply upward recoil kick.")
	assert_true(muzzle_light.visible, "Firing must enable MuzzleFlashLight immediately.")

	assert_true(dan.try_fire_weapon())
	var dan_kick: float = dan.get_recoil_pitch()
	assert_gt(dan_kick, victor_kick, "Dan (lower aim_stability) must have stronger recoil kick than Victor.")

	await wait_seconds(0.12)
	assert_false(muzzle_light.visible, "MuzzleFlashLight must turn off automatically after ~0.05s.")
	await wait_seconds(0.35)
	assert_lt(victor.get_recoil_pitch(), victor_kick * 0.25, "Recoil kick must decay smoothly back to zero.")


func test_screen_shake_on_damage_melee_and_door_breach() -> void:
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0))
	var guard_scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = guard_scene.instantiate() as GuardAI
	guard.position = Vector3(0.0, 0.0, -1.5)
	guard.patrol_speed = 0.0
	guard.combat_enabled = false
	_fixture_root.add_child(guard)
	await wait_physics_frames(2)

	# Damage shake
	var dmg_events: Array[float] = []
	dan.damage_taken.connect(func(_ch: PlayerCharacter, amount: float, _cur: float, _max: float) -> void: dmg_events.append(amount))
	dan.take_damage(15.0)
	assert_eq(dmg_events.size(), 1, "take_damage must emit damage_taken signal.")
	assert_gt(dan.get_shake_remaining(), 0.05, "Taking damage must trigger screen shake.")
	await wait_seconds(0.32)
	assert_approx(dan.get_shake_remaining(), 0.0, 0.01, "Screen shake must decay to 0.")

	# Melee hit shake
	dan.get_combat().melee_cooldown = 0.01
	assert_true(dan.try_melee_attack())
	assert_gt(dan.get_shake_remaining(), 0.05, "Melee hit must trigger screen shake.")
	await wait_seconds(0.28)
	assert_approx(dan.get_shake_remaining(), 0.0, 0.01)

	# JammedDoor breach shake in TestArena
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)
	var switcher: CharacterSwitcher = arena.get_switcher()
	switcher.switch_to_next()
	var start_ms: int = Time.get_ticks_msec()
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < 2500:
		await wait_process_frames(1)
	var arena_dan: PlayerCharacter = switcher.get_active_character()
	var door: JammedDoorInteractable = arena.get_jammed_door()
	assert_true(door.try_interact(arena_dan), "Dan must breach JammedDoor.")
	assert_gt(arena_dan.get_shake_remaining(), 0.1, "Breaching JammedDoor must trigger screen shake.")


func test_damage_vignette_flash_and_low_health_pulse() -> void:
	var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)
	await wait_process_frames(2)

	assert_not_null(hud.get_node_or_null("RootControl/DamageVignette"), "GameHUD must include DamageVignette ColorRect.")
	assert_approx(hud.get_damage_vignette_intensity(), 0.0, 0.01, "Vignette must start invisible at full HP.")

	hud.trigger_damage_vignette(0.85)
	assert_gt(hud.get_damage_vignette_intensity(), 0.7, "Damage flash must spike vignette intensity.")
	await wait_seconds(0.45)
	assert_lt(hud.get_damage_vignette_intensity(), 0.4, "Damage flash must fade out smoothly.")

	# Low HP pulse stays visible even after flash decays
	hud.set_low_health_state(0.2, false)
	await wait_seconds(0.15)
	assert_gt(hud.get_damage_vignette_intensity(), 0.15, "Low HP must maintain pulsing vignette.")

	# DOWNED state keeps strong vignette
	hud.set_low_health_state(0.0, true)
	await wait_seconds(0.15)
	assert_gt(hud.get_damage_vignette_intensity(), 0.35, "DOWNED state must maintain strong vignette pulse.")

	# Restoring HP clears vignette back to 0
	hud.set_low_health_state(1.0, false)
	await wait_seconds(0.55)
	assert_approx(hud.get_damage_vignette_intensity(), 0.0, 0.02, "Full HP must clear vignette intensity to 0.")

