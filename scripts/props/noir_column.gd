@tool
class_name NoirColumn
extends PropBody
## Classic marble column: plinth, tapered shaft, capital. Full-height cover.

const MARBLE: StandardMaterial3D = preload("res://resources/props/mat_marble.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const SIDES: int = 24
const FLUTES: int = 16

@export var height: float = 7.6:
	set(value):
		height = value
		rebuild()
@export_range(0.15, 0.8, 0.01) var radius: float = 0.36:
	set(value):
		radius = value
		rebuild()


func _build() -> void:
	var key: String = "column_%.2f_%.2f" % [height, radius]
	var stone: ArrayMesh = MeshKit.get_cached(key)
	if stone == null:
		var kit: MeshKit = MeshKit.new()
		var r: float = radius
		kit.add_bevel_box(Vector3(0.0, 0.09, 0.0), Vector3(r * 2.7, 0.18, r * 2.7), 0.02)
		_add_profile(kit, [
			Vector2(0.18, r * 1.28), Vector2(0.21, r * 1.33), Vector2(0.25, r * 1.33), Vector2(0.28, r * 1.26),
			Vector2(0.32, r * 1.12), Vector2(0.36, r * 1.1), Vector2(0.42, r * 1.02),
		] as Array[Vector2])
		_add_fluted_shaft(kit, 0.42, height - 0.5, r, r * 0.86)
		_add_profile(kit, [
			Vector2(height - 0.44, r * 0.9), Vector2(height - 0.38, r * 0.92), Vector2(height - 0.3, r * 1.08),
			Vector2(height - 0.23, r * 1.32), Vector2(height - 0.18, r * 1.36),
		] as Array[Vector2])
		kit.add_bevel_box(Vector3(0.0, height - 0.09, 0.0), Vector3(r * 2.8, 0.18, r * 2.8), 0.02)
		stone = kit.commit()
		MeshKit.store_cached(key, stone)
	add_mesh_part("StoneMesh", stone, MARBLE)
	var ring: ArrayMesh = MeshKit.get_cached(key + "_ring")
	if ring == null:
		var kit: MeshKit = MeshKit.new()
		kit.add_frustum(Vector3(0.0, height - 0.5, 0.0), Vector3(0.0, height - 0.44, 0.0), radius * 0.98, radius * 0.98, SIDES, true)
		kit.add_frustum(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 0.45, 0.0), radius * 1.1, radius * 1.1, SIDES, true)
		ring = kit.commit()
		MeshKit.store_cached(key + "_ring", ring)
	add_mesh_part("RingMesh", ring, GOLD)
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(radius * 2.0, height, radius * 2.0))


## `profile` is (height, radius) from the floor up.
static func _add_profile(kit: MeshKit, profile: Array[Vector2]) -> void:
	for i: int in range(profile.size() - 1):
		kit.add_frustum(Vector3(0.0, profile[i].x, 0.0), Vector3(0.0, profile[i + 1].x, 0.0), profile[i].y, profile[i + 1].y, SIDES, false)


## Shallow vertical grooves: the light breaks on them instead of sliding over a pipe.
static func _add_fluted_shaft(kit: MeshKit, from: float, to: float, radius_from: float, radius_to: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Vector3 in [Vector3(from, radius_from, 0.0), Vector3(from + 0.08, radius_from, 1.0), Vector3(to - 0.08, radius_to, 1.0), Vector3(to, radius_to, 0.0)]:
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in range(FLUTES * 3):
			var angle: float = TAU * float(i) / float(FLUTES * 3)
			var depth: float = 0.07 * level.z if i % 3 == 0 else 0.0
			ring.append(Vector3(cos(angle), 0.0, sin(angle)) * level.y * (1.0 - depth) + Vector3(0.0, level.x, 0.0))
		rings.append(ring)
	kit.add_loft(rings, true, 24.0)
