@tool
class_name Helicopter
extends PropBody
## Light black helicopter, nose towards -Z. Origin: ground between the skids.

const PAINT: StandardMaterial3D = preload("res://resources/props/mat_car_black.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_car_glass.tres")
const STEEL: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const LIGHT: StandardMaterial3D = preload("res://resources/props/mat_beacon.tres")
const ROTOR_SPEED: float = 26.0
const SPIN_UP_SEC: float = 2.5

@export var is_spinning: bool = false

var _rotor: Node3D = null
var _tail_rotor: Node3D = null
var _speed: float = 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _rotor == null:
		return
	_speed = move_toward(_speed, ROTOR_SPEED if is_spinning else 0.0, ROTOR_SPEED * delta / SPIN_UP_SEC)
	if _speed > 0.0:
		_rotor.rotate_y(_speed * delta)
		_tail_rotor.rotate_x(_speed * 1.7 * delta)


func set_spinning(spinning: bool) -> void:
	is_spinning = spinning


func _build() -> void:
	var body: MeshKit = MeshKit.new()
	body.add_frustum(Vector3(0.0, 1.35, 1.0), Vector3(0.0, 1.3, -1.3), 0.82, 0.86, 14, true)
	body.add_frustum(Vector3(0.0, 1.3, -1.3), Vector3(0.0, 1.08, -2.5), 0.86, 0.24, 14, true)
	body.add_frustum(Vector3(0.0, 1.35, 1.0), Vector3(0.0, 1.6, 2.1), 0.82, 0.3, 14, false)
	body.add_frustum(Vector3(0.0, 1.62, 1.9), Vector3(0.0, 1.85, 5.6), 0.27, 0.12, 10, true)
	body.add_box(Vector3(0.0, 2.35, 5.5), Vector3(0.08, 1.3, 0.55), Basis(Vector3.RIGHT, -0.35))
	body.add_box(Vector3(0.0, 1.85, 4.7), Vector3(1.5, 0.05, 0.36))
	body.add_box(Vector3(0.0, 2.25, 0.1), Vector3(0.7, 0.34, 1.5))
	add_mesh_part("BodyMesh", body.commit(), PAINT)
	var glass: MeshKit = MeshKit.new()
	glass.add_frustum(Vector3(0.0, 1.5, -1.0), Vector3(0.0, 1.2, -2.35), 0.8, 0.34, 14, false)
	for side: float in [-1.0, 1.0]:
		glass.add_box(Vector3(side * 0.8, 1.55, -0.35), Vector3(0.1, 0.6, 1.1))
	add_mesh_part("GlassMesh", glass.commit(), GLASS)
	var steel: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		steel.add_tube(Vector3(side * 0.95, 0.06, -1.7), Vector3(side * 0.95, 0.06, 1.7), 0.05, 6)
		for z: float in [-0.9, 0.9]:
			steel.add_beam(Vector3(side * 0.95, 0.06, z), Vector3(side * 0.45, 0.72, z), 0.06, 0.06)
	steel.add_tube(Vector3(0.0, 2.4, 0.1), Vector3(0.0, 2.78, 0.1), 0.06, 8)
	add_mesh_part("SkidMesh", steel.commit(), STEEL)
	var lights: MeshKit = MeshKit.new()
	lights.add_box(Vector3(0.0, 3.05, 5.75), Vector3.ONE * 0.1)
	lights.add_box(Vector3(0.0, 0.62, -0.4), Vector3.ONE * 0.1)
	add_mesh_part("LightMesh", lights.commit(), LIGHT)
	_rotor = _add_rotor("Rotor", Vector3(0.0, 2.8, 0.1), Vector3(4.7, 0.03, 0.24))
	_tail_rotor = _add_rotor("TailRotor", Vector3(0.12, 2.3, 5.6), Vector3(0.02, 0.9, 0.1))
	add_box_collider(Vector3(0.0, 1.3, -0.5), Vector3(1.9, 2.4, 4.0))
	add_box_collider(Vector3(0.0, 1.75, 3.7), Vector3(0.6, 0.7, 4.2))


func _add_rotor(part_name: String, at: Vector3, blade: Vector3) -> Node3D:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3.ZERO, blade * 2.0 if blade.x > 1.0 else Vector3(blade.x, blade.y * 2.0, blade.z))
	if blade.x > 1.0:
		kit.add_box(Vector3.ZERO, Vector3(blade.z * 2.0, blade.y * 2.0, blade.x * 2.0))
	var rotor: MeshInstance3D = add_mesh_part(part_name, kit.commit(), STEEL)
	rotor.position = at
	return rotor
