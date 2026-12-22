extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	Input.action_release(InputActions.LEAN_LEFT)
	Input.action_release(InputActions.LEAN_RIGHT)
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _add_box(pos: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	_fixture_root.add_child(body)


func _spawn_victor() -> PlayerCharacter:
	_add_box(Vector3(0.0, -0.5, 0.0), Vector3(40.0, 1.0, 40.0))
	var op: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	_fixture_root.add_child(op)
	op.apply_profile(load(PROFILE_1_PATH) as CharacterProfile, null)
	op.set_active(true)
	return op


func test_lean_shifts_and_rolls_camera_smoothly_both_ways() -> void:
	var op: PlayerCharacter = _spawn_victor()
	await wait_physics_frames(3)
	var rest_x: float = op.get_shoot_origin().x
	op.set_lean_direction(1)
	await wait_physics_frames(2)
	var partial: float = op.get_shoot_origin().x - rest_x
	assert_true(partial > 0.0 and partial < 0.35, "Lean must be gradual, got %.3f after 2 frames." % partial)
	await wait_physics_frames(45)
	assert_approx(op.get_shoot_origin().x - rest_x, 0.42, 0.01, "Lean right must shift the head 0.42 m.")
	assert_approx(rad_to_deg(op.get_lean_roll()), -12.0, 0.4, "Lean right must roll the camera 12 degrees clockwise.")
	assert_approx(op.get_shoot_forward().z, -1.0, 0.001, "Roll must not move the aim direction.")

	op.set_lean_direction(-1)
	await wait_physics_frames(60)
	assert_approx(op.get_shoot_origin().x - rest_x, -0.42, 0.01)
	assert_approx(rad_to_deg(op.get_lean_roll()), 12.0, 0.4)
	op.set_lean_direction(0)
	await wait_physics_frames(45)
	assert_approx(op.get_lean_offset(), 0.0, 0.002)


func test_lean_never_enters_wall() -> void:
	var op: PlayerCharacter = _spawn_victor()
	# Wall face is 0.45 m to the right of the body axis.
	_add_box(Vector3(0.95, 1.5, 0.0), Vector3(1.0, 3.0, 6.0))
	await wait_physics_frames(3)
	op.set_lean_direction(1)
	var near_radius: float = 0.14
	for _i: int in range(45):
		await wait_physics_frames(1)
		assert_lt(op.get_camera_global_transform().origin.x + near_radius, 0.45, "Camera near plane must stay outside the wall.")
	assert_gt(op.get_lean_offset(), 0.05, "Lean must still use the free space.")
	assert_lt(op.get_lean_offset(), 0.30)

	# Free side is not restricted, and turning around toward the wall re-clamps at once.
	op.set_lean_direction(-1)
	await wait_physics_frames(60)
	assert_approx(op.get_lean_offset(), -0.42, 0.01)
	op.apply_look_delta(Vector2(-PI / op.look_sensitivity, 0.0))
	assert_lt(op.get_camera_global_transform().origin.x + near_radius, 0.46, "Turning must not push the camera into the wall.")


func test_lean_lets_player_shoot_around_cover() -> void:
	var op: PlayerCharacter = _spawn_victor()
	# Cover edge at x = 0.2: a centered shot is blocked, a leaned one is not.
	_add_box(Vector3(-1.8, 1.5, -1.0), Vector3(4.0, 3.0, 0.4))
	_add_box(Vector3(0.0, 1.5, -8.0), Vector3(12.0, 3.0, 0.4))
	await wait_physics_frames(3)
	var hits: Array[Vector3] = []
	op.get_combat().weapon_fired.connect(func(_t: Node, pos: Vector3, _s: float) -> void: hits.append(pos))
	op.get_combat().fire_cooldown = 0.0
	op.get_combat().max_spread_deg = 0.0
	assert_true(op.try_fire_weapon())
	op.set_lean_direction(1)
	await wait_physics_frames(45)
	assert_true(op.try_fire_weapon())
	assert_eq(hits.size(), 2)
	if hits.size() == 2:
		assert_gt(hits[0].z, -1.5, "Centered shot must hit the cover.")
		assert_lt(hits[1].z, -7.0, "Leaned shot must pass the cover.")


func test_lean_keyboard_actions_and_reset_rules() -> void:
	var op: PlayerCharacter = _spawn_victor()
	for pair: Array in [[InputActions.LEAN_LEFT, KEY_Z], [InputActions.LEAN_RIGHT, KEY_X]]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = pair[1] as Key
		ev.keycode = pair[1] as Key
		ev.pressed = true
		assert_true(InputMap.event_is_action(ev, pair[0] as StringName), "Lean key must be bound.")
	await wait_physics_frames(3)
	Input.action_press(InputActions.LEAN_LEFT)
	await wait_physics_frames(30)
	assert_lt(op.get_lean_offset(), -0.3, "Holding Z must lean left.")
	Input.action_release(InputActions.LEAN_LEFT)
	await wait_physics_frames(45)
	assert_approx(op.get_lean_offset(), 0.0, 0.01, "Releasing Z must return upright.")

	op.set_lean_direction(1)
	await wait_physics_frames(30)
	op.set_crouching(true)
	await wait_seconds(0.3)
	assert_gt(op.get_lean_offset(), 0.35, "Lean must work while crouching.")
	op.set_active(false)
	assert_approx(op.get_lean_offset(), 0.0, 0.0001, "Switching character must reset lean.")
	assert_eq(op.get_lean_direction(), 0)
	op.set_active(true)
	op.set_lean_direction(1)
	await wait_physics_frames(20)
	op.take_damage(500.0)
	assert_approx(op.get_lean_offset(), 0.0, 0.0001, "DOWNED must reset lean.")


func test_touch_buttons_toggle_lean_through_arena() -> void:
	var arena: TestArena = (load(ARENA_SCENE_PATH) as PackedScene).instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(3)
	var hud: GameHUD = arena.get_hud()
	var op: PlayerCharacter = arena.get_switcher().get_active_character()
	hud.set_touch_hud_enabled(true)
	hud.get_lean_right_button().pressed.emit()
	assert_eq(op.get_lean_direction(), 1, "Tap must start leaning.")
	await wait_process_frames(2)
	assert_eq(hud.get_active_lean(), 1, "HUD must highlight the active side.")
	hud.get_lean_left_button().pressed.emit()
	assert_eq(op.get_lean_direction(), -1, "The other button must switch side.")
	hud.get_lean_left_button().pressed.emit()
	assert_eq(op.get_lean_direction(), 0, "Second tap must cancel lean.")
	hud.get_lean_right_button().pressed.emit()
	hud.set_touch_hud_enabled(false)
	assert_eq(op.get_lean_direction(), 0, "Hiding the touch HUD must release a latched lean.")
	hud.set_touch_hud_enabled(true)
	hud.get_lean_right_button().pressed.emit()
	Input.action_press(InputActions.LEAN_LEFT)
	await wait_physics_frames(3)
	Input.action_release(InputActions.LEAN_LEFT)
	assert_eq(op.get_lean_direction(), 0, "Lean keys must take over from the latched button.")
	hud.set_hide_pc_hotkeys(true)
	assert_false(hud.get_lean_left_button().text.contains("["))
	hud.set_controls_locked(true)
	assert_true(hud.get_lean_left_button().disabled and hud.get_lean_right_button().disabled)
