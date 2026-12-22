@tool
class_name GateLeaf
extends PropBody
## Corrugated hangar gate leaf hinged at the origin and extending along +X.

const PANEL: StandardMaterial3D = preload("res://resources/props/mat_gate.tres")

@export var leaf_size: Vector2 = Vector2(2.5, 6.2):
	set(value):
		leaf_size = value
		rebuild()


func _build() -> void:
	var key: String = "gate_%s" % str(leaf_size)
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		mesh = _create_mesh()
		MeshKit.store_cached(key, mesh)
	add_mesh_part("LeafMesh", mesh, PANEL)
	add_box_collider(Vector3(leaf_size.x * 0.5, leaf_size.y * 0.5, 0.0), Vector3(leaf_size.x, leaf_size.y, 0.14))


func _create_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var w: float = leaf_size.x
	var h: float = leaf_size.y
	for side: float in [-1.0, 1.0]:
		kit.add_corrugated(Vector3(0.0, 0.05, side * 0.025), Vector3(w, 0.0, 0.0), Vector3(0.0, h - 0.05, 0.0), Vector3(0.0, 0.0, side), 0.25, 0.02)
	for x: float in [0.06, w - 0.06]:
		kit.add_box(Vector3(x, h * 0.5, 0.0), Vector3(0.12, h, 0.14))
	var levels: Array[float] = [0.1, h * 0.5, h - 0.08]
	for y: float in levels:
		kit.add_box(Vector3(w * 0.5, y, 0.0), Vector3(w, 0.14, 0.14))
	for i: int in range(2):
		kit.add_beam(Vector3(0.1, levels[i], 0.0), Vector3(w - 0.1, levels[i + 1], 0.0), 0.12, 0.09)
	return kit.commit()
