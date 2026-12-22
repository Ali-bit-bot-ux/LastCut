@tool
class_name MotelBackdrop
extends Node3D
## Night road and pine silhouettes around the yard. Decor only, no collisions.

const ASPHALT: StandardMaterial3D = preload("res://resources/materials/mat_asphalt.tres")
const SILHOUETTE: StandardMaterial3D = preload("res://resources/props/mat_silhouette.tres")
const PINE_COUNT: int = 70

## Half size of the clearing kept free of trees.
@export var clearing: Vector2 = Vector2(25.0, 25.0)


func _ready() -> void:
	var ground: MeshKit = MeshKit.new()
	ground.add_quad(Vector3(-80.0, -0.06, -80.0), Vector3(80.0, -0.06, -80.0), Vector3(80.0, -0.06, 80.0), Vector3(-80.0, -0.06, 80.0), Vector3.UP)
	_add_part("Ground", ground.commit(), ASPHALT)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var pines: MeshKit = MeshKit.new()
	for i: int in range(PINE_COUNT):
		var angle: float = TAU * float(i) / float(PINE_COUNT) + rng.randf_range(-0.03, 0.03)
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		# Distance to the edge of the rectangular clearing along this direction.
		var edge: float = minf(clearing.x / maxf(absf(dir.x), 0.001), clearing.y / maxf(absf(dir.y), 0.001))
		var spot: Vector2 = dir * (edge + rng.randf_range(1.0, 13.0))
		var height: float = rng.randf_range(8.0, 15.0)
		var base: Vector3 = Vector3(spot.x, 0.0, spot.y)
		pines.add_frustum(base, base + Vector3(0.0, height * 0.3, 0.0), 0.25, 0.2, 5, false)
		for tier: int in range(3):
			var low: float = height * (0.18 + 0.25 * float(tier))
			var radius: float = height * (0.2 - 0.045 * float(tier))
			pines.add_frustum(base + Vector3(0.0, low, 0.0), base + Vector3(0.0, low + height * 0.36, 0.0), radius, 0.03, 7, false)
	_add_part("Pines", pines.commit(), SILHOUETTE)


func _add_part(part_name: String, mesh: Mesh, material: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
