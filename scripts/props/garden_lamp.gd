@tool
class_name GardenLamp
extends PropBody
## Cast-iron lantern on a post. The light itself belongs to the location.

const IRON: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const GLOW: StandardMaterial3D = preload("res://resources/props/mat_candle.tres")

@export var height: float = 3.6:
	set(value):
		height = value
		rebuild()


func _build() -> void:
	var iron: MeshKit = MeshKit.new()
	iron.add_frustum(Vector3.ZERO, Vector3(0.0, 0.5, 0.0), 0.17, 0.08, 8, false)
	iron.add_frustum(Vector3(0.0, 0.5, 0.0), Vector3(0.0, height, 0.0), 0.055, 0.04, 8, false)
	iron.add_frustum(Vector3(0.0, height, 0.0), Vector3(0.0, height + 0.08, 0.0), 0.06, 0.17, 6, true)
	iron.add_frustum(Vector3(0.0, height + 0.5, 0.0), Vector3(0.0, height + 0.72, 0.0), 0.24, 0.02, 6, true)
	for i: int in range(6):
		var angle: float = TAU * float(i) / 6.0
		var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		iron.add_beam(dir * 0.16 + Vector3(0.0, height + 0.06, 0.0), dir * 0.22 + Vector3(0.0, height + 0.5, 0.0), 0.02, 0.02)
	add_mesh_part("IronMesh", iron.commit(), IRON)
	var glow: MeshKit = MeshKit.new()
	glow.add_frustum(Vector3(0.0, height + 0.09, 0.0), Vector3(0.0, height + 0.46, 0.0), 0.11, 0.15, 6, true)
	add_mesh_part("GlowMesh", glow.commit(), GLOW).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(0.24, height, 0.24))
