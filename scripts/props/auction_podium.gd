@tool
class_name AuctionPodium
extends PropBody
## Auctioneer's rostrum with a gavel, facing +Z.

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_panel_wood.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")


func _build() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, 0.08, 0.0), Vector3(1.7, 0.16, 1.0))
	kit.add_box(Vector3(0.0, 0.62, 0.1), Vector3(1.4, 0.94, 0.6))
	kit.add_box(Vector3(0.0, 1.14, 0.02), Vector3(1.6, 0.06, 0.8), Basis(Vector3.RIGHT, 0.16))
	kit.add_box(Vector3(0.42, 1.24, 0.12), Vector3(0.14, 0.06, 0.14))
	kit.add_beam(Vector3(0.38, 1.3, 0.1), Vector3(0.16, 1.3, -0.04), 0.025, 0.025)
	add_mesh_part("WoodMesh", kit.commit(), WOOD)
	var trim: MeshKit = MeshKit.new()
	for x: float in [-0.62, 0.62]:
		trim.add_box(Vector3(x, 0.62, 0.41), Vector3(0.05, 0.86, 0.02))
	trim.add_box(Vector3(0.0, 0.7, 0.41), Vector3(0.34, 0.34, 0.02), Basis(Vector3.BACK, PI * 0.25))
	trim.add_box(Vector3(0.0, 0.7, 0.42), Vector3(0.2, 0.2, 0.02), Basis(Vector3.BACK, PI * 0.25))
	add_mesh_part("TrimMesh", trim.commit(), GOLD)
	add_box_collider(Vector3(0.0, 0.6, 0.05), Vector3(1.6, 1.2, 0.9))
