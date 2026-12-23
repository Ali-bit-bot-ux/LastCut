extends ChapterTestCase
## Phone performance: cheaper preset that can be undone, adaptive resolution, background loading.

const CHAPTER_PATH: String = "res://scenes/chapter_3_auction.tscn"

var _settings_path: String = ""


func before_each() -> void:
	super.before_each()
	_settings_path = "user://test_perf_%d.cfg" % OS.get_process_id()
	_settings().use_settings_path(_settings_path)
	_settings().reset_to_defaults()


func after_each() -> void:
	super.after_each()
	_settings().reset_to_defaults()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _snapshot(root: Node) -> Dictionary:
	var state: Dictionary = {}
	var nodes: Array[Node] = []
	find_all(root, func(n: Node) -> bool: return n is MeshInstance3D or n is Light3D, nodes)
	for node: Node in nodes:
		if node is MeshInstance3D:
			var mesh: MeshInstance3D = node as MeshInstance3D
			state[node.get_instance_id()] = [mesh.cast_shadow, mesh.visibility_range_end]
		else:
			state[node.get_instance_id()] = [(node as Light3D).shadow_enabled, (node as Light3D).light_energy]
	return state


func test_balanced_preset_removes_small_shadows_and_high_restores_everything() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	var before: Dictionary = _snapshot(chapter)
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	var after: Dictionary = _snapshot(chapter)
	var changed: int = 0
	for id: int in before:
		if before[id] != after[id]:
			changed += 1
	assert_gt(float(changed), 40.0)
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	assert_eq(_snapshot(chapter), before, "HIGH is exactly the authored look.")


## A restart loads the chapter while the old one is still there, so both share everything that is not a node.
func test_restarted_chapter_does_not_inherit_changes() -> void:
	# Sharp floors are the same for every location of a session, so they are a part of the starting point.
	var floors: Array[Resource] = []
	for path: String in GraphicsPreset.FLOOR_MATERIALS:
		floors.append(load(path))
	GraphicsPreset.sharpen_floor_materials()
	for number: int in [1, 2, 3, 4, 5]:
		var path: String = ChapterCatalog.get_scene_path(number)
		var scene: PackedScene = load(path) as PackedScene
		var fresh: Node = scene.instantiate()
		var authored: Dictionary = _collect_resources(fresh)
		fresh.free()
		var chapter: StoryChapter = await spawn_chapter(path) as StoryChapter
		_settings().set_graphics(GameSettings.Graphics.BALANCED)
		operative(chapter, &"victor").get_ability().trigger()
		var items: Array[Node] = []
		find_all(chapter, func(n: Node) -> bool: return n is ElectricPanelInteractable, items)
		for panel: Node in items:
			(panel as ElectricPanelInteractable).try_interact(operative(chapter, &"victor"))
		await wait_process_frames(12)
		var restarted: Node = scene.instantiate()
		var after: Dictionary = _collect_resources(restarted)
		for key: String in authored:
			assert_eq(after.get(key), authored[key], "Chapter %d, %s" % [number, key])
		restarted.free()
		chapter.queue_free()
		await settle()


func _collect_resources(root: Node) -> Dictionary:
	var found: Dictionary = {}
	var nodes: Array[Node] = []
	find_all(root, func(_n: Node) -> bool: return true, nodes)
	for node: Node in nodes:
		for property: Dictionary in node.get_property_list():
			if (property["type"] as int) != TYPE_OBJECT or ((property["usage"] as int) & PROPERTY_USAGE_STORAGE) == 0:
				continue
			var resource: Resource = node.get(property["name"] as StringName) as Resource
			if resource != null and (resource is Environment or resource is Material or resource is Shape3D):
				found["%s:%s" % [root.get_path_to(node), property["name"]]] = _describe(resource)
	return found


func _describe(resource: Resource) -> String:
	var parts: PackedStringArray = []
	for property: Dictionary in resource.get_property_list():
		if ((property["usage"] as int) & PROPERTY_USAGE_STORAGE) != 0 and (property["type"] as int) != TYPE_OBJECT:
			parts.append("%s=%s" % [property["name"], str(resource.get(property["name"] as StringName))])
	return ", ".join(parts)


