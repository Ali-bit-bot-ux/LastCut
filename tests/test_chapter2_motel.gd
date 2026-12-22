extends TestCase

const CHAPTER_2_SCENE_PATH: String = "res://scenes/chapter_2_motel_north.tscn"
const FLOOR_2_Y: float = 3.6

var _fixture_root: Node3D


func before_each() -> void:
	StoryState.get_instance(get_tree()).reset_campaign()
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _instantiate() -> Chapter2MotelNorth:
	return (load(CHAPTER_2_SCENE_PATH) as PackedScene).instantiate() as Chapter2MotelNorth


func _spawn_chapter() -> Chapter2MotelNorth:
	var chapter: Chapter2MotelNorth = _instantiate()
	chapter.auto_change_scene = false
	_fixture_root.add_child(chapter)
	for _i: int in range(60):
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			break
	await wait_physics_frames(4)
	assert_true(chapter.is_navigation_ready())
	for g: GuardAI in chapter.get_guards():
		g.combat_enabled = false
		g.perception_enabled = false
		g.patrol_speed = 0.0
	return chapter


func _find_all(node: Node, predicate: Callable, out_list: Array[Node]) -> void:
	if predicate.call(node):
		out_list.append(node)
	for child: Node in node.get_children():
		_find_all(child, predicate, out_list)


func _count(root: Node, predicate: Callable) -> int:
	var found: Array[Node] = []
	_find_all(root, predicate, found)
	return found.size()


func _assert_reachable(nav_map: RID, from: Vector3, goal: Vector3) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, from, goal, true)
	var end: Vector3 = path[path.size() - 1] if not path.is_empty() else Vector3.INF
	var gap: float = Vector2(end.x - goal.x, end.z - goal.z).length()
	assert_true(gap < 0.7 and absf(end.y - goal.y) < 0.6, "Goal %s unreachable, path ends at %s." % [str(goal), str(end)])


func test_commander_drops_a_reachable_phone_even_next_to_a_wall() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var phone: CommanderPhone = chapter.get_commander_phone()
	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_false(phone.is_available())
	for g: GuardAI in chapter.get_guards():
		if not g is CommanderGuard:
			g.neutralize_silently(victor)
	assert_false(phone.is_dropped(), "Regular cleaners do not carry the phone.")
	var corner: Vector3 = Vector3(-11.6, 0.02, -9.6)
	chapter.get_commander().global_position = corner
	await wait_physics_frames(2)
	chapter.get_commander().take_damage(500.0, victor)
	assert_true(phone.is_dropped())
	assert_lt(phone.global_position.distance_to(corner), 2.5)
	assert_approx(phone.global_position.y, 0.0, 0.06, "The phone lies on the floor.")
	_assert_reachable(chapter.get_navigation_region().get_navigation_map(), victor.global_position, phone.global_position)


func test_phone_is_never_walled_in() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var commander: CommanderGuard = chapter.get_commander()
	# Next to solid blocks: balconies, ground floor, stairs, the car.
	for spot: Vector3 in [
		Vector3(-3.0, 3.62, -9.6), Vector3(-11.6, 3.62, 2.0), Vector3(-6.0, 0.02, -9.6),
		Vector3(-11.6, 0.02, 2.0), Vector3(10.4, 1.9, -4.2), Vector3(2.6, 0.02, 3.0),
	]:
		for yaw_deg: float in [0.0, 90.0, 180.0, 270.0]:
			commander.global_position = spot
			commander.rotation.y = deg_to_rad(yaw_deg)
			var found: Vector3 = chapter.find_phone_spot(spot)
			_assert_reachable(nav_map, chapter.get_extraction_zone().global_position, found)
			assert_lt(found.distance_to(spot), 2.0, "Phone flew from %s to %s." % [str(spot), str(found)])


