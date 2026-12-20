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


func _collect_csg_shapes(node: Node, out_list: Array[CSGShape3D]) -> void:
	if node is CSGBox3D or node is CSGPolygon3D:
		out_list.append(node as CSGShape3D)
	for child: Node in node.get_children():
		_collect_csg_shapes(child, out_list)


func _collect_warm_lights(node: Node, out_list: Array[Light3D]) -> void:
	if node is SpotLight3D or node is OmniLight3D:
		out_list.append(node as Light3D)
	for child: Node in node.get_children():
		_collect_warm_lights(child, out_list)


func _wait_for_switch(switcher: CharacterSwitcher, max_wait: float = 2.0) -> void:
	var start_ms: int = Time.get_ticks_msec()
	var max_ms: int = int(max_wait * 1000.0)
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < max_ms:
		await wait_process_frames(1)
	assert_false(switcher.is_transitioning())


func _wait_for_navigation(chapter: Chapter1Pier4, max_frames: int = 30) -> void:
	for _i: int in range(max_frames):
		await wait_process_frames(1)
		await wait_physics_frames(1)
		if chapter.is_navigation_ready():
			await wait_physics_frames(4)
			return
	assert_true(chapter.is_navigation_ready(), "Chapter 1 NavMesh must finish baking within %d frames." % max_frames)


