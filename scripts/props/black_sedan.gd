@tool
class_name BlackSedan
extends PropBody
## Low-poly executive sedan, front towards -Z. Headlights are one shadowless spot plus two fake beams.

const PAINT: StandardMaterial3D = preload("res://resources/props/mat_car_black.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_car_glass.tres")
const TIRE: StandardMaterial3D = preload("res://resources/props/mat_cable.tres")
const CHROME: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const BEAM: ShaderMaterial = preload("res://resources/props/mat_light_beam.tres")
const HALF_WIDTH: float = 0.92
const HALF_LENGTH: float = 2.4
const DECK_Y: float = 0.95
const ROOF_Y: float = 1.42
const HEADLIGHT_COLOR: Color = Color(1.0, 0.93, 0.78)

@export var headlights_on: bool = true:
	set(value):
		headlights_on = value
		rebuild()
@export_range(0.0, 16.0, 0.5) var headlight_energy: float = 9.0:
	set(value):
		headlight_energy = value
		rebuild()
## Leaves the boot hollow and without a lid: TrunkCash brings its own.
@export var hollow_trunk: bool = false:
	set(value):
		hollow_trunk = value
		rebuild()


func _build() -> void:
	add_mesh_part("BodyMesh", _build_body(), PAINT)
	add_mesh_part("GlassMesh", _build_glass(), GLASS)
	add_mesh_part("TireMesh", _build_wheels(0.33, 0.2), TIRE)
	var chrome: MeshKit = MeshKit.new()
	chrome.add_box(Vector3(0.0, 0.62, -HALF_LENGTH - 0.01), Vector3(0.8, 0.2, 0.05))
	for z: float in [-HALF_LENGTH - 0.03, HALF_LENGTH + 0.03]:
		chrome.add_box(Vector3(0.0, 0.38, z), Vector3(HALF_WIDTH * 1.9, 0.12, 0.08))
	add_mesh_part("ChromeMesh", chrome.commit(_build_wheels(0.2, 0.215)), CHROME)
	_build_lamps()
	if hollow_trunk:
		# TrunkCash collides in the boot itself and must stay reachable by the interaction ray.
		add_box_collider(Vector3(0.0, 0.55, -0.52), Vector3(HALF_WIDTH * 2.0, 0.9, 3.76))
		add_box_collider(Vector3(0.0, 0.3, 1.88), Vector3(HALF_WIDTH * 2.0, 0.4, 1.04))
	else:
		add_box_collider(Vector3(0.0, 0.55, 0.0), Vector3(HALF_WIDTH * 2.0, 0.9, HALF_LENGTH * 2.0))
	add_box_collider(Vector3(0.0, 1.2, 0.2), Vector3(1.5, 0.5, 2.2))


func _build_body() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var trunk_z: float = 1.36
	kit.add_box(Vector3(0.0, 0.42, 0.0), Vector3(HALF_WIDTH * 2.0, 0.4, HALF_LENGTH * 2.0))
	# Sloped bonnet.
	_add_slab(kit, -HALF_LENGTH, 0.74, -0.95, DECK_Y, 0.6)
	kit.add_box(Vector3(0.0, 0.78, (trunk_z - 0.95) * 0.5), Vector3(HALF_WIDTH * 2.0, DECK_Y - 0.6, trunk_z + 0.95))
	var trunk_len: float = HALF_LENGTH - trunk_z
	var trunk_mid: float = trunk_z + trunk_len * 0.5
	if hollow_trunk:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(side * (HALF_WIDTH - 0.05), 0.78, trunk_mid), Vector3(0.1, DECK_Y - 0.6, trunk_len))
		kit.add_box(Vector3(0.0, 0.78, HALF_LENGTH - 0.03), Vector3(HALF_WIDTH * 2.0, DECK_Y - 0.6, 0.06))
	else:
		kit.add_box(Vector3(0.0, 0.78, trunk_mid), Vector3(HALF_WIDTH * 2.0, DECK_Y - 0.6, trunk_len))
	# Roof and pillars.
	kit.add_box(Vector3(0.0, ROOF_Y, 0.25), Vector3(1.36, 0.05, 1.35))
	for side: float in [-1.0, 1.0]:
		var low: float = side * (HALF_WIDTH - 0.08)
		var high: float = side * 0.66
		kit.add_beam(Vector3(low, DECK_Y, -0.95), Vector3(high, ROOF_Y, -0.4), 0.06, 0.06)
		kit.add_beam(Vector3(low, DECK_Y, 0.3), Vector3(high, ROOF_Y, 0.3), 0.07, 0.05)
		kit.add_beam(Vector3(low, DECK_Y, 1.4), Vector3(high, ROOF_Y, 0.9), 0.1, 0.08)
		kit.add_box(Vector3(side * (HALF_WIDTH + 0.08), 1.0, -0.72), Vector3(0.17, 0.12, 0.08))
	return kit.commit()


