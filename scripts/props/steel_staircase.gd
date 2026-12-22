@tool
class_name SteelStaircase
extends PropBody
## Steel stairs climbing along -Z from the origin. Bodies walk on one smooth tilted box, not on steps.

const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const RAMP_THICKNESS: float = 0.2
const RAIL_HEIGHT: float = 1.0
const STEP_RISE: float = 0.2

@export var width: float = 3.0:
	set(value):
		width = value
		rebuild()
@export var run_length: float = 9.6:
	set(value):
		run_length = value
		rebuild()
@export var rise_height: float = 3.6:
	set(value):
		rise_height = value
		rebuild()


func _build() -> void:
	var foot: Vector3 = Vector3.ZERO
	var head: Vector3 = Vector3(0.0, rise_height, -run_length)
	var basis: Basis = MeshKit.basis_along(head - foot)
	var slope_normal: Vector3 = basis.y
	add_box_collider(
		(foot + head) * 0.5 - slope_normal * RAMP_THICKNESS * 0.5,
		Vector3(width, RAMP_THICKNESS, foot.distance_to(head)), basis
	)
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = Vector3(side * (width * 0.5 - 0.04), 0.0, 0.0)
		for height: float in [RAIL_HEIGHT, RAIL_HEIGHT * 0.5]:
			var lift: Vector3 = edge + Vector3(0.0, height, 0.0)
			add_bar_collider(foot + lift, head + lift, 0.07)

	var key: String = "stairs_%.2f_%.2f_%.2f" % [width, run_length, rise_height]
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		mesh = _create_mesh(foot, head)
		MeshKit.store_cached(key, mesh)
	add_mesh_part("StairMesh", mesh, METAL)


func _create_mesh(foot: Vector3, head: Vector3) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var steps: int = maxi(int(roundf(rise_height / STEP_RISE)), 1)
	var tread: float = run_length / float(steps)
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var center: Vector3 = foot.lerp(head, t)
		# Grating look: three slats per tread.
		for slat: float in [-0.33, 0.0, 0.33]:
			kit.add_box(center + Vector3(0.0, -0.01, slat * tread), Vector3(width - 0.12, 0.035, tread * 0.27))
		kit.add_box(center + Vector3(0.0, -0.03, tread * 0.47), Vector3(width - 0.12, 0.07, 0.025))
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = Vector3(side * (width * 0.5 - 0.04), 0.0, 0.0)
		kit.add_beam(foot + edge + Vector3(0.0, -0.05, 0.0), head + edge + Vector3(0.0, -0.05, 0.0), 0.07, 0.3)
		for height: float in [RAIL_HEIGHT, RAIL_HEIGHT * 0.5]:
			var lift: Vector3 = edge + Vector3(0.0, height, 0.0)
			kit.add_tube(foot + lift, head + lift, 0.028, 6)
		var posts: int = maxi(int(run_length / 1.6), 1)
		for i: int in range(posts + 1):
			var base: Vector3 = (foot + edge).lerp(head + edge, float(i) / float(posts))
			kit.add_box(base + Vector3(0.0, RAIL_HEIGHT * 0.5, 0.0), Vector3(0.05, RAIL_HEIGHT, 0.05))
	return kit.commit()
