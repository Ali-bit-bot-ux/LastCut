extends TestCase

const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"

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


func _wait_for_navigation(chapter: Chapter1Pier4, max_frames: int = 50) -> void:
	for _i: int in range(max_frames):
		await wait_process_frames(1)
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
			var iter_before: int = NavigationServer3D.map_get_iteration_id(nav_map)
			await wait_physics_frames(4)
			var test_pt: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, Vector3(3.5, 0.0, 6.8))
			if NavigationServer3D.map_get_iteration_id(nav_map) > iter_before or test_pt.length_squared() > 0.01:
				return
	assert_true(chapter.is_navigation_ready(), "Chapter 1 NavMesh must finish baking.")
	var final_map: RID = chapter.get_navigation_region().get_navigation_map()
	assert_gt(float(NavigationServer3D.map_get_iteration_id(final_map)), 0.0, "NavMesh map must sync (iteration > 0).")


func test_planning_overlay_opens_in_chapter1_and_applies_default_plan() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	chapter.skip_planning_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)

	var overlay: HeistPlanningOverlay = chapter.get_planning_overlay()
	assert_not_null(overlay, "Chapter 1 must instantiate HeistPlanningOverlay.")
	assert_true(chapter.is_planning_active())
	assert_true(get_tree().paused, "Game tree must pause during planning phase.")
	assert_true(overlay.visible)

	var paper: TextureRect = overlay.get_paper_texture_rect()
	assert_not_null(paper, "PlanningMapCanvas must reuse MapPaperTexture.")
	if paper != null:
		assert_not_null(paper.texture)
		assert_eq(paper.texture.resource_path, "res://assets/textures/ui/pier4_map_paper.jpeg")
		assert_true(paper.show_behind_parent)

	var radio: RadioDialogueManager = chapter.get_radio_manager()
	assert_false(radio.has_triggered(&"mission_start"), "Mission start dialogue must wait until heist starts.")

	# Game hotkeys (Esc, M, Tab, G) must be ignored while planning overlay is open
	for act: StringName in [InputActions.RELEASE_MOUSE, InputActions.TOGGLE_MAP, InputActions.SWITCH_CHARACTER, InputActions.PARTNER_ORDER]:
		var ev: InputEventAction = InputEventAction.new()
		ev.action = act
		ev.pressed = true
		chapter._unhandled_input(ev)
	assert_false(chapter.get_hud().is_pause_menu_visible(), "Esc during planning must not open PauseMenu.")
	assert_false(chapter.get_hud().is_tactical_map_visible(), "M during planning must not open TacticalMapOverlay.")
	assert_true(chapter.is_planning_active(), "Planning overlay must stay active on blocked hotkeys.")

	# Confirm default plan (Victor start, FOLLOW, SILENT)
	overlay.get_start_button().pressed.emit()
	await wait_process_frames(2)

	assert_false(chapter.is_planning_active())
	assert_false(get_tree().paused, "Game tree must unpause when heist starts.")
	assert_false(overlay.visible)
	assert_eq(chapter.get_switcher().get_active_character().get_character_id(), &"victor")

	var victor: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_approx(victor.get_combat().gunshot_noise_radius, 4.5, 0.01, "SILENT approach must give Victor quiet shots (4.5m).")
	assert_eq(victor.get_combat().get_reserve_ammo(), 17, "SILENT approach must reduce reserve ammo by 30% (17).")
	assert_true(radio.has_triggered(&"mission_start"), "Mission start radio must play after confirming plan.")


func test_planning_overlay_auto_bluff_only_when_partner_is_dan_and_loud_approach() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	chapter.skip_planning_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)

	var overlay: HeistPlanningOverlay = chapter.get_planning_overlay()
	var auto_bluff_btn: Button = overlay.get_auto_bluff_button()
	assert_not_null(auto_bluff_btn)
	assert_false(auto_bluff_btn.disabled, "AUTO_BLUFF must be enabled when Victor starts (Dan is partner).")

	overlay.select_instruction(HeistPlanData.PartnerInstruction.AUTO_BLUFF)
	assert_eq(overlay.build_plan().partner_instruction, HeistPlanData.PartnerInstruction.AUTO_BLUFF)

	# Switch starter to Dan -> partner becomes Victor -> AUTO_BLUFF disabled & reset
	overlay.select_starting_character(&"dan")
	assert_true(auto_bluff_btn.disabled, "AUTO_BLUFF must disable when Dan starts (Victor is partner).")
	assert_eq(overlay.build_plan().partner_instruction, HeistPlanData.PartnerInstruction.FOLLOW)

	# Pick MOVE_TO_POINT + stairs_2f + LOUD
	overlay.select_instruction(HeistPlanData.PartnerInstruction.MOVE_TO_POINT)
	overlay.select_point(&"stairs_2f")
	overlay.select_approach(HeistPlanData.Approach.LOUD)
	overlay.get_start_button().pressed.emit()
	await wait_process_frames(2)

	var dan: PlayerCharacter = chapter.get_switcher().get_active_character()
	assert_eq(dan.get_character_id(), &"dan")
	assert_approx(dan.get_health().get_max_health(), 145.0, 0.1, "LOUD approach must grant Dan +25 HP (145).")
	assert_eq(dan.get_combat().get_reserve_ammo(), 31, "LOUD approach must boost reserve ammo by 30% (31).")

	var victor: PlayerCharacter = chapter.get_node_or_null("Operatives/OperativeOne") as PlayerCharacter
	assert_not_null(victor)
	assert_approx(victor.get_combat().gunshot_noise_radius, 18.0, 0.01)
	assert_eq(victor.get_combat().get_reserve_ammo(), 31)
	assert_eq(victor.get_partner_ai().get_order(), PartnerAI.Order.MOVE_TO_POINT)
	assert_lt(victor.get_partner_ai().get_tactical_target().distance_to(Vector3(-14.5, 0.0, 2.2)), 0.1)


