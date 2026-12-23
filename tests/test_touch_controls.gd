extends ChapterTestCase
## Phone controls: several fingers at once, hold to fire, floating stick, layouts, notches.

const HUD_PATH: String = "res://scenes/hud.tscn"
const CHAPTER_PATH: String = "res://scenes/chapter_3_auction.tscn"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720)]

var _settings_path: String = ""
var _original_size: Vector2i


func before_each() -> void:
	super.before_each()
	_original_size = get_tree().root.size
	get_tree().root.size = SIZES[0]
	_settings_path = "user://test_touch_%d.cfg" % OS.get_process_id()
	_settings().use_settings_path(_settings_path)
	_settings().reset_to_defaults()


func after_each() -> void:
	get_tree().root.size = _original_size
	super.after_each()
	_settings().reset_to_defaults()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _spawn_hud() -> GameHUD:
	var hud: GameHUD = (load(HUD_PATH) as PackedScene).instantiate() as GameHUD
	_fixture_root.add_child(hud)
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	return hud


func _touch(index: int, at: Vector2, is_down: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = is_down
	get_viewport().push_input(event, true)


func _drag(index: int, at: Vector2, relative: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	get_viewport().push_input(event, true)


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func test_second_finger_fires_while_the_first_one_walks() -> void:
	var hud: GameHUD = await _spawn_hud()
	var moves: Array[Vector2] = []
	var shots: Array[int] = []
	hud.move_vector_changed.connect(func(v: Vector2) -> void: moves.append(v))
	hud.fire_requested.connect(func() -> void: shots.append(1))
	var stick: Vector2 = _center(hud.get_virtual_joystick())
	_touch(0, stick, true)
	_drag(0, stick + Vector2(0.0, -60.0), Vector2(0.0, -60.0))
	_touch(1, _center(hud.get_fire_button()), true)
	assert_eq(shots.size(), 1, "The second finger must work.")
	assert_lt(moves[moves.size() - 1].y, -0.7, "Walking goes on.")
	_touch(2, _center(hud.get_reload_button()), true)
	_touch(1, _center(hud.get_fire_button()), false)
	assert_lt(hud.get_virtual_joystick().get_output_vector().y, -0.7)
	_touch(0, stick, false)
	assert_eq(hud.get_virtual_joystick().get_output_vector(), Vector2.ZERO)


func test_one_tap_is_one_press() -> void:
	var hud: GameHUD = await _spawn_hud()
	var jumps: Array[int] = []
	hud.jump_requested.connect(func() -> void: jumps.append(1))
	var at: Vector2 = _center(hud.get_jump_button())
	_touch(0, at, true)
	# The engine also sends a mouse click for the first finger.
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = is_down
		get_viewport().push_input(click, true)
	_touch(0, at, false)
	await wait_process_frames(2)
	assert_eq(jumps.size(), 1)


func test_holding_fire_repeats_and_the_same_finger_aims() -> void:
	var hud: GameHUD = await _spawn_hud()
	var held: Array[int] = []
	var looks: Array[Vector2] = []
	hud.fire_held.connect(func() -> void: held.append(1))
	(hud.get_fire_button() as TouchActionButton).repeat_delay = 0.0
	hud.look_delta_received.connect(func(d: Vector2) -> void: looks.append(d))
	var at: Vector2 = _center(hud.get_fire_button())
	_touch(3, at, true)
	await wait_process_frames(4)
	assert_gt(float(held.size()), 1.0, "Holding keeps firing.")
	_drag(3, at + Vector2(200.0, -30.0), Vector2(200.0, -30.0))
	assert_eq(looks, [Vector2(200.0, -30.0)] as Array[Vector2], "The aim follows the firing thumb, even outside the button.")
	_touch(3, at + Vector2(200.0, -30.0), false)
	var count_after: int = held.size()
	await wait_process_frames(4)
	assert_eq(held.size(), count_after, "Lifting the finger stops the fire.")


func test_locking_and_hiding_release_every_button() -> void:
	var hud: GameHUD = await _spawn_hud()
	var held: Array[int] = []
	hud.fire_held.connect(func() -> void: held.append(1))
	(hud.get_fire_button() as TouchActionButton).repeat_delay = 0.0
	_touch(1, _center(hud.get_fire_button()), true)
	hud.set_controls_locked(true)
	held.clear()
	await wait_process_frames(3)
	assert_eq(held.size(), 0, "A cutscene must not start with a stuck trigger.")
	hud.set_controls_locked(false)
	await wait_process_frames(3)
	assert_eq(held.size(), 0, "The finger has to be lifted first.")


func test_stick_appears_under_the_thumb_and_follows_it() -> void:
	var hud: GameHUD = await _spawn_hud()
	var stick: TouchJoystick = hud.get_virtual_joystick()
	var rest: Vector2 = _center(stick)
	var thumb: Vector2 = rest + Vector2(110.0, -70.0)
	_touch(0, thumb, true)
	assert_eq(stick.get_output_vector(), Vector2.ZERO, "No jerk on the first touch away from the center.")
	_drag(0, thumb + Vector2(0.0, -40.0), Vector2(0.0, -40.0))
	assert_lt(stick.get_output_vector().y, -0.3)
	assert_approx(stick.get_output_vector().x, 0.0, 0.05)
	# Far beyond the ring the base is dragged along, so turning back works at once.
	_drag(0, thumb + Vector2(0.0, -260.0), Vector2(0.0, -220.0))
	assert_approx(stick.get_output_vector().y, -1.0, 0.01)
	_drag(0, thumb + Vector2(0.0, -190.0), Vector2(0.0, 70.0))
	assert_gt(stick.get_output_vector().y, -0.6)
	_touch(0, thumb, false)
	assert_eq(stick.get_output_vector(), Vector2.ZERO)
	assert_lt(stick.get_base_center().distance_to(rest), 1.0, "It returns to its place.")


func test_stick_leaves_its_neighbours_alone() -> void:
	var hud: GameHUD = await _spawn_hud()
	var orders: Array[int] = []
	hud.partner_order_requested.connect(func() -> void: orders.append(1))
	_touch(0, _center(hud.get_partner_order_button()), true)
	assert_eq(orders.size(), 1)
	assert_false(hud.get_virtual_joystick().is_pressed())


func _button_rects(hud: GameHUD) -> Dictionary:
	var rects: Dictionary = {}
	for button: TouchActionButton in hud.get_touch_buttons():
		rects[button.name] = button.get_global_rect()
	return rects


func _check_layout(hud: GameHUD, label: String) -> void:
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(get_tree().root.size))
	var rects: Dictionary = _button_rects(hud)
	rects["Joystick"] = hud.get_virtual_joystick().get_global_rect()
	for fixed: String in ["TopLeftPanel", "MapButton", "PauseButton", "RadioPanel", "InteractionPromptLabel"]:
		rects[fixed] = (hud.get_node("RootControl/" + fixed) as Control).get_global_rect()
	var names: Array = rects.keys()
	for i: int in range(names.size()):
		var a: Rect2 = rects[names[i]] as Rect2
		assert_true(view.encloses(a), "%s: %s %s is outside the screen." % [label, str(names[i]), str(a)])
		for k: int in range(i + 1, names.size()):
			assert_false(a.intersects(rects[names[k]] as Rect2), "%s: %s overlaps %s." % [label, str(names[i]), str(names[k])])


func test_layout_fits_every_screen_size_scale_and_hand() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		var hud: GameHUD = await _spawn_hud()
		for is_left_handed: bool in [false, true]:
			for button_scale: float in [GameSettings.MIN_BUTTON_SCALE, 1.0, GameSettings.MAX_BUTTON_SCALE]:
				_settings().left_handed = is_left_handed
				_settings().touch_button_scale = button_scale
				_settings().notify_controls_changed()
				await wait_process_frames(2)
				_check_layout(hud, "%s scale %.1f left-handed %s" % [str(size), button_scale, str(is_left_handed)])
		hud.queue_free()
		await wait_process_frames(2)


func test_fire_is_the_largest_and_sits_under_the_thumb() -> void:
	var hud: GameHUD = await _spawn_hud()
	var fire: Rect2 = hud.get_fire_button().get_global_rect()
	var corner: Vector2 = Vector2(get_tree().root.size)
	for button: TouchActionButton in hud.get_touch_buttons():
		if button != hud.get_fire_button():
			assert_lt(button.size.x, fire.size.x)
	assert_lt(fire.get_center().distance_to(corner), 320.0)
	_settings().left_handed = true
	_settings().notify_controls_changed()
	await wait_process_frames(2)
	assert_lt(_center(hud.get_fire_button()).x, corner.x * 0.4)
	assert_gt(_center(hud.get_virtual_joystick()).x, corner.x * 0.6)
	# The look area has moved to the other side together with the buttons.
	assert_lt(hud.get_touch_look_area().get_global_rect().position.x, 5.0)


func test_notch_moves_the_controls_inwards() -> void:
	var hud: GameHUD = await _spawn_hud()
	var fire_before: Vector2 = _center(hud.get_fire_button())
	var stick_before: Vector2 = _center(hud.get_virtual_joystick())
	var panel: Control = hud.get_node("RootControl/TopLeftPanel") as Control
	var panel_before: float = panel.get_global_rect().position.x
	hud.set_safe_insets(60.0, 40.0)
	await wait_process_frames(2)
	assert_approx(_center(hud.get_virtual_joystick()).x, stick_before.x + 60.0, 0.5)
	assert_approx(_center(hud.get_fire_button()).x, fire_before.x - 40.0, 0.5)
	assert_approx(panel.get_global_rect().position.x, panel_before + 60.0, 0.5)
	_check_layout(hud, "notch")


func test_action_button_lights_up_only_with_something_to_do() -> void:
	var hud: GameHUD = await _spawn_hud()
	var button: TouchActionButton = hud.get_interact_button() as TouchActionButton
	hud.set_interaction_prompt("", false)
	assert_true(button.disabled)
	assert_eq(button.caption, "")
	hud.set_interaction_prompt("[E] Взломать: Серверная", true)
	assert_false(button.disabled)
	assert_eq(button.caption, "Взломать", "The button says what it is going to do.")


func test_a_tap_is_one_shot_and_a_pause_does_not_stop_the_thumbs() -> void:
	var hud: GameHUD = await _spawn_hud()
	assert_gt((hud.get_fire_button() as TouchActionButton).repeat_delay, 0.2)
	var stick: Vector2 = _center(hud.get_virtual_joystick())
	_touch(0, stick, true)
	_drag(0, stick + Vector2(0.0, -60.0), Vector2(0.0, -60.0))
	# Switching the operative locks the controls for a moment.
	hud.set_controls_locked(true)
	assert_eq(hud.get_virtual_joystick().get_output_vector(), Vector2.ZERO)
	hud.set_controls_locked(false)
	assert_lt(hud.get_virtual_joystick().get_output_vector().y, -0.7, "The same thumb goes on walking at once.")
	hud.set_controls_locked(true)
	_touch(0, stick, false)
	hud.set_controls_locked(false)
	_drag(0, stick + Vector2(0.0, -60.0), Vector2(0.0, -60.0))
	assert_eq(hud.get_virtual_joystick().get_output_vector(), Vector2.ZERO, "A lifted thumb is forgotten even while locked.")


func test_touch_play_in_a_chapter() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var combat: CombatController = victor.get_combat()
	var hud: GameHUD = chapter.get_hud()
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	assert_gt(combat.aim_assist_half_angle_deg, 6.0, "Thumbs get more help than a mouse.")
	# Hold the trigger until the magazine is empty: it reloads by itself.
	(hud.get_fire_button() as TouchActionButton).repeat_delay = 0.0
	combat.fire_cooldown = 0.0
	combat.reload_duration = 0.1
	var magazine: int = combat.get_mag_ammo()
	_touch(1, _center(hud.get_fire_button()), true)
	for _i: int in range(60):
		await wait_process_frames(1)
		if combat.is_reloading():
			break
	assert_true(combat.is_reloading(), "Magazine of %d, left %d." % [magazine, combat.get_mag_ammo()])
	_touch(1, _center(hud.get_fire_button()), false)
	hud.set_touch_hud_enabled(false)
	assert_approx(combat.aim_assist_half_angle_deg, 6.0)


func test_view_slows_down_next_to_a_guard() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var hud: GameHUD = chapter.get_hud()
	hud.set_touch_hud_enabled(true)
	var guard: GuardAI = get_tree().get_first_node_in_group(GuardAI.GUARD_GROUP) as GuardAI
	guard.set_physics_process(false)
	victor.global_position = Vector3(-3.0, 0.05, 20.0)
	guard.global_position = victor.global_position + Vector3(0.0, 0.0, -4.0)
	victor.rotation.y = 0.0
	await wait_physics_frames(2)
	assert_true(victor.get_combat().has_target_in_sight())
	var before: float = victor.rotation.y
	hud.look_delta_received.emit(Vector2(1.0, 0.0))
	var slow: float = absf(victor.rotation.y - before)
	victor.rotation.y = PI
	await wait_physics_frames(2)
	assert_false(victor.get_combat().has_target_in_sight())
	before = victor.rotation.y
	hud.look_delta_received.emit(Vector2(1.0, 0.0))
	assert_approx(slow, absf(angle_difference(victor.rotation.y, before)) * TestArena.AIM_FRICTION, 0.0002)


func test_settings_screen_changes_the_controls_at_once() -> void:
	var hud: GameHUD = await _spawn_hud()
	var panel: SettingsPanel = hud.get_settings_panel()
	panel.open()
	var before: float = hud.get_fire_button().size.x
	panel.get_slider(SettingsPanel.KEY_BUTTON_SCALE).value = GameSettings.MAX_BUTTON_SCALE
	assert_approx(hud.get_fire_button().size.x, before * GameSettings.MAX_BUTTON_SCALE, 0.5)
	panel.get_slider(SettingsPanel.KEY_OPACITY).value = 0.4
	assert_approx((hud.get_fire_button().get_parent() as Control).modulate.a, 0.4)
	panel.get_choice_button(SettingsPanel.KEY_HAND, 1).pressed.emit()
	assert_true(_settings().left_handed)
	assert_lt(_center(hud.get_fire_button()).x, 640.0)
	panel.get_choice_button(SettingsPanel.KEY_FPS, 60).pressed.emit()
	assert_eq(Engine.max_fps, 60)
	panel.get_choice_button(SettingsPanel.KEY_FPS, 0).pressed.emit()
	assert_eq(Engine.max_fps, 0)


func test_half_tilt_walks_slower_and_quieter() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	await switch_to(chapter, &"dan")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.global_position = Vector3(-3.0, 0.05, 20.0)
	dan.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(6)
	var full: float = Vector2(dan.velocity.x, dan.velocity.z).length()
	var loud: float = dan.get_effective_noise_level()
	dan.set_touch_move_input(Vector2(0.0, -0.5))
	await wait_physics_frames(6)
	var half: float = Vector2(dan.velocity.x, dan.velocity.z).length()
	assert_approx(full, dan.profile.move_speed, 0.05)
	assert_true(half > full * 0.4 and half < full * 0.65, "Got %.2f of %.2f." % [half, full])
	assert_lt(dan.get_effective_noise_level(), loud * 0.8)
	dan.set_touch_move_input(Vector2.ZERO)


func test_new_operative_walks_on_under_the_same_thumb() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	var hud: GameHUD = chapter.get_hud()
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	var stick: Vector2 = _center(hud.get_virtual_joystick())
	_touch(0, stick, true)
	_drag(0, stick + Vector2(0.0, -66.0), Vector2(0.0, -66.0))
	await switch_to(chapter, &"dan")
	await wait_physics_frames(4)
	var dan: PlayerCharacter = operative(chapter, &"dan")
	assert_gt(Vector2(dan.velocity.x, dan.velocity.z).length(), 1.0)
	_touch(0, stick, false)
	await wait_physics_frames(3)
	assert_lt(Vector2(dan.velocity.x, dan.velocity.z).length(), 0.1)


func test_pause_and_map_work_with_a_thumb_on_the_stick() -> void:
	var hud: GameHUD = await _spawn_hud()
	var pauses: Array[int] = []
	hud.pause_requested.connect(func() -> void: pauses.append(1))
	_touch(0, _center(hud.get_virtual_joystick()), true)
	_touch(1, _center(hud.get_pause_button()), true)
	_touch(1, _center(hud.get_pause_button()), false)
	assert_eq(pauses.size(), 1)
	_touch(1, _center(hud.get_map_button()), true)
	_touch(1, _center(hud.get_map_button()), false)
	assert_true(hud.is_tactical_map_visible())
	await wait_process_frames(2)
	var close: Control = hud.get_node("RootControl/MapOverlayPanel/Margin/VBox/Header/CloseMapButton") as Control
	_touch(1, _center(close), true)
	_touch(1, _center(close), false)
	assert_false(hud.is_tactical_map_visible())


func test_touches_on_the_open_map_stay_on_the_map() -> void:
	_settings().touch_button_scale = GameSettings.MAX_BUTTON_SCALE
	var hud: GameHUD = await _spawn_hud()
	hud.set_tactical_map_visible(true)
	await wait_process_frames(2)
	var events: Array[int] = []
	hud.look_delta_received.connect(func(_d: Vector2) -> void: events.append(1))
	hud.reload_requested.connect(func() -> void: events.append(2))
	var panel: Rect2 = (hud.get_node("RootControl/MapOverlayPanel") as Control).get_global_rect()
	for at: Vector2 in [panel.position + Vector2(40.0, 300.0), panel.end - Vector2(60.0, 200.0)]:
		_touch(2, at, true)
		_drag(2, at + Vector2(30.0, 0.0), Vector2(30.0, 0.0))
		assert_false(hud.get_virtual_joystick().is_pressed())
		_touch(2, at, false)
	var reload: Rect2 = hud.get_reload_button().get_global_rect()
	var shared: Rect2 = reload.intersection(panel)
	assert_gt(shared.size.x, 4.0, "The test needs a button that is partly under the map.")
	_touch(2, Vector2(shared.end.x - 2.0, reload.get_center().y), true)
	_touch(2, Vector2.ZERO, false)
	assert_eq(events.size(), 0)


func test_one_touch_is_one_control() -> void:
	_settings().touch_button_scale = GameSettings.MIN_BUTTON_SCALE
	var hud: GameHUD = await _spawn_hud()
	var events: Array[String] = []
	hud.fire_requested.connect(func() -> void: events.append("fire"))
	hud.melee_requested.connect(func() -> void: events.append("melee"))
	var fire: Vector2 = _center(hud.get_fire_button())
	var melee: Vector2 = _center(hud.get_melee_button())
	_touch(1, fire.lerp(melee, 0.592), true)
	_touch(1, fire, false)
	assert_eq(events.size(), 1, str(events))
	# Just below a small button the stick must not start together with it.
	var orders: Array[int] = []
	hud.partner_order_requested.connect(func() -> void: orders.append(1))
	var partner: Rect2 = hud.get_partner_order_button().get_global_rect()
	_touch(1, Vector2(partner.get_center().x, partner.end.y + 5.0), true)
	assert_eq(orders.size(), 1)
	assert_false(hud.get_virtual_joystick().is_pressed())


func test_view_turns_over_a_button_with_nothing_to_do() -> void:
	var hud: GameHUD = await _spawn_hud()
	var looks: Array[Vector2] = []
	var actions: Array[int] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: looks.append(d))
	hud.interact_requested.connect(func() -> void: actions.append(1))
	hud.set_interaction_prompt("", false)
	var at: Vector2 = _center(hud.get_interact_button())
	_touch(1, at, true)
	_drag(1, at + Vector2(20.0, 0.0), Vector2(20.0, 0.0))
	_touch(1, at, false)
	assert_eq(looks.size(), 1)
	assert_eq(actions.size(), 0)
	hud.set_controls_locked(true)
	_touch(1, at, true)
	_drag(1, at + Vector2(20.0, 0.0), Vector2(20.0, 0.0))
	_touch(1, at, false)
	assert_eq(looks.size(), 1, "Locked controls do not look around either.")


