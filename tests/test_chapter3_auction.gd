extends ChapterTestCase

const SCENE_PATH: String = "res://scenes/chapter_3_auction.tscn"
const FLOOR_2_Y: float = 4.2


func _spawn() -> Chapter3Auction:
	return await spawn_chapter(SCENE_PATH) as Chapter3Auction


func test_location_is_a_two_floor_mansion_within_the_mobile_budget() -> void:
	var chapter: Chapter3Auction = await _spawn()
	assert_eq(chapter.get_guards().size(), 5)
	assert_eq(chapter.get_security_cameras().size(), 3)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is SteelStaircase), 2)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is DisplayCase), 6)
	assert_gt(float(count(chapter, func(n: Node) -> bool: return n is NoirColumn)), 7.0)
	assert_gt(float(count(chapter, func(n: Node) -> bool: return n is ServerRack)), 6.0)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is PowerCable), 3, "Every camera shows its cable.")
	assert_true((chapter.get_node("NightRain") as GPUParticles3D).emitting)
	assert_csg_uses_project_materials(chapter)
	assert_light_budget(chapter)


func test_routes_and_the_two_gates() -> void:
	var chapter: Chapter3Auction = await _spawn()
	var victor: Vector3 = operative(chapter, &"victor").global_position
	var dan: Vector3 = operative(chapter, &"dan").global_position
	var in_front_of_key: Vector3 = Vector3(8.2, FLOOR_2_Y, -11.5)
	var service_room: Vector3 = Vector3(11.6, 0.0, -4.4)
	assert_route_points_reachable(chapter, victor)
	assert_reachable(chapter, dan, chapter.get_extraction_zone().global_position, "exit")
	assert_reachable(chapter, dan, Vector3(0.0, 0.0, -4.4), "rare lot")
	assert_reachable(chapter, victor, Vector3(-14.4, FLOOR_2_Y, -10.0), "tech panel")
	assert_reachable(chapter, victor, Vector3(2.4, FLOOR_2_Y, -9.3), "server door")
	assert_gt(get_path_end_gap(chapter, victor, in_front_of_key).x, 1.0, "The server room is locked at first.")
	assert_gt(get_path_end_gap(chapter, dan, service_room).x, 1.0, "The service room is behind Dan's door.")
	assert_false(chapter.get_service_gate().can_interact(operative(chapter, &"victor")), "Victor cannot bypass Dan's door.")

	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	assert_true(chapter.get_service_gate().is_open(), "The breach releases the gate upstairs.")
	chapter.get_server_door().open()
	await wait_navigation(chapter)
	assert_reachable(chapter, victor, in_front_of_key, "key")
	assert_reachable(chapter, dan, service_room, "hall panel")
	# The service stairs lead straight to the tech floor.
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, service_room, Vector3(11.6, FLOOR_2_Y, -12.0), true)
	var length: float = 0.0
	for i: int in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	assert_lt(length, 22.0, "Dan's stairs must be a shortcut.")


func test_hero_climbs_both_staircases() -> void:
	var chapter: Chapter3Auction = await _spawn()
	var op: PlayerCharacter = chapter.get_switcher().get_active_character()
	for foot: Vector3 in [Vector3(-18.4, 0.05, 13.0), Vector3(14.6, 0.05, -4.4)]:
		await walk(op, foot, 0.0, 170, func() -> bool: return op.global_position.z < foot.z - 9.0)
		assert_gt(op.global_position.y, FLOOR_2_Y - 0.1, "Stuck on the stairs at %s." % str(op.global_position))
	# Through the fire door into the gallery.
	await walk(op, Vector3(-17.6, FLOOR_2_Y + 0.05, 2.0), -90.0, 60, func() -> bool: return op.global_position.x > -14.6)
	assert_gt(op.global_position.x, -14.7, "The fire door must be passable.")


func test_guards_patrol_without_noticing_the_start() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(SCENE_PATH, false) as Chapter3Auction
	var starts: Array[Vector3] = []
	for guard: GuardAI in chapter.get_guards():
		starts.append(guard.global_position)
	await wait_physics_frames(260)
	for i: int in range(starts.size()):
		var guard: GuardAI = chapter.get_guards()[i]
		assert_gt(guard.global_position.distance_to(starts[i]), 1.5, "%s does not patrol." % guard.name)
		assert_eq(guard.get_state(), GuardAI.State.PATROL, "%s must not notice the start." % guard.name)
	assert_false(chapter.is_loud())


func test_guards_use_both_staircases_in_a_chase() -> void:
	var chapter: Chapter3Auction = await _spawn()
	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	await wait_navigation(chapter)
	var routes: Array[Array] = [
		[Vector3(-13.0, FLOOR_2_Y + 0.05, 2.0), Vector3(-14.0, 0.0, 12.0)],
		[Vector3(-14.0, 0.05, 8.5), Vector3(-13.0, FLOOR_2_Y, 2.0)],
		[Vector3(11.6, FLOOR_2_Y + 0.05, -11.0), Vector3(11.4, 0.0, -9.0)],
		[Vector3(11.4, 0.05, -9.0), Vector3(11.6, FLOOR_2_Y, -11.0)],
	]
	await assert_guards_walk(chapter, routes, 620)


