extends TestCase
## Mechanics shared by chapters 3-5: timed hacks, security doors, investigated noise, cutscene actors.

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PANEL_SCENE_PATH: String = "res://scenes/electric_panel.tscn"
const DOOR_SCENE_PATH: String = "res://scenes/security_door.tscn"
const CAMERA_SCENE_PATH: String = "res://scenes/props/security_camera.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn(path: String, position: Vector3 = Vector3.ZERO) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	node.position = position
	_fixture_root.add_child(node)
	return node


func _spawn_operative(profile_index: int, position: Vector3) -> PlayerCharacter:
	var op: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	op.profile = load("res://resources/character_%d_profile.tres" % profile_index) as CharacterProfile
	op.position = position
	_fixture_root.add_child(op)
	op.set_physics_process(false)
	op.set_active(true)
	return op


func test_panel_is_instant_by_default_and_timed_when_asked() -> void:
	var victor: PlayerCharacter = _spawn_operative(1, Vector3(0.0, 0.0, 1.2))
	var instant: ElectricPanelInteractable = _spawn(PANEL_SCENE_PATH) as ElectricPanelInteractable
	assert_true(instant.try_interact(victor))
	assert_true(instant.is_power_cut(), "Chapters 1 and 2 keep the instant panel.")

	var timed: ElectricPanelInteractable = _spawn(PANEL_SCENE_PATH) as ElectricPanelInteractable
	timed.hack_duration = 0.3
	assert_true(timed.get_prompt_text(victor).contains("0.3"))
	assert_true(timed.try_interact(victor))
	assert_true(timed.is_hacking())
	assert_false(timed.is_power_cut())
	assert_false(timed.try_interact(victor), "A running hack must not restart.")
	await wait_seconds(0.4)
	assert_true(timed.is_power_cut())
	assert_false(timed.is_available())


func test_timed_hack_is_cancelled_by_leaving_and_can_be_repeated() -> void:
	var victor: PlayerCharacter = _spawn_operative(1, Vector3(0.0, 0.0, 1.2))
	var panel: ElectricPanelInteractable = _spawn(PANEL_SCENE_PATH) as ElectricPanelInteractable
	panel.hack_duration = 0.4
	var cancelled: Array[int] = []
	panel.hack_cancelled.connect(func() -> void: cancelled.append(1))
	panel.try_interact(victor)
	victor.global_position = Vector3(0.0, 0.0, 9.0)
	await wait_process_frames(3)
	assert_eq(cancelled.size(), 1)
	assert_false(panel.is_hacking())
	assert_true(panel.is_available())
	victor.global_position = Vector3(0.0, 0.0, 1.2)
	assert_true(panel.try_interact(victor))
	await wait_seconds(0.5)
	assert_true(panel.is_power_cut())


func test_security_door_needs_victor_and_toggles_the_blocker() -> void:
	var victor: PlayerCharacter = _spawn_operative(1, Vector3(0.0, 0.0, 1.5))
	var dan: PlayerCharacter = _spawn_operative(2, Vector3(1.0, 0.0, 1.5))
	var door: SecurityDoorInteractable = _spawn(DOOR_SCENE_PATH) as SecurityDoorInteractable
	door.hack_duration = 0.2
	var toggles: Array[bool] = []
	door.door_toggled.connect(func(is_open: bool) -> void: toggles.append(is_open))
	assert_false(door.try_interact(dan))
	assert_true(door.try_interact(victor))
	assert_false(door.is_open())
	await wait_seconds(0.3)
	assert_true(door.is_open())
	await wait_physics_frames(1)
	assert_true((door.get_node("BlockerCollision") as CollisionShape3D).disabled)

	door.close_and_lock("Заблокировано")
	await wait_physics_frames(1)
	assert_false(door.is_open())
	assert_false((door.get_node("BlockerCollision") as CollisionShape3D).disabled)
	assert_false(door.can_interact(victor))
	assert_true(door.get_prompt_text(victor).contains("Заблокировано"))
	door.release_lock()
	assert_true(door.can_interact(victor), "A released door can be hacked again.")
	door.open()
	assert_eq(toggles, [true, false, true] as Array[bool])


func test_guard_investigates_a_noise_without_raising_the_alarm() -> void:
	var guard: GuardAI = _spawn(GUARD_SCENE_PATH) as GuardAI
	guard.suspicion_decay_time = 0.4
	await wait_physics_frames(2)
	var alarms: Array[int] = []
	guard.alert_triggered.connect(func(_t: Node3D) -> void: alarms.append(1))
	# The guard looks along -Z, the noise comes from behind.
	assert_true(guard.investigate_noise(Vector3(0.0, 0.0, 6.0), 0.6))
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS)
	await wait_physics_frames(14)
	assert_gt((-guard.global_basis.z).dot(Vector3.BACK), 0.3, "The guard must turn towards the noise.")
	await wait_physics_frames(40)
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Nothing was found, so the patrol goes on.")
	assert_eq(alarms.size(), 0)
	guard.perception_enabled = false
	assert_false(guard.investigate_noise(Vector3(0.0, 0.0, 6.0), 0.6))


