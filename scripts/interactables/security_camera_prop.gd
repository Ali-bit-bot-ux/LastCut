class_name SecurityCameraProp
extends Node3D

@onready var _cone_mesh: MeshInstance3D = get_node_or_null("ConeMesh") as MeshInstance3D
@onready var _status_light: OmniLight3D = get_node_or_null("StatusLight") as OmniLight3D
@onready var _lens_mesh: MeshInstance3D = get_node_or_null("LensMesh") as MeshInstance3D

var is_powered: bool = true


func set_powered(powered: bool) -> void:
	is_powered = powered
	if _cone_mesh != null:
		_cone_mesh.visible = powered
	if _status_light != null:
		_status_light.visible = powered
	if _lens_mesh != null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		if powered:
			mat.albedo_color = Color(1.0, 0.2, 0.15, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.15, 0.1, 1.0)
		else:
			mat.albedo_color = Color(0.18, 0.18, 0.2, 1.0)
		_lens_mesh.material_override = mat

