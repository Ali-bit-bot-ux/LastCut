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
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	_geometry_root.add_child(floor_body)

	_nav_region = NavigationRegion3D.new()
	_fixture_root.add_child(_nav_region)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_geometry_root = null
	_nav_region = null


func _bake_nav() -> void:
	NavMeshBuilder.bake_region_from_colliders(_nav_region, _geometry_root)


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


func test_partner_follows_leader_via_navmesh_and_stops_within_band() -> void:
	_bake_nav()
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(8.0, 0.0, 0.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	assert_not_null(dan_ai, "PlayerCharacter must expose PartnerAI component.")

	await wait_physics_frames(4)
	for _i: int in range(160):
		await wait_physics_frames(1)
		var dist_now: float = Vector2(dan.global_position.x - victor.global_position.x, dan.global_position.z - victor.global_position.z).length()
		if dist_now < 3.05 and Vector2(dan.velocity.x, dan.velocity.z).length() < 0.05:
			break

	var final_dist: float = Vector2(dan.global_position.x - victor.global_position.x, dan.global_position.z - victor.global_position.z).length()
	assert_lt(final_dist, 3.9, "Partner must close distance toward leader via NavigationAgent3D.")
	assert_gt(final_dist, 2.2, "Partner must stop before crowding leader (< 3.0m stop band).")
	var horiz_speed: float = Vector2(dan.velocity.x, dan.velocity.z).length()
	assert_lt(horiz_speed, 0.1, "Partner must stop moving once inside follow distance band.")
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: За мной")


func test_partner_mirrors_leader_crouch_in_follow_mode() -> void:
	_bake_nav()
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(2.8, 0.0, 0.0), false)
	await wait_physics_frames(3)
	assert_false(dan.is_crouching(), "Partner should start standing when leader stands.")

	victor.set_crouching(true, true)
	await wait_physics_frames(4)
	assert_true(dan.is_crouching(), "Following partner must mirror leader crouch state.")

	victor.set_crouching(false, true)
	await wait_physics_frames(4)
	assert_false(dan.is_crouching(), "Following partner must stand up when leader stands up.")


func test_hold_order_keeps_partner_in_place() -> void:
	_bake_nav()
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(10.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	dan_ai.set_order(PartnerAI.Order.HOLD)

	var start_pos: Vector3 = dan.global_position
	await wait_physics_frames(35)
	assert_lt(dan.global_position.distance_to(start_pos), 0.15, "Partner in HOLD must stay in place.")
	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.HOLDING)
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: Ждет")


func test_bluff_forces_auto_hold_until_distraction_ends() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, -3.5))
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(9.0, 0.0, 0.0), false)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0), true)

	var bluff: BluffAbility = dan.get_ability() as BluffAbility
	assert_not_null(bluff, "Dan must have BluffAbility.")
	bluff.bluff_duration = 0.55
	await wait_physics_frames(2)

	dan.trigger_ability()
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED, "Guard must be DISTRACTED by Dan's Bluff.")

	# Switch active control to Victor 9m away
	dan.set_active(false)
	victor.set_active(true)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	var dan_start: Vector3 = dan.global_position

	await wait_physics_frames(6)
	assert_true(dan_ai.is_bluff_hold_active(), "Dan must auto-HOLD while guard is DISTRACTED watching him.")
	assert_eq(dan_ai.get_effective_order(), PartnerAI.Order.HOLD)
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: Ждет")
	assert_lt(dan.global_position.distance_to(dan_start), 0.15, "Dan must stay put during active Bluff.")

	# Wait for distraction to expire
	await wait_seconds(0.65)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Guard must return to PATROL after Bluff expires.")
	assert_false(dan_ai.is_bluff_hold_active(), "Auto-HOLD must release once Bluff ends.")
	assert_eq(dan_ai.get_effective_order(), PartnerAI.Order.FOLLOW)

	await wait_physics_frames(30)
	assert_gt(dan.global_position.x - dan_start.x, 0.4, "Dan must resume following Victor after Bluff ends.")


