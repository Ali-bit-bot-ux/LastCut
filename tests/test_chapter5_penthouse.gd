extends ChapterTestCase

const SCENE_PATH: String = "res://scenes/chapter_5_penthouse.tscn"
const FLOOR_2_Y: float = 4.2


func _spawn() -> Chapter5Penthouse:
	return await spawn_chapter(SCENE_PATH) as Chapter5Penthouse


func _take_folder(chapter: Chapter5Penthouse) -> PlayerCharacter:
	var victor: PlayerCharacter = operative(chapter, &"victor")
	victor.global_position = Vector3(-5.6, FLOOR_2_Y + 0.05, -9.2)
	assert_true(chapter.get_target_case().try_interact(victor))
	return victor


func _leave(chapter: Chapter5Penthouse) -> void:
	chapter.get_switcher().get_active_character().global_position = chapter.get_extraction_zone().global_position + Vector3(0.0, 0.05, 0.0)
	await wait_physics_frames(5)


func test_location_is_a_tower_with_two_levels_and_a_helipad() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	assert_eq(chapter.get_guards().size(), 6)
	assert_eq(chapter.get_security_cameras().size(), 4)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is SteelStaircase), 2)
	assert_gt(float(count(chapter, func(n: Node) -> bool: return n is PanoramaGlass)), 5.0)
	assert_gt(float(count(chapter, func(n: Node) -> bool: return n is BuildingMaterials)), 9.0)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is Helicopter), 1)
	assert_eq(count(chapter, func(n: Node) -> bool: return n is CitySkyline), 1)
	assert_not_null(chapter.get_broker())
	assert_csg_uses_project_materials(chapter)
	assert_light_budget(chapter)
	var elite: int = 0
	for guard: GuardAI in chapter.get_guards():
		elite += int(guard.max_health > 120.0)
	assert_eq(elite, 4, "The penthouse is held by the elite.")


func test_two_ways_up_and_the_locked_office() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	var start: Vector3 = operative(chapter, &"victor").global_position
	var desk: Vector3 = Vector3(-5.6, FLOOR_2_Y, -9.0)
	assert_route_points_reachable(chapter, start)
	assert_reachable(chapter, start, chapter.get_extraction_zone().global_position, "helipad")
	assert_reachable(chapter, start, Vector3(16.4, FLOOR_2_Y, -11.2), "penthouse panel")
	assert_reachable(chapter, start, Vector3(8.0, 0.0, -2.2), "site panel")
	assert_gt(get_path_end_gap(chapter, start, desk).length(), 1.0, "The office is locked.")
	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var lounge: Vector3 = Vector3(10.6, FLOOR_2_Y, -2.6)
	var before: float = _path_length(NavigationServer3D.map_get_path(nav_map, start, lounge, true))
	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	chapter.get_office_door().open()
	await wait_navigation(chapter)
	assert_reachable(chapter, start, desk, "desk")
	assert_reachable(chapter, start, Vector3(0.4, FLOOR_2_Y, -10.4), "vault")
	assert_lt(_path_length(NavigationServer3D.map_get_path(nav_map, start, lounge, true)), before - 8.0, "Dan's shaft must be the shorter way.")


func _path_length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total


func test_guards_use_both_staircases_and_reach_the_helipad() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	await wait_navigation(chapter)
	await assert_guards_walk(chapter, [
		[Vector3(-13.6, 0.05, 12.0), Vector3(-16.4, FLOOR_2_Y, 1.0)],
		[Vector3(-16.4, FLOOR_2_Y + 0.05, 1.0), Vector3(-13.6, 0.0, 12.0)],
		[Vector3(12.6, 0.05, 7.4), Vector3(13.6, FLOOR_2_Y, -7.0)],
		[Vector3(13.6, FLOOR_2_Y + 0.05, -7.0), Vector3(12.6, 0.0, 7.4)],
		[Vector3(-2.4, FLOOR_2_Y + 0.05, -3.4), Vector3(9.4, FLOOR_2_Y, -16.8)],
	] as Array[Array], 720)


func test_guards_do_not_notice_the_lift() -> void:
	var chapter: Chapter5Penthouse = await spawn_chapter(SCENE_PATH, false) as Chapter5Penthouse
	await wait_physics_frames(260)
	for guard: GuardAI in chapter.get_guards():
		assert_eq(guard.get_state(), GuardAI.State.PATROL, "%s must not notice the start." % guard.name)
	assert_false(chapter.is_loud())


