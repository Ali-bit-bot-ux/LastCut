@tool
class_name PanoramaGlass
extends PropBody
## Floor-to-ceiling window along X with thin mullions. Transparent, but stops bodies, sight and bullets.

const FRAME: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_glass_clean.tres")
const THICKNESS: float = 0.12
const PANE: float = 2.2

@export var length: float = 6.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 3.6:
	set(value):
		height = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var frame: MeshKit = MeshKit.new()
	for y: float in [0.06, height - 0.08]:
		frame.add_box(Vector3(0.0, y, 0.0), Vector3(length, 0.14, THICKNESS))
	frame.add_box(Vector3(0.0, 1.0, 0.0), Vector3(length, 0.04, THICKNESS * 0.6))
	var panes: int = maxi(int(roundf(length / PANE)), 1)
	for i: int in range(panes + 1):
		var x: float = lerpf(-half + 0.03, half - 0.03, float(i) / float(panes))
		frame.add_box(Vector3(x, height * 0.5, 0.0), Vector3(0.06, height, THICKNESS))
	add_mesh_part("FrameMesh", frame.commit(), FRAME)
	var glass: MeshKit = MeshKit.new()
	glass.add_quad(Vector3(-half, 0.0, 0.0), Vector3(half, 0.0, 0.0), Vector3(half, height, 0.0), Vector3(-half, height, 0.0), Vector3.BACK, Vector2(length, height))
	add_mesh_part("GlassMesh", glass.commit(), GLASS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, THICKNESS))
