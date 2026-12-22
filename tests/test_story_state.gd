extends TestCase

const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"

var _fixture_root: Node
var _save_path: String = ""


func before_each() -> void:
	_fixture_root = Node.new()
	add_child(_fixture_root)
	_save_path = "user://test_story_%d.json" % OS.get_process_id()
	_remove_save_files()


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_remove_save_files()
	StoryState.get_instance(get_tree()).reset_campaign()


func _remove_save_files() -> void:
	for suffix: String in ["", SaveSystem.TEMP_SUFFIX, SaveSystem.CORRUPT_SUFFIX]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)


func _new_state() -> StoryState:
	var state: StoryState = StoryState.new()
	state.save_path = _save_path
	_fixture_root.add_child(state)
	return state


func _write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(_save_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_new_campaign_defaults() -> void:
	var state: StoryState = _new_state()
	assert_eq(state.unlocked_chapters, [1] as Array[int])
	assert_eq(state.stealth_rating, 0)
	assert_eq(state.greed_score, 0)
	assert_true(state.trust_dan, "Victor trusts Dan until chapter 4.")
	assert_eq(state.lethal_count, 0)
	assert_eq(state.total_cash, 0)
	assert_eq(StoryState.DEFAULT_SAVE_PATH, "user://savegame.json")


func test_test_runner_never_uses_the_player_save() -> void:
	assert_ne(StoryState.get_instance(get_tree()).save_path, StoryState.DEFAULT_SAVE_PATH)


func test_completed_chapter_is_saved_and_loaded() -> void:
	var state: StoryState = _new_state()
	state.record_chapter_result(1, true, true, 2, 135000)
	state.trust_dan = false
	assert_true(state.save_progress())

	var loaded: StoryState = _new_state()
	assert_eq(loaded.unlocked_chapters, [1, 2] as Array[int])
	assert_true(loaded.is_chapter_unlocked(2))
	assert_false(loaded.is_chapter_unlocked(3))
	assert_eq(loaded.stealth_rating, 1)
	assert_eq(loaded.greed_score, 1)
	assert_false(loaded.trust_dan)
	assert_eq(loaded.lethal_count, 2)
	assert_eq(loaded.total_cash, 135000)
	assert_false(FileAccess.file_exists(_save_path + SaveSystem.TEMP_SUFFIX))


func test_replay_replaces_the_chapter_contribution() -> void:
	var state: StoryState = _new_state()
	state.record_chapter_result(1, true, true, 0, 135000)
	state.record_chapter_result(2, false, false, 3, 0)
	# The previous contribution must survive a reload to be replaced later.
	var loaded: StoryState = _new_state()
	loaded.record_chapter_result(1, false, false, 1, 100000)
	assert_eq(loaded.stealth_rating, 0)
	assert_eq(loaded.greed_score, 0)
	assert_eq(loaded.lethal_count, 4)
	assert_eq(loaded.total_cash, 100000)
	assert_eq(loaded.unlocked_chapters, [1, 2, 3] as Array[int])


func test_corrupt_save_is_backed_up_and_campaign_restarts() -> void:
	_write_raw("{ not json")
	var state: StoryState = _new_state()
	assert_eq(state.unlocked_chapters, [1] as Array[int])
	assert_eq(state.total_cash, 0)
	assert_true(FileAccess.file_exists(_save_path + SaveSystem.CORRUPT_SUFFIX))


func test_invalid_values_are_sanitized() -> void:
	_write_raw('{"version":1,"unlocked_chapters":["x",2,99,2,-1],"stealth_rating":-4,"greed_score":"many","trust_dan":"no","lethal_count":null,"total_cash":500.0,"chapter_results":{"1":{"cash":300.0,"lethal":"x","silent":7},"2":[1],"99":{"cash":9}}}')
	var state: StoryState = _new_state()
	assert_eq(state.unlocked_chapters, [1, 2] as Array[int])
	assert_eq(state.greed_score, 0)
	assert_true(state.trust_dan)
	assert_eq(state.lethal_count, 0)
	assert_eq(state.total_cash, 300, "Totals come only from valid chapter results.")
	assert_eq(state.stealth_rating, 1)


func _finish_mission(arena: TestArena) -> void:
	await wait_physics_frames(4)
	var op: PlayerCharacter = arena.get_switcher().get_active_character()
	for g: GuardAI in arena.get_guards():
		g.combat_enabled = false
	arena.get_guards()[0].neutralize_silently(op)
	arena.get_target_case().try_interact(op)
	op.global_position = arena.get_extraction_zone().global_position
	await wait_physics_frames(4)
	assert_true(arena.get_hud().is_mission_victory())


func test_chapter_1_extraction_updates_campaign_and_offers_chapter_2() -> void:
	var arena: Chapter1Pier4 = (load(CHAPTER_1_SCENE_PATH) as PackedScene).instantiate() as Chapter1Pier4
	arena.auto_change_scene = false
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)
	arena.get_guards()[1].take_damage(500.0, null)
	await _finish_mission(arena)

	var state: StoryState = StoryState.get_instance(get_tree())
	assert_true(state.is_chapter_unlocked(2))
	assert_eq(state.lethal_count, 1, "A silent knockout is not a kill, a gunshot is.")
	assert_eq(state.total_cash, TestArena.PRIMARY_LOOT_VALUE)
	assert_eq(state.stealth_rating, 1)
	assert_true(FileAccess.file_exists(state.save_path), "Progress must be on disk right after extraction.")

	var hud: GameHUD = arena.get_hud()
	var button: Button = hud.get_next_chapter_button()
	assert_true(button.visible)
	assert_eq(button.text, "Следующая глава: Мотель \"Север\"")
	assert_true(hud.get_mission_summary_text().contains("$%d" % state.total_cash))
	var requested: Array[String] = []
	arena.next_chapter_requested.connect(func(path: String) -> void: requested.append(path))
	button.pressed.emit()
	assert_eq(requested, ["res://scenes/chapter_2_motel_north.tscn"] as Array[String])


