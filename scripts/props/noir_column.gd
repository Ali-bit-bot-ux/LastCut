@tool
class_name NoirColumn
extends PropBody
## Classic marble column: plinth, tapered shaft, capital. Full-height cover.

const MARBLE: StandardMaterial3D = preload("res://resources/props/mat_marble.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const SIDES: int = 14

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
		kit.add_box(Vector3(0.0, 0.12, 0.0), Vector3(r * 2.7, 0.24, r * 2.7))
		kit.add_frustum(Vector3(0.0, 0.24, 0.0), Vector3(0.0, 0.42, 0.0), r * 1.28, r * 1.04, SIDES, false)
		kit.add_frustum(Vector3(0.0, 0.42, 0.0), Vector3(0.0, height - 0.5, 0.0), r, r * 0.86, SIDES, false)
		kit.add_frustum(Vector3(0.0, height - 0.44, 0.0), Vector3(0.0, height - 0.2, 0.0), r * 0.9, r * 1.35, SIDES, false)
		kit.add_box(Vector3(0.0, height - 0.1, 0.0), Vector3(r * 2.8, 0.2, r * 2.8))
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
