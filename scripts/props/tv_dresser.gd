@tool
class_name TvDresser
extends PropBody
## Chest of drawers with an old television, back to the wall at -Z.

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_panel_wood.tres")
const BRASS: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const PLASTIC: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const SCREEN: ShaderMaterial = preload("res://resources/props/mat_tv_static.tres")
const SIZE: Vector3 = Vector3(1.5, 0.78, 0.5)


func _build() -> void:
	var wood: MeshKit = MeshKit.new()
	wood.add_bevel_box(Vector3(0.0, 0.41, 0.0), Vector3(SIZE.x - 0.04, 0.66, SIZE.z - 0.03), 0.012)
	wood.add_bevel_box(Vector3(0.0, SIZE.y - 0.02, 0.0), Vector3(SIZE.x, 0.04, SIZE.z), 0.012)
	var knobs: MeshKit = MeshKit.new()
	for column: float in [-0.36, 0.36]:
		for y: float in [0.22, 0.42, 0.62]:
			wood.add_bevel_box(Vector3(column, y, SIZE.z * 0.5 - 0.01), Vector3(0.68, 0.18, 0.02), 0.008)
			for x: float in [-0.18, 0.18]:
				knobs.add_ellipsoid(Vector3(column + x, y, SIZE.z * 0.5 + 0.012), Vector3(0.016, 0.016, 0.013), 10, 5)
		for z: float in [-0.18, 0.18]:
			wood.add_frustum(Vector3(column * 1.85, 0.09, z), Vector3(column * 1.85, 0.0, z), 0.03, 0.018, 10, true)
	add_mesh_part("Dresser", wood.commit(), WOOD)
	add_mesh_part("Knobs", knobs.commit(), BRASS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var set_kit: MeshKit = MeshKit.new()
	var center: Vector3 = Vector3(-0.22, SIZE.y + 0.24, 0.02)
	set_kit.add_bevel_box(center, Vector3(0.62, 0.46, 0.36), 0.03)
	set_kit.add_bevel_box(center + Vector3(0.0, 0.0, -0.14), Vector3(0.44, 0.34, 0.2), 0.05)
	for side: float in [-1.0, 1.0]:
		set_kit.add_tube(center + Vector3(0.0, 0.23, -0.05), center + Vector3(side * 0.22, 0.56, -0.08), 0.004, 6)
	add_mesh_part("Television", set_kit.commit(), PLASTIC)
	var glass: MeshKit = MeshKit.new()
	var front: Vector3 = center + Vector3(-0.055, 0.01, 0.183)
	glass.add_quad(front + Vector3(-0.21, -0.17, 0.0), front + Vector3(0.21, -0.17, 0.0), front + Vector3(0.21, 0.17, 0.0), front + Vector3(-0.21, 0.17, 0.0), Vector3.BACK)
	add_mesh_part("Screen", glass.commit(), SCREEN).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, SIZE.y * 0.5, 0.0), SIZE)
