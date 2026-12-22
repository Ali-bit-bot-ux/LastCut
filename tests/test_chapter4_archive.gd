extends ChapterTestCase

const SCENE_PATH: String = "res://scenes/chapter_4_bank_archive.tscn"
const FLOOR_2_Y: float = 3.6


func _spawn() -> Chapter4BankArchive:
	return await spawn_chapter(SCENE_PATH) as Chapter4BankArchive


## Plays up to the moment the files have been read.
func _reach_escape(chapter: Chapter4BankArchive) -> void:
	var victor: PlayerCharacter = operative(chapter, &"victor")
	chapter.first_wave_delay = 0.05
	chapter.get_terminal().decrypt_duration = 0.4
	victor.global_position = Vector3(0.0, 0.05, -2.2)
	assert_true(chapter.get_terminal().try_interact(victor))
	await wait_seconds(0.6)
	pacify(chapter)
	assert_eq(chapter.get_phase(), Chapter4BankArchive.Phase.READ_FILES)
	assert_true(chapter.get_terminal().try_interact(victor))


func _open_the_way_out(chapter: Chapter4BankArchive) -> void:
	chapter.get_exit_airlock().open()
	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	await wait_navigation(chapter)
	pacify(chapter)


func _enter_choice_zone(chapter: Chapter4BankArchive) -> void:
	operative(chapter, &"victor").global_position = Vector3(8.4, FLOOR_2_Y + 0.05, -14.4)
	await wait_physics_frames(5)


func test_location_is_a_trap_with_real_architecture() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	assert_eq(chapter.get_guards().size(), 3, "Three night watchmen at first.")
	assert_eq(chapter.get_security_cameras().size(), 3)
	assert_gt(float(count(chapter, func(n: Node) -> bool: return n is ArchiveShelf)), 9.0)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is SecurityDoorInteractable), 4)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is SteelStaircase), 2)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is AlarmBeacon), 4)
	assert_csg_uses_project_materials(chapter)
	assert_light_budget(chapter)


func test_routes_open_in_story_order() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	var victor: Vector3 = operative(chapter, &"victor").global_position
	var dock: Vector3 = Vector3(12.0, FLOOR_2_Y, -14.0)
	var cells: Vector3 = Vector3(14.0, 0.0, -16.4)
	assert_reachable(chapter, victor, Vector3(0.0, 0.0, -2.0), "terminal")
	assert_reachable(chapter, victor, Vector3(-14.0, 0.0, -16.4), "panel")
	assert_reachable(chapter, victor, Vector3(0.0, FLOOR_2_Y, -10.6), "airlock")
	for name: String in ["WestA", "WestB", "WestC", "WestD", "EastA", "EastB", "EastC", "EastD", "GalleryA", "GalleryB", "AssaultGate", "CageFront", "HallCenter"]:
		assert_reachable(chapter, victor, (chapter.get_node("PatrolWaypoints/" + name) as Node3D).global_position, name)
	for point: Dictionary in chapter.get_tactical_points():
		assert_reachable(chapter, victor, point["position"] as Vector3, str(point["id"]))
	assert_gt(get_path_end_gap(chapter, victor, cells).x, 1.0, "The vault is closed.")
	assert_gt(get_path_end_gap(chapter, victor, dock).length(), 1.0, "The dock is closed.")
	assert_false(chapter.get_exit_airlock().can_interact(operative(chapter, &"victor")), "No codes, no airlock.")
	assert_false(chapter.get_cells().try_interact(operative(chapter, &"victor")))

	await _reach_escape(chapter)
	await wait_navigation(chapter)
	# The lobby is cut off by the lockdown, the heroes are at the terminal now.
	victor = Vector3(0.0, 0.0, -2.0)
	assert_reachable(chapter, victor, cells, "cells")
	assert_true(chapter.get_exit_airlock().can_interact(operative(chapter, &"victor")))
	assert_gt(get_path_end_gap(chapter, victor, dock).length(), 1.0, "The vault under the dock does not count.")
	await _open_the_way_out(chapter)
	assert_reachable(chapter, victor, dock, "dock")
	assert_reachable(chapter, victor, chapter.get_extraction_zone().global_position, "exit")


