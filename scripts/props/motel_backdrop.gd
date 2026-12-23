@tool
class_name MotelBackdrop
extends Node3D
## Night road and pine silhouettes around the yard. Decor only, no collisions.

const ASPHALT: StandardMaterial3D = preload("res://resources/materials/mat_asphalt.tres")
const NEEDLES: StandardMaterial3D = preload("res://resources/props/mat_pine.tres")
const PINE_COUNT: int = 96
const BRANCHES: int = 7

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
		var spot: Vector2 = dir * (edge + rng.randf_range(1.0, 15.0))
		var height: float = rng.randf_range(8.0, 15.0)
		var base: Vector3 = Vector3(spot.x, 0.0, spot.y)
		_add_pine(pines, base, height, rng)
	_add_part("Pines", pines.commit(), NEEDLES)


## Trunk with drooping rings of branches; every other tip is short, so the outline is ragged.
static func _add_pine(kit: MeshKit, base: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	kit.add_frustum(base, base + Vector3(0.0, height * 0.92, 0.0), height * 0.022, height * 0.004, 5, false)
	var tiers: int = int(height * 0.85)
	for tier: int in range(tiers):
		var t: float = float(tier) / float(tiers)
		var top: float = height * (0.2 + 0.8 * t) + height * 0.1
		var reach: float = height * 0.19 * pow(1.0 - t, 0.85) * rng.randf_range(0.85, 1.12) + 0.12
		var apex: Vector3 = base + Vector3(0.0, minf(top, height * 1.02), 0.0)
		var turn: float = rng.randf() * TAU
		var rim: Array[Vector3] = []
		for i: int in range(BRANCHES * 2):
			var angle: float = turn + TAU * float(i) / float(BRANCHES * 2)
			var out: float = reach * (rng.randf_range(0.85, 1.15) if i % 2 == 0 else 0.5)
			var droop: float = height * 0.1 + out * (0.42 if i % 2 == 0 else 0.2)
			rim.append(apex + Vector3(cos(angle) * out, -droop, sin(angle) * out))
		for i: int in range(rim.size()):
			var a: Vector3 = rim[i]
			var b: Vector3 = rim[(i + 1) % rim.size()]
			var middle: Vector3 = (a + b) * 0.5 - apex
			kit.add_triangle(apex, a, b, Vector3(middle.x, reach * 0.8, middle.z).normalized())


func _add_part(part_name: String, mesh: Mesh, material: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
