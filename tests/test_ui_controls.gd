extends TestCase

const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _hud: GameHUD
var _look_deltas: Array[Vector2] = []


func before_each() -> void:
	_look_deltas.clear()
	var scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	assert_not_null(scene, "hud.tscn must exist.")
	_hud = scene.instantiate() as GameHUD
	add_child(_hud)
	_hud.set_touch_hud_enabled(true)
	_hud.look_delta_received.connect(_on_look_delta)


func after_each() -> void:
	if is_instance_valid(_hud):
		_hud.queue_free()
	_hud = null


func _on_look_delta(delta: Vector2) -> void:
	_look_deltas.append(delta)


func _make_touch(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	return ev


func _make_drag(index: int, pos: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var ev: InputEventScreenDrag = InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = relative
	return ev


func test_virtual_joystick_drag_and_release() -> void:
	await wait_process_frames(2)
	var joystick: TouchJoystick = _hud.get_virtual_joystick()
	assert_not_null(joystick, "GameHUD must expose VirtualJoystick.")
	var center: Vector2 = joystick.get_global_rect().get_center()

	joystick.process_touch_event(_make_touch(0, center, true))
	joystick.process_touch_event(_make_drag(0, center + Vector2(60.0, -50.0), Vector2(60.0, -50.0)))

	var out: Vector2 = joystick.get_output_vector()
	assert_gt(out.x, 0.2, "Dragging right must produce positive X.")
	assert_lt(out.y, -0.2, "Dragging up must produce negative Y.")
	assert_true(out.length() <= 1.001, "Output vector must be clamped to unit circle.")

	joystick.process_touch_event(_make_touch(0, center, false))
	assert_eq(joystick.get_output_vector(), Vector2.ZERO, "Release must immediately stop joystick.")


func test_multitouch_isolation_between_joystick_and_look_area() -> void:
	await wait_process_frames(2)
	var joystick: TouchJoystick = _hud.get_virtual_joystick()
	var look_area: TouchLookArea = _hud.get_touch_look_area()

	var joy_center: Vector2 = joystick.get_global_rect().get_center()
	var look_center: Vector2 = look_area.get_global_rect().position + Vector2(80.0, 120.0)

	# Finger 0 presses joystick, Finger 1 presses look area
	joystick.process_touch_event(_make_touch(0, joy_center, true))
	look_area.process_touch_event(_make_touch(0, joy_center, true))
	joystick.process_touch_event(_make_touch(1, look_center, true))
	look_area.process_touch_event(_make_touch(1, look_center, true))

	# Drag finger 0 only -> joystick updates, no look deltas
	joystick.process_touch_event(_make_drag(0, joy_center + Vector2(45.0, 0.0), Vector2(45.0, 0.0)))
	look_area.process_touch_event(_make_drag(0, joy_center + Vector2(45.0, 0.0), Vector2(45.0, 0.0)))
	assert_gt(joystick.get_output_vector().x, 0.3)
	assert_eq(_look_deltas.size(), 0, "Finger 0 drag must not move camera.")

	# Drag finger 1 only -> look updates, joystick untouched
	var joy_before: Vector2 = joystick.get_output_vector()
	joystick.process_touch_event(_make_drag(1, look_center + Vector2(24.0, -12.0), Vector2(24.0, -12.0)))
	look_area.process_touch_event(_make_drag(1, look_center + Vector2(24.0, -12.0), Vector2(24.0, -12.0)))
	assert_eq(_look_deltas.size(), 1, "Finger 1 drag must emit look delta.")
	assert_approx(_look_deltas[0].x, 24.0, 0.01)
	assert_approx(_look_deltas[0].y, -12.0, 0.01)
	assert_eq(joystick.get_output_vector(), joy_before, "Finger 1 drag must not affect joystick.")

	# Release finger 0 -> joystick zeroes, finger 1 still drags camera
	joystick.process_touch_event(_make_touch(0, joy_center, false))
	look_area.process_touch_event(_make_touch(0, joy_center, false))
	assert_eq(joystick.get_output_vector(), Vector2.ZERO)

	look_area.process_touch_event(_make_drag(1, look_center + Vector2(34.0, -12.0), Vector2(10.0, 0.0)))
	assert_eq(_look_deltas.size(), 2, "Finger 1 must remain active after finger 0 lifts.")


func test_look_area_ignores_button_rects() -> void:
	await wait_process_frames(2)
	var look_area: TouchLookArea = _hud.get_touch_look_area()
	var switch_btn: Button = _hud.get_switch_button()
	var ability_btn: Button = _hud.get_ability_button()

	look_area.process_touch_event(_make_touch(2, switch_btn.get_global_rect().get_center(), true))
	look_area.process_touch_event(_make_drag(2, switch_btn.get_global_rect().get_center() + Vector2(20.0, 0.0), Vector2(20.0, 0.0)))
	assert_eq(_look_deltas.size(), 0, "Touch on switch button must not start camera look.")

	look_area.process_touch_event(_make_touch(3, ability_btn.get_global_rect().get_center(), true))
	look_area.process_touch_event(_make_drag(3, ability_btn.get_global_rect().get_center() + Vector2(20.0, 0.0), Vector2(20.0, 0.0)))
	assert_eq(_look_deltas.size(), 0, "Touch on ability button must not start camera look.")


func test_hud_bind_character_and_touch_toggle_and_lock() -> void:
	await wait_process_frames(2)
	var p1: CharacterProfile = load(PROFILE_1_PATH) as CharacterProfile
	var ability_1: ColdCalculationAbility = ColdCalculationAbility.new()
	add_child(ability_1)

	_hud.bind_character(p1, ability_1)
	assert_true(_hud.get_character_name_text().contains(p1.display_name), "HUD must display active operative name.")
	assert_true(_hud.get_ability_button().text.contains("Холодный"), "Ability button must show operative ability name.")

	_hud.set_touch_hud_enabled(false)
	assert_false(_hud.is_touch_hud_enabled())
	assert_false(_hud.get_virtual_joystick().visible)
	assert_false(_hud.get_touch_look_area().visible)

	_hud.set_touch_hud_enabled(true)
	assert_true(_hud.get_virtual_joystick().visible)
	assert_true(_hud.get_touch_look_area().visible)

	# Controls lock disables buttons and clears joystick
	var joy: TouchJoystick = _hud.get_virtual_joystick()
	var center: Vector2 = joy.get_global_rect().get_center()
	joy.process_touch_event(_make_touch(0, center, true))
	joy.process_touch_event(_make_drag(0, center + Vector2(50.0, 0.0), Vector2(50.0, 0.0)))
	_hud.set_controls_locked(true)
	assert_true(_hud.get_switch_button().disabled)
	assert_true(_hud.get_ability_button().disabled)
	assert_eq(joy.get_output_vector(), Vector2.ZERO, "Locking controls must reset joystick.")

	# New touches while locked must be ignored by both TouchJoystick and TouchLookArea
	var look_area: TouchLookArea = _hud.get_touch_look_area()
	var look_pos: Vector2 = look_area.get_global_rect().position + Vector2(80.0, 120.0)
	joy.process_touch_event(_make_touch(4, center, true))
	joy.process_touch_event(_make_drag(4, center + Vector2(55.0, 0.0), Vector2(55.0, 0.0)))
	look_area.process_touch_event(_make_touch(5, look_pos, true))
	look_area.process_touch_event(_make_drag(5, look_pos + Vector2(30.0, -10.0), Vector2(30.0, -10.0)))
	assert_eq(joy.get_output_vector(), Vector2.ZERO, "Locked joystick must ignore new touches.")
	assert_eq(_look_deltas.size(), 0, "Locked look area must ignore new touches.")

	_hud.set_controls_locked(false)
	assert_false(_hud.get_switch_button().disabled)
	assert_false(_hud.get_ability_button().disabled)

	# Rebind to Character 2 disconnects old ability signals (no duplicate feedback)
	var p2: CharacterProfile = load(PROFILE_2_PATH) as CharacterProfile
	var dummy_owner: Node3D = Node3D.new()
	add_child(dummy_owner)
	var ability_2: BluffAbility = BluffAbility.new()
	dummy_owner.add_child(ability_2)
	ability_2.setup(dummy_owner, null)
	_hud.bind_character(p2, ability_2)
	assert_eq(ability_1.state_changed.get_connections().size(), 0, "Old ability state_changed must disconnect on rebind.")
	assert_eq(ability_1.feedback_triggered.get_connections().size(), 0, "Old ability feedback_triggered must disconnect on rebind.")
	assert_true(_hud.get_character_name_text().contains(p2.display_name))
	ability_2.trigger()
	assert_true(_hud.get_feedback_text().contains("Блеф"), "HUD must display feedback from BluffAbility.")
	ability_1.feedback_triggered.emit("stale")
	assert_true(_hud.get_feedback_text().contains("Блеф"), "Disconnected old ability must not overwrite HUD feedback.")

	ability_1.queue_free()
	dummy_owner.queue_free()