func test_decryption_locks_the_entrance_and_brings_the_security() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	var terminal: DecryptTerminal = chapter.get_terminal()
	var entry: SecurityDoorInteractable = chapter.get_node("Interactables/EntryAirlock") as SecurityDoorInteractable
	assert_true(entry.is_open())
	assert_false(terminal.try_interact(dan), "Only Victor can start it.")
	chapter.first_wave_delay = 0.2
	terminal.decrypt_duration = 1.4
	assert_true(terminal.try_interact(victor))
	assert_eq(chapter.get_phase(), Chapter4BankArchive.Phase.DECRYPTING)
	assert_false(entry.is_open())
	assert_true(chapter.get_radio_manager().has_triggered(&"broker_call"))
	assert_true((chapter.get_node("Lamps/Beacon0") as AlarmBeacon).is_active())
	await wait_seconds(0.5)
	assert_true(chapter.get_hud().get_countdown_text().contains("ДЕШИФРОВКА"))
	assert_true(terminal.get_screen_text().contains("%"))
	assert_eq(chapter.get_guards().size(), 5, "Two men come from the gallery.")
	var assault: GuardAI = chapter.get_guards()[4]
	assert_eq(assault.get_state(), GuardAI.State.PATROL)
	assault.neutralize_silently(victor)
	assert_false(chapter.is_loud())
	await wait_seconds(1.2)
	assert_eq(terminal.get_stage(), DecryptTerminal.Stage.READY)
	assert_eq(chapter.get_hud().get_countdown_text(), "")


func test_reinforcements_walk_from_the_security_room_to_the_hall() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	chapter.first_wave_delay = 0.05
	chapter.get_terminal().try_interact(operative(chapter, &"victor"))
	await wait_seconds(0.3)
	await wait_navigation(chapter)
	for i: int in range(3, 5):
		var guard: GuardAI = chapter.get_guards()[i]
		guard.perception_enabled = false
		guard.combat_enabled = false
		guard.patrol_speed = 5.0
	for _i: int in range(960):
		await wait_physics_frames(1)
		if chapter.get_guards()[3].global_position.y < 0.5 and chapter.get_guards()[4].global_position.y < 0.5:
			break
	for i: int in range(3, 5):
		assert_lt(chapter.get_guards()[i].global_position.y, 0.5, "%s is stuck at %s." % [chapter.get_guards()[i].name, str(chapter.get_guards()[i].global_position)])


func _walks_to(guard: GuardAI, goal: Vector3, max_frames: int) -> bool:
	for _i: int in range(max_frames):
		await wait_physics_frames(1)
		if guard.global_position.distance_to(goal) < 0.8:
			return true
	return false


func test_guard_behind_a_closed_door_goes_on_and_comes_out_when_it_opens() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	var guard: GuardAI = chapter.get_guards()[2]
	var outside: Vector3 = Vector3(-13.0, FLOOR_2_Y, -10.4)
	var inside: Vector3 = Vector3(-17.0, FLOOR_2_Y, -15.0)
	guard.global_position = Vector3(-13.0, FLOOR_2_Y + 0.05, -15.0)
	guard.patrol_speed = 4.0
	guard.patrol_wait_time = 0.0
	guard.set_patrol_points([outside, inside])
	assert_true(await _walks_to(guard, inside, 420), "The closed door must not stop the patrol for good, stands at %s." % str(guard.global_position))
	(chapter.get_node("Interactables/AssaultGate") as SecurityDoorInteractable).open()
	assert_true(await _walks_to(guard, outside, 420), "The opened gate is ignored, stands at %s." % str(guard.global_position))


