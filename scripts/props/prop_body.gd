@tool
class_name PropBody
extends StaticBody3D
## Base for generated static props: subclasses describe meshes and box colliders in _build().
## Generated children have no owner, so the editor never writes them into scene files.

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


func add_mesh_part(part_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	add_child(part)
	_generated.append(part)
	return part


func add_box_collider(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	col.shape = box
	col.transform = Transform3D(basis, center)
	add_child(col)
	_generated.append(col)


## Thin box between two points: rails stop bodies but leave gaps for sight and bullets.
func add_bar_collider(from: Vector3, to: Vector3, thickness: float) -> void:
	add_box_collider((from + to) * 0.5, Vector3(thickness, thickness, from.distance_to(to)), MeshKit.basis_along(to - from))
