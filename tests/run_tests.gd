extends SceneTree

const TEST_SUITES: Array[String] = [
	"res://tests/test_smoke.gd",
	"res://tests/test_character_profile.gd",
	"res://tests/test_abilities.gd",
	"res://tests/test_player_controller.gd",
	"res://tests/test_ui_controls.gd",
	"res://tests/test_character_switcher_and_arena.gd",
	"res://tests/test_interactables.gd",
	"res://tests/test_guard_ai.gd",
	"res://tests/test_bluff_stealth.gd",
	"res://tests/test_health_and_revive.gd",
	"res://tests/test_guard_combat.gd",
	"res://tests/test_combat_controller.gd",
	"res://tests/test_heist_loop.gd",
	"res://tests/test_radio_dialogue.gd",
	"res://tests/test_menus_and_pause.gd",
	"res://tests/test_chapter1_pier4.gd",
	"res://tests/test_guard_flashlight_and_indicator.gd",
	"res://tests/test_game_feel.gd",
	"res://tests/test_noir_hud_and_map.gd",
	"res://tests/test_audio_manager.gd",
	"res://tests/test_crouch_and_jump.gd",
	"res://tests/test_weapon_viewmodel.gd",
	"res://tests/test_cold_calculation_color_pass.gd",
	"res://tests/test_partner_ai.gd",
	"res://tests/test_partner_combat_assist.gd",
	"res://tests/test_partner_plan_execution.gd",
	"res://tests/test_heist_planning.gd",
	"res://tests/test_mixamo_characters_and_animations.gd",
	"res://tests/test_hand_weapons_and_android_readiness.gd",
	"res://tests/test_props_library.gd",
	"res://tests/test_security_camera.gd",
	"res://tests/test_lean.gd",
	"res://tests/test_pier4_redesign.gd",
	"res://tests/test_story_state.gd",
	"res://tests/test_cutscene_manager.gd",
	"res://tests/test_motel_interactables.gd",
	"res://tests/test_chapter2_motel.gd",
	"res://tests/test_chapter2_location.gd",
	"res://tests/test_chapter_systems.gd",
	"res://tests/test_chapter3_auction.gd",
	"res://tests/test_chapter4_archive.gd",
	"res://tests/test_chapter5_penthouse.gd",
	"res://tests/test_equipment_and_settings.gd",
	"res://tests/test_campaign_full_run.gd",
	"res://tests/test_release_audit.gd",
	"res://tests/test_ui_aspect_ratios.gd",
	"res://tests/test_touch_controls.gd",
	"res://tests/test_performance.gd",
	"res://tests/test_graphics_quality.gd",
]

const WATCHDOG_TIMEOUT_SEC: float = 300.0
const SHARD_ARG_PREFIX: String = "--shard="
const SUITE_ARG_PREFIX: String = "--suite="

var _completed: bool = false
var _shard_index: int = 0
var _shard_count: int = 1


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(WATCHDOG_TIMEOUT_SEC)
	watchdog.timeout.connect(_on_watchdog_timeout)
	_execute_suite.call_deferred()


func _on_watchdog_timeout() -> void:
	if not _completed:
		push_error("Test runner watchdog timed out after %.1f seconds." % WATCHDOG_TIMEOUT_SEC)
		quit(2)


func _execute_suite() -> void:
	var passed_count: int = 0
	var failed_count: int = 0

	# Tests finish chapters; the player's own save must stay untouched.
	var story: StoryState = StoryState.get_instance(self)
	story.use_save_path("user://test_savegame_%d.json" % OS.get_process_id())
	GameSettings.get_instance(self).use_settings_path("user://test_settings_%d.cfg" % OS.get_process_id())

	var suites: Array[String] = _select_suites()
	if suites.is_empty():
		push_error("No test suites match the arguments %s." % str(OS.get_cmdline_user_args()))
		_completed = true
		quit(1)
		return
	var test_index: int = 0
	for suite_path: String in suites:
		var script_res: Resource = load(suite_path)
		if script_res == null or not (script_res is GDScript):
			printerr("[FAIL] %s — failed to load test script." % suite_path)
			failed_count += 1
			continue

		var gd_script: GDScript = script_res as GDScript
		if not gd_script.can_instantiate():
			printerr("[FAIL] %s — script failed to compile / cannot instantiate." % suite_path)
			failed_count += 1
			continue
		var raw_instance: Variant = gd_script.new()
		if not (raw_instance is TestCase):
			printerr("[FAIL] %s — script does not extend TestCase." % suite_path)
			failed_count += 1
			continue

		var suite: TestCase = raw_instance as TestCase
		suite.name = suite_path.get_file().get_basename()
		root.add_child(suite)

		var test_methods: Array[String] = _collect_test_methods(suite)
		for method_name: String in test_methods:
			test_index += 1
			if (test_index - 1) % _shard_count != _shard_index:
				continue
			suite.reset_failures()
			suite.before_each()
			await suite.call(method_name)
			suite.after_each()
			await process_frame

			var label: String = "%s::%s" % [suite_path.get_file(), method_name]
			if suite.failures.is_empty():
				print("[PASS] %s" % label)
				passed_count += 1
			else:
				printerr("[FAIL] %s" % label)
				for failure_msg: String in suite.failures:
					printerr("       -> %s" % failure_msg)
				failed_count += 1

		suite.queue_free()
		await process_frame

	print("========================================")
	print("Tests passed: %d | failed: %d" % [passed_count, failed_count])
	print("========================================")

	var audio: AudioManager = AudioManager.get_existing(self)
	if audio != null:
		audio.stop_all()
	CharacterAnimator.clear_cache()
	CharacterModelSetup.clear_cache()
	story.reset_campaign()

	_completed = true
	quit(0 if failed_count == 0 else 1)


# User args (after "--"): --shard=i/n runs every n-th test, --suite=text filters by file name.
func _select_suites() -> Array[String]:
	var name_filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(SHARD_ARG_PREFIX):
			var parts: PackedStringArray = arg.trim_prefix(SHARD_ARG_PREFIX).split("/")
			_shard_index = parts[0].to_int() - 1
			_shard_count = parts[1].to_int() if parts.size() == 2 else 0
			if _shard_index < 0 or _shard_index >= _shard_count:
				push_error("Invalid shard argument '%s', expected --shard=i/n with 1 <= i <= n." % arg)
				return []
		elif arg.begins_with(SUITE_ARG_PREFIX):
			name_filter = arg.trim_prefix(SUITE_ARG_PREFIX)

	var selected: Array[String] = []
	for suite_path: String in TEST_SUITES:
		if name_filter.is_empty() or suite_path.contains(name_filter):
			selected.append(suite_path)
	return selected


func _collect_test_methods(suite: TestCase) -> Array[String]:
	var names: Array[String] = []
	var methods: Array[Dictionary] = suite.get_method_list()
	for method_info: Dictionary in methods:
		var method_name: String = str(method_info.get("name", ""))
		if method_name.begins_with("test_"):
			names.append(method_name)
	names.sort()
	return names

