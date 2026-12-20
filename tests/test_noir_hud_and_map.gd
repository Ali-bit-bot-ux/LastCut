extends TestCase

const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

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


func test_noir_hud_defaults_hide_debug_stats_and_strip_pc_hotkeys_on_mobile() -> void:
	InputActions.ensure_registered()
	assert_true(InputMap.has_action(InputActions.TOGGLE_MAP), "InputActions must register TOGGLE_MAP.")
	var has_m: bool = false
	for ev: InputEvent in InputMap.action_get_events(InputActions.TOGGLE_MAP):
		if ev is InputEventKey and ((ev as InputEventKey).keycode == KEY_M or (ev as InputEventKey).physical_keycode == KEY_M):
			has_m = true
			assert_eq(ev.device, -1, "TOGGLE_MAP must listen on all devices (-1).")
	assert_true(has_m, "TOGGLE_MAP must bind KEY_M.")

	var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)
	await wait_process_frames(2)

	# Debug stats hidden by default
	assert_false(hud.is_debug_stats_visible(), "Debug stats line must be hidden by default.")
	hud.set_show_debug_stats(true)
	assert_true(hud.is_debug_stats_visible(), "set_show_debug_stats(true) must reveal debug stats.")
	hud.set_show_debug_stats(false)
	assert_false(hud.is_debug_stats_visible())

	# Noir card: uppercase name, HealthBar, compact ammo "8 / 24", alert badge
	var p1: CharacterProfile = load(PROFILE_1_PATH) as CharacterProfile
	var cold: ColdCalculationAbility = ColdCalculationAbility.new()
	_fixture_root.add_child(cold)
	hud.bind_character(p1, cold)
	var name_label: Label = hud.get_node_or_null("RootControl/TopLeftPanel/VBox/CharacterNameLabel") as Label
	assert_not_null(name_label)
	assert_true(name_label.uppercase, "CharacterNameLabel must render uppercase for noir style.")
	assert_true(hud.get_character_name_text().contains(p1.display_name))

	var hp_bar: ProgressBar = hud.get_health_bar()
	assert_not_null(hp_bar, "GameHUD must expose HealthBar ProgressBar.")
	hud.set_health_status(50.0, 100.0, "")
	assert_approx(hp_bar.value, 50.0, 0.1)

	hud.set_ammo_status(8, 12, 24, false)
	assert_eq(hud.get_ammo_text(), "8 / 24", "AmmoLabel must show compact '8 / 24' format.")

	hud.set_alert_status(0)
	assert_true(hud.get_alert_status_text().contains("СКРЫТНО"))
	hud.set_alert_status(1)
	assert_true(hud.get_alert_status_text().contains("ПОДОЗРЕНИЕ"))
	hud.set_alert_status(2)
	assert_true(hud.get_alert_status_text().contains("ТРЕВОГА"))

	# Hide PC hotkeys (Android/mobile mode)
	hud.set_hide_pc_hotkeys(true)
	assert_true(hud.are_pc_hotkeys_hidden())
	var controls_hint: Label = hud.get_node_or_null("RootControl/ControlsHintLabel") as Label
	assert_not_null(controls_hint)
	assert_false(controls_hint.visible, "ControlsHintLabel must hide when PC hotkeys are hidden.")
	for btn: Button in [
		hud.get_fire_button(),
		hud.get_reload_button(),
		hud.get_melee_button(),
		hud.get_interact_button(),
		hud.get_ability_button(),
		hud.get_switch_button(),
		hud.get_pause_button(),
		hud.get_map_button(),
	]:
		assert_not_null(btn)
		assert_false(btn.text.contains("["), "Mobile button '%s' must strip PC hotkey brackets." % btn.text)

	hud.set_interaction_prompt("[E] Открыть дверь", true)
	assert_false(hud.get_interaction_prompt_text().contains("[E]"), "Interaction prompt must strip '[E]' on mobile.")


