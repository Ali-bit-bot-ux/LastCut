class_name NavMeshBuilder
extends RefCounted


static func bake_region_from_colliders(region: NavigationRegion3D, geometry_root: Node3D, agent_radius: float = 0.5) -> void:
	if region == null or geometry_root == null:
		return

	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.agent_radius = agent_radius
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.25
	nav_mesh.agent_max_slope = 40.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN

	var source_data: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	_append_node_colliders(geometry_root, source_data)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source_data)
	region.navigation_mesh = nav_mesh
	if region.is_inside_tree():
		var reg_rid: RID = region.get_rid()
		if reg_rid.is_valid():
			NavigationServer3D.region_set_navigation_mesh(reg_rid, nav_mesh)
		var nav_map: RID = region.get_navigation_map()
		if nav_map.is_valid():
			NavigationServer3D.map_force_update(nav_map)


static func _append_node_colliders(node: Node, source_data: NavigationMeshSourceGeometryData3D) -> void:
	if node is CSGCombiner3D:
		var combiner: CSGCombiner3D = node as CSGCombiner3D
		if combiner.use_collision:
			var baked_shape: Shape3D = combiner.bake_collision_shape()
			if baked_shape is ConcavePolygonShape3D:
				var concave: ConcavePolygonShape3D = baked_shape as ConcavePolygonShape3D
				source_data.add_faces(concave.get_faces(), combiner.global_transform)
	elif node is StaticBody3D:
		var static_body: StaticBody3D = node as StaticBody3D
		for child: Node in static_body.get_children():
			if child is CollisionShape3D:
				var col: CollisionShape3D = child as CollisionShape3D
				if col.disabled or col.shape == null:
					continue
				_append_shape_faces(col.shape, col.global_transform, source_data)

	for child: Node in node.get_children():
		_append_node_colliders(child, source_data)


static func _append_shape_faces(shape: Shape3D, xform: Transform3D, source_data: NavigationMeshSourceGeometryData3D) -> void:
	if shape is ConcavePolygonShape3D:
		source_data.add_faces((shape as ConcavePolygonShape3D).get_faces(), xform)
	elif shape is BoxShape3D:
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = (shape as BoxShape3D).size
		source_data.add_faces(box_mesh.get_faces(), xform)
	elif shape is CylinderShape3D:
		var cyl: CylinderShape3D = shape as CylinderShape3D
		var cyl_mesh: CylinderMesh = CylinderMesh.new()
		cyl_mesh.top_radius = cyl.radius
		cyl_mesh.bottom_radius = cyl.radius
		cyl_mesh.height = cyl.height
		source_data.add_faces(cyl_mesh.get_faces(), xform)
	elif shape is SphereShape3D:
		var sph: SphereShape3D = shape as SphereShape3D
		var sph_mesh: SphereMesh = SphereMesh.new()
		sph_mesh.radius = sph.radius
		sph_mesh.height = sph.radius * 2.0
		source_data.add_faces(sph_mesh.get_faces(), xform)
	elif shape is CapsuleShape3D:
		var cap: CapsuleShape3D = shape as CapsuleShape3D
		var cap_mesh: CapsuleMesh = CapsuleMesh.new()
		cap_mesh.radius = cap.radius
		cap_mesh.height = cap.height
		source_data.add_faces(cap_mesh.get_faces(), xform)
	else:
		var debug_mesh: ArrayMesh = shape.get_debug_mesh()
		if debug_mesh != null:
			source_data.add_faces(debug_mesh.get_faces(), xform)