func test_files_need_both_heroes_on_their_feet() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	chapter.get_terminal().decrypt_duration = 0.1
	chapter.get_terminal().try_interact(victor)
	await wait_seconds(0.2)
	pacify(chapter)
	dan.take_damage(500.0, null)
	await wait_process_frames(3)
	assert_false(chapter.get_terminal().try_interact(victor))
	assert_true(chapter.get_terminal().get_prompt_text(victor).contains("напарника"))
	dan.revive()
	await wait_process_frames(3)
	assert_true(chapter.get_terminal().try_interact(victor))
	assert_true(chapter.get_terminal().get_screen_text().contains("ДЭН"), "The contract names Dan.")


func test_partner_is_not_locked_in_the_lobby() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.get_partner_ai().set_order(PartnerAI.Order.HOLD)
	victor.global_position = Vector3(0.0, 0.05, -2.2)
	dan.take_damage(500.0, null)
	await wait_process_frames(3)
	assert_false(chapter.get_terminal().try_interact(victor), "Nobody is left bleeding behind the lockdown door.")
	dan.revive()
	await wait_process_frames(3)
	assert_true(chapter.get_terminal().try_interact(victor))
	assert_lt(dan.global_position.z, Chapter4BankArchive.LOBBY_Z)
	chapter.get_terminal().decrypt_duration = 0.1
	await wait_seconds(0.2)
	pacify(chapter)
	chapter.get_terminal().try_interact(victor)
	assert_false((chapter.get_terminal().get_node("CollisionShape3D") as CollisionShape3D).disabled, "The desk stays solid.")


func test_choice_opens_after_reviving_the_partner_inside_the_zone() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	await _reach_escape(chapter)
	await _open_the_way_out(chapter)
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.global_position = Vector3(6.4, FLOOR_2_Y + 0.05, -14.4)
	dan.take_damage(500.0, null)
	await _enter_choice_zone(chapter)
	assert_false(chapter.is_choice_open())
	dan.revive()
	await wait_process_frames(4)
	assert_true(chapter.is_choice_open())


func test_secret_cells_work_only_while_the_codes_live() -> void:
	var chapter: Chapter4BankArchive = await _spawn()
	chapter.cells_window = 0.6
	await _reach_escape(chapter)
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var cells: DepositCells = chapter.get_cells()
	await wait_process_frames(2)
	assert_true(chapter.get_hud().get_countdown_text().contains("КОДЫ"))
	victor.global_position = Vector3(14.0, 0.05, -16.2)
	cells.victor_crack_duration = 5.0
	assert_true(cells.try_interact(victor))
	await wait_seconds(0.8)
	assert_false(cells.is_cracking(), "The codes expired in the middle.")
	assert_false(cells.is_completed())
	assert_false(cells.try_interact(victor))
	assert_eq(chapter.get_hud().get_countdown_text(), "")

	var second: Chapter4BankArchive = await _spawn()
	await _reach_escape(second)
	second.get_cells().victor_crack_duration = 0.1
	operative(second, &"victor").global_position = Vector3(14.0, 0.05, -16.2)
	assert_true(second.get_cells().try_interact(operative(second, &"victor")))
	await wait_seconds(0.25)
	assert_true(second.get_cells().is_completed())


func _finish_with_choice(index: int) -> Chapter4BankArchive:
	var chapter: Chapter4BankArchive = await _spawn()
	var story: StoryState = StoryState.get_instance(get_tree())
	await _reach_escape(chapter)
	await _open_the_way_out(chapter)
	assert_false(chapter.get_extraction_zone().is_unlocked(), "No exit before the answer.")
	await _enter_choice_zone(chapter)
	var overlay: ChoiceOverlay = chapter.get_choice_overlay()
	assert_true(chapter.is_choice_open())
	if overlay == null:
		return chapter
	assert_false(operative(chapter, &"victor").is_active())
	overlay.choose(index)
	assert_true(overlay.is_open(), "A hasty tap must not decide anything.")
	await wait_seconds(ChoiceOverlay.INPUT_GUARD_SEC + 0.1)
	overlay.get_option_button(index).pressed.emit()
	assert_false(overlay.is_open())
	assert_eq(story.trust_dan, index == 0)
	assert_true(operative(chapter, &"victor").is_active())
	assert_true(chapter.get_extraction_zone().is_unlocked())
	operative(chapter, &"victor").global_position = chapter.get_extraction_zone().global_position + Vector3(0.0, 0.05, 0.0)
	await wait_physics_frames(5)
	assert_true(chapter.get_hud().is_mission_victory())
	assert_true(story.is_chapter_unlocked(5))
	return chapter


