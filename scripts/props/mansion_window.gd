@tool
class_name MansionWindow
extends PropDecor
## Tall mullioned window on a wall, facing +Z. Origin: middle of the sill at wall level.

const FRAME: StandardMaterial3D = preload("res://resources/props/mat_marble.tres")
const LIT: StandardMaterial3D = preload("res://resources/props/mat_window_warm.tres")
const DARK: StandardMaterial3D = preload("res://resources/props/mat_car_glass.tres")
const CURTAIN: StandardMaterial3D = preload("res://resources/props/mat_velvet.tres")

@export var size: Vector2 = Vector2(1.5, 2.4):
	set(value):
		size = value
		rebuild()
@export var is_lit: bool = true:
	set(value):
		is_lit = value
		rebuild()


func _build() -> void:
	var frame: MeshKit = MeshKit.new()
	var half: float = size.x * 0.5
	for side: float in [-1.0, 1.0]:
		frame.add_box(Vector3(side * (half + 0.08), size.y * 0.5, 0.06), Vector3(0.16, size.y + 0.1, 0.12))
	frame.add_box(Vector3(0.0, size.y + 0.12, 0.09), Vector3(size.x + 0.5, 0.2, 0.18))
	frame.add_box(Vector3(0.0, -0.06, 0.12), Vector3(size.x + 0.44, 0.12, 0.26))
	frame.add_box(Vector3(0.0, size.y * 0.5, 0.05), Vector3(0.05, size.y, 0.05))
	for i: int in range(1, 4):
		frame.add_box(Vector3(0.0, size.y * float(i) / 4.0, 0.05), Vector3(size.x, 0.04, 0.05))
	add_part("FrameMesh", frame.commit(), FRAME)
	var pane: MeshKit = MeshKit.new()
	pane.add_box(Vector3(0.0, size.y * 0.5, 0.015), Vector3(size.x, size.y, 0.03))
	add_part("PaneMesh", pane.commit(), LIT if is_lit else DARK)
	if is_lit:
		var curtain: MeshKit = MeshKit.new()
		for side: float in [-1.0, 1.0]:
			curtain.add_box(Vector3(side * (half - 0.16), size.y * 0.5, 0.032), Vector3(0.3, size.y, 0.012))
		add_part("CurtainMesh", curtain.commit(), CURTAIN)
