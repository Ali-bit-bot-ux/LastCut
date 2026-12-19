class_name NavMeshBuilder
extends RefCounted


static func bake_region_from_colliders(region: NavigationRegion3D, geometry_root: Node3D, agent_radius: float = 0.5) -> void:
	if region == null or geometry_root == null:
		return

	var nav_mesh: NavigationMesh = region.navigation_mesh
	if nav_mesh == null:
		nav_mesh = NavigationMesh.new()
	nav_mesh.agent_radius = agent_radius
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.25
	nav_mesh.agent_max_slope = 40.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN

	var source_data: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	var csg_nodes: Array[Node] = geometry_root.find_children("*", "CSGCombiner3D", true, false)
	if not csg_nodes.is_empty():
		for csg_node: Node in csg_nodes:
			var combiner: CSGCombiner3D = csg_node as CSGCombiner3D
			var baked_shape: Shape3D = combiner.bake_collision_shape()
			if baked_shape is ConcavePolygonShape3D:
				var concave: ConcavePolygonShape3D = baked_shape as ConcavePolygonShape3D
				source_data.add_faces(concave.get_faces(), combiner.global_transform)
	else:
		NavigationServer3D.parse_source_geometry_data(nav_mesh, source_data, geometry_root)

	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source_data)
	region.navigation_mesh = nav_mesh

