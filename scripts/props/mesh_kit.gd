@tool
class_name MeshKit
extends RefCounted
## Builds low-poly props as one surface per material, so a detailed prop costs one draw call.
## Identical props share a mesh through a weak cache (nothing outlives the last user).

## From this many sides on a tube is shaded as a round one.
const ROUND_SIDES: int = 5

static var _cache: Dictionary = {}

var _vertices: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _colors: PackedColorArray = PackedColorArray()


static func get_cached(key: String) -> ArrayMesh:
	var ref: WeakRef = _cache.get(key) as WeakRef
	return ref.get_ref() as ArrayMesh if ref != null else null


static func store_cached(key: String, mesh: ArrayMesh) -> void:
	_cache[key] = weakref(mesh)


func is_empty() -> bool:
	return _vertices.is_empty()


## Winding is derived from `normal`, so callers may pass corners in either order.
func add_triangle(
	a: Vector3, b: Vector3, c: Vector3, normal: Vector3,
	uv_a: Vector2 = Vector2.ZERO, uv_b: Vector2 = Vector2.ZERO, uv_c: Vector2 = Vector2.ZERO,
	color_a: Color = Color.WHITE, color_b: Color = Color.WHITE, color_c: Color = Color.WHITE
) -> void:
	_append_corner(a, normal, uv_a, color_a)
	# Godot front faces are clockwise seen from the normal side.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		_append_corner(c, normal, uv_c, color_c)
		_append_corner(b, normal, uv_b, color_b)
	else:
		_append_corner(b, normal, uv_b, color_b)
		_append_corner(c, normal, uv_c, color_c)


## Own normal in every corner: rounded surfaces shade smoothly without more triangles.
func add_smooth_triangle(a: Vector3, b: Vector3, c: Vector3, normal_a: Vector3, normal_b: Vector3, normal_c: Vector3) -> void:
	var face: Vector3 = (b - a).cross(c - a)
	if face.length_squared() < 1e-14:
		return
	_append_corner(a, normal_a, Vector2.ZERO, Color.WHITE)
	if face.dot(normal_a + normal_b + normal_c) > 0.0:
		_append_corner(c, normal_c, Vector2(1.0, 1.0), Color.WHITE)
		_append_corner(b, normal_b, Vector2(1.0, 0.0), Color.WHITE)
	else:
		_append_corner(b, normal_b, Vector2(1.0, 0.0), Color.WHITE)
		_append_corner(c, normal_c, Vector2(1.0, 1.0), Color.WHITE)


## Corners and normals go around the quad.
func add_smooth_quad(corners: Array[Vector3], normals: Array[Vector3]) -> void:
	add_smooth_triangle(corners[0], corners[1], corners[2], normals[0], normals[1], normals[2])
	add_smooth_triangle(corners[0], corners[2], corners[3], normals[0], normals[2], normals[3])


func _append_corner(point: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	_vertices.append(point)
	_normals.append(normal)
	_uvs.append(uv)
	_colors.append(color)


func add_quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
	uv_size: Vector2 = Vector2.ONE
) -> void:
	var uv_b: Vector2 = Vector2(uv_size.x, 0.0)
	var uv_d: Vector2 = Vector2(0.0, uv_size.y)
	add_triangle(a, b, c, normal, Vector2.ZERO, uv_b, uv_size)
	add_triangle(a, c, d, normal, Vector2.ZERO, uv_size, uv_d)


