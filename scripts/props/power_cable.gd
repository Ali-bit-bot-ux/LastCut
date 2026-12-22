@tool
class_name PowerCable
extends Node3D
## Cable bundle along `points` (local space). In group "clue", so Cold Calculation reveals the link.

const CABLE_MATERIAL: StandardMaterial3D = preload("res://resources/props/mat_cable.tres")
const CLAMP_SPACING: float = 1.6

@export var points: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 1.0, 0.0)]):
	set(value):
		points = value
		_rebuild()
@export_range(0.01, 0.1, 0.005) var radius: float = 0.03:
	set(value):
		radius = value
		_rebuild()

var _mesh_instance: MeshInstance3D = null


func _ready() -> void:
	_rebuild()


func get_start_point() -> Vector3:
	return points[0] if not points.is_empty() else Vector3.ZERO


func get_end_point() -> Vector3:
	return points[points.size() - 1] if not points.is_empty() else Vector3.ZERO


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "CableMesh"
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh_instance.material_override = CABLE_MATERIAL
		add_child(_mesh_instance)
	var kit: MeshKit = MeshKit.new()
	for i: int in range(points.size() - 1):
		var from: Vector3 = points[i]
		var to: Vector3 = points[i + 1]
		kit.add_tube(from, to, radius, 6)
		var length: float = from.distance_to(to)
		var clamps: int = int(length / CLAMP_SPACING)
		for c: int in range(1, clamps + 1):
			var pos: Vector3 = from.lerp(to, float(c) / float(clamps + 1))
			kit.add_box(pos, Vector3(radius * 3.4, radius * 3.4, 0.05), MeshKit.basis_along(to - from))
	for i: int in range(1, points.size() - 1):
		kit.add_box(points[i], Vector3.ONE * radius * 2.6)
	_mesh_instance.mesh = kit.commit()
