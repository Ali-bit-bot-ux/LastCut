@tool
class_name CitySkyline
extends PropDecor
## Ring of towers seen from a roof. One MultiMesh, no colliders. Origin: roof level of our own building.

const CITY: ShaderMaterial = preload("res://resources/props/mat_city.tres")

@export var tower_count: int = 110:
	set(value):
		tower_count = value
		rebuild()
@export var inner_radius: float = 46.0:
	set(value):
		inner_radius = value
		rebuild()
@export var outer_radius: float = 165.0:
	set(value):
		outer_radius = value
		rebuild()
@export var base_y: float = -90.0:
	set(value):
		base_y = value
		rebuild()
## Highest roofs relative to the origin.
@export var max_top: float = 34.0:
	set(value):
		max_top = value
		rebuild()


func _build() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 505
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = kit.commit()
	multi.instance_count = tower_count
	for i: int in range(tower_count):
		var angle: float = TAU * (float(i) + rng.randf_range(-0.4, 0.4)) / float(tower_count) * 5.0
		var distance: float = lerpf(inner_radius, outer_radius, pow(rng.randf(), 0.8))
		var top: float = lerpf(-58.0, max_top, pow(rng.randf(), 1.7))
		var width: Vector2 = Vector2(rng.randf_range(9.0, 21.0), rng.randf_range(9.0, 21.0))
		var basis: Basis = Basis.from_scale(Vector3(width.x, maxf(top - base_y, 8.0), width.y))
		multi.set_instance_transform(i, Transform3D(basis, Vector3(cos(angle) * distance, base_y, sin(angle) * distance)))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Towers"
	node.multimesh = multi
	node.material_override = CITY
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_generated.append(node)