func add_box(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var half: Vector3 = size * 0.5
	for axis: int in range(3):
		var u_axis: int = (axis + 1) % 3
		var v_axis: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var normal: Vector3 = Vector3.ZERO
			normal[axis] = side
			var u: Vector3 = Vector3.ZERO
			u[u_axis] = half[u_axis]
			var v: Vector3 = Vector3.ZERO
			v[v_axis] = half[v_axis]
			var face: Vector3 = normal * half[axis]
			add_quad(
				center + basis * (face - u - v),
				center + basis * (face + u - v),
				center + basis * (face + u + v),
				center + basis * (face - u + v),
				basis * normal
			)


## Box with rounded-looking edges: the narrow chamfers catch the light. 44 triangles instead of 12.
func add_bevel_box(center: Vector3, size: Vector3, bevel: float, basis: Basis = Basis.IDENTITY) -> void:
	var half: Vector3 = size * 0.5
	var r: float = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.95)
	for axis: int in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var ring: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
				ring.append(center + basis * _bevel_point(half, r, axis, side, u, corner.x, v, corner.y))
			add_quad(ring[0], ring[1], ring[2], ring[3], basis * _axis_normal(axis, side))
			# Strip along the third axis between this face and the next one.
			for other: float in [-1.0, 1.0]:
				var n_a: Vector3 = basis * _axis_normal(axis, side)
				var n_b: Vector3 = basis * _axis_normal(u, other)
				add_smooth_quad([
					center + basis * _bevel_point(half, r, axis, side, u, other, v, -1.0),
					center + basis * _bevel_point(half, r, axis, side, u, other, v, 1.0),
					center + basis * _bevel_point(half, r, u, other, axis, side, v, 1.0),
					center + basis * _bevel_point(half, r, u, other, axis, side, v, -1.0),
				] as Array[Vector3], [n_a, n_a, n_b, n_b] as Array[Vector3])
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				add_smooth_triangle(
					center + basis * _bevel_point(half, r, 0, sx, 1, sy, 2, sz),
					center + basis * _bevel_point(half, r, 1, sy, 2, sz, 0, sx),
					center + basis * _bevel_point(half, r, 2, sz, 0, sx, 1, sy),
					basis * _axis_normal(0, sx), basis * _axis_normal(1, sy), basis * _axis_normal(2, sz)
				)


## Corner of the face looking along `axis`, pulled in by the bevel along the other two axes.
static func _bevel_point(half: Vector3, r: float, axis: int, side: float, u: int, side_u: float, v: int, side_v: float) -> Vector3:
	var point: Vector3 = Vector3.ZERO
	point[axis] = side * half[axis]
	point[u] = side_u * (half[u] - r)
	point[v] = side_v * (half[v] - r)
	return point


static func _axis_normal(axis: int, side: float) -> Vector3:
	var normal: Vector3 = Vector3.ZERO
	normal[axis] = side
	return normal


func add_ellipsoid(center: Vector3, radii: Vector3, sides: int = 12, rings: int = 6, basis: Basis = Basis.IDENTITY) -> void:
	var shells: Array[PackedVector3Array] = []
	for i: int in range(rings + 1):
		var polar: float = PI * float(i) / float(rings)
		var shell: PackedVector3Array = PackedVector3Array()
		for j: int in range(sides):
			var angle: float = TAU * float(j) / float(sides)
			shell.append(Vector3(sin(polar) * cos(angle), cos(polar), sin(polar) * sin(angle)))
		shells.append(shell)
	for i: int in range(rings):
		for j: int in range(sides):
			var next: int = (j + 1) % sides
			var unit: Array[Vector3] = [shells[i][j], shells[i][next], shells[i + 1][next], shells[i + 1][j]]
			var corners: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for dir: Vector3 in unit:
				corners.append(center + basis * (dir * radii))
				normals.append((basis * (dir / radii)).normalized())
			add_smooth_quad(corners, normals)


## Skin over a row of cross-sections with the same number of points. Edges sharper than `crease_deg`
## stay sharp, the rest is shaded as one curved surface.
func add_loft(sections: Array[PackedVector3Array], is_closed: bool, crease_deg: float = 38.0) -> void:
	var columns: int = sections[0].size()
	var spans: int = columns if is_closed else columns - 1
	var faces: Array[PackedVector3Array] = []
	for i: int in range(sections.size() - 1):
		var row: PackedVector3Array = PackedVector3Array()
		# Outward is judged next to the face: the middle of a long shape is far away along its axis.
		var middle: Vector3 = Vector3.ZERO
		for j: int in range(columns):
			middle += (sections[i][j] + sections[i + 1][j]) / float(columns * 2)
		for j: int in range(spans):
			var k: int = (j + 1) % columns
			var normal: Vector3 = (sections[i + 1][k] - sections[i][j]).cross(sections[i + 1][j] - sections[i][k]).normalized()
			var face_middle: Vector3 = (sections[i][j] + sections[i + 1][k]) * 0.5
			row.append(-normal if normal.dot(face_middle - middle) < 0.0 else normal)
		faces.append(row)
	var limit: float = cos(deg_to_rad(crease_deg))
	for i: int in range(faces.size()):
		for j: int in range(spans):
			var k: int = (j + 1) % columns
			var corners: Array[Vector3] = [sections[i][j], sections[i][k], sections[i + 1][k], sections[i + 1][j]]
			var normals: Array[Vector3] = [
				_blend_normal(faces, i, j, -1, -1, is_closed, limit), _blend_normal(faces, i, j, -1, 1, is_closed, limit),
				_blend_normal(faces, i, j, 1, 1, is_closed, limit), _blend_normal(faces, i, j, 1, -1, is_closed, limit),
			]
			add_smooth_quad(corners, normals)


