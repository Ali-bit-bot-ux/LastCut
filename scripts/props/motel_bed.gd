@tool
class_name MotelBed
extends PropBody
## Cheap double bed with a nightstand, headboard towards -Z.

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_wood.tres")


func _build() -> void:
	var wood: MeshKit = MeshKit.new()
	wood.add_box(Vector3(0.0, 0.15, 0.0), Vector3(1.6, 0.3, 2.0))
	wood.add_box(Vector3(0.0, 0.55, -1.03), Vector3(1.7, 1.1, 0.06))
	wood.add_box(Vector3(1.15, 0.28, -0.8), Vector3(0.5, 0.56, 0.42))
	add_mesh_part("FrameMesh", wood.commit(), WOOD)
	var linen: MeshKit = MeshKit.new()
	linen.add_box(Vector3(0.0, 0.4, 0.0), Vector3(1.55, 0.2, 1.95))
	for x: float in [-0.38, 0.38]:
		linen.add_box(Vector3(x, 0.55, -0.7), Vector3(0.62, 0.12, 0.4), Basis(Vector3.RIGHT, 0.12))
	add_mesh_part("LinenMesh", linen.commit(), _cloth(Color(0.5, 0.47, 0.42)))
	var blanket: MeshKit = MeshKit.new()
	blanket.add_box(Vector3(0.0, 0.42, 0.35), Vector3(1.62, 0.2, 1.3))
	add_mesh_part("BlanketMesh", blanket.commit(), _cloth(Color(0.3, 0.1, 0.09)))
	add_box_collider(Vector3(0.0, 0.27, 0.0), Vector3(1.65, 0.54, 2.1))
	add_box_collider(Vector3(1.15, 0.28, -0.8), Vector3(0.5, 0.56, 0.42))


func _cloth(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	return mat
