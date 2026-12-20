extends TestCase

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if get_tree() != null:
		get_tree().paused = false
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func test_main_menu_loads_with_title_and_navigation_buttons() -> void:
	assert_eq(MainMenu.CHAPTER_1_SCENE_PATH, "res://scenes/chapter_1_pier4.tscn")
	assert_eq(MainMenu.TEST_ARENA_SCENE_PATH, "res://scenes/test_arena.tscn")

	var scene: PackedScene = load(MAIN_MENU_SCENE_PATH) as PackedScene
	assert_not_null(scene, "main_menu.tscn must exist.")
	var menu: MainMenu = scene.instantiate() as MainMenu
	menu.auto_change_scene = false
	_fixture_root.add_child(menu)

	assert_true(menu.get_title_text().contains("LASTCUT"), "MainMenu title must contain LASTCUT.")
	var ch1_btn: Button = menu.get_chapter_1_button()
	var arena_btn: Button = menu.get_test_arena_button()
	var quit_btn: Button = menu.get_quit_button()
	assert_not_null(ch1_btn)
	assert_not_null(arena_btn)
	assert_not_null(quit_btn)
	assert_true(ch1_btn.text.contains("Глава 1"), "Chapter 1 button must have Russian label.")
	assert_true(arena_btn.text.contains("Тестовая арена"), "Test arena button must have Russian label.")
	assert_true(quit_btn.text.contains("Выход"), "Quit button must have Russian label.")

	var signals_seen: Array[String] = []
	menu.chapter_1_selected.connect(func() -> void: signals_seen.append("ch1"))
	menu.test_arena_selected.connect(func() -> void: signals_seen.append("arena"))
	menu.quit_selected.connect(func() -> void: signals_seen.append("quit"))
	ch1_btn.pressed.emit()
	arena_btn.pressed.emit()
	quit_btn.pressed.emit()
	assert_eq(signals_seen.size(), 3, "All 3 main menu buttons must emit their signals.")


func test_pause_menu_toggles_pause_and_excludes_touch_button() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)

	var hud: GameHUD = arena.get_hud()
	var pause_btn: Button = hud.get_pause_button()
	assert_not_null(pause_btn, "GameHUD must expose PauseButton.")
	assert_not_null(hud.get_resume_button(), "PausePanel must expose ResumeButton.")
	assert_not_null(hud.get_pause_restart_button(), "PausePanel must expose PauseRestartButton.")
	assert_not_null(hud.get_pause_main_menu_button(), "PausePanel must expose PauseMainMenuButton.")
	assert_true(hud.get_resume_button().text.contains("Продолжить"))
	assert_true(hud.get_pause_restart_button().text.contains("Перезапустить"))
	assert_true(hud.get_pause_main_menu_button().text.contains("главное меню"))

	# Verify pause button is excluded from TouchLookArea
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	var center: Vector2 = pause_btn.get_global_rect().get_center()
	var t: InputEventScreenTouch = InputEventScreenTouch.new()
	t.index = 9
	t.position = center
	t.pressed = true
	var dr: InputEventScreenDrag = InputEventScreenDrag.new()
	dr.index = 9
	dr.position = center + Vector2(30.0, 0.0)
	dr.relative = Vector2(30.0, 0.0)
	hud.get_touch_look_area().process_touch_event(t)
	hud.get_touch_look_area().process_touch_event(dr)
	assert_eq(look_deltas.size(), 0, "PauseButton must be excluded from TouchLookArea.")

	# Toggle pause ON & OFF
	assert_false(get_tree().paused)
	assert_false(hud.is_pause_menu_visible())
	hud.pause_requested.emit()
	assert_true(get_tree().paused, "Pause must pause SceneTree.")
	assert_true(hud.is_pause_menu_visible(), "Pause menu must become visible.")
	hud.resume_requested.emit()
	assert_false(get_tree().paused, "Resume must unpause SceneTree.")
	assert_false(hud.is_pause_menu_visible(), "Pause menu must hide on resume.")

	# Unpausing during CharacterSwitcher transition must keep HUD controls locked
	var switcher: CharacterSwitcher = arena.get_switcher()
	hud.switch_requested.emit()
	assert_true(switcher.is_transitioning(), "Switch transition must be active.")
	assert_true(hud.get_switch_button().disabled, "Switch button must be locked during transition.")
	hud.pause_requested.emit()
	assert_true(get_tree().paused)
	hud.resume_requested.emit()
	assert_false(get_tree().paused)
	assert_true(hud.get_switch_button().disabled, "Resuming mid-transition must keep HUD controls locked.")


func test_arena_discovers_multiple_guards() -> void:
	var arena_scene: PackedScene = load(ARENA_SCENE_PATH) as PackedScene
	var arena: TestArena = arena_scene.instantiate() as TestArena
	var guard_scene: PackedScene = load("res://scenes/guard.tscn") as PackedScene
	var extra_guard: GuardAI = guard_scene.instantiate() as GuardAI
	extra_guard.name = "ExtraGuard"
	extra_guard.position = Vector3(8.0, 0.0, 1.8)
	arena.add_child(extra_guard)
	_fixture_root.add_child(arena)
	await wait_physics_frames(2)

	var guards: Array[GuardAI] = arena.get_guards()
	assert_eq(guards.size(), 2, "TestArena must discover all GuardAI nodes recursively.")
	assert_not_null(arena.get_guard())

