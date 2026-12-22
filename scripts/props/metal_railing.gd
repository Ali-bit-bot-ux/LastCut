@tool
class_name MetalRailing
extends PropBody
## Catwalk railing along X, centered on the origin at deck level, with a steel fascia below.

const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const HEIGHT: float = 1.0

@export var length: float = 6.0:
	set(value):
		length = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var kit: MeshKit = MeshKit.new()
	for height: float in [HEIGHT, HEIGHT * 0.5]:
		var from: Vector3 = Vector3(-half, height, 0.0)
		var to: Vector3 = Vector3(half, height, 0.0)
		kit.add_tube(from, to, 0.03, 6)
		add_bar_collider(from, to, 0.08)
	kit.add_box(Vector3(0.0, 0.08, 0.0), Vector3(length, 0.16, 0.02))
	add_box_collider(Vector3(0.0, 0.08, 0.0), Vector3(length, 0.16, 0.06))
	# I-beam hiding the deck edge.
	kit.add_box(Vector3(0.0, -0.2, 0.22), Vector3(length, 0.46, 0.04))
	for y: float in [-0.43, 0.02]:
		kit.add_box(Vector3(0.0, y, 0.2), Vector3(length, 0.04, 0.2))
	var posts: int = maxi(int(roundf(length / 1.6)), 1)
	for i: int in range(posts + 1):
		var x: float = lerpf(-half + 0.03, half - 0.03, float(i) / float(posts))
		kit.add_box(Vector3(x, HEIGHT * 0.5, 0.0), Vector3(0.05, HEIGHT, 0.05))
	add_mesh_part("RailingMesh", kit.commit(), METAL)