func test_reinforcements_get_the_same_preset() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	var guard: GuardAI = chapter._spawn_guard("Extra", Vector3(-3.0, 0.05, 20.0), [Vector3(-3.0, 0.05, 20.0)] as Array[Vector3])
	await wait_physics_frames(2)
	var skins: Array[Node] = []
	find_all(guard, func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).skin != null, skins)
	assert_gt(float(skins.size()), 0.0)
	for node: Node in skins:
		assert_eq((node as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_resolution_follows_the_frame_rate() -> void:
	var adaptive: AdaptiveResolution = AdaptiveResolution.new()
	_fixture_root.add_child(adaptive)
	var start: float = adaptive.get_scale()
	# A phone that renders 25 ms at the starting scale and is limited by its GPU.
	var frame: Callable = func() -> float: return maxf(25.0 * pow(adaptive.get_scale() / start, 2.0), 16.6)
	for _i: int in range(12):
		adaptive.feed(frame.call() as float, 16.67)
	assert_lt(frame.call() as float, 16.67 * AdaptiveResolution.SLOW_SHARE + 0.01)
	var settled: float = adaptive.get_scale()
	var changes: int = 0
	for _i: int in range(25):
		var previous: float = adaptive.get_scale()
		adaptive.feed(frame.call() as float, 16.67)
		if not is_equal_approx(previous, adaptive.get_scale()):
			changes += 1
	assert_lt(float(changes), 3.0, "The picture must not pump between two sizes.")
	assert_true(settled >= AdaptiveResolution.MIN_SCALE)


func test_resolution_is_not_wasted_on_a_slow_processor() -> void:
	var adaptive: AdaptiveResolution = AdaptiveResolution.new()
	_fixture_root.add_child(adaptive)
	var start: float = adaptive.get_scale()
	for _i: int in range(14):
		adaptive.feed(28.0, 16.67)
	assert_approx(adaptive.get_scale(), start, 0.001, "Blurring did not help, so the picture stays sharp.")


func test_growing_load_is_not_mistaken_for_a_slow_processor() -> void:
	var adaptive: AdaptiveResolution = AdaptiveResolution.new()
	_fixture_root.add_child(adaptive)
	var start: float = adaptive.get_scale()
	var cost: Callable = func(ms: float) -> float: return maxf(ms * pow(adaptive.get_scale() / start, 2.0), 16.6)
	for load_ms: float in [25.0, 28.0, 36.0]:
		for _i: int in range(8):
			adaptive.feed(cost.call(load_ms) as float, 16.67)
	assert_lt(adaptive.get_scale(), start - 0.15, "Every heavier place needs a smaller picture.")


func test_fast_phone_gets_a_sharper_picture() -> void:
	var adaptive: AdaptiveResolution = AdaptiveResolution.new()
	_fixture_root.add_child(adaptive)
	for _i: int in range(40):
		adaptive.feed(16.6, 16.67)
	assert_approx(adaptive.get_scale(), AdaptiveResolution.MAX_SCALE, 0.001)
	adaptive.reset()
	assert_approx(adaptive.get_scale(), GraphicsPreset.RENDER_SCALE)


func test_loading_screen_loads_the_chapter_in_the_background() -> void:
	var screen: LoadingScreen = LoadingScreen.new()
	_fixture_root.add_child(screen)
	screen.build("Закрытый лот")
	assert_true(await screen.load_all(CHAPTER_PATH))
	assert_approx(screen.get_progress(), 1.0, 0.001)
	assert_eq(screen.get_scene().resource_path, CHAPTER_PATH)


func test_animations_are_ready_before_the_chapter_starts() -> void:
	CharacterAnimator.clear_cache()
	var screen: LoadingScreen = LoadingScreen.new()
	_fixture_root.add_child(screen)
	await screen.warm_up_characters()
	# Characters with the same skeleton share one set.
	var prepared: int = CharacterAnimator.get_prepared_count()
	assert_gt(float(prepared), 0.0)
	await spawn_chapter(CHAPTER_PATH)
	assert_eq(CharacterAnimator.get_prepared_count(), prepared, "The chapter must find everything prepared.")


func test_loading_screen_reports_a_missing_file() -> void:
	var screen: LoadingScreen = LoadingScreen.new()
	_fixture_root.add_child(screen)
	assert_false(await screen.load_all("res://scenes/no_such_chapter.tscn"))


func test_characters_out_of_sight_do_not_animate() -> void:
	var chapter: Chapter3Auction = await spawn_chapter(CHAPTER_PATH) as Chapter3Auction
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	var guard: GuardAI = chapter.get_guards()[0]
	var animator: CharacterAnimator = guard.get_character_animator()
	assert_true(animator.is_animating())
	animator.set_on_screen(false)
	assert_false(animator.is_animating())
	animator.play_state(CharacterAnimator.ANIM_DIE)
	assert_true(animator.is_animating(), "Nobody may be found standing after a takedown.")
	animator.play_state(CharacterAnimator.ANIM_IDLE)
	animator.set_on_screen(true)
	assert_true(animator.is_animating())
	animator.set_on_screen(false)
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	assert_true(animator.is_animating(), "Shadows are visible in HIGH, so everyone moves.")


func test_project_does_not_reserve_memory_for_unused_reflections() -> void:
	var count: int = ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count") as int
	assert_true(count <= 4, "Got %d; one probe is used, every slot costs up to 4 MB." % count)
