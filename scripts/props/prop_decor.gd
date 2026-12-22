@tool
class_name PropDecor
extends Node3D
## Base for generated decor without colliders. Same rules as PropBody.

var _generated: Array[Node] = []


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	for node: Node in _generated:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_generated.clear()
	_build()


func _build() -> void:
	pass


func add_part(part_name: String, mesh: Mesh, material: Material, casts_shadow: bool = false) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	if not casts_shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_generated.append(part)
	return part
