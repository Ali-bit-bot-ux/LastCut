extends TestCase

const CAMERA_SCENE_PATH: String = "res://scenes/props/security_camera.tscn"
const PANEL_SCENE_PATH: String = "res://scenes/electric_panel.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
	_add_box(Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0))


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _add_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	_fixture_root.add_child(body)
	return body


# Fixed camera at 3 m looking north (-Z); fast alert keeps the suite short.
func _spawn_camera() -> SecurityCamera:
	var scene: PackedScene = load(CAMERA_SCENE_PATH) as PackedScene
	assert_not_null(scene, "security_camera.tscn must exist.")
	if scene == null:
		return null
	var cam: SecurityCamera = scene.instantiate() as SecurityCamera
	cam.sweep_half_angle_deg = 0.0
	cam.suspicion_to_alert_time = 0.4
	cam.suspicion_decay_time = 0.3
	cam.position = Vector3(0.0, 3.0, 0.0)
	_fixture_root.add_child(cam)
	return cam


func _spawn_victor(pos: Vector3) -> PlayerCharacter:
	var op: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	op.apply_profile(load(PROFILE_1_PATH) as CharacterProfile, null)
	op.set_active(true)
	return op


func _wait_state(cam: SecurityCamera, state: SecurityCamera.State, max_frames: int = 90) -> void:
	for _i: int in range(max_frames):
		if cam.get_state() == state:
			return
		await wait_physics_frames(1)


func test_camera_sees_operative_and_escalates_to_alert_with_guards() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	var alerts: Array[Node3D] = []
	cam.camera_alerted.connect(func(target: Node3D) -> void: alerts.append(target))
	var guard: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	guard.combat_enabled = false
	guard.position = Vector3(12.0, 0.0, 10.0)
	_fixture_root.add_child(guard)
	var victor: PlayerCharacter = _spawn_victor(Vector3(0.0, 0.0, -5.5))

	await _wait_state(cam, SecurityCamera.State.SUSPICIOUS)
	assert_eq(cam.get_state(), SecurityCamera.State.SUSPICIOUS, "Camera must first become suspicious.")
	assert_eq(alerts.size(), 0, "Alert must not be instant.")
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	var early: float = cam.get_suspicion()
	await wait_physics_frames(6)
	assert_gt(cam.get_suspicion(), early, "Suspicion must grow while the target is visible.")
	await _wait_state(cam, SecurityCamera.State.ALERT)
	assert_eq(cam.get_state(), SecurityCamera.State.ALERT)
	assert_eq(alerts.size(), 1, "Alert must fire once.")
	assert_eq(alerts[0] if not alerts.is_empty() else null, victor)
	assert_eq(guard.get_state(), GuardAI.State.ALERT, "Camera alarm must call guards.")


func test_camera_ignores_targets_behind_out_of_range_and_occluded() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	var victor: PlayerCharacter = _spawn_victor(Vector3(0.0, 0.0, 5.0))
	await wait_physics_frames(4)
	assert_false(cam.can_see(victor), "Target behind the camera must be invisible.")
	victor.global_position = Vector3(0.0, 0.0, -25.0)
	await wait_physics_frames(2)
	assert_false(cam.can_see(victor), "Target out of range must be invisible.")
	victor.global_position = Vector3(0.0, 0.0, -5.5)
	await wait_physics_frames(2)
	assert_true(cam.can_see(victor))
	_add_box(Vector3(0.0, 1.5, -3.8), Vector3(4.0, 3.0, 0.4))
	await wait_physics_frames(3)
	assert_false(cam.can_see(victor), "A wall must block the camera ray.")


func test_visible_cone_matches_real_sector() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	var cone: MeshInstance3D = cam.get_node("Head/VisionCone") as MeshInstance3D
	var bounds: AABB = cone.transform * cone.mesh.get_aabb()
	assert_approx(bounds.size.z, cam.vision_range, 0.4, "Drawn sector must reach as far as the camera sees.")
	assert_approx(bounds.size.x * 0.5, tan(deg_to_rad(cam.vision_half_angle_deg)) * cam.vision_range, 0.3)


func test_suspicion_decays_when_target_leaves() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	var victor: PlayerCharacter = _spawn_victor(Vector3(0.0, 0.0, -5.5))
	await _wait_state(cam, SecurityCamera.State.SUSPICIOUS)
	await wait_physics_frames(4)
	victor.global_position = Vector3(0.0, 0.0, 8.0)
	await _wait_state(cam, SecurityCamera.State.IDLE)
	assert_eq(cam.get_state(), SecurityCamera.State.IDLE)
	assert_approx(cam.get_suspicion(), 0.0, 0.001)


func test_electric_panel_powers_camera_off_and_set_powered_restores_it() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	var panel: ElectricPanelInteractable = (load(PANEL_SCENE_PATH) as PackedScene).instantiate() as ElectricPanelInteractable
	panel.position = Vector3(8.0, 1.2, 8.0)
	_fixture_root.add_child(panel)
	panel.register_linked_node(cam)
	var victor: PlayerCharacter = _spawn_victor(Vector3(0.0, 0.0, -5.5))
	await _wait_state(cam, SecurityCamera.State.SUSPICIOUS)

	assert_true(panel.try_interact(victor), "Victor must be able to cut the power.")
	assert_false(cam.is_powered)
	assert_eq(cam.get_state(), SecurityCamera.State.OFFLINE)
	assert_approx(cam.get_suspicion(), 0.0, 0.001)
	assert_false(cam.is_status_led_lit())
	assert_false((cam.get_node("Head/VisionCone") as Node3D).visible)
	await wait_physics_frames(40)
	assert_eq(cam.get_state(), SecurityCamera.State.OFFLINE, "Unpowered camera must never raise an alert.")
	assert_false(cam.can_see(victor))

	cam.set_powered(true)
	assert_eq(cam.get_state(), SecurityCamera.State.IDLE)
	await _wait_state(cam, SecurityCamera.State.SUSPICIOUS)
	assert_eq(cam.get_state(), SecurityCamera.State.SUSPICIOUS, "Restored camera must see again.")


func test_head_sweeps_and_led_blinks() -> void:
	var cam: SecurityCamera = _spawn_camera()
	if cam == null:
		return
	cam.sweep_half_angle_deg = 35.0
	cam.sweep_period = 1.0
	var min_yaw: float = 0.0
	var max_yaw: float = 0.0
	var saw_lit: bool = false
	var saw_dark: bool = false
	var elapsed_ms: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - elapsed_ms < 1300:
		await wait_process_frames(1)
		var yaw: float = rad_to_deg(cam.get_head_yaw())
		min_yaw = minf(min_yaw, yaw)
		max_yaw = maxf(max_yaw, yaw)
		saw_lit = saw_lit or cam.is_status_led_lit()
		saw_dark = saw_dark or not cam.is_status_led_lit()
	assert_lt(min_yaw, -20.0, "Head must sweep to one side.")
	assert_gt(max_yaw, 20.0, "Head must sweep to the other side.")
	assert_true(min_yaw > -35.5 and max_yaw < 35.5, "Sweep must stay in its sector.")
	assert_true(saw_lit and saw_dark, "Red LED must blink.")
