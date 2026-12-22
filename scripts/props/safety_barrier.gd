@tool
class_name SafetyBarrier
extends PropBody
## Construction edge protection along X: scaffold tubes and an orange net. Nobody falls off the building.

const TUBE: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const NET: ShaderMaterial = preload("res://resources/props/mat_safety_net.tres")
const NET_HEIGHT: float = 1.5

@export var length: float = 8.0:
	set(value):
		length = value
		rebuild()
## Height of the invisible wall above the net.
@export var collider_height: float = 7.0:
	set(value):
		collider_height = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var tubes: MeshKit = MeshKit.new()
	for y: float in [0.12, 0.8, NET_HEIGHT]:
		tubes.add_tube(Vector3(-half, y, 0.0), Vector3(half, y, 0.0), 0.028, 5)
	var posts: int = maxi(int(roundf(length / 2.4)), 1)
	for i: int in range(posts + 1):
		var x: float = lerpf(-half + 0.03, half - 0.03, float(i) / float(posts))
		tubes.add_tube(Vector3(x, 0.0, 0.0), Vector3(x, NET_HEIGHT + 0.12, 0.0), 0.034, 6)
	add_mesh_part("TubeMesh", tubes.commit(), TUBE)
	var net: MeshKit = MeshKit.new()
	net.add_quad(Vector3(-half, 0.1, 0.03), Vector3(half, 0.1, 0.03), Vector3(half, NET_HEIGHT, 0.03), Vector3(-half, NET_HEIGHT, 0.03), Vector3.BACK, Vector2(length, NET_HEIGHT))
	add_mesh_part("NetMesh", net.commit(), NET).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, collider_height * 0.5, 0.0), Vector3(length, collider_height, 0.16))
