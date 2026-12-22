@tool
class_name IndustrialLamp
extends Node3D
## Pendant lamp. The visible beam is an unshaded cone, so it costs no volumetric fog on mobile.

const CONE_SHADER_COLOR: StringName = &"beam_color"

@export_range(0.1, 6.0, 0.05) var cord_length: float = 1.5:
	set(value):
		cord_length = value
		_refresh()
@export var lamp_color: Color = Color(1.0, 0.74, 0.38):
	set(value):
		lamp_color = value
		_refresh()
@export_range(0.0, 12.0, 0.1) var light_energy: float = 4.0:
	set(value):
		light_energy = value
		_refresh()
## Off = emissive bulb and beam only (keeps the per-mesh light budget of the Mobile renderer).
@export var light_enabled: bool = true:
	set(value):
		light_enabled = value
		_refresh()
@export_range(0.0, 1.0, 0.01) var beam_strength: float = 0.16:
	set(value):
		beam_strength = value
		_refresh()

@onready var _cord: MeshInstance3D = $Cord as MeshInstance3D
@onready var _bulb: MeshInstance3D = $Bulb as MeshInstance3D
@onready var _inner: MeshInstance3D = $ShadeInner as MeshInstance3D
@onready var _cone: MeshInstance3D = $LightCone as MeshInstance3D
@onready var _light: SpotLight3D = $Light as SpotLight3D

var _powered: bool = true


func _ready() -> void:
	_refresh()


func is_powered() -> bool:
	return _powered


func set_powered(enabled: bool) -> void:
	_powered = enabled
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	# Never write generated materials into industrial_lamp.tscn while it is open in the editor.
	if Engine.is_editor_hint() and get_tree().edited_scene_root == self:
		return
	_cord.scale.y = cord_length
	_cord.position.y = 0.2 + cord_length * 0.5
	_bulb.material_override = _create_glow_material(3.2)
	_inner.material_override = _create_glow_material(0.5)
	_light.light_color = lamp_color
	_light.light_energy = light_energy
	_light.visible = _powered and light_enabled
	_cone.visible = _powered and beam_strength > 0.0
	var cone_mat: ShaderMaterial = (_cone.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	cone_mat.set_shader_parameter(CONE_SHADER_COLOR, Color(lamp_color, beam_strength))
	_cone.material_override = cone_mat


func _create_glow_material(energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = lamp_color.lightened(0.3) if _powered else Color(0.18, 0.16, 0.14)
	mat.emission_enabled = _powered
	mat.emission = lamp_color
	mat.emission_energy_multiplier = energy
	return mat
