extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn_guard(pos: Vector3) -> GuardAI:
	var scene: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	var guard: GuardAI = scene.instantiate() as GuardAI
	guard.position = pos
	guard.patrol_speed = 0.0
	_fixture_root.add_child(guard)
	return guard


func _spawn_operative(pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(PROFILE_1_PATH) as CharacterProfile
	op.apply_profile(profile, null)
	return op


func test_guard_flashlight_properties_and_turns_off_on_neutralized() -> void:
	var guard: GuardAI = _spawn_guard(Vector3.ZERO)
	var flashlight: SpotLight3D = guard.get_flashlight()
	assert_not_null(flashlight, "Guard must expose SpotLight3D Flashlight.")
	if flashlight == null:
		return

	assert_eq(flashlight.name, "Flashlight")
	assert_true(flashlight.visible, "Flashlight must be enabled while guard is active.")
	assert_false(flashlight.shadow_enabled, "Guard Flashlight must disable shadows for Android Mobile perf.")
	assert_gt(flashlight.light_color.b, flashlight.light_color.r, "Guard Flashlight must have a cool blue-white tint.")
	var light_forward: Vector3 = -flashlight.global_transform.basis.z
	assert_lt(light_forward.z, -0.8, "Guard Flashlight must face forward along -Z.")

	# Lethal damage turns flashlight off
	guard.take_damage(100.0)
	assert_true(guard.is_neutralized())
	assert_false(flashlight.visible, "Flashlight must turn off when guard is NEUTRALIZED by damage.")

	# Silent neutralization also turns flashlight off
	var guard2: GuardAI = _spawn_guard(Vector3(6.0, 0.0, 0.0))
	var flashlight2: SpotLight3D = guard2.get_flashlight()
	assert_not_null(flashlight2)
	guard2.neutralize_silently()
	assert_true(guard2.is_neutralized())
	assert_false(flashlight2.visible, "Flashlight must turn off when guard is neutralized silently.")


func test_state_indicator_hidden_in_patrol_and_visible_in_active_states() -> void:
	var guard: GuardAI = _spawn_guard(Vector3.ZERO)
	guard.suspicion_to_alert_time = 1.2
	guard.suspicion_decay_time = 0.2
	guard.vision_range = 8.0

	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_false(guard.is_indicator_visible(), "StateIndicator must be hidden in PATROL by default.")
	assert_true(guard.get_state_indicator_text().contains("PATROL"), "Indicator text must still track PATROL state.")

	# SUSPICIOUS -> visible
	var op: PlayerCharacter = _spawn_operative(Vector3(0.0, 0.0, -4.0))
	await wait_physics_frames(4)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS)
	assert_true(guard.is_indicator_visible(), "StateIndicator must be visible in SUSPICIOUS.")

	# DISTRACTED -> visible
	assert_true(guard.apply_distraction(op, 0.2))
	assert_eq(guard.get_state(), GuardAI.State.DISTRACTED)
	assert_true(guard.is_indicator_visible(), "StateIndicator must be visible in DISTRACTED.")

	# Move player out of sight and wait for distraction to end -> back to PATROL -> hidden
	op.global_position = Vector3(0.0, 0.0, 12.0)
	await wait_seconds(0.32)
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_false(guard.is_indicator_visible(), "StateIndicator must hide again on return to PATROL.")

	# ALERT -> visible
	guard.hear_noise(op.global_position, op)
	assert_eq(guard.get_state(), GuardAI.State.ALERT)
	assert_true(guard.is_indicator_visible(), "StateIndicator must be visible in ALERT.")

	# NEUTRALIZED -> hidden
	guard.neutralize_silently()
	assert_eq(guard.get_state(), GuardAI.State.NEUTRALIZED)
	assert_false(guard.is_indicator_visible(), "StateIndicator must hide in NEUTRALIZED.")

	# VisualRoot swap safety keeps Flashlight & StateIndicator intact
	var guard3: GuardAI = _spawn_guard(Vector3(-8.0, 0.0, 0.0))
	var vr: Node3D = guard3.get_visual_root()
	if guard3.get_character_animator() != null:
		guard3.get_character_animator().unbind()
	for child: Node in vr.get_children():
		vr.remove_child(child)
		child.queue_free()
	await wait_process_frames(2)
	assert_not_null(guard3.get_flashlight(), "Flashlight must live outside VisualRoot.")
	assert_true(guard3.get_flashlight().visible)
	assert_not_null(guard3.get_node_or_null("StateIndicator"), "StateIndicator must live outside VisualRoot.")

