@tool
class_name ShippingContainer
extends PropBody

enum ColorVariant {
	RUST_RED = 0,
	NAVY_BLUE = 1,
	DIRTY_GREEN = 2,
}

const VARIANT_MATERIALS: Array[StandardMaterial3D] = [
	preload("res://resources/props/mat_container_rust.tres"),
	preload("res://resources/props/mat_container_navy.tres"),
	preload("res://resources/props/mat_container_green.tres"),
]
const RIB_PERIOD: float = 0.3
const RIB_DEPTH: float = 0.055
const POST: float = 0.15
const CASTING: float = 0.2

@export var color_variant: ColorVariant = ColorVariant.RUST_RED:
	set(value):
		color_variant = value
		if _body != null:
			_body.material_override = get_body_material()
## Width, height, length (doors face +Z).
@export var container_size: Vector3 = Vector3(2.44, 2.5, 6.06):
	set(value):
		container_size = value.max(Vector3(1.0, 1.0, 1.0))
		rebuild()

var _body: MeshInstance3D = null


func get_body_material() -> StandardMaterial3D:
	return VARIANT_MATERIALS[color_variant]


func get_body_mesh() -> Mesh:
	return _body.mesh if _body != null else null


func _build() -> void:
	_body = add_mesh_part("BodyMesh", build_mesh(container_size), get_body_material())
	add_box_collider(Vector3(0.0, container_size.y * 0.5, 0.0), container_size)


static func build_mesh(size: Vector3) -> ArrayMesh:
	var key: String = "container_%s" % str(size)
	var cached: ArrayMesh = MeshKit.get_cached(key)
	if cached != null:
		return cached
	var kit: MeshKit = MeshKit.new()
	var half_w: float = size.x * 0.5
	var half_l: float = size.z * 0.5
	var inset: float = 0.03

	# Corrugated side walls, blind end and roof.
	for side: float in [-1.0, 1.0]:
		kit.add_corrugated(
			Vector3(side * (half_w - inset), POST, -half_l + POST), Vector3(0.0, 0.0, size.z - POST * 2.0),
			Vector3(0.0, size.y - POST * 2.0, 0.0), Vector3(side, 0.0, 0.0), RIB_PERIOD, RIB_DEPTH
		)
	kit.add_corrugated(
		Vector3(-half_w + POST, POST, -half_l + inset), Vector3(size.x - POST * 2.0, 0.0, 0.0),
		Vector3(0.0, size.y - POST * 2.0, 0.0), Vector3.FORWARD, RIB_PERIOD, RIB_DEPTH
	)
	kit.add_corrugated(
		Vector3(-half_w + POST * 0.5, size.y - inset, -half_l + POST * 0.5), Vector3(0.0, 0.0, size.z - POST),
		Vector3(size.x - POST, 0.0, 0.0), Vector3.UP, RIB_PERIOD * 1.5, 0.03
	)

	_add_frame(kit, size, half_w, half_l)
	_add_doors(kit, size, half_w, half_l)
	var mesh: ArrayMesh = kit.commit()
	MeshKit.store_cached(key, mesh)
	return mesh


static func _add_frame(kit: MeshKit, size: Vector3, half_w: float, half_l: float) -> void:
	var post_x: float = half_w - POST * 0.5
	var post_z: float = half_l - POST * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.add_box(Vector3(sx * post_x, size.y * 0.5, sz * post_z), Vector3(POST, size.y, POST))
			for y: float in [CASTING * 0.5, size.y - CASTING * 0.5]:
				kit.add_box(
					Vector3(sx * (half_w - CASTING * 0.5), y, sz * (half_l - CASTING * 0.5)),
					Vector3(CASTING, CASTING, CASTING)
				)
	for y: float in [POST * 0.5, size.y - POST * 0.5]:
		for s: float in [-1.0, 1.0]:
			kit.add_box(Vector3(s * (half_w - 0.05), y, 0.0), Vector3(0.09, POST, size.z - POST))
			kit.add_box(Vector3(0.0, y, s * (half_l - 0.05)), Vector3(size.x - POST, POST, 0.09))


static func _add_doors(kit: MeshKit, size: Vector3, half_w: float, half_l: float) -> void:
	var leaf_w: float = half_w - POST - 0.02
	var leaf_h: float = size.y - POST * 2.0
	var door_z: float = half_l - 0.07
	for s: float in [-1.0, 1.0]:
		var center: Vector3 = Vector3(s * (leaf_w * 0.5 + 0.015), size.y * 0.5, door_z)
		kit.add_box(center, Vector3(leaf_w, leaf_h, 0.04))
		for y_frac: float in [-0.3, 0.0, 0.3]:
			kit.add_box(center + Vector3(0.0, leaf_h * y_frac, 0.025), Vector3(leaf_w - 0.12, leaf_h * 0.2, 0.02))
		for rod: float in [0.28, 0.72]:
			var x: float = s * leaf_w * rod
			kit.add_tube(Vector3(x, POST * 0.6, half_l - 0.02), Vector3(x, size.y - POST * 0.6, half_l - 0.02), 0.018, 6)
			kit.add_box(Vector3(x + s * 0.09, size.y * 0.42, half_l - 0.02), Vector3(0.22, 0.035, 0.025))
