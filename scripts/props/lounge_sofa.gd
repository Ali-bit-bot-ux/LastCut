@tool
class_name LoungeSofa
extends PropBody
## Low leather sofa along X, facing -Z. Crouch cover.

const LEATHER: StandardMaterial3D = preload("res://resources/props/mat_leather.tres")

@export var length: float = 2.6:
	set(value):
		length = value
		rebuild()


func _build() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, 0.2, 0.0), Vector3(length, 0.26, 0.95))
	kit.add_box(Vector3(0.0, 0.62, 0.38), Vector3(length, 0.62, 0.22), Basis(Vector3.RIGHT, 0.12))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(side * (length * 0.5 - 0.1), 0.44, 0.0), Vector3(0.2, 0.4, 0.95))
	var seats: int = maxi(int(length / 0.85), 1)
	for i: int in range(seats):
		var width: float = (length - 0.42) / float(seats)
		kit.add_box(Vector3((float(i) + 0.5) * width - (length - 0.42) * 0.5, 0.4, -0.06), Vector3(width - 0.03, 0.18, 0.76))
	add_mesh_part("SofaMesh", kit.commit(), LEATHER)
	add_box_collider(Vector3(0.0, 0.47, 0.0), Vector3(length, 0.94, 0.95))
