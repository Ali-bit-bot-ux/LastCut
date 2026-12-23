@tool
class_name InteractableTrim
extends PropDecor
## Details laid over the plain boxes of interactive objects. The boxes keep their own materials and stay
## the parts that gameplay moves or hides, so the trim is always a child of such a part.

enum Kind {
	CASE = 0,
	SAFE_BODY = 1,
	SAFE_DOOR = 2,
	PANEL = 3,
	DOOR = 4,
}

const LEATHER: StandardMaterial3D = preload("res://resources/props/mat_leather.tres")
const STEEL: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const CHROME: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const RUST: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")

@export var kind: Kind = Kind.CASE:
	set(value):
		kind = value
		rebuild()


func _build() -> void:
	match kind:
		Kind.CASE:
			_build_case()
		Kind.SAFE_BODY:
			_build_safe_body()
		Kind.SAFE_DOOR:
			_build_safe_door()
		Kind.PANEL:
			_build_panel()
		Kind.DOOR:
			_build_door()


## Reinforced briefcase around a golden core, which stays visible as the seam of the lid.
func _build_case() -> void:
	var shell: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		shell.add_bevel_box(Vector3(0.0, side * 0.118, 0.0), Vector3(0.75, 0.226, 0.45), 0.03)
		for x: float in [-0.2, 0.2]:
			shell.add_bevel_box(Vector3(x, side * 0.118, 0.0), Vector3(0.05, 0.236, 0.462), 0.012)
	for x: float in [-0.085, 0.085]:
		shell.add_beam(Vector3(x, 0.225, 0.0), Vector3(x, 0.29, 0.0), 0.022, 0.03)
	shell.add_bevel_box(Vector3(0.0, 0.295, 0.0), Vector3(0.21, 0.032, 0.04), 0.014)
	add_part("Shell", shell.commit(), LEATHER, true)
	var metal: MeshKit = MeshKit.new()
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				metal.add_bevel_box(Vector3(x * 0.352, y * 0.208, z * 0.204), Vector3(0.062, 0.062, 0.062), 0.022)
		metal.add_bevel_box(Vector3(x * 0.2, 0.0, 0.232), Vector3(0.07, 0.09, 0.02), 0.007)
		metal.add_bevel_box(Vector3(x * 0.2, 0.012, 0.245), Vector3(0.036, 0.05, 0.014), 0.005)
	add_part("Fittings", metal.commit(), GOLD)


func _build_safe_body() -> void:
	var kit: MeshKit = MeshKit.new()
	# Frame around the opening, a plinth and hinges. Origin: middle of the body.
	for side: float in [-1.0, 1.0]:
		kit.add_bevel_box(Vector3(side * 0.436, 0.0, 0.375), Vector3(0.085, 1.1, 0.06), 0.014)
		kit.add_bevel_box(Vector3(0.0, side * 0.508, 0.375), Vector3(0.95, 0.085, 0.06), 0.014)
		kit.add_bevel_box(Vector3(side * 0.478, 0.0, 0.0), Vector3(0.012, 0.86, 0.5), 0.005)
	kit.add_bevel_box(Vector3(0.0, -0.525, 0.0), Vector3(0.99, 0.06, 0.79), 0.015)
	kit.add_bevel_box(Vector3(0.0, 0.552, 0.0), Vector3(0.97, 0.03, 0.77), 0.012)
	add_part("Frame", kit.commit(), STEEL, true)
	var chrome: MeshKit = MeshKit.new()
	for y: float in [-0.32, 0.32]:
		chrome.add_frustum(Vector3(-0.41, y - 0.07, 0.43), Vector3(-0.41, y + 0.07, 0.43), 0.022, 0.022, 12, true)
	add_part("Hinges", chrome.commit(), CHROME)


## Steel slab with a golden border, combination dial and a wheel. Origin: middle of the door.
func _build_safe_door() -> void:
	var slab: MeshKit = MeshKit.new()
	slab.add_bevel_box(Vector3(0.0, 0.0, 0.035), Vector3(0.7, 0.86, 0.05), 0.016)
	slab.add_bevel_box(Vector3(0.0, 0.0, 0.058), Vector3(0.56, 0.72, 0.03), 0.014)
	add_part("Slab", slab.commit(), STEEL)
	var chrome: MeshKit = MeshKit.new()
	var dial: Vector3 = Vector3(-0.1, 0.15, 0.072)
	chrome.add_frustum(dial, dial + Vector3(0.0, 0.0, 0.012), 0.092, 0.092, 28, true)
	chrome.add_frustum(dial + Vector3(0.0, 0.0, 0.012), dial + Vector3(0.0, 0.0, 0.045), 0.05, 0.042, 24, true)
	for i: int in range(20):
		var tick: Vector2 = Vector2.from_angle(TAU * float(i) / 20.0)
		var length: float = 0.018 if i % 5 == 0 else 0.01
		chrome.add_beam(dial + Vector3(tick.x, tick.y, 0.0) * 0.086 + Vector3(0.0, 0.0, 0.014), dial + Vector3(tick.x, tick.y, 0.0) * (0.086 - length) + Vector3(0.0, 0.0, 0.014), 0.003, 0.003)
	var hub: Vector3 = Vector3(0.08, -0.13, 0.072)
	chrome.add_frustum(hub, hub + Vector3(0.0, 0.0, 0.06), 0.034, 0.03, 16, true)
	for i: int in range(3):
		var arm: Vector2 = Vector2.from_angle(TAU * float(i) / 3.0 + 0.5) * 0.13
		var tip: Vector3 = hub + Vector3(arm.x, arm.y, 0.05)
		chrome.add_tube(hub + Vector3(0.0, 0.0, 0.05), tip, 0.011, 10)
		chrome.add_ellipsoid(tip, Vector3.ONE * 0.02, 10, 6)
	add_part("Dial", chrome.commit(), CHROME)
	var plate: MeshKit = MeshKit.new()
	plate.add_bevel_box(Vector3(0.0, 0.3, 0.075), Vector3(0.2, 0.05, 0.006), 0.002)
	add_part("Plate", plate.commit(), GOLD)


