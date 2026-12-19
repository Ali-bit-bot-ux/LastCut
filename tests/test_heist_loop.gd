extends TestCase

const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"
const SAFE_SCENE_PATH: String = "res://scenes/bonus_safe.tscn"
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


func _wait_for_switch(switcher: CharacterSwitcher, max_wait: float = 2.0) -> void:
	var start_ms: int = Time.get_ticks_msec()
	var max_ms: int = int(max_wait * 1000.0)
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < max_ms:
		await wait_process_frames(1)
	assert_false(switcher.is_transitioning())


func test_bonus_safe_victor_silent_3s_crack_vs_dan_loud_smash() -> void:
	var safe_scene: PackedScene = load(SAFE_SCENE_PATH) as PackedScene
	assert_not_null(safe_scene, "bonus_safe.tscn must exist.")
	var safe_v: BonusSafeInteractable = safe_scene.instantiate() as BonusSafeInteractable
	safe_v.position = Vector3(0.0, 0.0, 0.0)
	_fixture_root.add_child(safe_v)
	assert_approx(safe_v.victor_crack_duration, 3.0, 0.01, "Default Victor crack time must be 3.0s.")

	var guard_v: GuardAI = _spawn_guard(Vector3(10.0, 0.0, 0.0))
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 1.5))

	var v_results: Array[Dictionary] = []
	safe_v.bonus_loot_secured.connect(func(_ch: PlayerCharacter, amount: int, was_loud: bool) -> void:
		v_results.append({"amount": amount, "loud": was_loud})
	)

	safe_v.victor_crack_duration = 0.25
	assert_true(safe_v.try_interact(victor), "Victor must start cracking BonusSafe.")
	assert_true(safe_v.is_cracking())
	assert_false(safe_v.is_completed(), "Victor crack must not complete instantly.")

	# Walking away (> 3.5m) cancels silent crack
	victor.global_position = Vector3(0.0, 0.0, 4.5)
	await wait_process_frames(2)
	assert_false(safe_v.is_cracking(), "Walking away must cancel Victor's in-progress crack.")
	assert_false(safe_v.is_completed())

	# Return and complete silent crack
	victor.global_position = Vector3(0.0, 0.0, 1.5)
	assert_true(safe_v.try_interact(victor), "Victor must restart cracking BonusSafe.")
	await wait_seconds(0.35)
	assert_false(safe_v.is_cracking())
	assert_true(safe_v.is_completed(), "Victor crack must complete after duration.")
	assert_eq(v_results.size(), 1)
	var v_amount: int = v_results[0].get("amount", 0) as int
	assert_gt(float(v_amount), 0.0)
	var v_loud: bool = v_results[0].get("loud", true) as bool
	assert_false(v_loud, "Victor crack must be silent.")
	assert_eq(guard_v.get_state(), GuardAI.State.PATROL, "Silent crack must not alert nearby guard.")

	# Dan loud smash on a second safe completes immediately and alerts guard
	var safe_d: BonusSafeInteractable = safe_scene.instantiate() as BonusSafeInteractable
	safe_d.position = Vector3(25.0, 0.0, 0.0)
	_fixture_root.add_child(safe_d)
	var guard_d: GuardAI = _spawn_guard(Vector3(35.0, 0.0, 0.0))
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(25.0, 0.0, 1.5))

	var d_results: Array[Dictionary] = []
	safe_d.bonus_loot_secured.connect(func(_ch: PlayerCharacter, amount: int, was_loud: bool) -> void:
		d_results.append({"amount": amount, "loud": was_loud})
	)

	assert_true(safe_d.try_interact(dan), "Dan must smash BonusSafe immediately.")
	assert_true(safe_d.is_completed(), "Dan smash must complete on the same frame.")
	assert_eq(d_results.size(), 1)
	var d_amount: int = d_results[0].get("amount", 0) as int
	assert_gt(float(d_amount), 0.0)
	var d_loud: bool = d_results[0].get("loud", false) as bool
	assert_true(d_loud, "Dan smash must be loud.")
	assert_eq(guard_d.get_state(), GuardAI.State.ALERT, "Dan loud smash must alert nearby guard.")


func test_pier4_heist_extraction_locked_until_case_and_summary_screens() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(4)

	var safe: BonusSafeInteractable = arena.get_bonus_safe()
	var zone: ExtractionZone = arena.get_extraction_zone()
	var target_case: TargetCaseInteractable = arena.get_target_case()
	var hud: GameHUD = arena.get_hud()
	var switcher: CharacterSwitcher = arena.get_switcher()

	assert_not_null(safe, "TestArena must contain BonusSafe.")
	assert_not_null(zone, "TestArena must contain ExtractionZone.")
	assert_false(zone.is_unlocked(), "ExtractionZone must start locked.")

	# Verify combat buttons are registered in TouchLookArea exclusions
	var look_area: TouchLookArea = hud.get_touch_look_area()
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	for btn: Button in [hud.get_fire_button(), hud.get_reload_button(), hud.get_melee_button()]:
		assert_not_null(btn, "GameHUD must expose combat buttons.")
		var center: Vector2 = btn.get_global_rect().get_center()
		var t: InputEventScreenTouch = InputEventScreenTouch.new()
		t.index = 7
		t.position = center
		t.pressed = true
		var dr: InputEventScreenDrag = InputEventScreenDrag.new()
		dr.index = 7
		dr.position = center + Vector2(25.0, 0.0)
		dr.relative = Vector2(25.0, 0.0)
		look_area.process_touch_event(t)
		look_area.process_touch_event(dr)
	assert_eq(look_deltas.size(), 0, "Combat buttons must be excluded from TouchLookArea.")

	# Entering locked ExtractionZone before securing TargetCase must NOT finish mission
	var victor: PlayerCharacter = switcher.get_active_character()
	victor.global_position = zone.global_position
	await wait_physics_frames(4)
	assert_false(hud.is_mission_end_visible(), "Locked ExtractionZone must not trigger victory.")

	# Move Victor away, silence guard for clean silent test
	var guard: GuardAI = arena.get_guard()
	guard.combat_enabled = false
	guard.neutralize_silently(victor)

	var completions: Array[Dictionary] = []
	arena.mission_completed.connect(func(is_silent: bool, primary_val: int, bonus_sec: bool, bonus_val: int) -> void:
		completions.append({
			"silent": is_silent,
			"primary": primary_val,
			"bonus_sec": bonus_sec,
			"bonus": bonus_val,
		})
	)

	# Secure primary TargetCase -> unlocks ExtractionZone & shows "Выход открыт"
	victor.global_position = target_case.global_position + Vector3(0.0, -target_case.global_position.y, 1.5)
	await wait_physics_frames(2)
	target_case.try_interact(victor)
	assert_true(zone.is_unlocked(), "ExtractionZone must unlock after securing TargetCase.")
	assert_true(hud.get_feedback_text().contains("Выход открыт"), "HUD must announce 'Выход открыт'.")

	# Crack BonusSafe silently as Victor
	victor.global_position = safe.global_position + Vector3(0.0, 0.0, 1.5)
	await wait_physics_frames(2)
	safe.victor_crack_duration = 0.2
	safe.try_interact(victor)
	await wait_seconds(0.3)
	assert_true(safe.is_completed())

	# Enter unlocked ExtractionZone -> Silent Victory Summary
	victor.global_position = zone.global_position
	await wait_physics_frames(4)
	assert_eq(completions.size(), 1)
	var silent_val: bool = completions[0].get("silent", false) as bool
	var bonus_sec_val: bool = completions[0].get("bonus_sec", false) as bool
	assert_true(silent_val)
	assert_true(bonus_sec_val)
	assert_true(hud.is_mission_end_visible())
	assert_true(hud.is_mission_victory())
	var summary: String = hud.get_mission_summary_text()
	assert_true(summary.contains("Тихо"), "Silent summary must contain 'Тихо', got: %s" % summary)
	assert_true(summary.contains("$"), "Summary must display loot values.")

	# Second arena: loud alert & no bonus safe -> Loud Victory Summary
	arena.queue_free()
	await wait_process_frames(2)

	var arena2: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena2)
	await wait_physics_frames(4)
	var v2: PlayerCharacter = arena2.get_switcher().get_active_character()
	arena2.get_guard().combat_enabled = false
	arena2.get_guard().hear_noise(v2.global_position, v2)
	arena2.get_target_case().try_interact(v2)
	v2.global_position = arena2.get_extraction_zone().global_position
	await wait_physics_frames(4)

	assert_true(arena2.get_hud().is_mission_end_visible())
	assert_true(arena2.get_hud().is_mission_victory())
	var loud_summary: String = arena2.get_hud().get_mission_summary_text()
	assert_true(loud_summary.contains("С боем"), "Loud summary must contain 'С боем', got: %s" % loud_summary)
	assert_true(loud_summary.contains("Не взят"), "Summary without safe must contain 'Не взят', got: %s" % loud_summary)