func test_vault_waits_for_the_folder_and_starts_the_race() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	var vault: BrokerVault = chapter.get_vault()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	victor.global_position = Vector3(0.4, FLOOR_2_Y + 0.05, -10.4)
	assert_false(vault.try_interact(victor), "The evidence comes first.")
	_take_folder(chapter)
	assert_true(chapter.get_extraction_zone().is_unlocked(), "The clean way out is open at once.")
	assert_true(chapter.get_objective_text().contains("или"), "The fork is spelled out.")
	assert_eq(chapter.get_hud().get_countdown_text(), "")
	chapter.alarm_duration = 0.8
	vault.victor_crack_duration = 0.2
	victor.global_position = Vector3(0.4, FLOOR_2_Y + 0.05, -10.4)
	assert_true(vault.try_interact(victor))
	await wait_process_frames(2)
	assert_true(chapter.get_hud().get_countdown_text().contains("ПОДМОГА"))
	await wait_seconds(0.4)
	assert_true(vault.is_completed())
	assert_false(chapter.is_risk_critical())
	assert_gt(float(chapter.get_guards().size()), 6.0, "The first squad is on its way at half time.")
	await wait_seconds(0.7)
	assert_true(chapter.is_risk_critical())
	assert_eq(chapter.get_hud().get_countdown_text(), "")
	var living: int = 0
	for guard: GuardAI in chapter.get_guards():
		living += int(not guard.is_neutralized())
	assert_true(living <= 6 + 2, "The crowd must stay limited, got %d." % living)


func test_ending_rules() -> void:
	assert_eq(EndingCatalog.resolve(true, false, false), EndingCatalog.CLEAN_EXIT)
	assert_eq(EndingCatalog.resolve(true, true, false), EndingCatalog.LAST_SHARE)
	assert_eq(EndingCatalog.resolve(false, false, false), EndingCatalog.PRICE_OF_GREED)
	assert_eq(EndingCatalog.resolve(false, true, false), EndingCatalog.PRICE_OF_GREED)
	assert_eq(EndingCatalog.resolve(true, true, true), EndingCatalog.PRICE_OF_GREED)
	assert_eq(EndingCatalog.resolve(true, false, true), EndingCatalog.PRICE_OF_GREED)
	for ending: StringName in EndingCatalog.ALL:
		assert_false(EndingCatalog.get_title(ending).is_empty())
		assert_gt(float(EndingCatalog.get_epilogue(ending).length()), 120.0)
		assert_true(ResourceLoader.exists(EndingCatalog.get_stage_path(ending)))


func _finish(trust: bool, take_vault: bool) -> Chapter5Penthouse:
	StoryState.get_instance(get_tree()).decide_trust(trust)
	var chapter: Chapter5Penthouse = await _spawn()
	var victor: PlayerCharacter = _take_folder(chapter)
	if take_vault:
		chapter.get_vault().victor_crack_duration = 0.1
		victor.global_position = Vector3(0.4, FLOOR_2_Y + 0.05, -10.4)
		chapter.get_vault().try_interact(victor)
		await wait_seconds(0.25)
	await _leave(chapter)
	return chapter


func test_all_three_finales_are_reachable() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	var expected: Array[Array] = [
		[true, false, EndingCatalog.CLEAN_EXIT], [true, true, EndingCatalog.LAST_SHARE], [false, false, EndingCatalog.PRICE_OF_GREED],
	]
	for row: Array in expected:
		var chapter: Chapter5Penthouse = await _finish(row[0] as bool, row[1] as bool)
		var ending: StringName = row[2] as StringName
		assert_eq(chapter.get_ending(), ending)
		assert_true(story.has_seen_ending(ending))
		var screen: EndingScreen = chapter.get_ending_screen()
		assert_not_null(screen)
		if screen != null:
			assert_true(screen.visible)
			assert_eq(screen.get_title_text(), EndingCatalog.get_title(ending))
			assert_eq(screen.get_epilogue_text(), EndingCatalog.get_epilogue(ending))
			await wait_process_frames(4)
			assert_true(screen.is_credits_visible(), "The credits must roll on the screen.")
		chapter.queue_free()
		await wait_process_frames(2)
	assert_eq(story.endings_seen, EndingCatalog.ALL)
	story.load_progress()
	assert_eq(story.endings_seen, EndingCatalog.ALL, "Finales survive a restart.")
	assert_eq(story.greed_score, 0, "The last run left the vault alone.")


func test_nobody_falls_off_the_tower() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	# A running jump over the gallery railing meets the edge wall.
	victor.global_position = Vector3(-16.4, FLOOR_2_Y + 0.05, 1.0)
	victor.rotation.y = deg_to_rad(90.0)
	await wait_physics_frames(4)
	victor.set_touch_move_input(Vector2(0.0, -1.0))
	await wait_physics_frames(6)
	victor.try_jump()
	await wait_physics_frames(60)
	victor.set_touch_move_input(Vector2.ZERO)
	assert_gt(victor.global_position.x, -18.1)
	assert_gt(victor.global_position.y, FLOOR_2_Y - 0.3)
	# And if a hero is out there anyway, he comes back to his last floor.
	var safe: Vector3 = victor.global_position
	victor.global_position = Vector3(-24.0, -1.0, 1.0)
	for _i: int in range(120):
		await wait_physics_frames(1)
		if victor.is_on_floor():
			break
	assert_lt(victor.global_position.distance_to(safe), 0.6, "Lost at %s." % str(victor.global_position))


