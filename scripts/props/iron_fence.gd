@tool
class_name IronFence
extends PropBody
## Estate fence along X: stone base, pillars and iron spears. Solid edge of the playable area.

const STONE: StandardMaterial3D = preload("res://resources/materials/mat_bricks.tres")
const IRON: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const COLLIDER_HEIGHT: float = 8.0
const HEIGHT: float = 2.9

@export var length: float = 10.0:
	set(value):
		length = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var stone: MeshKit = MeshKit.new()
	stone.add_box(Vector3(0.0, 0.35, 0.0), Vector3(length, 0.7, 0.35))
	var bays: int = maxi(int(roundf(length / 4.0)), 1)
	for i: int in range(bays + 1):
		var x: float = lerpf(-half, half, float(i) / float(bays))
		stone.add_box(Vector3(x, HEIGHT * 0.5, 0.0), Vector3(0.55, HEIGHT, 0.55))
		stone.add_box(Vector3(x, HEIGHT + 0.06, 0.0), Vector3(0.7, 0.12, 0.7))
	add_mesh_part("StoneMesh", stone.commit(), STONE)
	var iron: MeshKit = MeshKit.new()
	for y: float in [0.95, 2.35]:
		iron.add_box(Vector3(0.0, y, 0.0), Vector3(length, 0.05, 0.04))
	var bars: int = maxi(int(length / 0.22), 1)
	for i: int in range(bars):
		var x: float = lerpf(-half, half, (float(i) + 0.5) / float(bars))
		iron.add_box(Vector3(x, 1.65, 0.0), Vector3(0.025, 1.9, 0.025))
	add_mesh_part("IronMesh", iron.commit(), IRON)
	add_box_collider(Vector3(0.0, COLLIDER_HEIGHT * 0.5, 0.0), Vector3(length, COLLIDER_HEIGHT, 0.4))
