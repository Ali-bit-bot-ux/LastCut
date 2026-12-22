extends ChapterTestCase

const CHAPTER_1_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const CHAPTER_3_PATH: String = "res://scenes/chapter_3_auction.tscn"
const MENU_PATH: String = "res://scenes/main_menu.tscn"

var _settings_path: String = ""


func before_each() -> void:
	super.before_each()
	_settings_path = "user://test_settings_%d.cfg" % OS.get_process_id()
	_settings().use_settings_path(_settings_path)
	_settings().reset_to_defaults()


func after_each() -> void:
	super.after_each()
	_settings().reset_to_defaults()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _story() -> StoryState:
	return StoryState.get_instance(get_tree())


func _spawn_menu() -> MainMenu:
	var menu: MainMenu = (load(MENU_PATH) as PackedScene).instantiate() as MainMenu
	menu.auto_change_scene = false
	_fixture_root.add_child(menu)
	return menu


func test_upgrades_cost_money_once_and_survive_a_restart() -> void:
	var story: StoryState = _story()
	assert_false(story.buy_upgrade(UpgradeCatalog.HEAVY_VEST), "No money, no vest.")
	story.record_chapter_result(1, true, true, 0, 125000)
	assert_eq(story.get_balance(), 125000)
	assert_true(story.buy_upgrade(UpgradeCatalog.HEAVY_VEST))
	assert_false(story.buy_upgrade(UpgradeCatalog.HEAVY_VEST), "Nothing is sold twice.")
	assert_false(story.buy_upgrade(&"tank"))
	var left: int = 125000 - UpgradeCatalog.get_price(UpgradeCatalog.HEAVY_VEST)
	assert_eq(story.get_balance(), left)
	assert_eq(story.total_cash, 125000, "The campaign total keeps what was earned.")
	story.load_progress()
	assert_true(story.has_upgrade(UpgradeCatalog.HEAVY_VEST))
	assert_eq(story.get_balance(), left)
	# A poorer replay never takes the equipment back and never makes a debt.
	story.record_chapter_result(1, false, false, 0, 10000)
	assert_true(story.has_upgrade(UpgradeCatalog.HEAVY_VEST))
	assert_eq(story.get_balance(), left)
	assert_eq(story.total_cash, 10000, "The campaign numbers follow the last run.")
	story.record_chapter_result(2, true, true, 0, 60000)
	assert_eq(story.get_balance(), left + 60000, "There is no hidden debt to pay off first.")
	story.load_progress()
	assert_eq(story.get_balance(), left + 60000)
	# The same chapter over and over pays only for a better haul.
	for _i: int in range(3):
		story.record_chapter_result(2, true, true, 0, 60000)
	assert_eq(story.get_balance(), left + 60000)


func test_greed_pays_for_the_full_set() -> void:
	var total_price: int = 0
	for id: StringName in UpgradeCatalog.ALL:
		total_price += UpgradeCatalog.get_price(id)
		assert_false(UpgradeCatalog.get_title(id).is_empty())
		assert_false(UpgradeCatalog.get_text(id).is_empty())
	assert_eq(UpgradeCatalog.ALL.size(), 4)
	assert_gt(float(total_price), float(TestArena.PRIMARY_LOOT_VALUE), "Without the greedy loot the player cannot have everything.")
	assert_lt(float(total_price), 125000.0 + 60000.0 + 1.0, "Two greedy chapters pay for all of it.")


func test_corrupt_upgrade_data_is_ignored() -> void:
	var path: String = "user://test_upgrades_%d.json" % OS.get_process_id()
	SaveSystem.write(path, {"owned_upgrades": ["heavy_vest", "heavy_vest", "nuke", 7], "endings_seen": "none"})
	var state: StoryState = StoryState.new()
	state.save_path = path
	_fixture_root.add_child(state)
	assert_eq(state.owned_upgrades, [UpgradeCatalog.HEAVY_VEST] as Array[StringName])
	assert_eq(state.endings_seen.size(), 0)
	SaveSystem.remove(path)


func _buy_everything() -> void:
	_story().record_chapter_result(1, true, true, 0, 400000)
	for id: StringName in UpgradeCatalog.ALL:
		assert_true(_story().buy_upgrade(id))


