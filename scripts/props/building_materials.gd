@tool
class_name BuildingMaterials
extends PropBody
## Pallet with cement bags or a bundle of rebar on blocks: cover on the unfinished floors.

enum Kind {
	CEMENT = 0,
	REBAR = 1,
	BLOCKS = 2,
}

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_wood.tres")
const BAG: StandardMaterial3D = preload("res://resources/materials/mat_concrete.tres")
const STEEL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")

@export var kind: Kind = Kind.CEMENT:
	set(value):
		kind = value
		rebuild()


func _build() -> void:
	var wood: MeshKit = MeshKit.new()
	var load_kit: MeshKit = MeshKit.new()
	match kind:
		Kind.CEMENT:
			_add_pallet(wood)
			for layer: int in range(6):
				for i: int in range(4):
					var turned: bool = layer % 2 == 1
					var x: float = (float(i % 2) - 0.5) * 0.6
					var z: float = (floorf(float(i) * 0.5) - 0.5) * 0.52
					var size: Vector3 = Vector3(0.56, 0.15, 0.48) if not turned else Vector3(0.52, 0.15, 0.5)
					load_kit.add_box(Vector3(x, 0.24 + 0.16 * float(layer), z), size, Basis(Vector3.UP, 0.05 * float((i + layer) % 3 - 1)))
			add_box_collider(Vector3(0.0, 0.58, 0.0), Vector3(1.25, 1.16, 1.1))
		Kind.REBAR:
			for x: float in [-1.4, 0.0, 1.4]:
				wood.add_box(Vector3(x, 0.09, 0.0), Vector3(0.16, 0.18, 0.9))
			for row: int in range(4):
				for i: int in range(9 - row):
					var z: float = (float(i) - float(8 - row) * 0.5) * 0.085
					load_kit.add_tube(Vector3(-2.2, 0.23 + 0.075 * float(row), z), Vector3(2.2, 0.23 + 0.075 * float(row), z), 0.034, 4)
			add_box_collider(Vector3(0.0, 0.26, 0.0), Vector3(4.4, 0.52, 0.85))
		Kind.BLOCKS:
			_add_pallet(wood)
			for layer: int in range(4):
				for i: int in range(6):
					load_kit.add_box(
						Vector3((float(i % 3) - 1.0) * 0.4, 0.3 + 0.27 * float(layer), (floorf(float(i) / 3.0) - 0.5) * 0.5),
						Vector3(0.38, 0.25, 0.48)
					)
			add_box_collider(Vector3(0.0, 0.62, 0.0), Vector3(1.22, 1.24, 1.02))
	add_mesh_part("WoodMesh", wood.commit(), WOOD)
	add_mesh_part("LoadMesh", load_kit.commit(), STEEL if kind == Kind.REBAR else BAG)


static func _add_pallet(kit: MeshKit) -> void:
	for x: float in [-0.52, 0.0, 0.52]:
		kit.add_box(Vector3(x, 0.06, 0.0), Vector3(0.1, 0.12, 1.1))
	for i: int in range(5):
		kit.add_box(Vector3(0.0, 0.14, (float(i) - 2.0) * 0.25), Vector3(1.24, 0.04, 0.15))
