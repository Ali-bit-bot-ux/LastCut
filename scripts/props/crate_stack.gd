@tool
class_name CrateStack
extends PropBody

enum Layout {
	SINGLE = 0,
	TOWER = 1,
	PYRAMID = 2,
	PALLET = 3,
}

const WOOD_MATERIAL: StandardMaterial3D = preload("res://resources/props/mat_wood.tres")
const PALLET_HEIGHT: float = 0.16

@export var layout: Layout = Layout.SINGLE:
	set(value):
		layout = value
		rebuild()
@export_range(0.5, 1.6, 0.05) var crate_size: float = 1.0:
	set(value):
		crate_size = value
		rebuild()


func _build() -> void:
	var key: String = "crates_%d_%.2f" % [layout, crate_size]
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	var kit: MeshKit = MeshKit.new() if mesh == null else null
	var s: float = crate_size
	match layout:
		Layout.SINGLE:
			_add_crate(kit, Vector3.ZERO, s, 0.0)
		Layout.TOWER:
			_add_crate(kit, Vector3.ZERO, s, 0.0)
			_add_crate(kit, Vector3(s * 0.04, s, -s * 0.03), s * 0.86, 0.2)
		Layout.PYRAMID:
			_add_crate(kit, Vector3(-s * 0.53, 0.0, 0.0), s, 0.0)
			_add_crate(kit, Vector3(s * 0.53, 0.0, s * 0.05), s, 0.05)
			_add_crate(kit, Vector3(-s * 0.08, s, 0.0), s * 0.9, -0.14)
		Layout.PALLET:
			_add_pallet(kit, s * 1.35)
			_add_crate(kit, Vector3(0.0, PALLET_HEIGHT, 0.0), s, 0.08)
	if kit != null:
		mesh = kit.commit()
		MeshKit.store_cached(key, mesh)
	add_mesh_part("CrateMesh", mesh, WOOD_MATERIAL)


func _add_crate(kit: MeshKit, base: Vector3, size: float, yaw: float) -> void:
	var basis: Basis = Basis(Vector3.UP, yaw)
	var center: Vector3 = base + Vector3(0.0, size * 0.5, 0.0)
	add_box_collider(center, Vector3.ONE * size, basis)
	if kit == null:
		return
	var plank: float = size * 0.13
	var thick: float = size * 0.035
	var core: float = size - thick * 2.0
	kit.add_box(center, Vector3.ONE * core, basis)
	var bevel: float = size * 0.012
	# Framed planks with one diagonal brace on each vertical face.
	for face: int in range(4):
		var face_basis: Basis = basis * Basis(Vector3.UP, PI * 0.5 * float(face))
		var origin: Vector3 = center + face_basis * Vector3(0.0, 0.0, (size - thick) * 0.5)
		for y: float in [-1.0, 1.0]:
			kit.add_bevel_box(origin + face_basis * Vector3(0.0, y * (size - plank) * 0.5, 0.0), Vector3(size, plank, thick), bevel, face_basis)
		for x: float in [-1.0, 1.0]:
			kit.add_bevel_box(origin + face_basis * Vector3(x * (size - plank) * 0.5, 0.0, 0.0), Vector3(plank, size - plank * 2.0, thick), bevel, face_basis)
		var span: float = size - plank * 2.0
		kit.add_bevel_box(origin - face_basis * Vector3(0.0, 0.0, thick * 0.15), Vector3(plank, span * 1.28, thick * 0.7), bevel, face_basis * Basis(Vector3.BACK, PI * 0.25))
	for x: float in [-1.0, 1.0]:
		kit.add_bevel_box(center + basis * Vector3(x * (size - plank) * 0.5, (size - thick) * 0.5, 0.0), Vector3(plank, thick, size), bevel, basis)


func _add_pallet(kit: MeshKit, size: float) -> void:
	add_box_collider(Vector3(0.0, PALLET_HEIGHT * 0.5, 0.0), Vector3(size, PALLET_HEIGHT, size))
	if kit == null:
		return
	for i: int in range(3):
		var x: float = (float(i) - 1.0) * (size - 0.1) * 0.5
		kit.add_box(Vector3(x, 0.06, 0.0), Vector3(0.1, 0.12, size))
	for i: int in range(6):
		var z: float = lerpf(-0.5, 0.5, float(i) / 5.0) * (size - 0.14)
		kit.add_box(Vector3(0.0, 0.14, z), Vector3(size, 0.04, 0.14))
