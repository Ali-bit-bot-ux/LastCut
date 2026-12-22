@tool
class_name ChainFence
extends PropBody
## Chain-link fence along X, centered on the origin. Solid: marks the edge of the playable yard.

const NET: ShaderMaterial = preload("res://resources/props/mat_chainlink.tres")
const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const COLLIDER_HEIGHT: float = 8.0

@export var length: float = 10.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 3.0:
	set(value):
		height = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var frame: MeshKit = MeshKit.new()
	for y: float in [0.08, height]:
		frame.add_tube(Vector3(-half, y, 0.0), Vector3(half, y, 0.0), 0.03, 5)
	var posts: int = maxi(int(length / 2.8), 1)
	for i: int in range(posts + 1):
		var x: float = lerpf(-half, half, float(i) / float(posts))
		frame.add_tube(Vector3(x, 0.0, 0.0), Vector3(x, height + 0.05, 0.0), 0.045, 6)
	add_mesh_part("FrameMesh", frame.commit(), METAL)
	var net: MeshKit = MeshKit.new()
	net.add_quad(
		Vector3(-half, 0.0, 0.0), Vector3(half, 0.0, 0.0), Vector3(half, height, 0.0), Vector3(-half, height, 0.0),
		Vector3.BACK, Vector2(length, height)
	)
	add_mesh_part("NetMesh", net.commit(), NET).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Taller than the net: nobody jumps out of the level.
	add_box_collider(Vector3(0.0, COLLIDER_HEIGHT * 0.5, 0.0), Vector3(length, COLLIDER_HEIGHT, 0.2))