func test_test_arena_does_not_touch_the_campaign() -> void:
	var arena: TestArena = (load(ARENA_SCENE_PATH) as PackedScene).instantiate() as TestArena
	_fixture_root.add_child(arena)
	await _finish_mission(arena)
	var state: StoryState = StoryState.get_instance(get_tree())
	assert_eq(state.total_cash, 0)
	assert_false(state.is_chapter_unlocked(2))
	assert_false(arena.get_hud().get_next_chapter_button().visible)


func _spawn_menu() -> MainMenu:
	var menu: MainMenu = (load(MAIN_MENU_SCENE_PATH) as PackedScene).instantiate() as MainMenu
	menu.auto_change_scene = false
	_fixture_root.add_child(menu)
	return menu


func test_main_menu_locks_chapter_2_and_shows_cash() -> void:
	var state: StoryState = StoryState.get_instance(get_tree())
	state.reset_campaign()
	var menu: MainMenu = _spawn_menu()
	var selected: Array[int] = []
	menu.chapter_2_selected.connect(func() -> void: selected.append(2))
	assert_true(menu.get_chapter_2_button().disabled)
	menu.get_chapter_2_button().pressed.emit()
	assert_eq(selected.size(), 0, "A locked chapter must not start.")
	assert_true(menu.get_cash_text().contains("$0"))

	# Debug unlock opens the chapter for this session only.
	menu.get_debug_unlock_button().pressed.emit()
	assert_false(menu.get_chapter_2_button().disabled)
	menu.get_chapter_2_button().pressed.emit()
	assert_eq(selected.size(), 1)
	assert_false(state.is_chapter_unlocked(2), "Debug unlock must not change the campaign.")

	state.record_chapter_result(1, true, false, 0, 100000)
	var menu2: MainMenu = _spawn_menu()
	assert_false(menu2.get_chapter_2_button().disabled)
	assert_true(menu2.get_chapter_2_button().text.contains("Мотель \"Север\""))
	assert_true(menu2.get_cash_text().contains("$100000"))


func test_main_menu_lists_every_playable_chapter() -> void:
	var state: StoryState = StoryState.get_instance(get_tree())
	state.reset_campaign()
	state.record_chapter_result(1, true, false, 0, 100000)
	state.record_chapter_result(2, true, false, 0, 0)
	var menu: MainMenu = _spawn_menu()
	var selected: Array[int] = []
	menu.chapter_selected.connect(func(chapter: int) -> void: selected.append(chapter))
	for chapter: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		var button: Button = menu.get_chapter_button(chapter)
		if not ChapterCatalog.is_playable(chapter):
			assert_eq(button, null)
			continue
		assert_true(button.text.contains(ChapterCatalog.get_title(chapter)))
		assert_eq(button.disabled, chapter > 3, "Chapter %d." % chapter)
		button.pressed.emit()
	assert_eq(selected, [1, 2, 3] as Array[int])