static func _blend_normal(faces: Array[PackedVector3Array], row: int, column: int, row_step: int, column_step: int, is_closed: bool, limit: float) -> Vector3:
	var own: Vector3 = faces[row][column]
	var sum: Vector3 = own
	for step: Vector2i in [Vector2i(row_step, 0), Vector2i(0, column_step), Vector2i(row_step, column_step)]:
		var i: int = row + step.x
		var j: int = column + step.y
		if is_closed:
			j = posmod(j, faces[row].size())
		if i < 0 or i >= faces.size() or j < 0 or j >= faces[row].size():
			continue
		if faces[i][j].dot(own) >= limit:
			sum += faces[i][j]
	return sum.normalized()


## Rectangular beam between two points; `width` is horizontal, `depth` is the other cross axis.
func add_beam(from: Vector3, to: Vector3, width: float, depth: float) -> void:
	var length: float = from.distance_to(to)
	if length < 0.001:
		return
	add_box((from + to) * 0.5, Vector3(width, depth, length), basis_along(to - from))


func add_tube(from: Vector3, to: Vector3, radius: float, sides: int = 6) -> void:
	add_frustum(from, to, radius, radius, sides, false)


## Five sides and more look round, fewer keep their flat faces.
func add_frustum(from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int, capped: bool) -> void:
	var length: float = from.distance_to(to)
	if length < 0.0005:
		return
	var basis: Basis = basis_along(to - from)
	var slope: Vector3 = -basis.z * ((radius_from - radius_to) / length)
	for i: int in range(sides):
		var dir_a: Vector3 = _ring_dir(basis, i, sides)
		var dir_b: Vector3 = _ring_dir(basis, i + 1, sides)
		var corners: Array[Vector3] = [
			from + dir_a * radius_from, from + dir_b * radius_from,
			to + dir_b * radius_to, to + dir_a * radius_to,
		]
		if sides >= ROUND_SIDES:
			var normal_a: Vector3 = (dir_a + slope).normalized()
			var normal_b: Vector3 = (dir_b + slope).normalized()
			add_smooth_quad(corners, [normal_a, normal_b, normal_b, normal_a] as Array[Vector3])
		else:
			add_quad(corners[0], corners[1], corners[2], corners[3], (dir_a + dir_b + slope * 2.0).normalized())
		if capped:
			add_triangle(from, corners[0], corners[1], basis.z)
			add_triangle(to, corners[3], corners[2], -basis.z)


## Trapezoid sheet-metal profile. `along` runs across the ribs, `up` along them.
func add_corrugated(origin: Vector3, along: Vector3, up: Vector3, normal: Vector3, period: float, depth: float) -> void:
	var length: float = along.length()
	var dir: Vector3 = along / length
	var count: int = maxi(int(roundf(length / period)), 1)
	var step: float = length / float(count)
	var slope: float = step * 0.14
	for i: int in range(count):
		var start: float = float(i) * step
		var offsets: Array[float] = [start, start + step * 0.36, start + step * 0.36 + slope, start + step - slope, start + step]
		var heights: Array[float] = [0.0, 0.0, -depth, -depth, 0.0]
		for s: int in range(4):
			var p0: Vector3 = origin + dir * offsets[s] + normal * heights[s]
			var p1: Vector3 = origin + dir * offsets[s + 1] + normal * heights[s + 1]
			var face_normal: Vector3 = (p1 - p0).cross(up).normalized()
			if face_normal.dot(normal) < 0.0:
				face_normal = -face_normal
			add_quad(p0, p1, p1 + up, p0 + up, face_normal)


func commit(target: ArrayMesh = null) -> ArrayMesh:
	var mesh: ArrayMesh = target if target != null else ArrayMesh.new()
	if _vertices.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_COLOR] = _colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Basis whose -Z points along `direction`.
static func basis_along(direction: Vector3) -> Basis:
	var dir: Vector3 = direction.normalized()
	var up: Vector3 = Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	return Basis.looking_at(dir, up)


static func _ring_dir(basis: Basis, index: int, sides: int) -> Vector3:
	var angle: float = TAU * float(index % sides) / float(sides)
	return basis.x * cos(angle) + basis.y * sin(angle)