func test_full_chapter_scenario() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	var radio: RadioDialogueManager = chapter.get_radio_manager()
	var hud: GameHUD = chapter.get_hud()
	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_eq(victor.get_character_id(), &"victor")
	assert_true(radio.has_triggered(&"motel_intro"))
	assert_true(chapter.get_objective_text().contains("омандир"))

	# Dan talks to the commander, Victor knocks him out from behind.
	var commander: CommanderGuard = chapter.get_commander()
	var dan: PlayerCharacter = chapter.get_node("Operatives/OperativeTwo") as PlayerCharacter
	dan.global_position = commander.global_position + Vector3(-3.0, 0.05, 0.0)
	chapter.get_switcher().switch_to_index(1)
	await chapter.get_switcher().switch_completed
	dan.trigger_ability()
	assert_eq(commander.get_state(), GuardAI.State.DISTRACTED)
	chapter.get_switcher().switch_to_index(0)
	await chapter.get_switcher().switch_completed
	victor.global_position = commander.global_position + commander.global_transform.basis.z * 1.3
	victor.look_at(commander.global_position + Vector3(0.0, victor.global_position.y - commander.global_position.y, 0.0))
	await wait_physics_frames(2)
	assert_true(victor.try_melee_attack())
	assert_true(commander.is_neutralized())

	var phone: CommanderPhone = chapter.get_commander_phone()
	var zone: ExtractionZone = chapter.get_extraction_zone()
	assert_true(phone.is_available())
	assert_false(zone.is_unlocked())
	assert_true(phone.try_interact(victor))
	assert_true(zone.is_unlocked())
	assert_true(radio.has_triggered(&"commander_phone"))

	# Greedy detour.
	var trunk: TrunkCash = chapter.get_bonus_safe() as TrunkCash
	trunk.victor_crack_duration = 0.2
	victor.global_position = trunk.to_global(Vector3(0.0, 0.05, 1.6))
	assert_true(trunk.try_interact(victor))
	await wait_seconds(0.35)
	assert_true(trunk.is_completed())

	victor.global_position = zone.global_position
	await wait_physics_frames(4)
	assert_true(hud.is_mission_victory())
	assert_true(hud.get_mission_summary_text().contains("Тихо"))
	var story: StoryState = StoryState.get_instance(get_tree())
	assert_eq(story.total_cash, trunk.payout_amount, "The phone itself is worth no money.")
	assert_eq(story.greed_score, 1)
	assert_eq(story.stealth_rating, 1)
	assert_eq(story.lethal_count, 0)
	assert_true(story.is_chapter_unlocked(3))
	assert_true(hud.get_next_chapter_button().visible, "The campaign goes on to chapter 3.")


func test_story_lines_follow_the_script() -> void:
	var intro: String = str(Chapter2MotelNorth.get_intro_lines())
	assert_true(intro.contains("долг") and intro.contains("commander"), "The commander must hint at Dan's old debt.")
	var phone: String = str(Chapter2MotelNorth.get_phone_lines())
	assert_true(phone.contains("Закрытый лот") and phone.contains("dan"))
	assert_gt(float(Chapter2MotelNorth.get_outro_lines().size()), 1.0)


func test_planning_then_intro_then_gameplay() -> void:
	var chapter: Chapter2MotelNorth = _instantiate()
	chapter.skip_planning_in_headless = false
	chapter.skip_cutscenes_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	var overlay: HeistPlanningOverlay = chapter.get_planning_overlay()
	assert_true(chapter.is_planning_active())
	assert_true(chapter.get_hud().get_map_title().contains("МОТЕЛЬ"))
	assert_true(overlay.get_title_text().contains("МОТЕЛЬ"))
	assert_false(overlay.get_paper_texture_rect().visible, "The Pier 4 paper map must not be shown for the motel.")
	var labels: Array[String] = []
	for point: Dictionary in chapter.get_tactical_points():
		labels.append(str(point["label"]))
	assert_eq(labels, ["Держать балкон", "Спуск по правой лестнице", "Отвлечь патруль во дворе"] as Array[String])
	overlay.select_starting_character(&"dan")
	overlay.select_approach(HeistPlanData.Approach.LOUD)
	overlay.get_start_button().pressed.emit()

	var cutscene: CutsceneManager = chapter.get_cutscene_manager()
	assert_true(cutscene.is_playing(), "The intro follows the plan.")
	assert_false(get_tree().paused, "Rain and patrols keep moving during the intro.")
	assert_false(chapter.get_hud().visible)
	assert_false(chapter.get_guards()[0].perception_enabled)
	var dan: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_eq(dan.get_character_id(), &"dan")
	assert_false(dan.is_active())
	var pause: InputEventAction = InputEventAction.new()
	pause.action = InputActions.RELEASE_MOUSE
	pause.pressed = true
	chapter._unhandled_input(pause)
	assert_false(get_tree().paused, "Pause is locked during a cutscene.")

	cutscene.skip()
	assert_true(dan.is_active())
	assert_true(chapter.get_hud().visible)
	assert_true(chapter.get_guards()[0].perception_enabled)
	assert_true(chapter.get_switcher().get_camera().current)
	assert_lt(cutscene.get_camera().global_position.distance_to(dan.get_camera_global_transform().origin), 0.3, "The intro must land in the hero's eyes.")


func test_outro_plays_before_the_summary_and_progress_is_already_saved() -> void:
	var chapter: Chapter2MotelNorth = await _spawn_chapter()
	chapter.skip_cutscenes_in_headless = false
	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	chapter.get_commander().neutralize_silently(victor)
	chapter.get_commander_phone().try_interact(victor)
	victor.global_position = chapter.get_extraction_zone().global_position
	await wait_physics_frames(4)
	assert_true(chapter.get_cutscene_manager().is_playing())
	assert_false(chapter.get_hud().is_mission_end_visible())
	chapter.get_guards()[0].alert_triggered.emit(victor)
	assert_true(StoryState.get_instance(get_tree()).is_chapter_unlocked(3))
	chapter.get_cutscene_manager().skip()
	assert_true(chapter.get_hud().is_mission_end_visible())
	assert_true(chapter.get_hud().get_mission_summary_text().contains("Тихо"), "The summary must match the saved result.")
	assert_true(chapter.get_hud().visible)
	assert_true(get_tree().paused)
	assert_true(chapter.get_cutscene_manager().get_camera().current, "The summary is shown over the wide shot.")
