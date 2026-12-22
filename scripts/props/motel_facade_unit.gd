@tool
class_name MotelFacadeUnit
extends PropBody
## Door, window and number plate of one motel room, on a wall facing +Z.
## Origin: middle of the 6 m wide room front at floor level.
## Closed rooms are pure decor on a solid wall; open ones frame real holes in it.

const DOOR_CENTER_X: float = -1.55
const DOOR_WIDTH: float = 1.7
const DOOR_HEIGHT: float = 2.3
const WINDOW_CENTER_X: float = 1.2
const WINDOW_SIZE: Vector2 = Vector2(2.0, 1.2)
const WINDOW_BOTTOM: float = 0.9
const TRIM: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const WOOD: StandardMaterial3D = preload("res://resources/props/mat_wood.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_glass_dirty.tres")
const WARM: Color = Color(1.0, 0.66, 0.34)

@export var room_number: String = "21":
	set(value):
		room_number = value
		rebuild()
## Open rooms have a swung door leaf and see-through glass that still stops sight and bullets.
@export var is_open: bool = false:
	set(value):
		is_open = value
		rebuild()
@export var window_lit: bool = false:
	set(value):
		window_lit = value
		rebuild()


func _build() -> void:
	var trim: MeshKit = MeshKit.new()
	_add_frame(trim, Vector3(DOOR_CENTER_X, DOOR_HEIGHT * 0.5, 0.0), Vector2(DOOR_WIDTH, DOOR_HEIGHT), false)
	var window_center: Vector3 = Vector3(WINDOW_CENTER_X, WINDOW_BOTTOM + WINDOW_SIZE.y * 0.5, 0.0)
	_add_frame(trim, window_center, WINDOW_SIZE, true)
	trim.add_box(window_center + Vector3(0.0, 0.0, 0.02), Vector3(0.05, WINDOW_SIZE.y, 0.05))
	# Air conditioner under the window.
	trim.add_box(Vector3(WINDOW_CENTER_X, 0.5, 0.16), Vector3(0.9, 0.42, 0.3))
	add_mesh_part("TrimMesh", trim.commit(), TRIM)
	_build_door()
	_build_window(window_center)

	var plate: Label3D = Label3D.new()
	plate.name = "RoomNumber"
	plate.text = room_number
	plate.font_size = 48
	plate.pixel_size = 0.004
	plate.modulate = Color(0.85, 0.76, 0.55)
	plate.shaded = true
	plate.position = Vector3(DOOR_CENTER_X + DOOR_WIDTH * 0.5 + 0.28, 1.6, 0.03)
	add_child(plate)
	_generated.append(plate)


func _build_door() -> void:
	var leaf: MeshKit = MeshKit.new()
	var leaf_size: Vector3 = Vector3(DOOR_WIDTH - 0.04, DOOR_HEIGHT - 0.03, 0.05)
	if is_open:
		# Swung inside, flat along the side wall of the doorway.
		leaf.add_box(Vector3(DOOR_CENTER_X - DOOR_WIDTH * 0.5 - 0.02, leaf_size.y * 0.5, -0.26 - leaf_size.x * 0.5), Vector3(0.05, leaf_size.y, leaf_size.x))
	else:
		leaf.add_box(Vector3(DOOR_CENTER_X, leaf_size.y * 0.5, 0.02), leaf_size)
		for y: float in [0.65, 1.6]:
			leaf.add_box(Vector3(DOOR_CENTER_X, y, 0.05), Vector3(1.2, 0.7, 0.02))
	add_mesh_part("DoorMesh", leaf.commit(), WOOD)


func _build_window(center: Vector3) -> void:
	var pane: MeshKit = MeshKit.new()
	pane.add_box(center + Vector3(0.0, 0.0, 0.01), Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.02))
	var mat: StandardMaterial3D = GLASS
	if is_open:
		add_box_collider(center - Vector3(0.0, 0.0, 0.1), Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.2))
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.26, 0.14) if window_lit else Color(0.05, 0.06, 0.08)
		mat.roughness = 0.18
		mat.emission_enabled = window_lit
		mat.emission = WARM
		mat.emission_energy_multiplier = 0.55
	add_mesh_part("PaneMesh", pane.commit(), mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_frame(kit: MeshKit, center: Vector3, size: Vector2, with_sill: bool) -> void:
	for side: float in [-1.0, 1.0]:
		kit.add_box(center + Vector3(side * (size.x * 0.5 + 0.04), 0.0, 0.03), Vector3(0.08, size.y, 0.1))
	kit.add_box(center + Vector3(0.0, size.y * 0.5 + 0.04, 0.03), Vector3(size.x + 0.16, 0.08, 0.1))
	if with_sill:
		kit.add_box(center - Vector3(0.0, size.y * 0.5 + 0.04, -0.06), Vector3(size.x + 0.24, 0.08, 0.2))
