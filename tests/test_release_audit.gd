extends ChapterTestCase
## Release checks that every chapter has to pass: patrols, abuse of the controls, leaks.

const LOOP_FRAMES: int = 1500
const LOOP_SPEED: float = 6.0


func _spawn_number(number: int) -> StoryChapter:
	return await spawn_chapter(ChapterCatalog.get_scene_path(number))


## Every guard must visit every point of his route: a point he cannot reach is a place where he gets stuck.
func _check_patrols(number: int) -> void:
	var chapter: StoryChapter = await _spawn_number(number)
	var left: Dictionary = {}
	for guard: GuardAI in chapter.get_guards():
		var route: Array[Vector3] = []
		for path: NodePath in guard.patrol_waypoint_paths:
			var point: Vector3 = (guard.get_node(path) as Node3D).global_position
			if not route.has(point):
				route.append(point)
		assert_gt(float(route.size()), 1.0, "%s has no route." % guard.name)
		left[guard] = route
		guard.patrol_speed = LOOP_SPEED
		guard.patrol_wait_time = 0.02
	for _i: int in range(LOOP_FRAMES):
		await wait_physics_frames(1)
		var waiting: int = 0
		for guard: GuardAI in left:
			var route: Array[Vector3] = left[guard]
			for k: int in range(route.size() - 1, -1, -1):
				if Vector2(guard.global_position.x - route[k].x, guard.global_position.z - route[k].z).length() < 0.8 and absf(guard.global_position.y - route[k].y) < 1.0:
					route.remove_at(k)
			waiting += route.size()
		if waiting == 0:
			break
	for guard: GuardAI in left:
		assert_eq((left[guard] as Array[Vector3]).size(), 0, "Chapter %d, %s never reached %s, stands at %s." % [
			number, guard.name, str(left[guard]), str(guard.global_position.snapped(Vector3.ONE * 0.1)),
		])


func test_patrols_of_chapter_1() -> void:
	await _check_patrols(1)


func test_patrols_of_chapter_2() -> void:
	await _check_patrols(2)


func test_patrols_of_chapter_3() -> void:
	await _check_patrols(3)


func test_patrols_of_chapter_4() -> void:
	await _check_patrols(4)


func test_patrols_of_chapter_5() -> void:
	await _check_patrols(5)


## Switching, pausing, the map and abilities in quick succession must leave a playable state.
func test_controls_survive_abuse_in_every_chapter() -> void:
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		var chapter: StoryChapter = await _spawn_number(number)
		var hud: GameHUD = chapter.get_hud()
		for round_index: int in range(6):
			hud.switch_requested.emit()
			hud.pause_requested.emit()
			hud.ability_requested.emit()
			hud.resume_requested.emit()
			hud.crouch_requested.emit()
			hud.toggle_tactical_map()
			hud.jump_requested.emit()
			hud.fire_requested.emit()
			hud.toggle_tactical_map()
			hud.partner_order_requested.emit()
			hud.lean_requested.emit(1 if round_index % 2 == 0 else -1)
			hud.reload_requested.emit()
			hud.melee_requested.emit()
			await wait_physics_frames(3)
		for _i: int in range(90):
			if not chapter.get_switcher().is_transitioning():
				break
			await wait_physics_frames(1)
		var active: PlayerCharacter = chapter.get_switcher().get_active_character()
		assert_false(get_tree().paused, "Chapter %d." % number)
		assert_true(active.is_active(), "Chapter %d has no hero under control." % number)
		assert_true(chapter.get_switcher().get_camera().current)
		assert_false(hud.is_tactical_map_visible())
		assert_false(hud.get_switch_button().disabled)
		chapter.queue_free()
		await wait_process_frames(3)


## Pause during a cutscene, then skip: nothing may stay frozen.
func test_every_intro_can_be_skipped_at_once() -> void:
	for number: int in range(2, ChapterCatalog.CHAPTER_COUNT + 1):
		var chapter: StoryChapter = (load(ChapterCatalog.get_scene_path(number)) as PackedScene).instantiate() as StoryChapter
		chapter.auto_change_scene = false
		chapter.skip_planning_in_headless = false
		chapter.skip_cutscenes_in_headless = false
		_fixture_root.add_child(chapter)
		await wait_process_frames(1)
		chapter.get_planning_overlay().get_start_button().pressed.emit()
		assert_true(chapter.is_cutscene_playing(), "Chapter %d has an intro." % number)
		chapter.get_hud().pause_requested.emit()
		chapter.get_hud().resume_requested.emit()
		chapter.get_cutscene_manager().skip()
		assert_false(get_tree().paused)
		assert_true(chapter.get_switcher().get_active_character().is_active())
		assert_true(chapter.get_hud().visible)
		for guard: GuardAI in chapter.get_guards():
			assert_true(guard.perception_enabled, "Chapter %d, %s is blind." % [number, guard.name])
		chapter.queue_free()
		await wait_process_frames(3)


func test_chapters_do_not_leak_nodes() -> void:
	# The first load fills caches (models, animations, meshes) that are kept on purpose.
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		await _load_and_drop(number)
	var nodes_before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var objects_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		await _load_and_drop(number)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nodes_before, "Nodes must not pile up.")
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), orphans_before)
	assert_lt(float(int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects_before), 60.0, "Objects pile up between loads.")


func _load_and_drop(number: int) -> void:
	var chapter: StoryChapter = (load(ChapterCatalog.get_scene_path(number)) as PackedScene).instantiate() as StoryChapter
	chapter.auto_change_scene = false
	_fixture_root.add_child(chapter)
	await wait_physics_frames(8)
	chapter.get_switcher().get_active_character().try_fire_weapon()
	await wait_physics_frames(20)
	chapter.queue_free()
	await wait_process_frames(6)
