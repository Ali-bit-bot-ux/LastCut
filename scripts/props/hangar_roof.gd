@tool
class_name HangarRoof
extends Node3D
## Gable roof with trusses, purlins and skylights. Origin: hangar center line at ground level.
## The sheet faces only downwards, so the overhead switch camera still sees the interior.

const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const BRICKS: StandardMaterial3D = preload("res://resources/materials/mat_bricks.tres")
const SHEET: StandardMaterial3D = preload("res://resources/props/mat_roof.tres")
const SKY_GLASS: StandardMaterial3D = preload("res://resources/props/mat_skylight.tres")
const SHAFT: ShaderMaterial = preload("res://resources/props/mat_moon_shaft.tres")

@export var half_width: float = 22.4
@export var eave_height: float = 7.7
@export var ridge_height: float = 10.8
@export var z_north: float = -22.0
@export var z_south: float = 9.0
@export var truss_z: PackedFloat32Array = PackedFloat32Array([-17.0, -11.0, -5.0, 1.0, 7.0])
## Skylight rectangles in plan (x, z). Each must lie on one slope.
@export var skylights: Array[Rect2] = [Rect2(-10.0, 2.0, 3.0, 4.0), Rect2(4.0, 2.5, 3.0, 4.0), Rect2(12.0, -4.0, 3.0, 4.0)]
@export var moon_direction: Vector3 = Vector3(-0.3536, -0.7071, -0.6124)