func test_noise_system_draws_attention_only_nearby() -> void:
	var near: GuardAI = _spawn(GUARD_SCENE_PATH, Vector3(4.0, 0.0, 0.0)) as GuardAI
	var far: GuardAI = _spawn(GUARD_SCENE_PATH, Vector3(14.0, 0.0, 0.0)) as GuardAI
	var above: GuardAI = _spawn(GUARD_SCENE_PATH, Vector3(1.0, 4.2, 0.0)) as GuardAI
	assert_eq(NoiseSystem.draw_attention(get_tree(), Vector3.ZERO, 6.0, 0.4), 1)
	assert_eq(near.get_state(), GuardAI.State.SUSPICIOUS)
	assert_eq(far.get_state(), GuardAI.State.PATROL)
	assert_eq(above.get_state(), GuardAI.State.PATROL, "A floor slab muffles quiet noises.")


func test_walls_muffle_quiet_noise() -> void:
	var guard: GuardAI = _spawn(GUARD_SCENE_PATH, Vector3(4.0, 0.0, 0.0)) as GuardAI
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 3.0, 6.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(2.0, 1.5, 0.0)
	_fixture_root.add_child(wall)
	await wait_physics_frames(2)
	assert_eq(NoiseSystem.draw_attention(get_tree(), Vector3.ZERO, 6.0, 0.4), 0, "Four meters away behind a wall.")
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	assert_eq(NoiseSystem.draw_attention(get_tree(), Vector3.ZERO, 6.0, 0.4, true), 1, "A kicked door is part of the wall.")


func test_cutscene_actor_poses_and_walks() -> void:
	var dan: CutsceneActor = CutsceneActor.create(
		CutsceneActor.Kind.DAN, Vector3(1.0, 0.0, 0.0), Vector3(1.0, 0.0, 5.0), CharacterAnimator.ANIM_TALK
	)
	_fixture_root.add_child(dan)
	assert_eq(dan.get_pose(), CharacterAnimator.ANIM_TALK)
	assert_gt((-dan.global_basis.z).dot(Vector3.BACK), 0.99, "The actor faces the given point.")
	dan.walk_to(Vector3(1.0, 0.0, 2.0), 0.2, CharacterAnimator.ANIM_IDLE)
	assert_eq(dan.get_pose(), CharacterAnimator.ANIM_WALK)
	await wait_seconds(0.35)
	assert_lt(dan.global_position.distance_to(Vector3(1.0, 0.0, 2.0)), 0.01)
	assert_eq(dan.get_pose(), CharacterAnimator.ANIM_IDLE)

	for kind: CutsceneActor.Kind in [CutsceneActor.Kind.VICTOR, CutsceneActor.Kind.GUARD, CutsceneActor.Kind.BROKER]:
		var actor: CutsceneActor = CutsceneActor.create(kind, Vector3.ZERO, Vector3.FORWARD)
		_fixture_root.add_child(actor)
		assert_not_null(actor.get_node_or_null("VisualRoot/%s" % CharacterModelSetup.MODEL_NODE_NAME))
		assert_false(actor.is_in_group(PlayerCharacter.OPERATIVE_GROUP), "Actors must be invisible to the gameplay code.")


func test_broker_has_his_own_radio_voice() -> void:
	var radio: RadioDialogueManager = RadioDialogueManager.new()
	_fixture_root.add_child(radio)
	var names: Array[String] = []
	radio.line_started.connect(func(_id: StringName, shown: String, _t: String, _c: Color) -> void: names.append(shown))
	radio.enqueue_line(RadioDialogueManager.SPEAKER_BROKER, "Добрый вечер.", 1.0)
	assert_eq(names, ["БРОКЕР"] as Array[String])


func test_every_camera_of_a_location_can_raise_the_alarm() -> void:
	var arena: Chapter1Pier4 = (load("res://scenes/chapter_1_pier4.tscn") as PackedScene).instantiate() as Chapter1Pier4
	var extra: SecurityCamera = (load(CAMERA_SCENE_PATH) as PackedScene).instantiate() as SecurityCamera
	extra.name = "ExtraCamera"
	arena.add_child(extra)
	_fixture_root.add_child(arena)
	assert_eq(arena.get_security_cameras().size(), 2)
	assert_false(arena.is_loud())
	extra.camera_alerted.emit(null)
	assert_true(arena.is_loud())


func test_walker_without_progress_steps_back_and_aside() -> void:
	var steering: NavSteering = NavSteering.new()
	var delta: float = 1.0 / 60.0
	var position: Vector3 = Vector3.ZERO
	for _i: int in range(40):
		position += Vector3.FORWARD * 3.0 * delta
		assert_eq(steering.steer(position, Vector3.FORWARD, 3.0, delta), Vector3.FORWARD, "Free walking is not changed.")
		await wait_physics_frames(1)
	var sides: Array[float] = []
	for _i: int in range(90):
		var walk: Vector3 = steering.steer(position, Vector3.FORWARD, 3.0, delta)
		if walk != Vector3.FORWARD:
			assert_gt(walk.z, 0.1, "It steps back from the obstacle.")
			if sides.is_empty() or signf(walk.x) != sides[sides.size() - 1]:
				sides.append(signf(walk.x))
		await wait_physics_frames(1)
	assert_gt(float(sides.size()), 1.0, "It tries both sides.")


func test_two_patrols_pass_each_other_in_a_corridor() -> void:
	var arena: Chapter1Pier4 = (load("res://scenes/chapter_1_pier4.tscn") as PackedScene).instantiate() as Chapter1Pier4
	_fixture_root.add_child(arena)
	var guards: Array[GuardAI] = arena.get_guards()
	assert_true(guards[1] in guards[0].get_collision_exceptions())
	assert_true(guards[0] in guards[2].get_collision_exceptions())