func test_forgiving_dan_is_saved() -> void:
	await _finish_with_choice(0)
	var story: StoryState = StoryState.get_instance(get_tree())
	story.load_progress()
	assert_true(story.trust_dan)


func test_going_alone_is_saved() -> void:
	await _finish_with_choice(1)
	var story: StoryState = StoryState.get_instance(get_tree())
	story.load_progress()
	assert_false(story.trust_dan, "The answer must survive a restart.")


func test_story_lines_follow_the_bible() -> void:
	var twist: String = str(Chapter4BankArchive.get_twist_lines())
	assert_true(twist.contains("Причал") and twist.contains("долг") and twist.contains("не знал"), "STORY.md, section 3.")
	assert_true(str(Chapter4BankArchive.get_broker_lines()).contains("Входы закрыты"))
	assert_ne(str(Chapter4BankArchive.get_answer_lines(true)), str(Chapter4BankArchive.get_answer_lines(false)))
	assert_ne(str(Chapter4BankArchive.get_outro_lines(true)), str(Chapter4BankArchive.get_outro_lines(false)))
	assert_gt(float(Chapter4BankArchive.get_choice_lines(true).size()), float(Chapter4BankArchive.get_choice_lines(false).size()), "Dan remembers being saved.")


func test_all_scenes_play_and_return_the_controls() -> void:
	var chapter: Chapter4BankArchive = (load(SCENE_PATH) as PackedScene).instantiate() as Chapter4BankArchive
	chapter.auto_change_scene = false
	chapter.skip_planning_in_headless = false
	chapter.skip_cutscenes_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	chapter.get_planning_overlay().get_start_button().pressed.emit()
	var cutscene: CutsceneManager = chapter.get_cutscene_manager()
	assert_eq(cutscene.get_title_text(), Chapter4BankArchive.TITLE_CARD)
	cutscene.skip()
	await wait_navigation(chapter)
	pacify(chapter)
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	chapter.get_terminal().decrypt_duration = 0.2
	victor.global_position = Vector3(0.0, 0.05, -2.2)
	chapter.get_terminal().try_interact(victor)
	assert_true(cutscene.is_playing(), "The Broker calls.")
	await wait_seconds(0.4)
	assert_eq(chapter.get_terminal().get_stage(), DecryptTerminal.Stage.RUNNING, "The clock waits for the scene.")
	cutscene.skip()
	await wait_seconds(0.4)
	pacify(chapter)
	chapter.get_terminal().try_interact(victor)
	assert_true(cutscene.is_playing(), "The contract.")
	cutscene.skip()
	assert_true(victor.is_active())
	assert_lt(dan.global_position.distance_to(victor.global_position), 4.0, "Dan was in the scene, so he stands there.")
	await _open_the_way_out(chapter)
	await _enter_choice_zone(chapter)
	assert_true(cutscene.is_playing(), "The talk at the dock.")
	cutscene.skip()
	assert_true(chapter.is_choice_open())
	assert_true(cutscene.get_camera().current, "The choice is shown over the last shot.")
	await wait_seconds(ChoiceOverlay.INPUT_GUARD_SEC + 0.1)
	chapter.get_choice_overlay().choose(1)
	assert_true(cutscene.is_playing(), "The answer.")
	cutscene.skip()
	assert_true(victor.is_active())
	assert_true(chapter.get_switcher().get_camera().current, "The hero gets the view back.")
	assert_eq(chapter.get_stage_actors().size(), 0)
	victor.global_position = chapter.get_extraction_zone().global_position + Vector3(0.0, 0.05, 0.0)
	await wait_physics_frames(5)
	assert_true(cutscene.is_playing(), "The finale.")
	cutscene.skip()
	assert_true(chapter.get_hud().is_mission_end_visible())
