@tool
class_name AlarmBeacon
extends PropDecor
## Red emergency lamp. Dark until set_active(true), then it pulses.

const BODY: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const COLOR: Color = Color(1.0, 0.1, 0.06)
const PULSE_SPEED: float = 4.2

## Off = only the dome glows (keeps the per-mesh light budget of the Mobile renderer).
@export var light_enabled: bool = true
@export var light_energy: float = 3.0
@export var light_range: float = 12.0

var _active: bool = false
var _time: float = 0.0
var _dome_material: StandardMaterial3D = null
var _light: OmniLight3D = null


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	var level: float = 0.25 + 0.75 * (0.5 + 0.5 * sin(_time * PULSE_SPEED))
	_dome_material.emission_energy_multiplier = 6.0 * level
	if _light != null:
		_light.light_energy = light_energy * level


func is_active() -> bool:
	return _active


func set_active(active: bool) -> void:
	_active = active
	_dome_material.emission_enabled = active
	if _light != null:
		_light.visible = active


func _build() -> void:
	var body: MeshKit = MeshKit.new()
	body.add_frustum(Vector3(0.0, -0.06, 0.0), Vector3.ZERO, 0.16, 0.18, 12, true)
	add_part("BodyMesh", body.commit(), BODY)
	var dome: MeshKit = MeshKit.new()
	dome.add_frustum(Vector3(0.0, -0.26, 0.0), Vector3(0.0, -0.06, 0.0), 0.08, 0.13, 12, true)
	_dome_material = StandardMaterial3D.new()
	_dome_material.albedo_color = COLOR.darkened(0.6)
	_dome_material.emission = COLOR
	add_part("DomeMesh", dome.commit(), _dome_material)
	if light_enabled and not Engine.is_editor_hint():
		_light = OmniLight3D.new()
		_light.name = "Light"
		_light.light_color = COLOR
		_light.omni_range = light_range
		_light.position.y = -0.4
		_light.visible = false
		add_child(_light)
		_generated.append(_light)
