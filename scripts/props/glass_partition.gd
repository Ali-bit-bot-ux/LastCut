@tool
class_name GlassPartition
extends PropBody
## Office wall along X: steel dado, mullions and dirty translucent panes. One box collider.

const FRAME: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_glass_dirty.tres")
const THICKNESS: float = 0.14
const DADO: float = 0.85

@export var length: float = 6.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 2.8:
	set(value):
		height = value
		rebuild()


func _build() -> void:
	var half: float = length * 0.5
	var frame: MeshKit = MeshKit.new()
	frame.add_box(Vector3(0.0, DADO * 0.5, 0.0), Vector3(length, DADO, 0.07))
	for y: float in [0.05, DADO, height * 0.72, height - 0.06]:
		frame.add_box(Vector3(0.0, y, 0.0), Vector3(length, 0.1, THICKNESS))
	var panes: int = maxi(int(roundf(length / 1.3)), 1)
	for i: int in range(panes + 1):
		var x: float = lerpf(-half + 0.04, half - 0.04, float(i) / float(panes))
		frame.add_box(Vector3(x, height * 0.5, 0.0), Vector3(0.08, height, THICKNESS))
	add_mesh_part("FrameMesh", frame.commit(), FRAME)

	var glass: MeshKit = MeshKit.new()
	glass.add_quad(
		Vector3(-half, DADO, 0.0), Vector3(half, DADO, 0.0), Vector3(half, height, 0.0), Vector3(-half, height, 0.0),
		Vector3.BACK, Vector2(length, height - DADO)
	)
	var pane: MeshInstance3D = add_mesh_part("GlassMesh", glass.commit(), GLASS)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, THICKNESS))
