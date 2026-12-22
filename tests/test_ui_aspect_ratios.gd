extends ChapterTestCase
## Every screen on a 16:9 and a 20:9 phone: inside the screen, big enough for a finger, not overlapping.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720)]
const MIN_TOUCH_HEIGHT: float = 44.0

var _original_size: Vector2i


func before_each() -> void:
	super.before_each()
	_original_size = get_tree().root.size


func after_each() -> void:
	get_tree().root.size = _original_size
	super.after_each()


func _spawn(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	_fixture_root.add_child(node)
	return node


func _check(screen: Node, label: String) -> void:
	await wait_process_frames(3)
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(get_tree().root.size)).grow(1.0)
	var buttons: Array[Node] = []
	var texts: Array[Node] = []
	find_all(screen, func(n: Node) -> bool: return n is Button and (n as Button).is_visible_in_tree(), buttons)
	find_all(screen, func(n: Node) -> bool: return n is Label and (n as Label).is_visible_in_tree() and not (n as Label).text.is_empty(), texts)
	assert_gt(float(buttons.size()), 0.0, "%s shows nothing to press." % label)
	for node: Node in buttons + texts:
		var control: Control = node as Control
		if _is_clipped(control):
			continue
		assert_true(view.encloses(control.get_global_rect()), "%s: %s %s leaves the screen %s." % [label, control.name, str(control.get_global_rect()), str(view.size)])
	for i: int in range(buttons.size()):
		var a: Button = buttons[i] as Button
		if not a.flat:
			assert_true(a.size.y >= MIN_TOUCH_HEIGHT, "%s: %s '%s' is only %.0f px high." % [label, a.name, a.text, a.size.y])
		for k: int in range(i + 1, buttons.size()):
			var b: Button = buttons[k] as Button
			assert_false(a.get_global_rect().grow(-1.0).intersects(b.get_global_rect()), "%s: '%s' overlaps '%s'." % [label, a.name, b.name])


## The rolling credits leave their column by design.
func _is_clipped(control: Control) -> bool:
	var parent: Node = control.get_parent()
	return parent is Control and (parent as Control).clip_contents


func test_menu_shop_and_settings() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		var menu: MainMenu = _spawn("res://scenes/main_menu.tscn") as MainMenu
		menu.auto_change_scene = false
		await _check(menu, "Menu %s" % str(size))
		menu.get_equipment_panel().open()
		await _check(menu.get_equipment_panel(), "Shop %s" % str(size))
		menu.get_equipment_panel().close()
		menu.get_settings_panel().open()
		await _check(menu.get_settings_panel(), "Settings %s" % str(size))
		menu.queue_free()
		await wait_process_frames(2)


func test_choice_and_epilogue() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		var overlay: ChoiceOverlay = _spawn("res://scenes/choice_overlay.tscn") as ChoiceOverlay
		overlay.open("Дэн привёл тебя на Причал №4. Что дальше?", [
			{"title": "Простить Дэна и идти вместе", "text": "Он солгал, но под пулями не бросил ни разу. К Брокеру поднимаются двое — и двое спускаются."},
			{"title": "Каждый сам за себя", "text": "До Брокера по пути, дальше порознь. Кто предал однажды, предаст и дважды."},
		])
		await _check(overlay, "Choice %s" % str(size))
		overlay.queue_free()
		for ending: StringName in EndingCatalog.ALL:
			var screen: EndingScreen = _spawn("res://scenes/ending_screen.tscn") as EndingScreen
			screen.open(ending, StoryState.get_instance(get_tree()))
			await _check(screen, "%s %s" % [ending, str(size)])
			screen.queue_free()
			await wait_process_frames(2)


func test_planning_of_every_chapter() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
			var chapter: StoryChapter = (load(ChapterCatalog.get_scene_path(number)) as PackedScene).instantiate() as StoryChapter
			chapter.auto_change_scene = false
			chapter.skip_planning_in_headless = false
			_fixture_root.add_child(chapter)
			await _check(chapter.get_planning_overlay(), "Planning %d %s" % [number, str(size)])
			chapter.queue_free()
			get_tree().paused = false
			await wait_process_frames(2)


func test_pause_and_summary() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		var hud: GameHUD = _spawn("res://scenes/hud.tscn") as GameHUD
		hud.set_touch_hud_enabled(false)
		hud.set_pause_menu_visible(true)
		await _check(hud.get_node("RootControl/PausePanel"), "Pause %s" % str(size))
		hud.set_pause_menu_visible(false)
		hud.set_next_chapter_title("Последняя доля")
		hud.show_mission_complete(true, 100000, true, 25000, 125000, "ВЫБРАЛИСЬ ИЗ АРХИВА")
		await _check(hud.get_node("RootControl/MissionEndPanel"), "Summary %s" % str(size))
		hud.queue_free()
		await wait_process_frames(2)


func test_countdown_does_not_cover_the_touch_hud() -> void:
	for size: Vector2i in SIZES:
		get_tree().root.size = size
		var hud: GameHUD = _spawn("res://scenes/hud.tscn") as GameHUD
		hud.set_touch_hud_enabled(true)
		hud.set_countdown("ДЕШИФРОВКА", 75.0)
		await wait_process_frames(3)
		var label: Rect2 = (hud.get_node("RootControl/CountdownLabel") as Control).get_global_rect()
		for path: String in ["TopLeftPanel", "MapButton", "PauseButton", "ToggleTouchHudButton", "TouchJoystick", "FeedbackLabel"]:
			var other: Rect2 = (hud.get_node("RootControl/" + path) as Control).get_global_rect()
			assert_false(label.intersects(other), "%s %s covers the countdown %s." % [path, str(other), str(label)])
		hud.queue_free()
		await wait_process_frames(2)
