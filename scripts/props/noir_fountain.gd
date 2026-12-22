@tool
class_name NoirFountain
extends PropBody
## Dry-looking stone fountain with black water, for a driveway roundabout.

const STONE: StandardMaterial3D = preload("res://resources/props/mat_marble.tres")
const WATER: StandardMaterial3D = preload("res://resources/props/mat_car_black.tres")
const SIDES: int = 16
const RADIUS: float = 2.2


func _build() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_frustum(Vector3.ZERO, Vector3(0.0, 0.62, 0.0), RADIUS, RADIUS * 0.96, SIDES, false)
	kit.add_frustum(Vector3(0.0, 0.62, 0.0), Vector3(0.0, 0.7, 0.0), RADIUS * 1.06, RADIUS * 1.06, SIDES, true)
	kit.add_frustum(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.5, 0.0), 0.34, 0.2, 10, false)
	kit.add_frustum(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.72, 0.0), 0.2, 0.95, SIDES, false)
	kit.add_frustum(Vector3(0.0, 1.72, 0.0), Vector3(0.0, 1.78, 0.0), 0.97, 0.97, SIDES, true)
	kit.add_frustum(Vector3(0.0, 1.78, 0.0), Vector3(0.0, 2.3, 0.0), 0.15, 0.06, 8, true)
	add_mesh_part("StoneMesh", kit.commit(), STONE)
	var water: MeshKit = MeshKit.new()
	water.add_frustum(Vector3(0.0, 0.69, 0.0), Vector3(0.0, 0.715, 0.0), RADIUS * 0.9, RADIUS * 0.9, SIDES, true)
	add_mesh_part("WaterMesh", water.commit(), WATER)
	for i: int in range(2):
		add_box_collider(Vector3(0.0, 0.9, 0.0), Vector3(RADIUS * 1.95, 1.8, RADIUS * 0.85), Basis(Vector3.UP, PI * 0.5 * float(i)))
		add_box_collider(Vector3(0.0, 0.36, 0.0), Vector3(RADIUS * 1.5, 0.72, RADIUS * 1.5), Basis(Vector3.UP, PI * 0.25 * float(i)))
