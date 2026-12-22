extends TestCase

const PROPS_DIR: String = "res://scenes/props/"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn(scene_name: String) -> Node3D:
	var scene: PackedScene = load(PROPS_DIR + scene_name) as PackedScene
	assert_not_null(scene, "%s must exist." % scene_name)
	if scene == null:
		return null
	var node: Node3D = scene.instantiate() as Node3D
	_fixture_root.add_child(node)
	return node


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)


func _count_triangles(node: Node) -> int:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var total: int = 0
	for mi: MeshInstance3D in meshes:
		total += int(float(mi.mesh.get_faces().size()) / 3.0)
	return total


func _assert_only_box_colliders(body: Node, label: String) -> void:
	assert_true(body is StaticBody3D, "%s must be a StaticBody3D." % label)
	var box_count: int = 0
	for child: Node in body.get_children():
		if child is CollisionShape3D:
			assert_true((child as CollisionShape3D).shape is BoxShape3D, "%s must use BoxShape3D colliders only." % label)
			box_count += 1
	assert_gt(float(box_count), 0.0, "%s must have a collider." % label)


func test_shipping_container_variants_bounds_and_shared_mesh() -> void:
	var a: ShippingContainer = _spawn("shipping_container.tscn") as ShippingContainer
	var b: ShippingContainer = _spawn("shipping_container.tscn") as ShippingContainer
	assert_not_null(a)
	assert_not_null(b)
	if a == null or b == null:
		return
	_assert_only_box_colliders(a, "ShippingContainer")

	var colors: Array[Color] = []
	for variant: ShippingContainer.ColorVariant in [
		ShippingContainer.ColorVariant.RUST_RED,
		ShippingContainer.ColorVariant.NAVY_BLUE,
		ShippingContainer.ColorVariant.DIRTY_GREEN,
	]:
		a.color_variant = variant
		var mat: StandardMaterial3D = a.get_body_material()
		assert_not_null(mat)
		assert_false(colors.has(mat.albedo_color), "Every color_variant must look different.")
		colors.append(mat.albedo_color)

	assert_eq(a.get_body_mesh(), b.get_body_mesh(), "Equal containers must share one mesh.")
	a.container_size = Vector3(3.2, 2.5, 6.2)
	var bounds: AABB = a.get_body_mesh().get_aabb()
	assert_true(bounds.size.is_equal_approx(Vector3(3.2, 2.5, 6.2)), "Mesh must fill container_size, got %s." % str(bounds.size))
	assert_approx(bounds.position.y, 0.0, 0.001, "Container origin must be on the floor.")
	assert_ne(a.get_body_mesh(), b.get_body_mesh(), "Resizing one container must not change the other.")
	var triangles: int = _count_triangles(a)
	assert_true(triangles > 200 and triangles < 3000, "Container must be detailed but mobile-friendly, got %d triangles." % triangles)


func test_crates_and_barrel_are_cover_with_box_colliders() -> void:
	var crates: CrateStack = _spawn("crate_stack.tscn") as CrateStack
	assert_not_null(crates)
	if crates != null:
		var expected: Dictionary = {
			CrateStack.Layout.SINGLE: 1,
			CrateStack.Layout.TOWER: 2,
			CrateStack.Layout.PYRAMID: 3,
			CrateStack.Layout.PALLET: 2,
		}
		for layout_key: Variant in expected.keys():
			crates.layout = layout_key as CrateStack.Layout
			await wait_process_frames(1)
			_assert_only_box_colliders(crates, "CrateStack")
			var count: int = 0
			for child: Node in crates.get_children():
				if child is CollisionShape3D:
					count += 1
			assert_eq(count, expected[layout_key], "Crate layout %s collider count." % str(layout_key))
	var barrel: MetalBarrel = _spawn("metal_barrel.tscn") as MetalBarrel
	assert_not_null(barrel)
	if barrel != null:
		_assert_only_box_colliders(barrel, "MetalBarrel")
		assert_lt(float(_count_triangles(barrel)), 800.0)


func test_industrial_lamp_glow_cone_and_power() -> void:
	var lamp: IndustrialLamp = _spawn("industrial_lamp.tscn") as IndustrialLamp
	assert_not_null(lamp)
	if lamp == null:
		return
	for part: String in ["Cord", "Shade", "Bulb", "LightCone", "Light"]:
		assert_not_null(lamp.get_node_or_null(part), "IndustrialLamp must contain '%s'." % part)
	var bulb: MeshInstance3D = lamp.get_node("Bulb") as MeshInstance3D
	var light: SpotLight3D = lamp.get_node("Light") as SpotLight3D
	var cone: MeshInstance3D = lamp.get_node("LightCone") as MeshInstance3D
	assert_true((bulb.material_override as StandardMaterial3D).emission_enabled)
	assert_false(light.shadow_enabled, "Lamp light must be shadowless on mobile.")
	assert_true(cone.material_override is ShaderMaterial, "Light cone must be a cheap shader, not volumetric fog.")

	lamp.set_powered(false)
	assert_false((bulb.material_override as StandardMaterial3D).emission_enabled)
	assert_false(light.visible)
	assert_false(cone.visible)
	lamp.set_powered(true)
	assert_true((bulb.material_override as StandardMaterial3D).emission_enabled)
	assert_true(light.visible)
	assert_true(cone.visible)
	lamp.light_enabled = false
	assert_false(lamp.light_enabled and light.visible, "Emissive-only lamp must not cost a real light.")
	assert_false(light.visible)


func test_staircase_ramp_is_flush_and_smooth() -> void:
	var stairs: SteelStaircase = _spawn("steel_staircase.tscn") as SteelStaircase
	assert_not_null(stairs)
	if stairs == null:
		return
	_assert_only_box_colliders(stairs, "SteelStaircase")
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = _fixture_root.get_world_3d().direct_space_state
	for i: int in range(1, 20):
		var t: float = float(i) / 20.0
		var z: float = -stairs.run_length * t
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0.0, 6.0, z), Vector3(0.0, -1.0, z))
		var hit: Dictionary = space.intersect_ray(query)
		assert_false(hit.is_empty(), "Ramp must be continuous at t=%.2f." % t)
		if not hit.is_empty():
			var pos: Vector3 = hit["position"] as Vector3
			assert_approx(pos.y, stairs.rise_height * t, 0.02, "Ramp must be an even slope.")


func test_power_cable_is_a_clue_following_its_points() -> void:
	var cable: PowerCable = _spawn("power_cable.tscn") as PowerCable
	assert_not_null(cable)
	if cable == null:
		return
	cable.points = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 2.0, 0.0), Vector3(3.0, 2.0, 0.0)])
	assert_true(cable.is_in_group(ColdCalculationAbility.CLUE_GROUP), "Cable must be highlighted by Cold Calculation.")
	assert_eq(cable.get_start_point(), Vector3.ZERO)
	assert_eq(cable.get_end_point(), Vector3(3.0, 2.0, 0.0))
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(cable, meshes)
	assert_eq(meshes.size(), 1, "Cable must be one draw call.")
	if not meshes.is_empty():
		var bounds: AABB = meshes[0].mesh.get_aabb()
		assert_true(bounds.grow(0.01).has_point(Vector3(3.0, 2.0, 0.0)) and bounds.grow(0.01).has_point(Vector3.ZERO))