func test_chapter1_structure_pbr_materials_atmosphere_and_two_floor_navmesh() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	assert_not_null(scene, "chapter_1_pier4.tscn must exist.")
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	assert_not_null(chapter, "chapter_1_pier4.tscn root must be Chapter1Pier4.")
	_fixture_root.add_child(chapter)
	await _wait_for_navigation(chapter)

	# 1. Every CSG block inside CSGArena MUST use one of the 5 existing PBR materials
	var csg_arena: Node = chapter.get_node_or_null("CSGArena")
	assert_not_null(csg_arena, "Chapter 1 must have CSGArena.")
	var shapes: Array[CSGShape3D] = []
	_collect_csg_shapes(csg_arena, shapes)
	assert_gt(float(shapes.size()), 12.0, "Chapter 1 warehouse must contain rich CSG geometry.")
	for sh: CSGShape3D in shapes:
		var mat: Material = null
		if sh is CSGBox3D:
			mat = (sh as CSGBox3D).material
		elif sh is CSGPolygon3D:
			mat = (sh as CSGPolygon3D).material
		assert_not_null(mat, "CSG block '%s' must have an assigned PBR material immediately." % sh.name)
		if mat != null:
			assert_true(
				mat.resource_path.begins_with("res://resources/materials/"),
				"CSG block '%s' must use a material from res://resources/materials/, got '%s'." % [sh.name, mat.resource_path]
			)

	# 2. Tactical roster, props, and floor elevations
	assert_eq(chapter.get_guards().size(), 3, "Chapter 1 must have 3 guards (2 hangar + 1 upper office).")
	assert_not_null(chapter.get_electric_panel())
	assert_not_null(chapter.get_jammed_door())
	assert_not_null(chapter.get_bonus_safe())
	assert_not_null(chapter.get_target_case())
	assert_not_null(chapter.get_extraction_zone())
	assert_gt(chapter.get_target_case().global_position.y, 3.0, "TargetCase must sit on 2nd floor.")
	assert_lt(chapter.get_extraction_zone().global_position.y, 1.0, "ExtractionZone must sit in courtyard.")

	# 3. Mobile-friendly noir atmosphere
	var world_env: WorldEnvironment = chapter.get_world_environment()
	assert_not_null(world_env)
	var env: Environment = world_env.environment
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES, "Chapter 1 must use ACES tonemap.")
	assert_true(env.fog_enabled, "Chapter 1 must enable subtle night fog.")
	assert_true(env.ambient_light_energy <= 0.35, "Night ambient light must be <= 0.35.")

	var warm_lights: Array[Light3D] = []
	_collect_warm_lights(chapter, warm_lights)
	assert_true(warm_lights.size() >= 4, "Chapter 1 must have at least 4 warm Spot/Omni lights.")

	var rain: GPUParticles3D = chapter.get_node_or_null("NightRain") as GPUParticles3D
	assert_not_null(rain, "Chapter 1 must contain NightRain GPUParticles3D.")
	if rain != null:
		assert_true(rain.emitting, "NightRain must be emitting.")
		assert_true(rain.amount >= 300, "NightRain must be denser (amount >= 300), got %d." % rain.amount)
		var rain_mat: ParticleProcessMaterial = rain.process_material as ParticleProcessMaterial
		assert_not_null(rain_mat, "NightRain must use ParticleProcessMaterial.")
		if rain_mat != null:
			assert_true(
				absf(rain_mat.direction.x) > 0.05 or absf(rain_mat.direction.z) > 0.05,
				"NightRain direction must be slanted by wind, got %s." % str(rain_mat.direction)
			)
			assert_true(rain_mat.particle_flag_align_y, "NightRain particles must align to velocity (align_y).")

	# Grounded noir light fixtures under scene lamps
	var fixtures: Node3D = chapter.get_node_or_null("LightFixtures") as Node3D
	assert_not_null(fixtures, "Chapter 1 must contain LightFixtures node.")
	if fixtures != null:
		assert_true(fixtures.get_child_count() >= 5, "LightFixtures must contain at least 5 grounded fixtures.")
		for fixture_name: String in ["CourtyardPost", "EntranceFixture", "HangarPendant", "OfficeFixture", "SafeRoomFixture", "SecurityBeaconFixture"]:
			var fx: Node3D = fixtures.get_node_or_null(fixture_name) as Node3D
			assert_not_null(fx, "LightFixtures must contain '%s'." % fixture_name)
			if fx != null:
				var found_bulb: bool = false
				var found_metal: bool = false
				for child: Node in fx.get_children():
					if child is MeshInstance3D:
						var mi: MeshInstance3D = child as MeshInstance3D
						if mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).emission_enabled:
							found_bulb = true
						elif mi.material_override != null and mi.material_override.resource_path.ends_with("mat_metal.tres"):
							found_metal = true
				assert_true(found_metal, "Fixture '%s' must include metal structural mesh." % fixture_name)
				assert_true(found_bulb, "Fixture '%s' must include emissive bulb mesh." % fixture_name)

	# 4. 2-floor NavMesh connectivity across staircase from Floor 1 to Floor 2
	var nav_region: NavigationRegion3D = chapter.get_navigation_region()
	assert_not_null(nav_region)
	assert_not_null(nav_region.navigation_mesh)
	if nav_region.navigation_mesh != null:
		assert_gt(float(nav_region.navigation_mesh.get_polygon_count()), 0.0, "Chapter 1 NavigationMesh must contain baked polygons.")
	var nav_map: RID = nav_region.get_navigation_map()
	var path: PackedVector3Array = NavigationServer3D.map_get_path(
		nav_map, Vector3(-14.5, 0.0, 1.0), Vector3(-11.0, 3.6, -12.0), true
	)
	assert_gt(float(path.size()), 1.0, "NavMesh must return a path from Floor 1 to Floor 2.")
	if not path.is_empty():
		var end_pt: Vector3 = path[path.size() - 1]
		assert_true(end_pt.y >= 3.0, "NavMesh path must climb to 2nd floor (y >= 3.0), got %s." % str(end_pt))
		assert_true(end_pt.z <= -10.5, "NavMesh path must reach upper office (z <= -10.5), got %s." % str(end_pt))

	# 5. GuardHangarEast waypoint EastB must be cleanly reachable on NavMesh (not inside PillarSE)
	var east_a: Marker3D = chapter.get_node_or_null("PatrolWaypoints/EastA") as Marker3D
	var east_b: Marker3D = chapter.get_node_or_null("PatrolWaypoints/EastB") as Marker3D
	assert_not_null(east_a)
	assert_not_null(east_b)
	if east_a != null and east_b != null:
		var patrol_path: PackedVector3Array = NavigationServer3D.map_get_path(
			nav_map, east_a.global_position, east_b.global_position, true
		)
		assert_gt(float(patrol_path.size()), 1.0, "GuardHangarEast patrol path must exist.")
		if not patrol_path.is_empty():
			var patrol_end: Vector3 = patrol_path[patrol_path.size() - 1]
			var horiz_gap: float = Vector2(patrol_end.x - east_b.global_position.x, patrol_end.z - east_b.global_position.z).length()
			assert_lt(horiz_gap, 0.5, "EastB waypoint must be walkable (got gap %.2fm)." % horiz_gap)

	# 6. SecurityCamera must face north (-Z) into the hangar, not into FacadeCenter
	var sec_cam: SecurityCameraProp = chapter.get_security_camera()
	assert_not_null(sec_cam)
	if sec_cam != null:
		var cam_forward: Vector3 = -sec_cam.global_transform.basis.z
		assert_lt(cam_forward.z, -0.5, "SecurityCamera must face north (-Z) into hangar, got %s." % str(cam_forward))