## Door of a switch cabinet with louvres, a lock and conduits. Origin: middle of the box.
func _build_panel() -> void:
	var door: MeshKit = MeshKit.new()
	door.add_bevel_box(Vector3(0.0, 0.0, 0.142), Vector3(0.77, 1.07, 0.02), 0.008)
	for i: int in range(5):
		door.add_bevel_box(Vector3(0.0, -0.3 - float(i) * 0.035, 0.155), Vector3(0.36, 0.014, 0.016), 0.005, Basis(Vector3.RIGHT, 0.5))
	door.add_bevel_box(Vector3(0.0, 0.587, 0.0), Vector3(0.9, 0.035, 0.34), 0.01)
	for x: float in [-0.22, 0.0, 0.22]:
		door.add_frustum(Vector3(x, 0.59, 0.0), Vector3(x, 0.65, 0.0), 0.045, 0.045, 12, true)
		door.add_tube(Vector3(x, 0.6, 0.0), Vector3(x, 1.0, 0.0), 0.028, 12)
	add_part("PanelDoor", door.commit(), STEEL)
	var chrome: MeshKit = MeshKit.new()
	for y: float in [-0.38, 0.38]:
		chrome.add_frustum(Vector3(-0.39, y - 0.05, 0.155), Vector3(-0.39, y + 0.05, 0.155), 0.014, 0.014, 10, true)
	chrome.add_bevel_box(Vector3(0.31, 0.0, 0.158), Vector3(0.035, 0.14, 0.02), 0.008)
	chrome.add_frustum(Vector3(0.31, -0.03, 0.165), Vector3(0.31, -0.03, 0.18), 0.012, 0.012, 10, true)
	add_part("Lock", chrome.commit(), CHROME)
	# High voltage triangle.
	var sign_kit: MeshKit = MeshKit.new()
	var apex: Array[Vector3] = []
	for i: int in range(3):
		var corner: Vector2 = Vector2.from_angle(PI * 0.5 + TAU * float(i) / 3.0) * 0.1
		apex.append(Vector3(corner.x, corner.y + 0.02, 0.1535))
	sign_kit.add_triangle(apex[0], apex[1], apex[2], Vector3.BACK)
	add_part("Sign", sign_kit.commit(), _sign_material(Color(0.85, 0.62, 0.08)))
	var bolt: MeshKit = MeshKit.new()
	bolt.add_triangle(Vector3(0.012, 0.075, 0.1545), Vector3(-0.022, 0.012, 0.1545), Vector3(0.006, 0.016, 0.1545), Vector3.BACK)
	bolt.add_triangle(Vector3(-0.01, -0.035, 0.1545), Vector3(0.024, 0.024, 0.1545), Vector3(-0.004, 0.02, 0.1545), Vector3.BACK)
	add_part("Bolt", bolt.commit(), _sign_material(Color(0.03, 0.03, 0.03)))


## Riveted steel sheet with stiffeners, both sides. Origin: middle of the leaf.
func _build_door() -> void:
	var kit: MeshKit = MeshKit.new()
	for face: float in [-1.0, 1.0]:
		var z: float = face * 0.095
		for y: float in [-1.12, 0.0, 1.12]:
			kit.add_bevel_box(Vector3(0.0, y, z), Vector3(1.98, 0.13, 0.03), 0.01)
		for x: float in [-0.93, 0.93]:
			kit.add_bevel_box(Vector3(x, 0.0, z), Vector3(0.12, 2.36, 0.03), 0.01)
		kit.add_beam(Vector3(-0.85, -1.02, z), Vector3(0.85, -0.1, z), 0.03, 0.1)
		kit.add_beam(Vector3(-0.85, 0.1, z), Vector3(0.85, 1.02, z), 0.03, 0.1)
		for x: int in range(7):
			for y: float in [-1.12, 0.0, 1.12]:
				kit.add_ellipsoid(Vector3(lerpf(-0.84, 0.84, float(x) / 6.0), y, z + face * 0.016), Vector3(0.018, 0.018, 0.01), 8, 4)
	add_part("Stiffeners", kit.commit(), RUST)


static func _sign_material(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	return mat