func test_equipment_changes_the_mission() -> void:
	var plain: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	var base_mag: int = operative(plain, &"victor").get_combat().mag_capacity
	var base_victor_hp: float = operative(plain, &"victor").get_health().get_max_health()
	var base_dan_hp: float = operative(plain, &"dan").get_health().get_max_health()
	var base_door: float = plain.get_server_door().hack_duration
	var base_panel: float = plain.get_electric_panel().hack_duration
	var base_safe: float = plain.get_bonus_safe().victor_crack_duration
	var base_steps: float = plain.get_step_noise_radius(1.0)
	plain.queue_free()
	await wait_process_frames(2)

	_buy_everything()
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	for id: StringName in [&"victor", &"dan"]:
		var cc: CombatController = operative(chapter, id).get_combat()
		assert_eq(cc.mag_capacity, base_mag + 4)
		assert_eq(cc.get_mag_ammo(), base_mag + 4, "The mission starts with a full magazine.")
	assert_approx(operative(chapter, &"victor").get_health().get_max_health(), base_victor_hp + 25.0)
	assert_approx(operative(chapter, &"dan").get_health().get_max_health(), base_dan_hp + 25.0)
	assert_approx(chapter.get_server_door().hack_duration, base_door * 0.65)
	assert_approx(chapter.get_electric_panel().hack_duration, base_panel * 0.65)
	assert_approx(chapter.get_bonus_safe().victor_crack_duration, base_safe * 0.65)
	assert_approx(chapter.get_step_noise_radius(1.0), base_steps * 0.75)


func test_plan_and_vest_add_up_and_do_not_stack() -> void:
	_buy_everything()
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	var plan: HeistPlanData = HeistPlanData.new()
	plan.approach = HeistPlanData.Approach.LOUD
	for _i: int in range(2):
		chapter.apply_heist_plan(plan)
		var victor: PlayerCharacter = operative(chapter, &"victor")
		var dan: PlayerCharacter = operative(chapter, &"dan")
		assert_approx(victor.get_health().get_max_health(), victor.profile.max_health + 25.0)
		assert_approx(dan.get_health().get_max_health(), dan.profile.max_health + 50.0, 0.01, "Loud approach and vest.")


func test_heavy_steps_turn_guards_and_quiet_shoes_help() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	var dan: PlayerCharacter = operative(chapter, &"dan")
	var guard: GuardAI = chapter.get_guards()[1]
	guard.perception_enabled = true
	# In the open: walls muffle steps.
	guard.global_position = Vector3(3.2, 0.05, 9.8)
	guard.rotation.y = 0.0
	await wait_physics_frames(2)
	var back: Vector3 = guard.global_basis.z
	var radius: float = chapter.get_step_noise_radius(dan.get_effective_noise_level())
	dan.global_position = guard.global_position + back * (radius * 0.85)
	chapter._on_operative_footstep(dan, dan.get_effective_noise_level())
	assert_eq(guard.get_state(), GuardAI.State.SUSPICIOUS, "Dan stomps behind a guard.")
	guard.apply_distraction(dan, 0.1)
	await wait_seconds(0.2)
	assert_eq(guard.get_state(), GuardAI.State.PATROL)
	dan.set_crouching(true, true)
	chapter._on_operative_footstep(dan, dan.get_effective_noise_level())
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Sneaking is silent at this distance.")
	dan.set_crouching(false, true)
	_buy_everything()
	assert_lt(chapter.get_step_noise_radius(dan.get_effective_noise_level()), radius * 0.8)
	chapter._on_operative_footstep(dan, dan.get_effective_noise_level())
	assert_eq(guard.get_state(), GuardAI.State.PATROL, "Quiet shoes.")


func test_android_back_acts_like_escape_and_settings_survive_a_kill() -> void:
	assert_false(ProjectSettings.get_setting("application/config/quit_on_go_back") as bool, "Back must not close the game.")
	var menu: MainMenu = _spawn_menu()
	menu.get_settings_panel().open()
	_settings().mouse_sensitivity = 2.2
	_settings().notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_true(FileAccess.file_exists(_settings_path), "Saved although the panel is still open.")
	_settings().notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(3)
	assert_false(menu.get_settings_panel().visible)
	menu.queue_free()

	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	_settings().notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(3)
	assert_true(chapter.get_hud().is_pause_menu_visible(), "Back pauses the mission.")
	_settings().notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(3)
	assert_false(chapter.get_hud().is_pause_menu_visible(), "And returns to it.")


