extends ChapterTestCase
## The whole campaign through the real scenes: five chapters, the choice, equipment, saves, three finales.

const LAST_CHAPTER: int = 5

var _paths_requested: Array[String] = []


func _story() -> StoryState:
	return StoryState.get_instance(get_tree())


## A second StoryState reading the same file: exactly what the next start of the game sees.
func _read_save() -> StoryState:
	var copy: StoryState = StoryState.new()
	copy.save_path = _story().save_path
	_fixture_root.add_child(copy)
	return copy


func _start(chapter_number: int) -> StoryChapter:
	var chapter: StoryChapter = await spawn_chapter(ChapterCatalog.get_scene_path(chapter_number))
	chapter.next_chapter_requested.connect(func(path: String) -> void: _paths_requested.append(path))
	assert_eq(chapter.get_chapter_number(), chapter_number)
	return chapter


func _close(chapter: StoryChapter) -> void:
	get_tree().paused = false
	chapter.queue_free()
	await wait_process_frames(3)


func _crack_bonus(chapter: StoryChapter) -> void:
	var victor: PlayerCharacter = operative(chapter, &"victor")
	var safe: BonusSafeInteractable = chapter.get_bonus_safe()
	safe.victor_crack_duration = 0.05
	victor.global_position = safe.get_focus_position() - Vector3(0.0, 0.8, 0.0)
	assert_true(safe.try_interact(victor), "Chapter %d bonus." % chapter.get_chapter_number())
	await wait_seconds(0.15)
	assert_true(safe.is_completed())


func _walk_into_exit(chapter: StoryChapter) -> void:
	assert_true(chapter.get_extraction_zone().is_unlocked(), "Chapter %d exit." % chapter.get_chapter_number())
	operative(chapter, &"victor").global_position = chapter.get_extraction_zone().global_position + Vector3(0.0, 0.05, 0.0)
	await wait_physics_frames(5)


func _finish_simple(chapter_number: int, greedy: bool) -> void:
	var chapter: StoryChapter = await _start(chapter_number)
	var victor: PlayerCharacter = operative(chapter, &"victor")
	if chapter is Chapter2MotelNorth:
		(chapter as Chapter2MotelNorth).get_commander().neutralize_silently(victor)
	assert_true(chapter.get_target_case().try_interact(victor))
	if greedy:
		await _crack_bonus(chapter)
	await _walk_into_exit(chapter)
	assert_true(chapter.get_hud().is_mission_victory())
	assert_true(chapter.get_hud().get_next_chapter_button().visible)
	chapter.get_hud().get_next_chapter_button().pressed.emit()
	await _close(chapter)


func _finish_archive(trust: bool, greedy: bool) -> void:
	var chapter: Chapter4BankArchive = await _start(4) as Chapter4BankArchive
	var victor: PlayerCharacter = operative(chapter, &"victor")
	chapter.get_terminal().decrypt_duration = 0.1
	assert_true(chapter.get_terminal().try_interact(victor))
	await wait_seconds(0.25)
	assert_true(chapter.get_terminal().try_interact(victor))
	pacify(chapter)
	if greedy:
		await _crack_bonus(chapter)
	chapter.get_exit_airlock().open()
	chapter.get_jammed_door().try_interact(operative(chapter, &"dan"))
	victor.global_position = Vector3(8.4, 3.65, -14.4)
	await wait_physics_frames(5)
	await wait_seconds(ChoiceOverlay.INPUT_GUARD_SEC + 0.1)
	chapter.get_choice_overlay().choose(0 if trust else 1)
	await _walk_into_exit(chapter)
	assert_true(chapter.get_hud().is_mission_victory())
	chapter.get_hud().get_next_chapter_button().pressed.emit()
	await _close(chapter)


func _finish_penthouse(greedy: bool) -> StringName:
	var chapter: Chapter5Penthouse = await _start(5) as Chapter5Penthouse
	assert_true(chapter.get_target_case().try_interact(operative(chapter, &"victor")))
	if greedy:
		await _crack_bonus(chapter)
	await _walk_into_exit(chapter)
	var ending: StringName = chapter.get_ending()
	assert_not_null(chapter.get_ending_screen())
	await _close(chapter)
	return ending


func test_campaign_from_the_pier_to_all_three_finales() -> void:
	var story: StoryState = _story()
	assert_eq(story.unlocked_chapters, [1] as Array[int])

	await _finish_simple(1, true)
	assert_true(story.buy_upgrade(UpgradeCatalog.EXTENDED_MAGS), "Money from the pier buys the first upgrade.")
	assert_eq(_read_save().unlocked_chapters, [1, 2] as Array[int])
	assert_true(_read_save().has_upgrade(UpgradeCatalog.EXTENDED_MAGS))

	await _finish_simple(2, true)
	for id: StringName in [UpgradeCatalog.QUIET_SHOES, UpgradeCatalog.HEAVY_VEST, UpgradeCatalog.FAST_HACK]:
		assert_true(story.buy_upgrade(id), "Greed in two chapters pays for %s." % id)
	var spent: int = 0
	for id: StringName in UpgradeCatalog.ALL:
		spent += UpgradeCatalog.get_price(id)
	assert_eq(story.get_balance(), story.total_cash - spent)

	await _finish_simple(3, true)
	await _finish_archive(true, true)
	assert_eq(_paths_requested, [
		ChapterCatalog.get_scene_path(2), ChapterCatalog.get_scene_path(3), ChapterCatalog.get_scene_path(4), ChapterCatalog.get_scene_path(5),
	] as Array[String], "Every summary leads to the next chapter.")
	assert_true(_read_save().is_chapter_unlocked(LAST_CHAPTER))

	assert_eq(await _finish_penthouse(false), EndingCatalog.CLEAN_EXIT)
	assert_eq(story.greed_score, 4)
	assert_eq(story.stealth_rating, LAST_CHAPTER)
	assert_eq(story.lethal_count, 0)

	# The last chapter again, this time with the vault.
	var cash_before: int = story.total_cash
	assert_eq(await _finish_penthouse(true), EndingCatalog.LAST_SHARE)
	assert_eq(story.greed_score, LAST_CHAPTER)
	assert_eq(story.total_cash, cash_before + 500000)
	assert_eq(story.stealth_rating, LAST_CHAPTER - 1, "The siren of the vault is an alarm.")

	# Back to the archive for the other answer.
	await _finish_archive(false, false)
	assert_eq(await _finish_penthouse(false), EndingCatalog.PRICE_OF_GREED)

	var restored: StoryState = _read_save()
	assert_eq(restored.endings_seen, EndingCatalog.ALL)
	assert_eq(restored.unlocked_chapters, [1, 2, 3, 4, 5] as Array[int])
	assert_false(restored.trust_dan)
	assert_eq(restored.owned_upgrades.size(), UpgradeCatalog.ALL.size())
	assert_eq(restored.total_cash, story.total_cash)
	assert_eq(restored.get_balance(), story.get_balance())


func test_menu_offers_the_whole_campaign_after_a_full_run() -> void:
	for chapter: int in range(1, LAST_CHAPTER + 1):
		_story().record_chapter_result(chapter, true, false, 0, 1000)
	var menu: MainMenu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.auto_change_scene = false
	_fixture_root.add_child(menu)
	for chapter: int in range(1, LAST_CHAPTER + 1):
		assert_true(ResourceLoader.exists(ChapterCatalog.get_scene_path(chapter)))
		assert_false(menu.get_chapter_button(chapter).disabled)
