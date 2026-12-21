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
]

const WATCHDOG_TIMEOUT_SEC: float = 180.0

var _completed: bool = false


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

	for suite_path: String in TEST_SUITES:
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

	_completed = true
	quit(0 if failed_count == 0 else 1)


func _collect_test_methods(suite: TestCase) -> Array[String]:
	var names: Array[String] = []
	var methods: Array[Dictionary] = suite.get_method_list()
	for method_info: Dictionary in methods:
		var method_name: String = str(method_info.get("name", ""))
		if method_name.begins_with("test_"):
			names.append(method_name)
	names.sort()
	return names