func test_chapter1_radio_story_triggers_and_full_heist() -> void:
	var scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(4)

	var radio: RadioDialogueManager = chapter.get_radio_manager()
	var hud: GameHUD = chapter.get_hud()
	var switcher: CharacterSwitcher = chapter.get_switcher()
	assert_not_null(radio, "Chapter 1 must contain RadioDialogueManager.")

	# 1. Mission Start radio exchange fires automatically
	assert_true(radio.has_triggered(&"mission_start"), "Mission start dialogue must trigger automatically.")
	assert_true(hud.is_radio_visible(), "HUD must show radio subtitle at mission start.")

	# Disable guard combat during automated story flow test
	for g: GuardAI in chapter.get_guards():
		g.combat_enabled = false

	# 2. Switch to Dan and trigger first successful Bluff
	var victor: PlayerCharacter = switcher.get_active_character()
	switcher.switch_to_next()
	await _wait_for_switch(switcher)
	var dan: PlayerCharacter = switcher.get_active_character()
	var guard_0: GuardAI = chapter.get_guards()[0]
	dan.global_position = guard_0.global_position + Vector3(2.5, 0.0, 0.0)
	await wait_physics_frames(2)
	dan.trigger_ability()
	assert_eq(guard_0.get_state(), GuardAI.State.DISTRACTED)
	assert_true(radio.has_triggered(&"first_bluff"), "First Bluff must trigger radio reaction.")

	# 3. Secure TargetCase on 2nd floor -> story twist dialogue + unlock extraction
	chapter.get_target_case().try_interact(dan)
	assert_true(radio.has_triggered(&"target_case_twist"), "TargetCase must trigger twist dialogue.")
	assert_true(chapter.get_extraction_zone().is_unlocked())

	# 3b. ElectricPanel turns off SecurityBeaconFixture bulb emission too
	var sec_bulb: MeshInstance3D = chapter.get_node_or_null("LightFixtures/SecurityBeaconFixture/Bulb") as MeshInstance3D
	assert_not_null(sec_bulb)
	assert_true((sec_bulb.material_override as StandardMaterial3D).emission_enabled)
	chapter.get_electric_panel().try_interact(victor)
	assert_false((sec_bulb.material_override as StandardMaterial3D).emission_enabled, "Cutting ElectricPanel power must turn off SecurityBeaconFixture bulb emission.")

	# 4. Loot BonusSafe -> Dan reaction dialogue
	chapter.get_bonus_safe().try_interact(dan)
	assert_true(radio.has_triggered(&"bonus_safe"), "BonusSafe loot must trigger radio reaction.")

	# 5. Down Victor while Dan stands -> urgent ally_downed radio call
	victor.take_damage(100.0)
	assert_true(victor.is_downed())
	assert_true(radio.has_triggered(&"ally_downed"), "Downing an operative must trigger urgent radio call.")

	# 6. Revive & extract cleanly
	victor.revive()
	var completions: Array[bool] = []
	chapter.mission_completed.connect(func(_s: bool, _p: int, _b: bool, _bv: int) -> void: completions.append(true))
	dan.global_position = chapter.get_extraction_zone().global_position
	await wait_physics_frames(4)
	assert_eq(completions.size(), 1, "Entering unlocked ExtractionZone must complete Chapter 1.")
	assert_true(hud.is_mission_end_visible())
	assert_true(hud.is_mission_victory())