func test_folder_needs_both_heroes_and_the_vault_is_loud() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var dan: PlayerCharacter = operative(chapter, &"dan")
	dan.take_damage(500.0, null)
	await wait_process_frames(3)
	assert_false(chapter.get_target_case().try_interact(victor))
	dan.revive()
	await wait_process_frames(3)
	_take_folder(chapter)
	assert_false(chapter.is_loud())
	chapter.get_vault().try_interact(victor)
	assert_true(chapter.is_loud(), "A siren is an alarm.")


func test_skipping_the_last_stand_silences_the_guns() -> void:
	StoryState.get_instance(get_tree()).decide_trust(false)
	var chapter: Chapter5Penthouse = await _spawn()
	_take_folder(chapter)
	chapter.skip_cutscenes_in_headless = false
	await _leave(chapter)
	var stage: EndingPriceOfGreed = chapter.get_ending_stage() as EndingPriceOfGreed
	assert_not_null(stage)
	stage._fire_volley()
	chapter.get_cutscene_manager().skip()
	await wait_seconds(0.1)
	var shots: Array[StringName] = []
	AudioManager.get_instance(get_tree()).sfx_played.connect(func(id: StringName, _db: float) -> void: shots.append(id))
	await wait_seconds(0.6)
	assert_false(shots.has(AudioManager.SFX_GUNSHOT))


func test_wounded_partner_is_not_left_on_the_roof() -> void:
	var chapter: Chapter5Penthouse = await _spawn()
	_take_folder(chapter)
	operative(chapter, &"dan").take_damage(500.0, null)
	await _leave(chapter)
	assert_eq(chapter.get_ending(), &"")
	assert_true(chapter.get_hud().get_feedback_text().contains("без него"))
	operative(chapter, &"dan").revive()
	await wait_physics_frames(3)
	assert_eq(chapter.get_ending(), EndingCatalog.CLEAN_EXIT)


func test_scenes_and_the_finale_stage() -> void:
	var chapter: Chapter5Penthouse = (load(SCENE_PATH) as PackedScene).instantiate() as Chapter5Penthouse
	chapter.auto_change_scene = false
	chapter.skip_planning_in_headless = false
	chapter.skip_cutscenes_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)
	assert_true(chapter.get_planning_overlay().get_title_text().contains("ПОСЛЕДНЯЯ ДОЛЯ"))
	chapter.get_planning_overlay().get_start_button().pressed.emit()
	var cutscene: CutsceneManager = chapter.get_cutscene_manager()
	assert_eq(cutscene.get_title_text(), Chapter5Penthouse.TITLE_CARD)
	cutscene.skip()
	await wait_navigation(chapter)
	pacify(chapter)
	var victor: PlayerCharacter = _take_folder(chapter)
	assert_true(cutscene.is_playing(), "The Broker makes his offer.")
	cutscene.skip()
	assert_true(victor.is_active())
	await _leave(chapter)
	assert_true(cutscene.is_playing(), "The finale.")
	var stage: EndingStage = chapter.get_ending_stage()
	assert_true(stage is EndingCleanExit)
	assert_true(StoryState.get_instance(get_tree()).has_seen_ending(EndingCatalog.CLEAN_EXIT), "Saved before the finale.")
	assert_false((chapter.get_node("Architecture") as Node3D).visible)
	assert_not_null(cutscene.get_camera().environment)
	assert_eq(chapter.get_ending_screen(), null)
	await wait_seconds(0.3)
	cutscene.skip()
	assert_not_null(chapter.get_ending_screen())
	assert_true(cutscene.get_camera().current)


func test_every_finale_has_its_own_talk_and_the_survivor_decides_the_last_one() -> void:
	var texts: Array[String] = []
	for ending: StringName in EndingCatalog.ALL:
		var stage: EndingStage = (load(EndingCatalog.get_stage_path(ending)) as PackedScene).instantiate() as EndingStage
		_fixture_root.add_child(stage)
		stage.setup(CutsceneActor.Kind.VICTOR)
		var shots: Array[CutsceneShot] = stage.build_shots(Callable())
		assert_gt(float(shots.size()), 3.0, "%s is a real scene." % ending)
		assert_eq(shots[0].title, EndingCatalog.get_title(ending))
		assert_not_null(stage.environment)
		var total: float = 0.0
		for shot: CutsceneShot in shots:
			total += shot.duration
		var talk: float = 0.0
		for line: Dictionary in stage.get_lines():
			talk += line["duration"] as float
		assert_gt(total, talk, "%s must not cut its last line." % ending)
		texts.append(str(stage.get_lines()))
	assert_eq(texts.size(), 3)
	assert_true(texts[0] != texts[1] and texts[1] != texts[2] and texts[0] != texts[2])

	var price: EndingPriceOfGreed = (load(EndingCatalog.get_stage_path(EndingCatalog.PRICE_OF_GREED)) as PackedScene).instantiate() as EndingPriceOfGreed
	_fixture_root.add_child(price)
	price.setup(CutsceneActor.Kind.DAN)
	assert_eq(price.get_stayer(), CutsceneActor.Kind.VICTOR)
	assert_ne(str(price.get_lines()), texts[2])