func test_chapter1_tactical_points_are_navmesh_walkable_and_auto_bluff_radio_fires() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	chapter.skip_planning_in_headless = false
	_fixture_root.add_child(chapter)
	await wait_process_frames(2)

	var overlay: HeistPlanningOverlay = chapter.get_planning_overlay()
	overlay.select_starting_character(&"victor")
	overlay.select_instruction(HeistPlanData.PartnerInstruction.AUTO_BLUFF)
	overlay.select_point(&"patrol_bluff")
	overlay.get_start_button().pressed.emit()
	await _wait_for_navigation(chapter)

	var nav_map: RID = chapter.get_navigation_region().get_navigation_map()
	var points: Array[Dictionary] = chapter.get_tactical_points()
	assert_eq(points.size(), 4, "Chapter 1 must define 4 tactical planning points.")
	for pt_info: Dictionary in points:
		var pos_var: Variant = pt_info.get("position", Vector3.ZERO)
		var pos: Vector3 = pos_var as Vector3 if pos_var is Vector3 else Vector3.ZERO
		var closest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, pos)
		var horiz_gap: float = Vector2(closest.x - pos.x, closest.z - pos.z).length()
		var vert_gap: float = absf(closest.y - pos.y)
		assert_lt(horiz_gap, 0.55, "Tactical point '%s' must sit on NavMesh horizontally (pos=%s closest=%s)." % [str(pt_info.get("label", "")), str(pos), str(closest)])
		assert_lt(vert_gap, 0.75, "Tactical point '%s' must sit on NavMesh vertically (pos=%s closest=%s)." % [str(pt_info.get("label", "")), str(pos), str(closest)])

	# Verify REAL AUTO_BLUFF flow (no synthetic signal emit) avoids duplicate generic bluff line
	var radio: RadioDialogueManager = chapter.get_radio_manager()
	var dan: PlayerCharacter = chapter.get_node_or_null("Operatives/OperativeTwo") as PlayerCharacter
	var guard: GuardAI = chapter.get_guards()[1]
	guard.patrol_speed = 0.0
	var heard_lines: Array[String] = []
	radio.line_started.connect(func(_id: StringName, _name: String, text: String, _col: Color) -> void:
		heard_lines.append(text)
	)
	radio.clear()

	# Place Dan directly at patrol_bluff near GuardHangarEast so real PartnerAI triggers BluffAbility.trigger()
	dan.global_position = Vector3(5.8, 0.0, 1.8)
	dan.get_partner_ai().assign_auto_bluff(Vector3(5.8, 0.0, 1.8), "Патруль (Блеф)")
	await wait_physics_frames(5)

	var found_auto_bluff: bool = false
	var found_generic_bluff: bool = false
	var found_arrival: bool = false
	var all_lines: Array[String] = []
	all_lines.append(radio.get_current_text())
	for s: String in heard_lines:
		all_lines.append(s)
	while radio.get_queue_size() > 0:
		radio.skip_current()
		all_lines.append(radio.get_current_text())

	for txt: String in all_lines:
		if txt.contains("Я его занял, давай, двигай!"):
			found_auto_bluff = true
		if txt.contains("Заговорил охранника"):
			found_generic_bluff = true
		if txt.contains("Я на месте, жду сигнала"):
			found_arrival = true

	assert_true(guard.get_state() == GuardAI.State.DISTRACTED, "Real PartnerAI AUTO_BLUFF must distract guard.")
	assert_true(found_auto_bluff, "Auto-bluff trigger must enqueue 'Я его занял, давай, двигай!' on radio.")
	assert_false(found_generic_bluff, "Auto-bluff must NOT duplicate generic 'Заговорил охранника' line.")
	assert_false(found_arrival, "Immediate AUTO_BLUFF must NOT spam arrival line in the same frame.")

	# Verify MOVE_TO_POINT emits arrival radio line
	dan.get_partner_ai().tactical_point_reached.emit(dan, "Дверь хранилища")
	var found_move_arrival: bool = radio.get_current_text().contains("Я на месте, жду сигнала")
	while radio.get_queue_size() > 0 and not found_move_arrival:
		radio.skip_current()
		found_move_arrival = radio.get_current_text().contains("Я на месте, жду сигнала")
	assert_true(found_move_arrival, "MOVE_TO_POINT arrival must enqueue 'Я на месте, жду сигнала'.")

