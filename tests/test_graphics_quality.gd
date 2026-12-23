extends ChapterTestCase
## Look of the game: smooth geometry, first person arms, weather, and what each graphics preset switches.

const CHAPTER_PATH: String = "res://scenes/chapter_3_auction.tscn"
const PROPS_DIR: String = "res://scenes/props/"
## Scenery is one mesh around the whole location.
const BACKDROPS: Array[String] = ["motel_backdrop.tscn", "port_backdrop.tscn", "city_skyline.tscn", "hangar_roof.tscn"]
const MAX_PROP_TRIANGLES: int = 12000

var _settings_path: String = ""


func before_each() -> void:
	super.before_each()
	_settings_path = "user://test_graphics_%d.cfg" % OS.get_process_id()
	_settings().use_settings_path(_settings_path)
	_settings().reset_to_defaults()


func after_each() -> void:
	super.after_each()
	_settings().reset_to_defaults()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _count_triangles(root: Node) -> int:
	var found: Array[Node] = []
	find_all(root, func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).mesh != null, found)
	var total: int = 0
	for node: Node in found:
		total += int(float((node as MeshInstance3D).mesh.get_faces().size()) / 3.0)
	return total


## Every triangle is seen from the side its normals point to (front faces are clockwise).
func _assert_faces_outward(mesh: ArrayMesh, label: String) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var wrong: int = 0
	var center: Vector3 = mesh.get_aabb().get_center()
	for i: int in range(0, points.size(), 3):
		var face: Vector3 = (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
		var normal: Vector3 = normals[i] + normals[i + 1] + normals[i + 2]
		if face.dot(normal) < 0.0 or normal.dot(points[i] - center) < -0.001:
			wrong += 1
	assert_eq(wrong, 0, "%s: %d triangles are inside out." % [label, wrong])


func test_rounded_shapes_keep_their_size_and_face_outward() -> void:
	var size: Vector3 = Vector3(1.2, 0.4, 0.8)
	var box: MeshKit = MeshKit.new()
	box.add_bevel_box(Vector3(2.0, 1.0, 0.0), size, 0.05)
	var box_mesh: ArrayMesh = box.commit()
	assert_true(box_mesh.get_aabb().size.is_equal_approx(size), "Bevels must not change the size: %s." % str(box_mesh.get_aabb().size))
	assert_true(box_mesh.get_aabb().get_center().is_equal_approx(Vector3(2.0, 1.0, 0.0)))
	_assert_faces_outward(box_mesh, "Bevel box")
	var ball: MeshKit = MeshKit.new()
	ball.add_ellipsoid(Vector3.ZERO, Vector3(0.5, 0.2, 0.3))
	_assert_faces_outward(ball.commit(), "Ellipsoid")
	var tube: MeshKit = MeshKit.new()
	tube.add_frustum(Vector3.ZERO, Vector3(0.0, 2.0, 0.0), 0.5, 0.2, 12, true)
	_assert_faces_outward(tube.commit(), "Frustum")
	var sections: Array[PackedVector3Array] = []
	for z: float in [0.0, 1.0, 2.0]:
		sections.append(PackedVector3Array([Vector3(-1.0, -1.0, z), Vector3(1.0, -1.0, z), Vector3(1.0, 1.0, z), Vector3(-1.0, 1.0, z)]))
	var loft: MeshKit = MeshKit.new()
	loft.add_loft(sections, true)
	_assert_faces_outward(loft.commit(), "Loft")


func test_grooves_of_a_long_column_are_not_inside_out() -> void:
	var column: NoirColumn = (load(PROPS_DIR + "noir_column.tscn") as PackedScene).instantiate() as NoirColumn
	_fixture_root.add_child(column)
	var arrays: Array = (column.get_node("StoneMesh") as MeshInstance3D).mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var inward: int = 0
	for i: int in range(points.size()):
		# Only the shaft: the plinth and the capital have flat tops.
		if points[i].y > 0.45 and points[i].y < column.height - 0.55 and normals[i].dot(Vector3(points[i].x, 0.0, points[i].z)) <= 0.0:
			inward += 1
	assert_eq(inward, 0)


func test_bevel_larger_than_the_box_is_clamped() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_bevel_box(Vector3.ZERO, Vector3(0.1, 1.0, 1.0), 0.4)
	assert_true(kit.commit().get_aabb().size.is_equal_approx(Vector3(0.1, 1.0, 1.0)))


func test_round_props_share_normals_and_few_sided_ones_stay_faceted() -> void:
	var counts: Array[int] = []
	for sides: int in [MeshKit.ROUND_SIDES - 1, 12]:
		var kit: MeshKit = MeshKit.new()
		kit.add_frustum(Vector3.ZERO, Vector3.UP, 0.5, 0.5, sides, false)
		var normals: PackedVector3Array = kit.commit().surface_get_arrays(0)[Mesh.ARRAY_NORMAL] as PackedVector3Array
		counts.append(0 if normals[0].is_equal_approx(normals[1]) and normals[1].is_equal_approx(normals[2]) else 1)
	assert_eq(counts, [0, 1] as Array[int], "Four sides are flat, twelve are round.")


func test_every_prop_is_affordable_for_a_phone() -> void:
	for file: String in DirAccess.get_files_at(PROPS_DIR):
		if not file.ends_with(".tscn") or BACKDROPS.has(file):
			continue
		var prop: Node = (load(PROPS_DIR + file) as PackedScene).instantiate()
		_fixture_root.add_child(prop)
		var triangles: int = _count_triangles(prop)
		assert_true(triangles < MAX_PROP_TRIANGLES, "%s has %d triangles." % [file, triangles])
		prop.queue_free()
		await wait_process_frames(1)


func test_first_person_weapon_is_held_by_the_arms_of_its_owner() -> void:
	var meshes: Array[Mesh] = []
	for hero: StringName in [&"victor", &"dan"]:
		var weapon: WeaponViewModel = WeaponViewModel.new()
		_fixture_root.add_child(weapon)
		weapon.configure_for_operative(hero)
		var slot: Node3D = weapon.get_model_slot()
		for part: String in ["FrameMesh", "SlideMesh", "GripMesh", "FrontSightMesh", "ArmsMesh"]:
			assert_not_null(slot.get_node_or_null(part), "%s: %s is missing." % [hero, part])
		var arms: MeshInstance3D = slot.get_node("ArmsMesh") as MeshInstance3D
		meshes.append(arms.mesh)
		assert_eq(arms.mesh.get_surface_count(), 2, "Sleeves and hands.")
		assert_true(arms.get_aabb().has_point(Vector3(0.0, -0.06, 0.03)), "The grip must be inside of the hands.")
		for surface: int in range(arms.mesh.get_surface_count()):
			var skin: StandardMaterial3D = arms.get_surface_override_material(surface) as StandardMaterial3D
			assert_true(skin != null and skin.albedo_texture != null, "%s: arms need the texture of the hero." % hero)
		assert_lt(float(_count_triangles(slot)), 16000.0)
	assert_ne(meshes[0], meshes[1])


func test_muzzle_flash_is_at_the_end_of_the_barrel() -> void:
	for has_suppressor: bool in [true, false]:
		var pistol: Node3D = CharacterModelSetup.build_hand_pistol(has_suppressor)
		_fixture_root.add_child(pistol)
		var front: float = 0.0
		for part: Node in pistol.get_children():
			var mesh: MeshInstance3D = part as MeshInstance3D
			front = minf(front, (mesh.transform * mesh.get_aabb()).position.z)
		assert_approx(PistolModel.get_muzzle_position(has_suppressor).z, front, 0.01)


func test_every_chapter_has_weather_that_follows_the_preset() -> void:
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		_settings().set_graphics(GameSettings.Graphics.HIGH)
		var chapter: StoryChapter = await spawn_chapter(ChapterCatalog.get_scene_path(number)) as StoryChapter
		var weather: Atmosphere = chapter.get_node_or_null("Atmosphere") as Atmosphere
		assert_not_null(weather, "Chapter %d has no Atmosphere." % number)
		if weather == null:
			continue
		assert_gt(float(weather.wet_surfaces.size()), 0.0)
		assert_eq(weather.rains.size(), weather.rain_floors.size(), "Chapter %d: every rain needs its floor." % number)
		assert_eq(count(weather, func(n: Node) -> bool: return n is GPUParticles3D), weather.rains.size(), "Chapter %d: rings under every rain." % number)
		assert_true(weather.get_contact_shade().visible)
		for path: NodePath in weather.wet_surfaces:
			var ground: GeometryInstance3D = weather.get_node_or_null(path) as GeometryInstance3D
			assert_true(ground != null and ground.material_overlay != null, "Chapter %d: %s is dry." % [number, path])
		_settings().set_graphics(GameSettings.Graphics.BALANCED)
		assert_false(weather.get_contact_shade().visible, "Reading the depth buffer is too expensive for a phone.")
		for path: NodePath in weather.wet_surfaces:
			assert_eq((weather.get_node(path) as GeometryInstance3D).material_overlay, null)
		chapter.queue_free()
		await settle()


func test_phone_preset_drops_the_costly_haze_and_high_brings_it_back() -> void:
	var chapter: StoryChapter = await spawn_chapter(CHAPTER_PATH) as StoryChapter
	var environment: Environment = chapter.get_world_environment().environment
	var look: Callable = func() -> Array: return [environment.glow_enabled, environment.fog_aerial_perspective, environment.ambient_light_source]
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	var authored: Array = look.call() as Array
	assert_gt(authored[1] as float, 0.0)
	_settings().set_graphics(GameSettings.Graphics.BALANCED)
	assert_eq(look.call(), [false, 0.0, Environment.AMBIENT_SOURCE_COLOR])
	_settings().set_graphics(GameSettings.Graphics.HIGH)
	assert_eq(look.call(), authored)


func test_film_layer_is_under_the_interface_and_never_takes_a_touch() -> void:
	var weather: Atmosphere = Atmosphere.new()
	_fixture_root.add_child(weather)
	var layer: CanvasLayer = weather.get_node("FilmLayer") as CanvasLayer
	assert_lt(float(layer.layer), 0.0)
	var film: ColorRect = layer.get_node("Film") as ColorRect
	assert_eq(film.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	weather.set_high_quality(false)
	assert_approx((film.material as ShaderMaterial).get_shader_parameter(&"grain") as float, 0.0, 0.0001, "No grain on phones.")


## The Mobile renderer scales unshaded colors: anything but black with alpha dims the whole picture.
func test_contact_shade_only_adds_black() -> void:
	var code: String = (load("res://resources/environment/contact_shade.gdshader") as Shader).code
	assert_true(code.contains("ALBEDO = vec3(0.0);"))
	assert_false(code.contains("blend_mul"))


## GLSL leaves smoothstep() with falling edges undefined: fine on a PC, garbage on some phones.
func test_shaders_have_no_reversed_smoothstep() -> void:
	var pattern: RegEx = RegEx.create_from_string("smoothstep\\((?:vec\\d\\()?(-?[\\d.]+)\\)?, (?:vec\\d\\()?(-?[\\d.]+)\\)?,")
	for dir: String in ["res://resources/environment/", "res://resources/effects/", "res://resources/props/"]:
		for file: String in DirAccess.get_files_at(dir):
			if not file.contains(".gdshader") or file.ends_with(".uid"):
				continue
			for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(dir + file)):
				assert_true(found.get_string(1).to_float() < found.get_string(2).to_float(), "%s: %s" % [file, found.get_string()])


## A sky that moves would rebuild its reflections every frame.
func test_night_sky_stands_still() -> void:
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		var chapter: Node = (load(ChapterCatalog.get_scene_path(number)) as PackedScene).instantiate()
		var environment: Environment = (chapter.get_node("WorldEnvironment") as WorldEnvironment).environment
		var look: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
		assert_not_null(look, "Chapter %d must use the night sky." % number)
		if look != null:
			assert_false(look.shader.code.contains("TIME"), "Chapter %d: the sky must not animate." % number)
			assert_not_null(look.get_shader_parameter(&"cloud_noise") as Texture2D)
		chapter.free()


func test_floor_textures_are_sharp_in_memory_and_untouched_on_disk() -> void:
	var chapter: StoryChapter = await spawn_chapter(ChapterCatalog.get_scene_path(1)) as StoryChapter
	assert_not_null(chapter)
	for path: String in GraphicsPreset.FLOOR_MATERIALS:
		assert_true(ResourceLoader.has_cached(path), "Chapter 1 uses %s." % path)
		assert_eq((load(path) as BaseMaterial3D).texture_filter, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC, path)
		assert_false(FileAccess.get_file_as_string(path).contains("texture_filter"), "%s belongs to the art pass." % path)


func test_puddles_mirror_the_scene_only_with_the_high_preset() -> void:
	for is_rained_on: bool in [false, true]:
		var puddle: Puddle = Puddle.new()
		puddle.is_rained_on = is_rained_on
		_fixture_root.add_child(puddle)
		var plain: ShaderMaterial = puddle.get_water_material()
		assert_approx(plain.get_shader_parameter(&"rain") as float, 1.0 if is_rained_on else 0.0, 0.001)
		GraphicsPreset.apply_to_node(puddle, true)
		assert_ne(puddle.get_water_material().shader, plain.shader)
		GraphicsPreset.apply_to_node(puddle, false)
		assert_eq(puddle.get_water_material(), plain)


func test_shots_leave_marks_that_go_away() -> void:
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(5.0, 0.0, 0.0)
	_fixture_root.add_child(holder)
	ShotEffects.spawn_tracer(holder, Vector3.ZERO, Vector3(0.0, 0.0, -6.0), ShotEffects.PLAYER_TINT)
	ShotEffects.spawn_tracer(holder, Vector3.ZERO, Vector3(0.0, 0.0, -0.05), ShotEffects.PLAYER_TINT)
	assert_eq(holder.get_child_count(), 1, "Point-blank shots have no tracer.")
	var hit: Dictionary = {"position": Vector3(1.0, 2.0, 3.0), "normal": Vector3.RIGHT}
	ShotEffects.spawn_impact(holder, hit)
	var mark: OneShotEffect = holder.get_child(1) as OneShotEffect
	assert_true(mark.global_position.distance_to(Vector3(1.0, 2.0, 3.0)) < 0.02, "Got %s." % str(mark.global_position))
	assert_gt((-mark.global_transform.basis.z).dot(Vector3.RIGHT), 0.99, "Sparks fly away from the wall.")
	ShotEffects.spawn_impact(holder, {})
	var body: CharacterBody3D = CharacterBody3D.new()
	_fixture_root.add_child(body)
	ShotEffects.spawn_impact(holder, {"position": Vector3.ZERO, "normal": Vector3.ZERO, "collider": body})
	assert_eq(holder.get_child(2).get_node_or_null("Mark"), null, "Nobody walks around with a hole in the air behind.")
	assert_eq(holder.get_child_count(), 3, "A miss leaves nothing, a hit without a normal still shows.")
	await wait_seconds(1.1)
	assert_eq(holder.get_child_count(), 1, "Only the bullet hole stays for a while.")


func test_doors_keep_no_bullet_holes() -> void:
	var door: Node = (load("res://scenes/jammed_door.tscn") as PackedScene).instantiate()
	_fixture_root.add_child(door)
	ShotEffects.spawn_impact(_fixture_root, {"position": Vector3.UP, "normal": Vector3.BACK, "collider": door})
	var effect: Node = _fixture_root.get_child(_fixture_root.get_child_count() - 1)
	assert_false((effect.get_node("Mark") as Node3D).visible)


## Rings hang over the ground they belong to: not under it, not past its edge, not inside of a house.
func test_rain_rings_lie_on_the_ground() -> void:
	var scenes: Array[String] = []
	for number: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		scenes.append(ChapterCatalog.get_scene_path(number))
	for path: String in scenes:
		var chapter: StoryChapter = await spawn_chapter(path) as StoryChapter
		var space: PhysicsDirectSpaceState3D = chapter.get_world_3d().direct_space_state
		for node: Node in chapter.get_node("Atmosphere").get_children():
			var rings: GPUParticles3D = node as GPUParticles3D
			if rings == null:
				continue
			var half: Vector3 = (rings.process_material as ParticleProcessMaterial).emission_box_extents * 0.97
			for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
				var at: Vector3 = rings.global_position + Vector3(corner.x * half.x, 0.0, corner.y * half.z)
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.05, at + Vector3.DOWN * 0.3)
				ray.hit_from_inside = true
				assert_false(space.intersect_ray(ray).is_empty(), "%s: %s hangs in the air at %s." % [path, rings.name, str(at)])
		chapter.queue_free()
		await settle()


func test_trim_belongs_to_the_part_that_gameplay_moves_or_hides() -> void:
	var case_item: Node = (load("res://scenes/target_case.tscn") as PackedScene).instantiate()
	_fixture_root.add_child(case_item)
	assert_true(case_item.get_node_or_null("CaseMesh/Trim") is InteractableTrim)
	var safe: Node = (load("res://scenes/bonus_safe.tscn") as PackedScene).instantiate()
	_fixture_root.add_child(safe)
	assert_true(safe.get_node_or_null("DoorMesh/Trim") is InteractableTrim)
	for kind: int in InteractableTrim.Kind.values():
		var trim: InteractableTrim = InteractableTrim.new()
		trim.kind = kind as InteractableTrim.Kind
		_fixture_root.add_child(trim)
		assert_gt(float(_count_triangles(trim)), 100.0)
