@tool
class_name MetalBarrel
extends PropBody

const MATERIALS: Array[StandardMaterial3D] = [
	preload("res://resources/props/mat_barrel_blue.tres"),
	preload("res://resources/props/mat_container_rust.tres"),
]
const RADIUS: float = 0.32
const HEIGHT: float = 0.95
const SIDES: int = 14

@export_enum("Blue", "Rust") var color_variant: int = 0:
	set(value):
		color_variant = clampi(value, 0, MATERIALS.size() - 1)
		rebuild()


func _build() -> void:
	var mesh: ArrayMesh = MeshKit.get_cached("barrel")
	if mesh == null:
		mesh = _create_mesh()
		MeshKit.store_cached("barrel", mesh)
	add_mesh_part("BarrelMesh", mesh, MATERIALS[color_variant]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, HEIGHT * 0.5, 0.0), Vector3(RADIUS * 1.8, HEIGHT, RADIUS * 1.8))


static func _create_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var wall: float = RADIUS - 0.02
	var profile: Array[Vector2] = [
		Vector2(RADIUS, 0.0), Vector2(RADIUS, 0.04), Vector2(wall, 0.06),
		Vector2(wall, 0.3), Vector2(RADIUS, 0.32), Vector2(RADIUS, 0.35), Vector2(wall, 0.37),
		Vector2(wall, 0.59), Vector2(RADIUS, 0.61), Vector2(RADIUS, 0.64), Vector2(wall, 0.66),
		Vector2(wall, 0.89), Vector2(RADIUS, 0.91), Vector2(RADIUS, HEIGHT),
	]
	for i: int in range(profile.size() - 1):
		kit.add_frustum(
			Vector3(0.0, profile[i].y, 0.0), Vector3(0.0, profile[i + 1].y, 0.0),
			profile[i].x, profile[i + 1].x, SIDES, false
		)
	kit.add_frustum(Vector3(0.0, HEIGHT - 0.06, 0.0), Vector3(0.0, HEIGHT - 0.03, 0.0), wall, wall, SIDES, true)
	kit.add_frustum(Vector3(0.14, HEIGHT - 0.03, 0.0), Vector3(0.14, HEIGHT - 0.005, 0.0), 0.04, 0.04, 6, true)
	# Rim ring between the outer edge and the recessed lid.
	for i: int in range(SIDES):
		var a: float = TAU * float(i) / float(SIDES)
		var b: float = TAU * float(i + 1) / float(SIDES)
		var dir_a: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var dir_b: Vector3 = Vector3(cos(b), 0.0, sin(b))
		var top: Vector3 = Vector3(0.0, HEIGHT, 0.0)
		kit.add_quad(top + dir_a * RADIUS, top + dir_b * RADIUS, top + dir_b * wall, top + dir_a * wall, Vector3.UP)
	return kit.commit()