func test_fair_stealth_guard_ignores_following_partner_only_when_no_alert() -> void:
	_bake_nav()
	var guard: GuardAI = _spawn_guard(Vector3(0.0, 0.0, 0.0))
	guard.vision_range = 9.0
	guard.suspicion_to_alert_time = 2.0
	# Active Victor safely behind guard out of sight
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(0.0, 0.0, 5.0), true)
	# Inactive Dan directly in front of guard (-Z) within 4m
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, -4.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()
	dan_ai.set_order(PartnerAI.Order.FOLLOW)

	await wait_seconds(0.45)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Guard must ignore FOLLOWING partner when no ALERT is active.")
	assert_approx(guard.get_suspicion(), 0.0, 0.001, "Guard suspicion must stay 0 for FOLLOWING partner.")

	# HOLD partner is NOT ignored by guard vision
	dan_ai.set_order(PartnerAI.Order.HOLD)
	await wait_seconds(0.45)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Guard must spot partner when ordered to HOLD.")
	assert_gt(guard.get_suspicion(), 0.05)

	# During ALERT, even FOLLOW partner is never ignored
	dan_ai.set_order(PartnerAI.Order.FOLLOW)
	guard.hear_noise(Vector3(0.0, 0.0, -4.0), dan)
	assert_false(dan.should_be_ignored_by_guard_vision(), "During ALERT, guard vision must not ignore partner.")


func test_fair_stealth_persists_during_camera_switch_transition() -> void:
	var arena_scene: PackedScene = load("res://scenes/chapter_1_pier4.tscn") as PackedScene
	var chapter: Chapter1Pier4 = arena_scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(4)

	var dan: PlayerCharacter = chapter.get_node_or_null("Operatives/OperativeTwo") as PlayerCharacter
	assert_not_null(dan)
	var guard: GuardAI = chapter.get_guards()[0]
	guard.patrol_speed = 0.0
	# Place inactive FOLLOWING Dan right in front of guard
	dan.global_position = guard.global_position + (-guard.global_transform.basis.z.normalized() * 3.5)
	await wait_physics_frames(3)
	assert_true(dan.should_be_ignored_by_guard_vision(), "FOLLOW partner must be ignored before switch.")

	# Start CharacterSwitcher camera flight (both operatives temporarily set_active(false))
	var switcher: CharacterSwitcher = chapter.get_switcher()
	assert_true(switcher.switch_to_next(), "Switch must start.")
	await wait_physics_frames(6)
	assert_true(switcher.is_transitioning())
	assert_true(dan.should_be_ignored_by_guard_vision(), "FOLLOW partner must remain ignored during camera flight.")
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_approx(guard.get_suspicion(), 0.0, 0.001, "Camera switch must not spike guard suspicion on FOLLOW partner.")


func test_downed_disables_partner_ai() -> void:
	_bake_nav()
	var _victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3(8.0, 0.0, 0.0), true)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(0.0, 0.0, 0.0), false)
	var dan_ai: PartnerAI = dan.get_partner_ai()

	dan.take_damage(500.0, null)
	assert_true(dan.is_downed(), "Dan must enter DOWNED state.")
	var start_pos: Vector3 = dan.global_position
	await wait_physics_frames(20)

	assert_eq(dan_ai.get_runtime_state(), PartnerAI.RuntimeState.DISABLED)
	assert_eq(dan_ai.get_hud_status_text(), "Напарник: Ранен")
	assert_lt(dan.global_position.distance_to(start_pos), 0.05, "DOWNED partner must not move.")


