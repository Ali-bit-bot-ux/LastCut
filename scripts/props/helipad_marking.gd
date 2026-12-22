@tool
class_name HelipadMarking
extends PropDecor
## Painted circle with an H. Origin: center of the pad, slightly above the slab.

const PAINT: StandardMaterial3D = preload("res://resources/props/mat_pad_paint.tres")

@export var radius: float = 4.6:
	set(value):
		radius = value
		rebuild()


func _build() -> void:
	var kit: MeshKit = MeshKit.new()
	var segments: int = 40
	for i: int in range(segments):
		var a: float = TAU * float(i) / float(segments)
		var b: float = TAU * float(i + 1) / float(segments)
		var da: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var db: Vector3 = Vector3(cos(b), 0.0, sin(b))
		kit.add_quad(da * (radius - 0.28), db * (radius - 0.28), db * radius, da * radius, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		_add_bar(kit, Vector3(side * 0.9, 0.0, 0.0), Vector2(0.42, 3.0))
	_add_bar(kit, Vector3.ZERO, Vector2(1.5, 0.42))
	add_part("PaintMesh", kit.commit(), PAINT)


static func _add_bar(kit: MeshKit, center: Vector3, size: Vector2) -> void:
	var half: Vector2 = size * 0.5
	kit.add_quad(
		center + Vector3(-half.x, 0.0, -half.y), center + Vector3(half.x, 0.0, -half.y),
		center + Vector3(half.x, 0.0, half.y), center + Vector3(-half.x, 0.0, half.y), Vector3.UP
	)