func test_duo_heist_from_the_garden_to_the_car() -> void:
	var chapter: Chapter3Auction = await _spawn()
	var radio: RadioDialogueManager = chapter.get_radio_manager()
	var gallery_camera: SecurityCamera = chapter.get_node("Interactables/GalleryCamera") as SecurityCamera
	var server_camera: SecurityCamera = chapter.get_node("Interactables/ServerCamera") as SecurityCamera
	var hall_camera: SecurityCamera = chapter.get_node("Interactables/SecurityCamera") as SecurityCamera
	assert_true(radio.has_triggered(&"auction_intro"))
	assert_true(chapter.get_objective_text().contains("дешифратор"))

	# Dan keeps the porch busy with his invitation.
	var dan: PlayerCharacter = await switch_to(chapter, &"dan")
	var porch: GuardAI = chapter.get_guards()[0]
	dan.global_position = porch.global_position + Vector3(-2.0, 0.05, 2.0)
	dan.trigger_ability()
	assert_eq(porch.get_state(), GuardAI.State.DISTRACTED)
	assert_gt(porch.get_distraction_time_left(), 20.0, "The invitation buys Dan more time.")

	# Victor blinds the tech floor and hacks the server room.
	var victor: PlayerCharacter = await switch_to(chapter, &"victor")
	var panel: ElectricPanelInteractable = chapter.get_electric_panel()
	panel.hack_duration = 0.1
	victor.global_position = Vector3(-14.4, FLOOR_2_Y + 0.05, -10.0)
	assert_true(panel.try_interact(victor))
	await wait_seconds(0.2)
	assert_eq(gallery_camera.get_state(), SecurityCamera.State.OFFLINE)
	assert_eq(server_camera.get_state(), SecurityCamera.State.OFFLINE)
	assert_true(hall_camera.is_powered, "The hall camera has its own panel.")
	var door: SecurityDoorInteractable = chapter.get_server_door()
	door.hack_duration = 0.1
	victor.global_position = Vector3(2.4, FLOOR_2_Y + 0.05, -9.2)
	assert_true(door.try_interact(victor))
	await wait_seconds(0.2)
	assert_true(door.is_open())
	assert_false(chapter.get_extraction_zone().is_unlocked())
	victor.global_position = Vector3(8.2, FLOOR_2_Y + 0.05, -11.2)
	assert_true(chapter.get_target_case().try_interact(victor))
	assert_true(chapter.get_extraction_zone().is_unlocked())
	assert_true(radio.has_triggered(&"decoder_key"))
	assert_true(chapter.get_objective_text().contains("машине"))

	# Greedy detour needs both heroes: Dan's door, Victor's panel, then the falcon.
	assert_false(chapter.get_jammed_door().try_interact(victor))
	assert_true(chapter.get_jammed_door().try_interact(dan))
	victor.global_position = Vector3(11.6, 0.05, -4.4)
	chapter.get_hall_panel().hack_duration = 0.1
	assert_true(chapter.get_hall_panel().try_interact(victor))
	await wait_seconds(0.2)
	assert_eq(hall_camera.get_state(), SecurityCamera.State.OFFLINE)
	var lot: RareLotCase = chapter.get_bonus_safe() as RareLotCase
	lot.victor_crack_duration = 0.1
	victor.global_position = Vector3(0.0, 0.05, -4.2)
	assert_true(lot.try_interact(victor))
	await wait_seconds(0.2)
	assert_true(lot.is_lot_taken())

	victor.global_position = chapter.get_extraction_zone().global_position
	await wait_physics_frames(4)
	var hud: GameHUD = chapter.get_hud()
	assert_true(hud.is_mission_victory())
	assert_true(hud.get_mission_summary_text().contains("Тихо"))
	var story: StoryState = StoryState.get_instance(get_tree())
	assert_eq(story.total_cash, lot.payout_amount)
	assert_eq(story.greed_score, 1)
	assert_eq(story.stealth_rating, 1)
	assert_true(story.is_chapter_unlocked(4))


func test_hidden_story_hints() -> void:
	var key_talk: String = str(Chapter3Auction.get_key_lines())
	assert_true(key_talk.contains("Просто отдадим кому надо или продадим"), "STORY.md, section 3: Dan talks Victor out of it.")
	assert_true(str(Chapter3Auction.get_outro_lines()).contains("не договариваешь"))
	var chapter: Chapter3Auction = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	for path: String in ["Clues/GuestList", "Clues/Catalogue"]:
		var note: StoryNote = chapter.get_node(path) as StoryNote
		assert_gt(float(chapter.get_note_lines(note.note_id).size()), 1.0, "%s has nothing to say." % path)
		assert_true(note.try_interact(victor))
		assert_true(chapter.get_radio_manager().has_triggered(note.note_id))
		assert_false(note.is_available())