func test_tactical_map_overlay_toggle_exclusion_and_chapter1_data() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(3)

	var hud: GameHUD = chapter.get_hud()
	var map_btn: Button = hud.get_map_button()
	assert_not_null(map_btn, "GameHUD must expose MapButton.")
	assert_false(hud.is_tactical_map_visible(), "Tactical map must start closed.")

	# Verify MapButton is excluded from TouchLookArea
	hud.set_touch_hud_enabled(true)
	await wait_process_frames(2)
	var look_deltas: Array[Vector2] = []
	hud.look_delta_received.connect(func(d: Vector2) -> void: look_deltas.append(d))
	var center: Vector2 = map_btn.get_global_rect().get_center()
	var t: InputEventScreenTouch = InputEventScreenTouch.new()
	t.index = 11
	t.position = center
	t.pressed = true
	var dr: InputEventScreenDrag = InputEventScreenDrag.new()
	dr.index = 11
	dr.position = center + Vector2(28.0, 0.0)
	dr.relative = Vector2(28.0, 0.0)
	hud.get_touch_look_area().process_touch_event(t)
	hud.get_touch_look_area().process_touch_event(dr)
	assert_eq(look_deltas.size(), 0, "MapButton must be excluded from TouchLookArea.")

	# Open map -> receives live Chapter 1 coordinates for Victor, Dan, TargetCase, BonusSafe, ExtractionZone
	hud.toggle_tactical_map()
	assert_true(hud.is_tactical_map_visible())
	var overlay: TacticalMapOverlay = hud.get_tactical_map_overlay()
	assert_not_null(overlay, "GameHUD must expose TacticalMapOverlay.")
	var data: Dictionary = overlay.get_last_map_data()
	assert_true(data.has("victor_pos"), "Map data must include Victor position.")
	assert_true(data.has("dan_pos"), "Map data must include Dan position.")
	assert_true(data.has("target_pos"), "Map data must include TargetCase position.")
	assert_true(data.has("safe_pos"), "Map data must include BonusSafe position.")
	assert_true(data.has("extraction_pos"), "Map data must include ExtractionZone position.")
	var is_ch1: bool = data.get("is_chapter_1", false) as bool
	assert_true(is_ch1, "Chapter 1 map must enable blueprint warehouse layout.")

	# Esc closes open tactical map before triggering Pause
	var esc_event: InputEventAction = InputEventAction.new()
	esc_event.action = InputActions.RELEASE_MOUSE
	esc_event.pressed = true
	chapter._unhandled_input(esc_event)
	assert_false(hud.is_tactical_map_visible(), "Esc must close open tactical map first.")
	assert_false(get_tree().paused, "Esc closing tactical map must not immediately pause game.")

	hud.toggle_tactical_map()
	assert_true(hud.is_tactical_map_visible())
	# Pause closes open tactical map and disables MapButton
	hud.pause_requested.emit()
	assert_true(get_tree().paused)
	assert_false(hud.is_tactical_map_visible(), "Opening Pause must close tactical map.")
	assert_true(map_btn.disabled, "MapButton must be disabled while paused.")
	hud.resume_requested.emit()
	assert_false(get_tree().paused)
	assert_false(map_btn.disabled, "MapButton must re-enable after resuming.")

	# Low HP fill style must actually turn red (not muddy brown multiply)
	hud.set_health_status(10.0, 100.0, "")
	var fill_sb: StyleBoxFlat = hud.get_health_bar().get_theme_stylebox("fill") as StyleBoxFlat
	assert_not_null(fill_sb)
	assert_gt(fill_sb.bg_color.r, 0.8, "Low HP bar fill must be bright red, got %s." % str(fill_sb.bg_color))
	assert_lt(fill_sb.bg_color.g, 0.4, "Low HP bar fill green must be low, got %s." % str(fill_sb.bg_color))