func test_leaving_the_game_lifts_every_finger() -> void:
	var hud: GameHUD = await _spawn_hud()
	_touch(0, _center(hud.get_virtual_joystick()), true)
	_drag(0, _center(hud.get_virtual_joystick()) + Vector2(0.0, -60.0), Vector2(0.0, -60.0))
	_touch(1, _center(hud.get_fire_button()), true)
	hud.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false((hud.get_fire_button() as TouchActionButton).is_held())
	assert_eq(hud.get_virtual_joystick().get_output_vector(), Vector2.ZERO)


func test_control_settings_are_saved() -> void:
	_settings().touch_button_scale = 1.2
	_settings().touch_opacity = 0.5
	_settings().left_handed = true
	_settings().fps_limit = 30
	assert_true(_settings().save())
	_settings().reset_to_defaults()
	assert_false(_settings().left_handed)
	_settings().use_settings_path(_settings_path)
	assert_approx(_settings().touch_button_scale, 1.2)
	assert_approx(_settings().touch_opacity, 0.5)
	assert_true(_settings().left_handed)
	assert_eq(_settings().fps_limit, 30)
	_settings().touch_button_scale = 9.0
	assert_approx(_settings().touch_button_scale, GameSettings.MAX_BUTTON_SCALE)
	_settings().fps_limit = 17
	assert_eq(_settings().fps_limit, 30, "Only the offered limits are accepted.")
