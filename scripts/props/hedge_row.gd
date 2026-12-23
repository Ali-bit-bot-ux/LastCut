@tool
class_name HedgeRow
extends PropBody
## Clipped hedge along X: a lumpy green body with twigs sticking out. Crouch cover by default.

const LEAVES: StandardMaterial3D = preload("res://resources/props/mat_hedge.tres")
const STEP: float = 0.16
const TWIGS_PER_METER: int = 46

@export var length: float = 4.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 1.1:
	set(value):
		height = value
		rebuild()
@export var depth: float = 0.8:
	set(value):
		depth = value
		rebuild()


func _build() -> void:
	var key: String = "hedge_%.2f_%.2f_%.2f" % [length, height, depth]
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		var kit: MeshKit = MeshKit.new()
		_add_leaves(kit)
		mesh = kit.commit()
		MeshKit.store_cached(key, mesh)
	add_mesh_part("LeafMesh", mesh, LEAVES)
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, depth))


func _add_leaves(kit: MeshKit) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(length * 100.0)
	var half: Vector2 = Vector2(depth * 0.5, height)
	var outline: Array[Vector2] = [
		Vector2(-0.92, 0.0), Vector2(-1.0, 0.18), Vector2(-1.0, 0.4), Vector2(-0.99, 0.62), Vector2(-0.97, 0.84), Vector2(-0.8, 0.97),
		Vector2(-0.4, 1.0), Vector2(0.0, 1.0), Vector2(0.4, 1.0), Vector2(0.8, 0.97), Vector2(0.97, 0.84), Vector2(0.99, 0.62),
		Vector2(1.0, 0.4), Vector2(1.0, 0.18), Vector2(0.92, 0.0),
	]
	var sections: Array[PackedVector3Array] = []
	var steps: int = maxi(int(length / STEP), 2)
	for i: int in range(steps + 1):
		var x: float = lerpf(-0.5, 0.5, float(i) / float(steps)) * length
		# Rounded ends.
		var taper: float = 0.86 if i == 0 or i == steps else 1.0
		var section: PackedVector3Array = PackedVector3Array()
		for point: Vector2 in outline:
			var lump: Vector3 = Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.045, 0.02), rng.randf_range(-0.035, 0.035))
			section.append(Vector3(x, point.y * half.y * (0.94 + 0.06 * taper), point.x * half.x * taper) + (lump if point.y > 0.0 else Vector3.ZERO))
		sections.append(section)
	kit.add_loft(sections, false, 80.0)
	for tip: int in [0, steps]:
		for j: int in range(1, outline.size() - 1):
			kit.add_triangle(sections[tip][0], sections[tip][j], sections[tip][j + 1], Vector3.LEFT if tip == 0 else Vector3.RIGHT)
	for _i: int in range(int(length * float(TWIGS_PER_METER))):
		var section: PackedVector3Array = sections[rng.randi_range(1, steps - 1)]
		var root: Vector3 = section[rng.randi_range(1, outline.size() - 2)]
		var out: Vector3 = (root - Vector3(root.x, height * 0.55, 0.0)).normalized()
		var side: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6), rng.randf_range(-1.0, 1.0)).normalized() * 0.026
		var tip_point: Vector3 = root + (out + side * 9.0).normalized() * rng.randf_range(0.05, 0.12)
		kit.add_triangle(root - side, root + side, tip_point, out)
		kit.add_smooth_triangle(root - side, root + side, tip_point, -out, -out, -out)