func test_hud_partner_status_and_order_button_with_mobile_hotkey_stripping() -> void:
	var arena_scene: PackedScene = load("res://scenes/chapter_1_pier4.tscn") as PackedScene
	var chapter: Chapter1Pier4 = arena_scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(3)

	var hud: GameHUD = chapter.get_hud()
	var order_btn: Button = hud.get_partner_order_button()
	assert_not_null(order_btn, "GameHUD must expose PartnerOrderButton.")
	assert_eq(hud.get_partner_status_text(), "Напарник: За мной")
	assert_true(order_btn.text.contains("[G]"), "PC mode must display [G] hotkey on PartnerOrderButton.")
	assert_true(order_btn.text.contains("За мной"))

	# Clicking order button toggles inactive partner to HOLD
	order_btn.pressed.emit()
	await wait_process_frames(2)
	var inactive_dan: PlayerCharacter = chapter.get_node_or_null("Operatives/OperativeTwo") as PlayerCharacter
	assert_not_null(inactive_dan)
	assert_eq(inactive_dan.get_partner_ai().get_order(), PartnerAI.Order.HOLD)
	assert_eq(hud.get_partner_status_text(), "Напарник: Ждет")
	assert_true(order_btn.text.contains("Ждать"))

	# G key action toggles back to FOLLOW
	var g_event: InputEventAction = InputEventAction.new()
	g_event.action = InputActions.PARTNER_ORDER
	g_event.pressed = true
	chapter._unhandled_input(g_event)
	await wait_process_frames(2)
	assert_eq(inactive_dan.get_partner_ai().get_order(), PartnerAI.Order.FOLLOW)
	assert_eq(hud.get_partner_status_text(), "Напарник: За мной")

	# Mobile hotkey stripping
	hud.set_hide_pc_hotkeys(true)
	assert_false(order_btn.text.contains("["), "Mobile mode must strip [G] brackets from PartnerOrderButton.")
	assert_true(order_btn.text.contains("За мной"))

	# Controls lock disables PartnerOrderButton
	hud.set_controls_locked(true)
	assert_true(order_btn.disabled, "PartnerOrderButton must disable when controls are locked.")
	hud.set_controls_locked(false)
	assert_false(order_btn.disabled)

	# TouchLookArea exclusion check
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	var center: Vector2 = order_btn.get_global_rect().get_center()
	var t: InputEventScreenTouch = InputEventScreenTouch.new()
	t.index = 14
	t.position = center
	t.pressed = true
	var dr: InputEventScreenDrag = InputEventScreenDrag.new()
	dr.index = 14
	dr.position = center + Vector2(24.0, 0.0)
	dr.relative = Vector2(24.0, 0.0)
	hud.get_touch_look_area().process_touch_event(t)
	hud.get_touch_look_area().process_touch_event(dr)
	assert_eq(look_deltas.size(), 0, "PartnerOrderButton must be excluded from TouchLookArea.")

	# Status transitions: COMBAT_ASSIST and DOWNED (disables order button)
	hud.set_partner_status("Напарник: В бою", false, true, false)
	assert_eq(hud.get_partner_status_text(), "Напарник: В бою")
	assert_false(order_btn.disabled)
	hud.set_partner_status("Напарник: Ранен", false, false, true)
	assert_eq(hud.get_partner_status_text(), "Напарник: Ранен")
	assert_true(order_btn.disabled, "PartnerOrderButton must be disabled when partner is DOWNED.")
	hud.set_partner_status("Напарник: За мной", false, false, false)
	assert_false(order_btn.disabled)

	# Active Bluff must block silent toggling of partner order via G
	var guard: GuardAI = chapter.get_guards()[0]
	inactive_dan.global_position = guard.global_position + Vector3(0.0, 0.0, 2.5)
	guard.apply_distraction(inactive_dan, 5.0)
	await wait_process_frames(2)
	assert_true(inactive_dan.get_partner_ai().is_bluff_hold_active())
	var order_before: PartnerAI.Order = inactive_dan.get_partner_ai().get_order()
	chapter._unhandled_input(g_event)
	await wait_process_frames(2)
	assert_eq(inactive_dan.get_partner_ai().get_order(), order_before, "Pressing G during active Bluff must not silently flip queued order.")
	assert_true(hud.get_feedback_text().contains("Блеф"), "HUD feedback must explain Bluff hold when G is pressed.")

