@tool
class_name FramedPainting
extends PropDecor
## Gilded frame with a dark canvas, on a wall facing +Z. Origin: center of the picture.

const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const CANVAS: StandardMaterial3D = preload("res://resources/props/mat_canvas.tres")

@export var size: Vector2 = Vector2(1.4, 1.0):
	set(value):
		size = value
		rebuild()


func _build() -> void:
	var frame: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		frame.add_box(Vector3(side * size.x * 0.5, 0.0, 0.04), Vector3(0.12, size.y + 0.12, 0.08))
		frame.add_box(Vector3(0.0, side * size.y * 0.5, 0.04), Vector3(size.x + 0.12, 0.12, 0.08))
	add_part("FrameMesh", frame.commit(), GOLD)
	var canvas: MeshKit = MeshKit.new()
	canvas.add_box(Vector3(0.0, 0.0, 0.02), Vector3(size.x, size.y, 0.03))
	add_part("CanvasMesh", canvas.commit(), CANVAS)
