@tool
class_name MeshKit
extends RefCounted
## Builds low-poly props as one surface per material, so a detailed prop costs one draw call.
## Identical props share a mesh through a weak cache (nothing outlives the last user).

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
	_vertices.append(a)
	_uvs.append(uv_a)
	_colors.append(color_a)
	# Godot front faces are clockwise seen from the normal side.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		_vertices.append_array(PackedVector3Array([c, b]))
		_uvs.append_array(PackedVector2Array([uv_c, uv_b]))
		_colors.append_array(PackedColorArray([color_c, color_b]))
	else:
		_vertices.append_array(PackedVector3Array([b, c]))
		_uvs.append_array(PackedVector2Array([uv_b, uv_c]))
		_colors.append_array(PackedColorArray([color_b, color_c]))
	for _i: int in range(3):
		_normals.append(normal)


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


## Rectangular beam between two points; `width` is horizontal, `depth` is the other cross axis.
func add_beam(from: Vector3, to: Vector3, width: float, depth: float) -> void:
	var length: float = from.distance_to(to)
	if length < 0.001:
		return
	add_box((from + to) * 0.5, Vector3(width, depth, length), basis_along(to - from))


func add_tube(from: Vector3, to: Vector3, radius: float, sides: int = 6) -> void:
	add_frustum(from, to, radius, radius, sides, false)


func add_frustum(from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int, capped: bool) -> void:
	if from.distance_to(to) < 0.0005:
		return
	var basis: Basis = basis_along(to - from)
	for i: int in range(sides):
		var dir_a: Vector3 = _ring_dir(basis, i, sides)
		var dir_b: Vector3 = _ring_dir(basis, i + 1, sides)
		var normal: Vector3 = (dir_a + dir_b).normalized()
		add_quad(
			from + dir_a * radius_from, from + dir_b * radius_from,
			to + dir_b * radius_to, to + dir_a * radius_to, normal
		)
		if capped:
			add_triangle(from, from + dir_a * radius_from, from + dir_b * radius_from, basis.z)
			add_triangle(to, to + dir_a * radius_to, to + dir_b * radius_to, -basis.z)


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
