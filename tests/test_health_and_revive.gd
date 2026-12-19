extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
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
	box.size = Vector3(40.0, 1.0, 40.0)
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
	return op


func _wait_for_switch(switcher: CharacterSwitcher, max_wait: float = 2.0) -> void:
	var start_ms: int = Time.get_ticks_msec()
	var max_ms: int = int(max_wait * 1000.0)
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < max_ms:
		await wait_process_frames(1)
	assert_false(switcher.is_transitioning(), "CharacterSwitcher transition should finish cleanly.")


func test_health_component_downed_bleedout_and_revive_50_percent() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(5.0, 0.0, 0.0))

	var vh: HealthComponent = victor.get_health()
	var dh: HealthComponent = dan.get_health()
	assert_not_null(vh, "PlayerCharacter must have HealthComponent.")
	assert_not_null(dh, "PlayerCharacter must have HealthComponent.")
	assert_approx(vh.get_max_health(), 75.0, 0.01)
	assert_approx(vh.get_current_health(), 75.0, 0.01)
	assert_approx(dh.get_max_health(), 120.0, 0.01)
	assert_approx(dh.get_current_health(), 120.0, 0.01)

	# Lethal damage puts Victor into DOWNED with 30s bleedout (not dead)
	victor.take_damage(90.0)
	assert_true(victor.is_downed(), "Lethal hit must put operative in DOWNED.")
	assert_false(victor.is_dead(), "DOWNED operative must not be instantly dead.")
	assert_gt(victor.get_bleedout_remaining(), 29.0, "Default bleedout timer must be 30s.")

	# Revive restores 50% of max HP (37.5 for Victor)
	assert_true(victor.revive(), "Revive must succeed on DOWNED operative.")
	assert_false(victor.is_downed())
	assert_approx(vh.get_current_health(), 37.5, 0.05, "Revive must restore 50% HP for Victor.")

	# Dan lethal damage + revive restores 60 HP
	dan.take_damage(150.0)
	assert_true(dan.is_downed())
	assert_true(dan.revive())
	assert_approx(dh.get_current_health(), 60.0, 0.05, "Revive must restore 50% HP for Dan.")

	# Bleedout expiration emits depleted and marks dead
	vh.configure(75.0, true, 0.2)
	var depleted_fired: Array[bool] = []
	vh.depleted.connect(func() -> void: depleted_fired.append(true))
	victor.take_damage(100.0)
	assert_true(victor.is_downed())
	await wait_seconds(0.32)
	assert_true(victor.is_dead(), "Expired bleedout must mark operative dead.")
	assert_eq(depleted_fired.size(), 1, "depleted signal must fire once on bleedout.")


func test_active_downed_auto_switches_to_teammate_and_blocks_switch_back() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(4.0, 0.0, 0.0))

	var switcher: CharacterSwitcher = CharacterSwitcher.new()
	_fixture_root.add_child(switcher)
	var roster: Array[PlayerCharacter] = [victor, dan]
	switcher.setup(roster, 0)
	assert_true(victor.is_active())

	# Down active Victor -> must auto-switch to Dan
	victor.take_damage(80.0)
	assert_true(victor.is_downed())
	assert_true(switcher.is_transitioning(), "Downing active operative must trigger auto-switch to ally.")
	await _wait_for_switch(switcher)
	assert_eq(switcher.get_active_character(), dan, "Control must switch to standing Dan.")
	assert_true(dan.is_active())

	# Cannot switch back to downed Victor
	assert_false(switcher.switch_to_next(), "Must block switching back to DOWNED teammate.")

	# Too far (> 2.5m) -> revive fails
	dan.global_position = Vector3(3.2, 0.0, 0.0)
	await wait_physics_frames(2)
	assert_eq(dan.find_revivable_teammate(), null, "Downed teammate beyond 2.5m must not be revivable.")
	assert_false(dan.try_interact_or_revive())
	assert_true(victor.is_downed())

	# Move within 2.5m -> revive succeeds and restores 50% HP
	dan.global_position = Vector3(2.0, 0.0, 0.0)
	await wait_physics_frames(2)
	assert_eq(dan.find_revivable_teammate(), victor, "Downed teammate within 2.5m must be revivable.")
	assert_true(dan.try_interact_or_revive(), "Interaction button/E must revive downed teammate.")
	assert_false(victor.is_downed())
	assert_approx(victor.get_health().get_current_health(), 37.5, 0.05)

	# Now switching back to Victor works again
	assert_true(switcher.switch_to_next(), "Revived teammate must be switchable again.")
	await _wait_for_switch(switcher)
	assert_eq(switcher.get_active_character(), victor)


func test_both_downed_or_bleedout_emits_mission_failed() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(3)

	var failed_reasons: Array[String] = []
	arena.mission_failed.connect(func(reason: String) -> void: failed_reasons.append(reason))

	var switcher: CharacterSwitcher = arena.get_switcher()
	var hud: GameHUD = arena.get_hud()
	var victor: PlayerCharacter = switcher.get_active_character()
	switcher.switch_to_next()
	await _wait_for_switch(switcher)
	var dan: PlayerCharacter = switcher.get_active_character()

	# Both downed -> mission_failed
	victor.take_damage(100.0)
	assert_eq(failed_reasons.size(), 0, "One operative DOWNED must not fail mission yet.")
	dan.take_damage(200.0)
	assert_eq(failed_reasons.size(), 1, "Both operatives DOWNED must emit mission_failed.")
	assert_true(hud.is_mission_end_visible(), "HUD must display mission end screen on failure.")
	assert_false(hud.is_mission_victory(), "Failure screen must report victory = false.")

	# Second arena: single downed operative bleedout expiration -> mission_failed
	arena.queue_free()
	await wait_process_frames(2)

	var arena2: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena2)
	await wait_physics_frames(3)
	var failed_2: Array[String] = []
	arena2.mission_failed.connect(func(reason: String) -> void: failed_2.append(reason))

	var v2: PlayerCharacter = arena2.get_switcher().get_active_character()
	v2.get_health().configure(75.0, true, 0.2)
	v2.take_damage(100.0)
	await wait_seconds(0.32)
	assert_eq(failed_2.size(), 1, "Bleedout expiration must emit mission_failed.")
	assert_true(arena2.get_hud().is_mission_end_visible())
	assert_false(arena2.get_hud().is_mission_victory())

