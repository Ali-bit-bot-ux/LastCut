@tool
class_name CeilingSheet
extends PropDecor
## Coffered ceiling visible only from below, so the overhead switch camera still sees the rooms.
## Origin: center of the ceiling plane.

@export var size: Vector2 = Vector2(10.0, 10.0):
	set(value):
		size = value
		rebuild()
@export var beam_step: float = 3.0:
	set(value):
		beam_step = value
		rebuild()
@export var sheet_material: Material = preload("res://resources/materials/mat_concrete.tres"):
	set(value):
		sheet_material = value
		rebuild()
@export var beam_material: Material = preload("res://resources/props/mat_panel_wood.tres"):
	set(value):
		beam_material = value
		rebuild()


func _build() -> void:
	var half: Vector2 = size * 0.5
	var sheet: MeshKit = MeshKit.new()
	sheet.add_quad(
		Vector3(-half.x, 0.0, -half.y), Vector3(half.x, 0.0, -half.y),
		Vector3(half.x, 0.0, half.y), Vector3(-half.x, 0.0, half.y), Vector3.DOWN
	)
	# Keeps moonlight out although the sheet has no upper side.
	add_part("Sheet", sheet.commit(), sheet_material, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	if beam_step <= 0.0:
		return
	var beams: MeshKit = MeshKit.new()
	for axis: int in range(2):
		var span: float = size[axis]
		var other: float = size[1 - axis]
		var count: int = maxi(int(roundf(span / beam_step)), 1)
		for i: int in range(count + 1):
			var at: float = lerpf(-span * 0.5, span * 0.5, float(i) / float(count))
			var depth: float = 0.22 if axis == 0 else 0.18
			var center: Vector3 = Vector3(at, -depth * 0.5, 0.0) if axis == 0 else Vector3(0.0, -depth * 0.5, at)
			beams.add_box(center, Vector3(0.16, depth, other) if axis == 0 else Vector3(other, depth, 0.16))
	add_part("Beams", beams.commit(), beam_material)