func _ready() -> void:
	_add_part("Structure", _create_structure(), METAL)
	# Double-sided shadows keep moonlight out everywhere except the skylights.
	_add_part("Sheet", _create_sheet(), SHEET).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_add_part("Gables", _create_gables(), BRICKS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_add_part("SkylightGlass", _create_glass(), SKY_GLASS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_part("MoonShafts", _create_shafts(), SHAFT).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func get_skylight_count() -> int:
	return skylights.size()


func get_roof_height(x: float) -> float:
	return lerpf(ridge_height, eave_height, clampf(absf(x) / half_width, 0.0, 1.0))


func _add_part(part_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	add_child(part)
	return part


func _roof_point(x: float, z: float, drop: float = 0.0) -> Vector3:
	return Vector3(x, get_roof_height(x) - drop, z)


func _create_sheet() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var cuts: Array[float] = [z_north, z_south]
	for hole: Rect2 in skylights:
		for z: float in [hole.position.y, hole.end.y]:
			if not cuts.has(z):
				cuts.append(z)
	cuts.sort()
	for i: int in range(cuts.size() - 1):
		for side: float in [-1.0, 1.0]:
			_add_sheet_band(kit, cuts[i], cuts[i + 1], side)
	return kit.commit()


func _add_sheet_band(kit: MeshKit, z0: float, z1: float, side: float) -> void:
	var from_x: float = 0.0 if side > 0.0 else -half_width
	var to_x: float = half_width if side > 0.0 else 0.0
	var mid_z: float = (z0 + z1) * 0.5
	var edges: Array[Vector2] = []
	var cursor: float = from_x
	var holes: Array[Rect2] = skylights.duplicate()
	holes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	for hole: Rect2 in holes:
		if mid_z > hole.position.y and mid_z < hole.end.y and hole.position.x >= from_x and hole.end.x <= to_x:
			edges.append(Vector2(cursor, hole.position.x))
			cursor = hole.end.x
	edges.append(Vector2(cursor, to_x))
	for edge: Vector2 in edges:
		if edge.y - edge.x < 0.01:
			continue
		var origin: Vector3 = _roof_point(edge.x, z0)
		var down_slope: Vector3 = _roof_point(edge.y, z0) - origin
		var normal: Vector3 = down_slope.cross(Vector3.BACK).normalized()
		if normal.y > 0.0:
			normal = -normal
		kit.add_corrugated(origin, Vector3(0.0, 0.0, z1 - z0), down_slope, normal, 0.5, 0.06)


func _create_structure() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var chord_y: float = eave_height - 0.1
	for z: float in truss_z:
		kit.add_beam(Vector3(-half_width, chord_y, z), Vector3(half_width, chord_y, z), 0.16, 0.2)
		var bays: int = 6
		for side: float in [-1.0, 1.0]:
			kit.add_beam(_roof_point(side * half_width, z, 0.2), _roof_point(0.0, z, 0.2), 0.16, 0.18)
			for i: int in range(bays):
				var x_out: float = side * half_width * (1.0 - float(i) / float(bays))
				var x_in: float = side * half_width * (1.0 - float(i + 1) / float(bays))
				kit.add_beam(Vector3(x_out, chord_y, z), _roof_point(x_in, z, 0.2), 0.08, 0.08)
				if i < bays - 1 or side > 0.0:
					kit.add_beam(Vector3(x_in, chord_y, z), _roof_point(x_in, z, 0.2), 0.08, 0.08)
	for x: float in [2.0, 6.0, 10.0, 14.0, 18.0]:
		for side: float in [-1.0, 1.0]:
			kit.add_beam(_roof_point(side * x, z_north, 0.13), _roof_point(side * x, z_south, 0.13), 0.1, 0.12)
	for hole: Rect2 in skylights:
		for z: float in [hole.position.y, hole.get_center().y, hole.end.y]:
			kit.add_beam(_roof_point(hole.position.x, z), _roof_point(hole.end.x, z), 0.09, 0.14)
		for x: float in [hole.position.x, hole.get_center().x, hole.end.x]:
			kit.add_beam(_roof_point(x, hole.position.y), _roof_point(x, hole.end.y), 0.09, 0.14)
	return kit.commit()


func _create_gables() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for z: float in [z_north, z_south]:
		# Overlaps the 7.2 m facade, so no moonlight leaks through the joint.
		var base_y: float = eave_height - 0.7
		for face: float in [-1.0, 1.0]:
			var plane_z: float = z + face * 0.3
			var a: Vector3 = Vector3(-half_width, base_y, plane_z)
			var b: Vector3 = Vector3(half_width, base_y, plane_z)
			var c: Vector3 = Vector3(half_width, eave_height, plane_z)
			var d: Vector3 = Vector3(-half_width, eave_height, plane_z)
			var normal: Vector3 = Vector3(0.0, 0.0, face)
			kit.add_quad(a, b, c, d, normal)
			kit.add_triangle(d, c, Vector3(0.0, ridge_height, plane_z), normal)
	return kit.commit()


func _create_glass() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for hole: Rect2 in skylights:
		kit.add_quad(
			_roof_point(hole.position.x, hole.position.y), _roof_point(hole.end.x, hole.position.y),
			_roof_point(hole.end.x, hole.end.y), _roof_point(hole.position.x, hole.end.y), Vector3.DOWN
		)
	return kit.commit()


## Slanted prisms from each skylight to the floor. UV.y runs from the window (0) to the floor (1).
func _create_shafts() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for hole: Rect2 in skylights:
		var corners: Array[Vector3] = [
			_roof_point(hole.position.x, hole.position.y), _roof_point(hole.end.x, hole.position.y),
			_roof_point(hole.end.x, hole.end.y), _roof_point(hole.position.x, hole.end.y),
		]
		var center: Vector3 = (corners[0] + corners[2]) * 0.5
		for i: int in range(4):
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[(i + 1) % 4]
			var a_floor: Vector3 = a + moon_direction * (a.y / -moon_direction.y)
			var b_floor: Vector3 = b + moon_direction * (b.y / -moon_direction.y)
			var normal: Vector3 = (b - a).cross(moon_direction).normalized()
			if normal.dot((a + b) * 0.5 - center) < 0.0:
				normal = -normal
			kit.add_quad(a, b, b_floor, a_floor, normal)
	return kit.commit()