func test_paper_map_texture_aspect_alignment_and_noir_palette() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(3)

	var hud: GameHUD = chapter.get_hud()
	hud.set_tactical_map_visible(true)
	await wait_process_frames(2)

	var overlay: TacticalMapOverlay = hud.get_tactical_map_overlay()
	assert_not_null(overlay)
	var paper_rect_node: TextureRect = overlay.get_paper_texture_rect()
	assert_not_null(paper_rect_node, "TacticalMapOverlay must contain MapPaperTexture TextureRect.")
	if paper_rect_node != null:
		assert_true(paper_rect_node.show_behind_parent, "MapPaperTexture must render behind dynamic markers.")
		assert_not_null(paper_rect_node.texture, "MapPaperTexture must have pier4_map_paper.jpeg loaded.")
		assert_eq(paper_rect_node.texture.resource_path, "res://assets/textures/ui/pier4_map_paper.jpeg")
		assert_eq(paper_rect_node.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		assert_true(paper_rect_node.visible, "Paper map texture must be visible for Chapter 1.")

	# 1:1 aspect ratio on paper sheet
	var paper_rect: Rect2 = overlay.get_paper_rect()
	assert_approx(paper_rect.size.x, paper_rect.size.y, 1.0, "Paper map must maintain 1:1 aspect ratio.")

	# Inner wall frame sits cleanly at ~0.09..0.91 UV inset inside paper_rect
	var inner_rect: Rect2 = overlay.get_inner_wall_rect()
	assert_gt(inner_rect.position.x, paper_rect.position.x)
	assert_gt(inner_rect.position.y, paper_rect.position.y)
	assert_lt(inner_rect.end.x, paper_rect.end.x)
	assert_lt(inner_rect.end.y, paper_rect.end.y)

	# World markers align to expected quadrants inside inner_wall_rect
	var center: Vector2 = inner_rect.get_center()
	var tgt_pt: Vector2 = overlay.world_to_map_point(chapter.get_target_case().global_position)
	var safe_pt: Vector2 = overlay.world_to_map_point(chapter.get_bonus_safe().global_position)
	var exit_pt: Vector2 = overlay.world_to_map_point(chapter.get_extraction_zone().global_position)
	assert_true(inner_rect.has_point(tgt_pt), "TargetCase marker must sit inside inner wall frame.")
	assert_true(inner_rect.has_point(safe_pt), "BonusSafe marker must sit inside inner wall frame.")
	assert_true(inner_rect.has_point(exit_pt), "ExtractionZone marker must sit inside inner wall frame.")
	assert_lt(tgt_pt.x, center.x, "TargetCase must map to upper-left office quadrant.")
	assert_lt(tgt_pt.y, center.y, "TargetCase must map to upper-left office quadrant.")
	assert_gt(safe_pt.x, center.x, "BonusSafe must map to upper-right vault quadrant.")
	assert_lt(safe_pt.y, center.y, "BonusSafe must map to upper-right vault quadrant.")
	assert_lt(exit_pt.x, center.x, "ExtractionZone must map to lower-left courtyard quadrant.")
	assert_gt(exit_pt.y, center.y, "ExtractionZone must map to lower-left courtyard quadrant.")

	# Muted noir ink palette (no bright neon cyan on light paper)
	for col: Color in [
		TacticalMapOverlay.VICTOR_COLOR,
		TacticalMapOverlay.DAN_COLOR,
		TacticalMapOverlay.TARGET_COLOR,
		TacticalMapOverlay.SAFE_COLOR,
	]:
		assert_lt(col.get_luminance(), 0.55, "Noir ink marker color %s must stay dark/muted for light paper." % str(col))

	var title_label: Label = hud.get_node_or_null("RootControl/MapOverlayPanel/Margin/VBox/Header/MapTitleLabel") as Label
	assert_not_null(title_label)
	var title_col: Color = title_label.get_theme_color("font_color")
	assert_gt(title_col.r, title_col.b, "MapTitleLabel must use warm parchment color, not sci-fi blue.")

	# Transparent outlined cream map labels directly on dark paper
	assert_true(TacticalMapOverlay.LABEL_TEXT_COLOR.is_equal_approx(Color("#e6dcc8")), "Map label text must be #e6dcc8.")
	assert_true(TacticalMapOverlay.LABEL_OUTLINE_COLOR.is_equal_approx(Color("#120e0a")), "Map label outline must be #120e0a.")
	assert_eq(TacticalMapOverlay.LABEL_OUTLINE_SIZE, 3, "Map label outline_size must be 3.")