func test_planning_intro_key_scene_and_outro() -> void:
	var chapter: Chapter3Auction = (load(SCENE_PATH) as PackedScene).instantiate() as Chapter3Auction
	chapter.auto_change_scene = false
	chapter.skip_planning_in_headless = false
	chapter.skip_cutscenes_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	assert_true(chapter.is_planning_active())
	var overlay: HeistPlanningOverlay = chapter.get_planning_overlay()
	assert_true(overlay.get_title_text().contains("ЗАКРЫТЫЙ ЛОТ"))
	overlay.select_instruction(HeistPlanData.PartnerInstruction.AUTO_BLUFF)
	assert_eq(overlay.build_plan().target_point_id, &"porch_bluff")
	overlay.get_start_button().pressed.emit()

	var cutscene: CutsceneManager = chapter.get_cutscene_manager()
	assert_true(cutscene.is_playing())
	assert_eq(cutscene.get_title_text(), Chapter3Auction.TITLE_CARD)
	assert_eq(chapter.get_stage_actors().size(), 2, "Both heroes act in the intro.")
	assert_false(operative(chapter, &"dan").visible, "The puppet replaces the hero.")
	cutscene.skip()
	assert_eq(chapter.get_stage_actors().size(), 0)
	assert_true(operative(chapter, &"dan").visible)
	await wait_navigation(chapter)
	pacify(chapter)

	var victor: PlayerCharacter = operative(chapter, &"victor")
	assert_true(victor.is_active())
	chapter.get_target_case().try_interact(victor)
	assert_true(cutscene.is_playing(), "The key scene starts at once.")
	assert_false(victor.is_active())
	cutscene.skip()
	assert_true(victor.is_active())
	assert_true(chapter.get_hud().visible)

	victor.global_position = chapter.get_extraction_zone().global_position
	await wait_physics_frames(4)
	assert_true(cutscene.is_playing())
	assert_true(StoryState.get_instance(get_tree()).is_chapter_unlocked(4), "Saved before the finale.")
	cutscene.skip()
	assert_true(chapter.get_hud().is_mission_end_visible())
	assert_eq(chapter.get_stage_actors().size(), 2, "The heroes stay in the last frame behind the summary.")


func test_partner_waiting_at_the_exit_does_not_end_the_mission() -> void:
	var chapter: Chapter3Auction = await _spawn()
	chapter.skip_cutscenes_in_headless = false
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.get_partner_ai().set_order(PartnerAI.Order.HOLD)
	dan.global_position = chapter.get_extraction_zone().global_position + Vector3(0.0, 0.05, 0.0)
	await wait_physics_frames(3)
	chapter.get_target_case().try_interact(operative(chapter, &"victor"))
	var cutscene: CutsceneManager = chapter.get_cutscene_manager()
	assert_true(chapter.get_radio_manager().has_triggered(&"decoder_key"), "The key scene must not be replaced by the outro.")
	cutscene.skip()
	await wait_physics_frames(4)
	assert_false(cutscene.is_playing(), "Victor is still upstairs.")
	assert_false(StoryState.get_instance(get_tree()).is_chapter_unlocked(4))
	await switch_to(chapter, &"dan")
	await wait_physics_frames(4)
	assert_true(StoryState.get_instance(get_tree()).is_chapter_unlocked(4), "The player took over the hero at the exit.")


func test_cutscene_freezes_cameras_bluff_and_the_previous_radio_line() -> void:
	var chapter: Chapter3Auction = await _spawn()
	chapter.skip_cutscenes_in_headless = false
	var dan: PlayerCharacter = operative(chapter, &"dan")
	var hall_camera: SecurityCamera = chapter.get_node("Interactables/SecurityCamera") as SecurityCamera
	hall_camera.suspicion_to_alert_time = 0.2
	dan.global_position = Vector3(1.6, 0.05, -3.4)
	var guard: GuardAI = chapter.get_guards()[0]
	guard.apply_distraction(dan, 5.0)
	chapter.get_radio_manager().enqueue_line(RadioDialogueManager.SPEAKER_DAN, "Старая реплика", 5.0)
	chapter.get_target_case().try_interact(operative(chapter, &"victor"))
	assert_true(chapter.get_radio_manager().get_current_text().contains("Дешифратор"), "The scene starts with its own line.")
	var bluff_left: float = guard.get_distraction_time_left()
	await wait_seconds(0.7)
	assert_eq(hall_camera.get_suspicion(), 0.0)
	assert_false(chapter.is_loud())
	assert_approx(guard.get_distraction_time_left(), bluff_left, 0.001)
	chapter.get_cutscene_manager().skip()
	await wait_physics_frames(6)
	assert_lt(guard.get_distraction_time_left(), bluff_left)


func test_wounded_partner_does_not_bleed_out_during_a_cutscene() -> void:
	var chapter: Chapter3Auction = await _spawn()
	chapter.skip_cutscenes_in_headless = false
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.take_damage(500.0, null)
	assert_true(dan.is_downed())
	chapter.get_target_case().try_interact(operative(chapter, &"victor"))
	var before: float = dan.get_bleedout_remaining()
	await wait_seconds(0.4)
	assert_approx(dan.get_bleedout_remaining(), before, 0.001)
	chapter.get_cutscene_manager().skip()
	await wait_seconds(0.2)
	assert_lt(dan.get_bleedout_remaining(), before)
