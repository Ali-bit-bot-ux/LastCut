@tool
class_name HedgeRow
extends PropBody
## Clipped hedge along X with an uneven surface. Crouch cover by default.

const LEAVES: StandardMaterial3D = preload("res://resources/props/mat_hedge.tres")
const STEP: float = 0.5

@export var length: float = 4.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 1.1:
	set(value):
		height = value
		rebuild()
@export var depth: float = 0.8:
	set(value):
		depth = value
		rebuild()


func _build() -> void:
	var key: String = "hedge_%.2f_%.2f_%.2f" % [length, height, depth]
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		var kit: MeshKit = MeshKit.new()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(length * 100.0)
		var pieces: int = maxi(int(length / STEP), 1)
		for i: int in range(pieces):
			var x: float = (float(i) + 0.5) / float(pieces) * length - length * 0.5
			var size: Vector3 = Vector3(length / float(pieces) + 0.1, height + rng.randf_range(-0.07, 0.05), depth + rng.randf_range(-0.1, 0.06))
			kit.add_box(Vector3(x, size.y * 0.5, rng.randf_range(-0.04, 0.04)), size, Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)))
		mesh = kit.commit()
		MeshKit.store_cached(key, mesh)
	add_mesh_part("LeafMesh", mesh, LEAVES)
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))