## Wedge across the full width: a sloped top between two heights over a flat bottom.
func _add_slab(kit: MeshKit, z0: float, y0: float, z1: float, y1: float, bottom: float) -> void:
	var w: float = HALF_WIDTH
	var up: Vector3 = Vector3(0.0, z1 - z0, -(y1 - y0)).normalized()
	kit.add_quad(Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y1, z1), up)
	kit.add_quad(Vector3(-w, bottom, z0), Vector3(w, bottom, z0), Vector3(w, y0, z0), Vector3(-w, y0, z0), Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		kit.add_quad(
			Vector3(side * w, bottom, z0), Vector3(side * w, bottom, z1),
			Vector3(side * w, y1, z1), Vector3(side * w, y0, z0), Vector3(side, 0.0, 0.0)
		)


func _build_glass() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var lw: float = HALF_WIDTH - 0.08
	var hw: float = 0.66
	kit.add_quad(Vector3(-lw, DECK_Y, -0.95), Vector3(lw, DECK_Y, -0.95), Vector3(hw, ROOF_Y, -0.4), Vector3(-hw, ROOF_Y, -0.4), Vector3(0.0, 0.76, -0.65))
	kit.add_quad(Vector3(-lw, DECK_Y, 1.4), Vector3(lw, DECK_Y, 1.4), Vector3(hw, ROOF_Y, 0.9), Vector3(-hw, ROOF_Y, 0.9), Vector3(0.0, 0.73, 0.68))
	for side: float in [-1.0, 1.0]:
		kit.add_quad(
			Vector3(side * lw, DECK_Y, -0.95), Vector3(side * lw, DECK_Y, 1.4),
			Vector3(side * hw, ROOF_Y, 0.9), Vector3(side * hw, ROOF_Y, -0.4), Vector3(side * 0.93, 0.36, 0.0)
		)
	return kit.commit()


func _build_wheels(radius: float, thickness: float) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.5, 1.45]:
			var hub: Vector3 = Vector3(side * (HALF_WIDTH - 0.08), 0.33, z)
			kit.add_frustum(hub - Vector3(thickness * 0.5, 0.0, 0.0), hub + Vector3(thickness * 0.5, 0.0, 0.0), radius, radius, 16, true)
	return kit.commit()


func _build_lamps() -> void:
	var front: MeshKit = MeshKit.new()
	var rear: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		front.add_box(Vector3(side * 0.66, 0.64, -HALF_LENGTH - 0.01), Vector3(0.36, 0.13, 0.05))
		rear.add_box(Vector3(side * 0.7, 0.74, HALF_LENGTH + 0.01), Vector3(0.34, 0.11, 0.04))
	add_mesh_part("HeadlightMesh", front.commit(), _glow(HEADLIGHT_COLOR, 5.0))
	add_mesh_part("TaillightMesh", rear.commit(), _glow(Color(1.0, 0.06, 0.04), 2.2))
	if not headlights_on:
		return

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "Headlights"
	spot.light_color = HEADLIGHT_COLOR
	spot.light_energy = headlight_energy
	spot.spot_range = 20.0
	spot.spot_angle = 30.0
	spot.spot_attenuation = 1.1
	spot.shadow_enabled = true
	spot.position = Vector3(0.0, 0.72, -HALF_LENGTH - 0.12)
	spot.rotation.x = deg_to_rad(-1.5)
	add_child(spot)
	_generated.append(spot)

	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.1
	beam_mesh.bottom_radius = 1.15
	beam_mesh.height = 7.5
	beam_mesh.radial_segments = 20
	beam_mesh.rings = 1
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var beam_material: ShaderMaterial = BEAM.duplicate() as ShaderMaterial
	beam_material.set_shader_parameter(&"beam_color", Color(HEADLIGHT_COLOR, 0.13))
	for side: float in [-1.0, 1.0]:
		var beam: MeshInstance3D = add_mesh_part("Beam", beam_mesh, beam_material)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(side * 0.66, 0.64, -HALF_LENGTH - 3.78)
		beam.rotation.x = PI * 0.5


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color if headlights_on else color.darkened(0.7)
	mat.roughness = 0.2
	mat.emission_enabled = headlights_on
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat
