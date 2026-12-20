extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _audio: AudioManager = null
var _sfx_events: Array[StringName] = []


func before_each() -> void:
	_sfx_events.clear()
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

	_audio = AudioManager.get_instance(get_tree())
	if _audio != null:
		_audio.set_muted(true)
		_audio.sfx_played.connect(_on_sfx_played)


func after_each() -> void:
	if _audio != null and is_instance_valid(_audio):
		if _audio.sfx_played.is_connected(_on_sfx_played):
			_audio.sfx_played.disconnect(_on_sfx_played)
		_audio.set_muted(false)
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _on_sfx_played(sound_id: StringName, _vol: float) -> void:
	_sfx_events.append(sound_id)


func _spawn_operative(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	op.apply_profile(profile, null)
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


func test_input_actions_bind_crouch_and_jump() -> void:
	InputActions.ensure_registered()
	assert_true(InputMap.has_action(InputActions.CROUCH))
	assert_true(InputMap.has_action(InputActions.JUMP))

	var has_ctrl: bool = false
	var has_c: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.CROUCH):
		if ev is InputEventKey:
			var ke: InputEventKey = ev as InputEventKey
			if ke.keycode == KEY_CTRL or ke.physical_keycode == KEY_CTRL:
				has_ctrl = true
			if ke.keycode == KEY_C or ke.physical_keycode == KEY_C:
				has_c = true
			assert_eq(ke.device, -1)
	assert_true(has_ctrl, "CROUCH must bind KEY_CTRL.")
	assert_true(has_c, "CROUCH must bind KEY_C.")

	var has_space: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.JUMP):
		if ev is InputEventKey:
			var ke: InputEventKey = ev as InputEventKey
			if ke.keycode == KEY_SPACE or ke.physical_keycode == KEY_SPACE:
				has_space = true
			assert_eq(ke.device, -1)
	assert_true(has_space, "JUMP must bind KEY_SPACE.")


func test_crouch_height_capsule_isolation_speed_noise_ceiling_and_guard_range() -> void:
	var op1: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(-6.0, 0.0, 0.0))
	var op2: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(6.0, 0.0, 0.0))
	var col1: CollisionShape3D = op1.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var col2: CollisionShape3D = op2.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var head1: Node3D = op1.get_node_or_null("HeadPivot") as Node3D

	assert_false(op1.is_crouching())
	var standing_noise: float = op1.get_effective_noise_level()
	assert_true(op1.toggle_crouch())
	assert_true(op1.is_crouching())
	await wait_seconds(0.24)
	assert_lt(head1.position.y, 1.15, "Crouched camera height must drop near 1.02m.")
	assert_lt((col1.shape as CapsuleShape3D).height, 1.25, "Crouched capsule must shrink near 1.15m.")
	assert_gt((col2.shape as CapsuleShape3D).height, 1.7, "Second operative capsule must remain independent.")
	assert_lt(op1.get_effective_noise_level(), standing_noise * 0.5, "Crouching must noticeably reduce noise level.")

	# Speed comparison: crouched vs standing
	op1.set_touch_move_input(Vector2(0.0, -1.0))
	op2.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(20)
	var dist_crouched: float = absf(op1.global_position.z)
	var dist_standing: float = absf(op2.global_position.z)
	assert_lt(dist_crouched, dist_standing * 0.72, "Crouched walk must be slower than standing.")
	op1.set_touch_move_input(Vector2.ZERO)
	op2.set_touch_move_input(Vector2.ZERO)

	# Low ceiling blocks standing up
	var ceiling: StaticBody3D = StaticBody3D.new()
	var c_shape: CollisionShape3D = CollisionShape3D.new()
	var c_box: BoxShape3D = BoxShape3D.new()
	c_box.size = Vector3(2.0, 0.3, 2.0)
	c_shape.shape = c_box
	ceiling.position = Vector3(op1.global_position.x, 1.5, op1.global_position.z)
	ceiling.add_child(c_shape)
	_fixture_root.add_child(ceiling)
	await wait_physics_frames(2)
	assert_false(op1.set_crouching(false), "Low ceiling must block standing up.")
	assert_false(op1.try_jump(), "Low ceiling must block jumping out of crouch.")
	assert_true(op1.is_crouching())
	ceiling.queue_free()
	await wait_physics_frames(2)
	assert_true(op1.set_crouching(false), "Clear ceiling must allow standing up.")

	# Guard detection range shrinks when operative crouches (7.5m < 9.0m, but > 9.0 * 0.62 = 5.58m)
	var guard: GuardAI = _spawn_guard(Vector3(25.0, 0.0, 0.0))
	guard.vision_range = 9.0
	guard.suspicion_to_alert_time = 1.5
	op2.set_active(false)
	op1.global_position = Vector3(25.0, 0.0, -7.5)
	assert_true(op1.set_crouching(true, true))
	await wait_physics_frames(6)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Crouched operative at 7.5m must stay undetected.")
	assert_true(op1.set_crouching(false, true))
	await wait_physics_frames(6)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Standing operative at 7.5m must be detected.")


func test_jump_arc_auto_uncrouch_landing_audio_and_hud_buttons() -> void:
	var op: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	var near_guard: GuardAI = _spawn_guard(Vector3(3.5, 0.0, 0.0))
	var far_guard: GuardAI = _spawn_guard(Vector3(10.0, 0.0, 0.0))
	await wait_physics_frames(4)

	var landed_impacts: Array[float] = []
	op.landed.connect(func(_ch: PlayerCharacter, impact: float) -> void:
		landed_impacts.append(impact)
		_audio.play_sfx(AudioManager.SFX_LAND, -9.0)
		NoiseSystem.emit_noise(get_tree(), op.global_position, 5.5, op)
	)

	assert_true(op.set_crouching(true, true))
	assert_true(op.try_jump(), "Jumping while crouched on floor must succeed.")
	assert_false(op.is_crouching(), "Jumping must automatically exit crouch.")
	assert_false(op.try_jump(), "Mid-air double jump must be blocked.")

	var max_y: float = 0.0
	var start_ms: int = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - start_ms) < 1200:
		await wait_physics_frames(1)
		max_y = maxf(max_y, op.global_position.y)
		if not landed_impacts.is_empty():
			break

	assert_true(max_y >= 0.75 and max_y <= 1.35, "Jump apex must be realistic [0.75..1.35m], got %.2fm." % max_y)
	assert_eq(landed_impacts.size(), 1, "Landing must emit landed signal once.")
	assert_true(_sfx_events.has(AudioManager.SFX_LAND), "Landing must play SFX_LAND.")
	assert_eq(near_guard.get_state(), GuardAI.State.ALERT, "Landing noise must alert very close guard (3.5m).")
	assert_eq(far_guard.get_state(), GuardAI.State.PATROL, "Landing noise must not alert far guard (10m).")

	# HUD buttons: exist, excluded from TouchLookArea, locked, hotkey-stripped, crouch highlight
	var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)

	var jump_btn: Button = hud.get_jump_button()
	var crouch_btn: Button = hud.get_crouch_button()
	assert_not_null(jump_btn)
	assert_not_null(crouch_btn)

	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	for btn: Button in [jump_btn, crouch_btn]:
		var c: Vector2 = btn.get_global_rect().get_center()
		var t: InputEventScreenTouch = InputEventScreenTouch.new()
		t.index = 14
		t.position = c
		t.pressed = true
		var dr: InputEventScreenDrag = InputEventScreenDrag.new()
		dr.index = 14
		dr.position = c + Vector2(20.0, 0.0)
		dr.relative = Vector2(20.0, 0.0)
		hud.get_touch_look_area().process_touch_event(t)
		hud.get_touch_look_area().process_touch_event(dr)
	assert_eq(look_deltas.size(), 0, "Jump/Crouch buttons must be excluded from TouchLookArea.")

	hud.set_controls_locked(true)
	assert_true(jump_btn.disabled and crouch_btn.disabled)
	hud.set_controls_locked(false)

	hud.set_crouch_active(true)
	assert_true(crouch_btn.text.contains("ВКЛ"))
	hud.set_hide_pc_hotkeys(true)
	assert_false(jump_btn.text.contains("["))
	assert_false(crouch_btn.text.contains("["))

