extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"
const PANEL_SCENE_PATH: String = "res://scenes/electric_panel.tscn"
const DOOR_SCENE_PATH: String = "res://scenes/jammed_door.tscn"
const CASE_SCENE_PATH: String = "res://scenes/target_case.tscn"
const CAMERA_PROP_SCENE_PATH: String = "res://scenes/security_camera_prop.tscn"
const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"

var _fixture_root: Node3D
var _denied_reasons: Array[String] = []


func before_each() -> void:
	_denied_reasons.clear()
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


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn_player(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var player: PlayerCharacter = scene.instantiate() as PlayerCharacter
	player.position = pos
	_fixture_root.add_child(player)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	player.apply_profile(profile, null)
	return player


func _on_denied(_character: PlayerCharacter, reason: String) -> void:
	_denied_reasons.append(reason)


func test_electric_panel_victor_only_and_disables_camera_and_light() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(0.0, 0.0, 1.5))
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(1.0, 0.0, 1.5))

	var panel_scene: PackedScene = load(PANEL_SCENE_PATH) as PackedScene
	var panel: ElectricPanelInteractable = panel_scene.instantiate() as ElectricPanelInteractable
	panel.position = Vector3(0.0, 1.2, 0.0)
	_fixture_root.add_child(panel)
	panel.interaction_denied.connect(_on_denied)

	var cam_scene: PackedScene = load(CAMERA_PROP_SCENE_PATH) as PackedScene
	var sec_cam: SecurityCameraProp = cam_scene.instantiate() as SecurityCameraProp
	_fixture_root.add_child(sec_cam)

	var sec_light: OmniLight3D = OmniLight3D.new()
	sec_light.visible = true
	_fixture_root.add_child(sec_light)

	panel.register_linked_node(sec_cam)
	panel.register_linked_node(sec_light)

	assert_true(panel.is_in_group(&"interactable"))
	assert_true(panel.is_in_group(&"clue"), "ElectricPanel should be highlighted in Cold Calculation.")
	assert_true(panel.get_prompt_text(dan).contains("Виктор"), "Denied prompt must mention Виктор.")

	# Dan is rejected
	assert_false(panel.try_interact(dan), "Dan must not activate ElectricPanel.")
	assert_false(panel.is_power_cut())
	assert_true(sec_cam.is_powered)
	assert_true(sec_light.visible)
	assert_gt(float(_denied_reasons.size()), 0.0)

	# Victor succeeds
	assert_true(panel.try_interact(victor), "Victor must activate ElectricPanel.")
	assert_true(panel.is_power_cut())
	assert_false(sec_cam.is_powered, "Linked SecurityCameraProp must turn off.")
	assert_false(sec_light.visible, "Linked OmniLight3D must turn off.")

	# One-shot guard
	assert_false(panel.try_interact(victor), "ElectricPanel must not trigger twice.")


func test_jammed_door_dan_only_opens_collision() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(0.0, 0.0, 1.5))
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, Vector3(0.5, 0.0, 1.5))

	var door_scene: PackedScene = load(DOOR_SCENE_PATH) as PackedScene
	var door: JammedDoorInteractable = door_scene.instantiate() as JammedDoorInteractable
	_fixture_root.add_child(door)
	door.interaction_denied.connect(_on_denied)

	var blocker: CollisionShape3D = door.get_node("BlockerCollision") as CollisionShape3D
	assert_false(blocker.disabled, "Closed door must block passage.")

	assert_false(door.try_interact(victor), "Victor must not open JammedDoor.")
	assert_false(door.is_open())
	assert_false(blocker.disabled)
	assert_true(door.get_prompt_text(victor).contains("Дэн"))

	assert_true(door.try_interact(dan), "Dan must open JammedDoor.")
	assert_true(door.is_open())
	assert_true(blocker.disabled, "Opening JammedDoor must disable blocker collision.")


func test_target_case_pickup_by_either_operative() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(0.0, 0.0, 1.0))
	var case_scene: PackedScene = load(CASE_SCENE_PATH) as PackedScene
	var target_case: TargetCaseInteractable = case_scene.instantiate() as TargetCaseInteractable
	_fixture_root.add_child(target_case)

	assert_true(target_case.is_in_group(&"clue"))
	assert_true(target_case.try_interact(victor))
	assert_true(target_case.is_secured())
	assert_false(target_case.is_available())


func test_player_focus_detection_and_hud_interact_button_exclusion() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, Vector3(0.0, 0.0, 2.0))
	victor.set_active(true)

	var panel_scene: PackedScene = load(PANEL_SCENE_PATH) as PackedScene
	var panel: ElectricPanelInteractable = panel_scene.instantiate() as ElectricPanelInteractable
	panel.position = Vector3(0.0, 1.2, 0.0)
	_fixture_root.add_child(panel)

	await wait_physics_frames(2)
	assert_eq(victor.find_focused_interactable(), panel, "Player facing panel within range must focus it.")

	# Turn 180 deg away
	victor.rotation.y = PI
	await wait_physics_frames(2)
	assert_eq(victor.find_focused_interactable(), null, "Player facing away must not focus panel.")

	# Turn back but move out of range
	victor.rotation.y = 0.0
	victor.position = Vector3(0.0, 0.0, 5.0)
	await wait_physics_frames(2)
	assert_eq(victor.find_focused_interactable(), null, "Player out of range must not focus panel.")

	# Wall between player and panel blocks focus even within range
	var wall: StaticBody3D = StaticBody3D.new()
	var wall_shape: CollisionShape3D = CollisionShape3D.new()
	var wall_box: BoxShape3D = BoxShape3D.new()
	wall_box.size = Vector3(3.0, 3.0, 0.3)
	wall_shape.shape = wall_box
	wall.position = Vector3(0.0, 1.5, 1.0)
	wall.add_child(wall_shape)
	_fixture_root.add_child(wall)
	victor.position = Vector3(0.0, 0.0, 2.0)
	await wait_physics_frames(2)
	assert_eq(victor.find_focused_interactable(), null, "Wall must block interactable focus.")
	wall.queue_free()

	# HUD prompt & TouchLookArea button exclusion
	var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	add_child(hud)
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)

	hud.set_interaction_prompt("[E] Электрический щиток", true)
	assert_true(hud.get_interaction_prompt_text().contains("щиток"))
	assert_false(hud.get_interact_button().disabled)

	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	var look_area: TouchLookArea = hud.get_touch_look_area()
	var btn_center: Vector2 = hud.get_interact_button().get_global_rect().get_center()
	var ev_touch: InputEventScreenTouch = InputEventScreenTouch.new()
	ev_touch.index = 7
	ev_touch.position = btn_center
	ev_touch.pressed = true
	var ev_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	ev_drag.index = 7
	ev_drag.position = btn_center + Vector2(20.0, 0.0)
	ev_drag.relative = Vector2(20.0, 0.0)
	look_area.process_touch_event(ev_touch)
	look_area.process_touch_event(ev_drag)
	assert_eq(look_deltas.size(), 0, "Touch on InteractButton must not trigger camera look.")

	hud.set_interaction_prompt("", false)
	assert_eq(hud.get_interaction_prompt_text(), "")
	hud.queue_free()

