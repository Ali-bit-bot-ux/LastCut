@tool
class_name MotelSign
extends PropBody
## Roadside pole sign facing +Z. The neon stutters like a dying tube; one light, no shadows.

const METAL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const BOARD: StandardMaterial3D = preload("res://resources/props/mat_silhouette.tres")
const NEON_COLOR: Color = Color(1.0, 0.16, 0.2)
const NAME_COLOR: Color = Color(0.35, 0.75, 1.0)
const NEON_ENERGY: float = 3.6
const BOARD_Y: float = 6.6
const FLICKER_RATE: float = 9.0

@export_range(0.0, 8.0, 0.1) var light_energy: float = 3.2

var _light: OmniLight3D = null
var _neon: StandardMaterial3D = null
var _noise: FastNoiseLite = FastNoiseLite.new()
var _time: float = 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _light == null:
		return
	_time += delta
	var level: float = get_flicker_level(_time)
	_light.light_energy = light_energy * level
	_neon.emission_energy_multiplier = NEON_ENERGY * level


func get_light() -> OmniLight3D:
	return _light


## 1.0 is a steady glow; short dips come from smooth noise, so they are irregular but never strobe.
func get_flicker_level(time: float) -> float:
	var value: float = _noise.get_noise_1d(time * FLICKER_RATE)
	return clampf(remap(value, -0.28, -0.12, 0.18, 1.0), 0.18, 1.0)


func _build() -> void:
	_noise.seed = 21
	_noise.frequency = 0.18
	var frame: MeshKit = MeshKit.new()
	for x: float in [-1.7, 1.7]:
		frame.add_tube(Vector3(x, 0.0, 0.0), Vector3(x, BOARD_Y + 1.35, 0.0), 0.1, 8)
	for y: float in [-1.35, 1.35]:
		frame.add_box(Vector3(0.0, BOARD_Y + y, 0.0), Vector3(5.4, 0.12, 0.34))
	for x: float in [-2.65, 2.65]:
		frame.add_box(Vector3(x, BOARD_Y, 0.0), Vector3(0.12, 2.7, 0.34))
	add_mesh_part("FrameMesh", frame.commit(), METAL)
	var board: MeshKit = MeshKit.new()
	board.add_box(Vector3(0.0, BOARD_Y, 0.0), Vector3(5.2, 2.6, 0.22))
	add_mesh_part("BoardMesh", board.commit(), BOARD)
	_neon = _create_neon(NEON_COLOR, NEON_ENERGY)
	_add_text("NeonText", "MOTEL", 1.25, Vector3(0.0, BOARD_Y + 0.38, 0.14), _neon)
	_add_text("NameText", "СЕВЕР", 0.62, Vector3(0.0, BOARD_Y - 0.78, 0.14), _create_neon(NAME_COLOR, 1.8))
	_light = OmniLight3D.new()
	_light.name = "SignLight"
	_light.light_color = NEON_COLOR
	_light.light_energy = light_energy
	_light.omni_range = 13.0
	_light.position = Vector3(0.0, BOARD_Y - 0.4, 1.6)
	add_child(_light)
	_generated.append(_light)
	for x: float in [-1.7, 1.7]:
		add_box_collider(Vector3(x, 2.5, 0.0), Vector3(0.25, 5.0, 0.25))


func _add_text(part_name: String, text: String, height: float, pos: Vector3, mat: StandardMaterial3D) -> void:
	var mesh: TextMesh = TextMesh.new()
	mesh.text = text
	mesh.font_size = 64
	mesh.pixel_size = height / 46.0
	mesh.depth = 0.06
	var part: MeshInstance3D = add_mesh_part(part_name, mesh, mat)
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _create_neon(color: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat
