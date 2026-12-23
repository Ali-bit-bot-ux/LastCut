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
	kit.add_bevel_box(Vector3(0.0, 0.2, 0.0), Vector3(length, 0.24, 0.93), 0.04)
	kit.add_bevel_box(Vector3(0.0, 0.6, 0.39), Vector3(length, 0.64, 0.18), 0.07, Basis(Vector3.RIGHT, 0.12))
	for side: float in [-1.0, 1.0]:
		kit.add_bevel_box(Vector3(side * (length * 0.5 - 0.11), 0.44, -0.01), Vector3(0.22, 0.42, 0.95), 0.085)
	var inner: float = length - 0.44
	var seats: int = maxi(int(length / 0.85), 1)
	var width: float = inner / float(seats)
	for i: int in range(seats):
		var x: float = (float(i) + 0.5) * width - inner * 0.5
		kit.add_bevel_box(Vector3(x, 0.41, -0.08), Vector3(width - 0.012, 0.19, 0.78), 0.075)
		kit.add_bevel_box(Vector3(x, 0.68, 0.25), Vector3(width - 0.012, 0.42, 0.17), 0.075, Basis(Vector3.RIGHT, 0.16))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.38, 0.38]:
			kit.add_frustum(Vector3(x * (length * 0.5 - 0.12), 0.1, z), Vector3(x * (length * 0.5 - 0.12), 0.0, z), 0.032, 0.02, 10, true)
	add_mesh_part("SofaMesh", kit.commit(), LEATHER)
	add_box_collider(Vector3(0.0, 0.47, 0.0), Vector3(length, 0.94, 0.95))