func test_volume_slider_does_not_rebuild_the_graphics() -> void:
	var calls: Array[int] = []
	_settings().graphics_changed.connect(func() -> void: calls.append(1))
	_settings().set_volume(GameSettings.BUS_SFX, 0.7)
	assert_eq(calls.size(), 0)
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	assert_eq(calls.size(), 1)


func test_menu_shop_sells_and_shows_the_balance() -> void:
	_story().record_chapter_result(1, true, false, 0, 100000)
	var menu: MainMenu = _spawn_menu()
	var panel: EquipmentPanel = menu.get_equipment_panel()
	assert_false(panel.visible)
	menu.get_equipment_button().pressed.emit()
	assert_true(panel.visible)
	assert_true(panel.get_balance_text().contains("100000"))
	var button: Button = panel.get_buy_button(UpgradeCatalog.EXTENDED_MAGS)
	assert_false(button.disabled)
	button.pressed.emit()
	assert_true(_story().has_upgrade(UpgradeCatalog.EXTENDED_MAGS))
	assert_true(button.disabled)
	assert_true(button.text.contains("Куплено"))
	assert_true(panel.get_balance_text().contains(str(_story().get_balance())))
	panel.get_buy_button(UpgradeCatalog.HEAVY_VEST).pressed.emit()
	assert_true(panel.get_buy_button(UpgradeCatalog.FAST_HACK).disabled, "Too expensive now.")
	assert_true(menu.get_cash_text().contains(str(_story().get_balance())))
	panel.get_close_button().pressed.emit()
	assert_false(panel.visible)


func test_shop_opens_from_the_summary_of_a_chapter() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	chapter.get_target_case().try_interact(operative(chapter, &"victor"))
	operative(chapter, &"victor").global_position = chapter.get_extraction_zone().global_position
	await wait_physics_frames(5)
	var hud: GameHUD = chapter.get_hud()
	assert_true(hud.is_mission_end_visible())
	assert_true(hud.get_equipment_button().is_visible_in_tree())
	hud.get_equipment_button().pressed.emit()
	assert_true(hud.get_equipment_panel().is_visible_in_tree())
	assert_true(hud.get_equipment_panel().can_process(), "The tree is paused on the summary.")


func test_settings_are_saved_and_loaded() -> void:
	var settings: GameSettings = _settings()
	settings.set_volume(GameSettings.BUS_SFX, 0.4)
	settings.set_volume(GameSettings.BUS_AMBIENT, 0.0)
	settings.mouse_sensitivity = 1.6
	settings.touch_sensitivity = 0.7
	settings.set_graphics(GameSettings.Graphics.BALANCED)
	assert_true(settings.save())
	settings.reset_to_defaults()
	assert_approx(settings.get_volume(GameSettings.BUS_SFX), 1.0)
	settings.use_settings_path(_settings_path)
	assert_approx(settings.get_volume(GameSettings.BUS_SFX), 0.4)
	assert_approx(settings.get_volume(GameSettings.BUS_AMBIENT), 0.0)
	assert_approx(settings.mouse_sensitivity, 1.6)
	assert_approx(settings.touch_sensitivity, 0.7)
	assert_eq(settings.graphics, GameSettings.Graphics.BALANCED)
	assert_ne(GameSettings.DEFAULT_PATH, _settings_path, "Tests never touch the player's settings.")


func test_broken_settings_fall_back_to_safe_values() -> void:
	var file: FileAccess = FileAccess.open(_settings_path, FileAccess.WRITE)
	file.store_string("[audio]\nMaster=\"loud\"\nSFX=99.0\n[controls]\nmouse=-4\n[graphics]\npreset=77\n")
	file.close()
	_settings().use_settings_path(_settings_path)
	assert_approx(_settings().get_volume(GameSettings.BUS_MASTER), 1.0)
	assert_approx(_settings().get_volume(GameSettings.BUS_SFX), 1.0)
	assert_approx(_settings().mouse_sensitivity, GameSettings.MIN_SENSITIVITY)
	assert_true(_settings().graphics == GameSettings.Graphics.HIGH or _settings().graphics == GameSettings.Graphics.BALANCED)


