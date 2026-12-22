extends TestCase

const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"

var _fixture_root: Node3D
var _game_camera: Camera3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
	_game_camera = Camera3D.new()
	_fixture_root.add_child(_game_camera)
	_game_camera.make_current()


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _new_manager() -> CutsceneManager:
	var manager: CutsceneManager = CutsceneManager.new()
	_fixture_root.add_child(manager)
	return manager


func _make_shots(duration: float, started: Array[int]) -> Array[CutsceneShot]:
	var a: Transform3D = CutsceneShot.look(Vector3(0.0, 5.0, 10.0), Vector3.ZERO)
	var b: Transform3D = CutsceneShot.look(Vector3(4.0, 2.0, 4.0), Vector3.ZERO)
	var c: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0))
	return [
		CutsceneShot.create(a, b, duration, "ТИТР", func() -> void: started.append(1)),
		CutsceneShot.create(b, c, duration, "", func() -> void: started.append(2)),
	]


func test_cutscene_plays_shots_in_order_and_returns_the_camera() -> void:
	var manager: CutsceneManager = _new_manager()
	var started: Array[int] = []
	var finished: Array[bool] = []
	manager.cutscene_finished.connect(func(skipped: bool) -> void: finished.append(skipped))
	manager.play(_make_shots(0.25, started))
	assert_true(manager.is_playing())
	assert_true(manager.get_camera().current, "The cutscene owns the view.")
	assert_eq(manager.get_title_text(), "ТИТР")
	await wait_seconds(0.35)
	assert_eq(started, [1, 2] as Array[int])
	assert_eq(manager.get_title_text(), "")
	await wait_seconds(0.4)
	assert_eq(finished, [false] as Array[bool])
	assert_false(manager.is_playing())
	assert_true(_game_camera.current, "The gameplay camera must be restored.")
	assert_lt(manager.get_camera().global_position.distance_to(Vector3(0.0, 1.6, 0.0)), 0.01, "The last frame must match the final shot.")


func test_skip_finishes_once() -> void:
	var manager: CutsceneManager = _new_manager()
	var started: Array[int] = []
	var finished: Array[bool] = []
	manager.cutscene_finished.connect(func(skipped: bool) -> void: finished.append(skipped))
	manager.play(_make_shots(30.0, started))
	manager.skip()
	manager.skip()
	assert_eq(finished, [true] as Array[bool])
	assert_true(_game_camera.current)
	manager.play([] as Array[CutsceneShot])
	assert_false(manager.is_playing(), "An empty cutscene must not lock the game.")


func test_subtitles_follow_the_radio_only_during_a_cutscene() -> void:
	var manager: CutsceneManager = _new_manager()
	var radio: RadioDialogueManager = RadioDialogueManager.new()
	_fixture_root.add_child(radio)
	manager.bind_radio(radio)
	radio.enqueue_line(RadioDialogueManager.SPEAKER_DAN, "До катсцены", 0.05)
	assert_eq(manager.get_subtitle_text(), "")
	radio.clear()
	var started: Array[int] = []
	manager.play(_make_shots(30.0, started))
	radio.enqueue_line(RadioDialogueManager.SPEAKER_COMMANDER, "Выходите.", 5.0)
	assert_true(manager.get_subtitle_text().contains("КОМАНДИР"))
	assert_true(manager.get_subtitle_text().contains("Выходите."))
	manager.skip()
	assert_eq(manager.get_subtitle_text(), "")


func test_guard_without_perception_ignores_operatives_and_noise() -> void:
	var op: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	op.profile = load("res://resources/character_1_profile.tres") as CharacterProfile
	op.position = Vector3(0.0, 0.0, -3.0)
	_fixture_root.add_child(op)
	op.set_active(true)
	var guard: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	_fixture_root.add_child(guard)
	guard.perception_enabled = false
	guard.hear_noise(op.global_position, op)
	await wait_physics_frames(10)
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	guard.perception_enabled = true
	await wait_physics_frames(5)
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS)
