extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(50.0, 1.0, 50.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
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


func _spawn_player(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	assert_not_null(scene, "player_character.tscn must exist.")
	var player: PlayerCharacter = scene.instantiate() as PlayerCharacter
	player.position = pos
	_fixture_root.add_child(player)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	player.apply_profile(profile, _world_env)
	return player


func test_active_moves_using_profile_speed_and_hides_body() -> void:
	var p1: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(-4.0, 0.0, 0.0))
	var p2: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(4.0, 0.0, 0.0))

	p1.set_active(true)
	p2.set_active(true)
	assert_false(p1.is_visual_body_visible(), "Active player body must be hidden in FPS view.")
	assert_false(p2.is_visual_body_visible(), "Active player body must be hidden in FPS view.")

	p1.set_touch_move_input(Vector2(0.0, -1.0))
	p2.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(20)

	var dist_1: float = p1.global_position.distance_to(Vector3(-4.0, 0.0, 0.0))
	var dist_2: float = p2.global_position.distance_to(Vector3(4.0, 0.0, 0.0))
	assert_gt(dist_1, 0.5, "Character 1 should move forward.")
	assert_gt(dist_2, dist_1, "Character 2 (faster move_speed) should travel further than Character 1.")


func test_inactive_character_shows_body_and_ignores_input() -> void:
	var player: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(0.0, 0.0, 0.0))
	player.set_active(true)
	player.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(5)

	player.set_active(false)
	assert_true(player.is_visual_body_visible(), "Inactive character body must be visible.")
	assert_approx(player.velocity.x, 0.0, 0.001, "Horizontal velocity X must reset immediately.")
	assert_approx(player.velocity.z, 0.0, 0.001, "Horizontal velocity Z must reset immediately.")

	var frozen_pos: Vector3 = player.global_position
	var frozen_yaw: float = player.rotation.y
	var frozen_pitch: float = player.get_head_pitch()

	player.set_touch_move_input(Vector2(1.0, -1.0))
	player.apply_look_delta(Vector2(120.0, -80.0))
	player.trigger_ability()
	await wait_physics_frames(10)

	assert_approx(player.global_position.x, frozen_pos.x, 0.02, "Inactive character must not move X.")
	assert_approx(player.global_position.z, frozen_pos.z, 0.02, "Inactive character must not move Z.")
	assert_approx(player.rotation.y, frozen_yaw, 0.001, "Inactive character must not rotate yaw.")
	assert_approx(player.get_head_pitch(), frozen_pitch, 0.001, "Inactive character must not rotate pitch.")
	assert_false(player.get_ability().is_active, "Inactive character must ignore trigger_ability.")


func test_look_rotation_and_pitch_clamp() -> void:
	var player: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3.ZERO)
	player.set_active(true)

	var initial_yaw: float = player.rotation.y
	player.apply_look_delta(Vector2(100.0, 0.0))
	assert_ne(player.rotation.y, initial_yaw, "Horizontal delta must rotate yaw.")

	var max_pitch: float = deg_to_rad(85.0)
	player.apply_look_delta(Vector2(0.0, -50000.0))
	assert_approx(player.get_head_pitch(), max_pitch, 0.001, "Upward pitch must clamp at +85 deg.")

	player.apply_look_delta(Vector2(0.0, 50000.0))
	assert_approx(player.get_head_pitch(), -max_pitch, 0.001, "Downward pitch must clamp at -85 deg.")


func test_input_actions_registered_idempotently() -> void:
	InputActions.ensure_registered()
	InputActions.ensure_registered()
	assert_true(InputMap.has_action(InputActions.MOVE_FORWARD))
	assert_true(InputMap.has_action(InputActions.MOVE_BACK))
	assert_true(InputMap.has_action(InputActions.MOVE_LEFT))
	assert_true(InputMap.has_action(InputActions.MOVE_RIGHT))
	assert_true(InputMap.has_action(InputActions.SWITCH_CHARACTER))
	assert_true(InputMap.has_action(InputActions.USE_ABILITY))
	assert_true(InputMap.has_action(InputActions.INTERACT))
	assert_true(InputMap.has_action(InputActions.TOGGLE_TOUCH_HUD))
	assert_true(InputMap.has_action(InputActions.RELEASE_MOUSE))

	var ability_has_q: bool = false
	var ability_has_e: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.USE_ABILITY):
		if ev is InputEventKey:
			var key_ev: InputEventKey = ev as InputEventKey
			if key_ev.physical_keycode == KEY_Q or key_ev.keycode == KEY_Q:
				ability_has_q = true
			if key_ev.physical_keycode == KEY_E or key_ev.keycode == KEY_E:
				ability_has_e = true
	assert_true(ability_has_q, "USE_ABILITY must be bound to Q.")
	assert_false(ability_has_e, "USE_ABILITY must not conflict with E (reserved for INTERACT).")

	var interact_has_e: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.INTERACT):
		if ev is InputEventKey:
			var key_ev: InputEventKey = ev as InputEventKey
			if key_ev.physical_keycode == KEY_E or key_ev.keycode == KEY_E:
				interact_has_e = true
	assert_true(interact_has_e, "INTERACT must be bound to E.")


func test_visual_root_slot_and_swappable_model_children() -> void:
	var player: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3.ZERO)
	assert_true(player.has_node("VisualRoot"), "PlayerCharacter must contain VisualRoot model slot.")
	var visual_root: Node3D = player.get_visual_root()
	assert_not_null(visual_root, "get_visual_root() must return VisualRoot.")
	assert_eq(player.get_character_id(), &"victor", "Character 1 ID must be victor.")

	var has_model: bool = visual_root.get_node_or_null("CharacterModel") != null
	assert_true(has_model, "VisualRoot must contain installed Mixamo CharacterModel.")
	var model_node: Node3D = visual_root.get_node_or_null("CharacterModel") as Node3D
	if model_node != null:
		assert_approx(wrapf(model_node.rotation.y - PI, -PI, PI), 0.0, 0.05, "Mixamo model must face forward (-Z).")

	# Simulate swapping placeholder meshes out for a future .glb + AnimationTree
	for child: Node in visual_root.get_children():
		child.free()
	await wait_process_frames(1)

	var profile_2: CharacterProfile = load(PROFILE_2_PATH) as CharacterProfile
	player.apply_profile(profile_2, _world_env)
	assert_eq(player.get_character_id(), &"dan")
	player.set_active(false)
	assert_true(player.is_visual_body_visible())
	player.set_active(true)
	assert_false(player.is_visual_body_visible())
	player.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(10)
	assert_gt(player.global_position.length(), 0.2, "Movement must still work when VisualRoot meshes are replaced.")