func test_volume_reaches_the_audio_buses() -> void:
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	audio.play_sfx(AudioManager.SFX_LAND)
	audio.start_rain_ambience()
	assert_eq(audio.get_sfx_bus(), GameSettings.BUS_SFX)
	assert_eq(audio.get_ambient_bus(), GameSettings.BUS_AMBIENT)
	_settings().set_volume(GameSettings.BUS_SFX, 0.5)
	assert_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(GameSettings.BUS_SFX)), linear_to_db(0.5), 0.05)
	_settings().set_volume(GameSettings.BUS_AMBIENT, 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(GameSettings.BUS_AMBIENT)))
	audio.stop_rain_ambience()


func test_sensitivity_scales_mouse_and_touch_separately() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	var victor: PlayerCharacter = operative(chapter, &"victor")
	_settings().touch_sensitivity = 2.0
	_settings().mouse_sensitivity = 0.5
	var before: float = victor.rotation.y
	chapter.get_hud().look_delta_received.emit(Vector2(10.0, 0.0))
	assert_approx(before - victor.rotation.y, 10.0 * 2.0 * victor.look_sensitivity, 0.0005)
	assert_eq(chapter.scale_mouse_delta(Vector2(10.0, 4.0)), Vector2(5.0, 2.0))


func test_graphics_preset_controls_shadows_and_rain_and_is_reversible() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_3_PATH) as Chapter3Auction
	var rain: GPUParticles3D = chapter.get_node("NightRain") as GPUParticles3D
	var moon: DirectionalLight3D = chapter.get_node("DirectionalLight3D") as DirectionalLight3D
	var spot: SpotLight3D = SpotLight3D.new()
	spot.shadow_enabled = true
	chapter.add_child(spot)
	var high_mode: DirectionalLight3D.ShadowMode = moon.directional_shadow_mode
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	assert_lt(rain.amount_ratio, 0.6)
	assert_false(spot.shadow_enabled)
	assert_true(moon.shadow_enabled, "Roofs need the moon shadow, or the rooms fill with moonlight.")
	assert_eq(moon.directional_shadow_mode, DirectionalLight3D.SHADOW_ORTHOGONAL)
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	assert_approx(rain.amount_ratio, 1.0)
	assert_true(spot.shadow_enabled)
	assert_eq(moon.directional_shadow_mode, high_mode)


func test_settings_panel_in_menu_and_pause() -> void:
	var menu: MainMenu = _spawn_menu()
	menu.get_settings_button().pressed.emit()
	var panel: SettingsPanel = menu.get_settings_panel()
	assert_true(panel.visible)
	panel.get_slider(GameSettings.BUS_MASTER).value = 0.3
	assert_approx(_settings().get_volume(GameSettings.BUS_MASTER), 0.3)
	panel.get_graphics_button(GameSettings.Graphics.BALANCED).pressed.emit()
	assert_eq(_settings().graphics, GameSettings.Graphics.BALANCED)
	panel.get_close_button().pressed.emit()
	assert_false(panel.visible)
	assert_true(FileAccess.file_exists(_settings_path), "Closing the panel saves the settings.")

	var arena: Chapter1Pier4 = (load(CHAPTER_1_PATH) as PackedScene).instantiate() as Chapter1Pier4
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)
	var hud: GameHUD = arena.get_hud()
	hud.pause_requested.emit()
	hud.get_pause_settings_button().pressed.emit()
	assert_true(hud.get_settings_panel().is_visible_in_tree())
	assert_true(hud.get_settings_panel().can_process())
	assert_approx(hud.get_settings_panel().get_slider(GameSettings.BUS_MASTER).value, 0.3, 0.02, "It shows the current values.")
	hud.resume_requested.emit()
	assert_false(hud.get_settings_panel().visible, "Resuming closes the settings too.")
