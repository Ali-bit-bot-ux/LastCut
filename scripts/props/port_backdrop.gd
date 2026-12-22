@tool
class_name PortBackdrop
extends Node3D
## Decor beyond the south boundary: chain-link fence, apron, container stacks and a crane in fog.
## No collisions. Origin: middle of the south boundary at ground level, scenery goes along +Z.

const SILHOUETTE: StandardMaterial3D = preload("res://resources/props/mat_silhouette.tres")
const FENCE: ShaderMaterial = preload("res://resources/props/mat_chainlink.tres")
const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const ASPHALT: StandardMaterial3D = preload("res://resources/materials/mat_asphalt.tres")
const BEACON: StandardMaterial3D = preload("res://resources/props/mat_beacon.tres")

@export var fence_width: float = 44.0
@export var fence_height: float = 3.4
@export var fence_base: float = 0.8
@export var crane_position: Vector3 = Vector3(9.0, 0.0, 34.0)

var _stack_spots: Array[Vector3] = [
	# x, z, number of tiers
	Vector3(-16.0, 12.0, 3.0), Vector3(-12.9, 12.6, 2.0), Vector3(-7.0, 17.0, 3.0), Vector3(-3.9, 17.4, 3.0),
	Vector3(-0.8, 16.8, 2.0), Vector3(16.0, 14.0, 2.0), Vector3(19.1, 14.5, 3.0), Vector3(22.5, 26.0, 4.0),
]


func _ready() -> void:
	_build_ground()
	_build_fence()
	_build_stacks()
	_build_crane()


func _add_part(part_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _build_ground() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_quad(Vector3(-70.0, -0.02, 0.4), Vector3(70.0, -0.02, 0.4), Vector3(70.0, -0.02, 80.0), Vector3(-70.0, -0.02, 80.0), Vector3.UP)
	_add_part("Apron", kit.commit(), ASPHALT)


func _build_fence() -> void:
	var half: float = fence_width * 0.5
	var top: float = fence_base + fence_height
	var frame: MeshKit = MeshKit.new()
	for y: float in [fence_base + 0.05, top]:
		frame.add_tube(Vector3(-half, y, 0.0), Vector3(half, y, 0.0), 0.03, 5)
	var posts: int = int(fence_width / 2.75)
	for i: int in range(posts + 1):
		var x: float = lerpf(-half, half, float(i) / float(posts))
		frame.add_tube(Vector3(x, fence_base, 0.0), Vector3(x, top, 0.0), 0.045, 6)
		frame.add_tube(Vector3(x, top, 0.0), Vector3(x, top + 0.45, 0.3), 0.025, 4)
	for strand: float in [0.2, 0.42]:
		frame.add_tube(Vector3(-half, top + strand, strand * 0.67), Vector3(half, top + strand, strand * 0.67), 0.01, 3)
	_add_part("FenceFrame", frame.commit(), METAL)
	var net: MeshKit = MeshKit.new()
	net.add_quad(
		Vector3(-half, fence_base, 0.0), Vector3(half, fence_base, 0.0), Vector3(half, top, 0.0), Vector3(-half, top, 0.0),
		Vector3.FORWARD, Vector2(fence_width, fence_height)
	)
	_add_part("FenceNet", net.commit(), FENCE)


func _build_stacks() -> void:
	var size: Vector3 = Vector3(2.44, 2.6, 6.06)
	var transforms: Array[Array] = [[], [], []]
	var index: int = 0
	for spot: Vector3 in _stack_spots:
		for tier: int in range(int(spot.z)):
			var origin: Vector3 = Vector3(spot.x + 0.12 * float(tier % 2), size.y * float(tier), spot.y)
			transforms[index % 3].append(Transform3D(Basis.IDENTITY, origin))
			index += 1
	for variant: int in range(3):
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = ShippingContainer.build_mesh(size)
		multi.instance_count = transforms[variant].size()
		for i: int in range(multi.instance_count):
			multi.set_instance_transform(i, transforms[variant][i] as Transform3D)
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.name = "Stacks%d" % variant
		node.multimesh = multi
		node.material_override = ShippingContainer.VARIANT_MATERIALS[variant]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## Level-luffing dock crane: portal legs, cabin, lattice jib.
func _build_crane() -> void:
	var kit: MeshKit = MeshKit.new()
	var o: Vector3 = crane_position
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.add_beam(o + Vector3(sx * 3.4, 0.0, sz * 3.0), o + Vector3(sx * 1.5, 8.5, sz * 1.5), 0.55, 0.55)
		kit.add_beam(o + Vector3(sx * 2.6, 3.5, -2.5), o + Vector3(sx * 2.6, 3.5, 2.5), 0.3, 0.3)
	kit.add_beam(o + Vector3(-2.6, 3.5, -2.4), o + Vector3(2.6, 3.5, -2.4), 0.3, 0.3)
	kit.add_box(o + Vector3(0.0, 8.8, 0.0), Vector3(4.2, 0.7, 4.0))
	kit.add_box(o + Vector3(-0.9, 10.7, 0.0), Vector3(4.6, 3.2, 3.0))
	kit.add_box(o + Vector3(1.9, 10.2, -1.2), Vector3(1.3, 1.8, 1.4))
	kit.add_box(o + Vector3(-3.6, 11.0, 0.0), Vector3(1.6, 2.0, 2.6))
	var jib_foot: Vector3 = o + Vector3(1.2, 12.0, 0.0)
	var jib_tip: Vector3 = o + Vector3(10.5, 23.0, 0.0)
	var mast_top: Vector3 = o + Vector3(-1.4, 18.0, 0.0)
	for sz: float in [-1.0, 1.0]:
		var side: Vector3 = Vector3(0.0, 0.0, sz * 0.7)
		kit.add_beam(jib_foot + side, jib_tip, 0.25, 0.25)
		kit.add_beam(jib_foot + side + Vector3(-1.0, 1.0, 0.0), jib_tip + Vector3(-0.3, 0.5, 0.0), 0.2, 0.2)
		kit.add_beam(o + Vector3(0.4, 12.0, sz), mast_top, 0.3, 0.3)
		kit.add_beam(o + Vector3(-2.8, 12.0, sz), mast_top, 0.3, 0.3)
		for i: int in range(8):
			var t: float = float(i) / 8.0
			var low: Vector3 = (jib_foot + side).lerp(jib_tip, t + 0.06)
			var high: Vector3 = (jib_foot + side + Vector3(-1.0, 1.0, 0.0)).lerp(jib_tip + Vector3(-0.3, 0.5, 0.0), t)
			kit.add_beam(low, high, 0.12, 0.12)
	kit.add_beam(mast_top, jib_foot.lerp(jib_tip, 0.7), 0.12, 0.12)
	kit.add_beam(jib_tip, jib_tip + Vector3(3.2, -2.4, 0.0), 0.3, 0.3)
	kit.add_beam(jib_tip + Vector3(3.2, -2.4, 0.0), jib_tip + Vector3(3.2, -11.0, 0.0), 0.07, 0.07)
	_add_part("Crane", kit.commit(), SILHOUETTE)

	var lamps: MeshKit = MeshKit.new()
	for spot: Vector3 in [Vector3(-3.6, 12.3, -1.4), Vector3(1.9, 11.4, -2.0), Vector3(10.5, 23.4, 0.0), Vector3(-9.0, 7.6, -4.0), Vector3(13.0, 7.2, -6.0)]:
		lamps.add_box(o + spot, Vector3.ONE * 0.4, Basis(Vector3(1.0, 1.0, 0.0).normalized(), 0.7))
	_add_part("Beacons", lamps.commit(), BEACON)
