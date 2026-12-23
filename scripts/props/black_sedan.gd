@tool
class_name BlackSedan
extends PropBody
## Executive sedan of the eighties, front towards -Z. Headlights are one shadowless spot plus two fake beams.

const PAINT: StandardMaterial3D = preload("res://resources/props/mat_car_black.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_car_glass.tres")
const TIRE: StandardMaterial3D = preload("res://resources/props/mat_cable.tres")
const CHROME: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const BEAM: ShaderMaterial = preload("res://resources/props/mat_light_beam.tres")
const HALF_WIDTH: float = 0.92
const HALF_LENGTH: float = 2.4
const DECK_Y: float = 0.95
const ROOF_Y: float = 1.4
const TRUNK_Z: float = 1.36
const AXLES: Array[float] = [-1.5, 1.45]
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
	add_mesh_part("TireMesh", _build_tires(), TIRE)
	add_mesh_part("ChromeMesh", _build_chrome(), CHROME)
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
	# Position along the car, height of the deck, share of the full width.
	var stations: Array[Vector3] = [
		Vector3(-2.4, 0.68, 0.9), Vector3(-2.34, 0.745, 0.95), Vector3(-2.1, 0.79, 0.985), Vector3(-1.6, 0.84, 1.0),
		Vector3(-0.98, 0.91, 1.0), Vector3(-0.2, 0.935, 1.0), Vector3(0.8, 0.945, 1.0), Vector3(TRUNK_Z, 0.95, 0.995),
	]
	if not hollow_trunk:
		stations.append_array([Vector3(1.9, 0.945, 0.985), Vector3(2.3, 0.925, 0.96), Vector3(2.38, 0.86, 0.93)])
	var sections: Array[PackedVector3Array] = []
	for station: Vector3 in stations:
		sections.append(_body_section(station))
	kit.add_loft(sections, false, 30.0)
	_add_cap(kit, sections[0], Vector3.FORWARD)
	_add_cap(kit, sections[sections.size() - 1], Vector3.BACK)
	if hollow_trunk:
		var length: float = HALF_LENGTH - TRUNK_Z
		var middle: float = TRUNK_Z + length * 0.5
		for side: float in [-1.0, 1.0]:
			kit.add_bevel_box(Vector3(side * (HALF_WIDTH - 0.05), 0.6, middle), Vector3(0.1, 0.72, length), 0.03)
		kit.add_bevel_box(Vector3(0.0, 0.6, HALF_LENGTH - 0.04), Vector3(HALF_WIDTH * 1.98, 0.72, 0.08), 0.03)
		kit.add_box(Vector3(0.0, 0.4, middle), Vector3(HALF_WIDTH * 1.9, 0.36, length - 0.04))
	_add_roof(kit)
	for side: float in [-1.0, 1.0]:
		# Lips over the wheels and the mirrors.
		for z: float in AXLES:
			for i: int in range(8):
				var from: Vector2 = Vector2.from_angle(PI * float(i) / 8.0) * 0.4
				var to: Vector2 = Vector2.from_angle(PI * float(i + 1) / 8.0) * 0.4
				kit.add_tube(Vector3(side * HALF_WIDTH, 0.33 + from.y, z + from.x), Vector3(side * HALF_WIDTH, 0.33 + to.y, z + to.x), 0.022, 6)
		kit.add_bevel_box(Vector3(side * (HALF_WIDTH + 0.09), 1.0, -0.72), Vector3(0.2, 0.125, 0.1), 0.035)
		kit.add_beam(Vector3(side * (HALF_WIDTH - 0.06), 0.95, -0.72), Vector3(side * (HALF_WIDTH + 0.06), 0.98, -0.72), 0.05, 0.035)
	return kit.commit()


## Half-open outline from one sill over the deck to the other sill.
static func _body_section(station: Vector3) -> PackedVector3Array:
	var w: float = HALF_WIDTH * station.z
	var deck: float = station.y
	var half: Array[Vector2] = [
		Vector2(w * 0.93, 0.2), Vector2(w * 0.985, 0.3), Vector2(w, 0.46), Vector2(w * 0.997, 0.6),
		Vector2(w * 0.975, deck - 0.1), Vector2(w * 0.93, deck - 0.03), Vector2(w * 0.8, deck), Vector2(w * 0.4, deck + 0.018),
	]
	var section: PackedVector3Array = PackedVector3Array()
	for point: Vector2 in half:
		section.append(Vector3(-point.x, point.y, station.x))
	section.append(Vector3(0.0, deck + 0.024, station.x))
	for i: int in range(half.size() - 1, -1, -1):
		section.append(Vector3(half[i].x, half[i].y, station.x))
	return section


static func _add_cap(kit: MeshKit, section: PackedVector3Array, normal: Vector3) -> void:
	for i: int in range(1, section.size() - 1):
		kit.add_triangle(section[0], section[i], section[i + 1], normal)


static func _add_roof(kit: MeshKit) -> void:
	var rings: Array[PackedVector3Array] = []
	# Half width, front and rear edge, height.
	for ring: Vector4 in [Vector4(0.665, -0.41, 0.91, 1.385), Vector4(0.65, -0.37, 0.87, 1.42), Vector4(0.52, -0.2, 0.7, 1.44), Vector4(0.02, 0.2, 0.3, 1.447)]:
		var points: PackedVector3Array = PackedVector3Array()
		var middle: float = (ring.y + ring.z) * 0.5
		for i: int in range(20):
			var angle: float = TAU * float(i) / 20.0
			var x: float = signf(cos(angle)) * pow(absf(cos(angle)), 0.35) * ring.x
			var z: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.35) * (ring.z - ring.y) * 0.5
			points.append(Vector3(x, ring.w, middle + z))
		rings.append(points)
	kit.add_loft(rings, true, 70.0)
	for side: float in [-1.0, 1.0]:
		var low: float = side * (HALF_WIDTH - 0.08)
		var high: float = side * 0.645
		kit.add_beam(Vector3(low, DECK_Y - 0.04, -0.98), Vector3(high, 1.4, -0.38), 0.055, 0.06)
		kit.add_beam(Vector3(low, DECK_Y - 0.04, 0.3), Vector3(high, 1.4, 0.3), 0.08, 0.05)
		kit.add_beam(Vector3(low, DECK_Y - 0.04, 1.36), Vector3(high, 1.4, 0.88), 0.16, 0.07)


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


## Tires, dark wheel arches, shut lines of the doors and the grille.
func _build_tires() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var out: Vector3 = Vector3(side, 0.0, 0.0)
		for z: float in AXLES:
			var hub: Vector3 = Vector3(side * (HALF_WIDTH - 0.1), 0.33, z)
			kit.add_frustum(hub + out * 0.07, hub + out * 0.102, 0.385, 0.385, 20, true)
			kit.add_frustum(hub - out * 0.1, hub + out * 0.09, 0.33, 0.33, 24, false)
			kit.add_frustum(hub + out * 0.09, hub + out * 0.118, 0.33, 0.295, 24, false)
			kit.add_frustum(hub + out * 0.118, hub + out * 0.112, 0.295, 0.22, 24, false)
		for z: float in [-0.78, 0.3, 1.02]:
			kit.add_box(Vector3(side * (HALF_WIDTH + 0.001), 0.6, z), Vector3(0.006, 0.52, 0.009))
		kit.add_box(Vector3(side * (HALF_WIDTH - 0.004), 0.335, 0.12), Vector3(0.006, 0.009, 1.8))
	kit.add_box(Vector3(0.0, 0.565, -HALF_LENGTH - 0.004), Vector3(0.84, 0.2, 0.03))
	kit.add_box(Vector3(0.0, 0.25, 0.0), Vector3(HALF_WIDTH * 1.6, 0.14, HALF_LENGTH * 1.9))
	return kit.commit()


func _build_chrome() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for i: int in range(13):
		kit.add_box(Vector3(lerpf(-0.38, 0.38, float(i) / 12.0), 0.565, -HALF_LENGTH - 0.022), Vector3(0.012, 0.18, 0.014))
	for y: float in [0.465, 0.665]:
		kit.add_bevel_box(Vector3(0.0, y, -HALF_LENGTH - 0.022), Vector3(0.88, 0.025, 0.036), 0.008)
	for z: float in [-HALF_LENGTH - 0.05, HALF_LENGTH + 0.03]:
		kit.add_bevel_box(Vector3(0.0, 0.37, z), Vector3(HALF_WIDTH * 1.96, 0.13, 0.13), 0.045)
	for side: float in [-1.0, 1.0]:
		var out: Vector3 = Vector3(side, 0.0, 0.0)
		kit.add_bevel_box(Vector3(side * (HALF_WIDTH + 0.004), 0.5, 0.1), Vector3(0.014, 0.022, 2.1), 0.006)
		for z: float in [-0.02, 0.88]:
			kit.add_bevel_box(Vector3(side * (HALF_WIDTH + 0.008), 0.78, z), Vector3(0.024, 0.024, 0.15), 0.01)
		for z: float in AXLES:
			var hub: Vector3 = Vector3(side * (HALF_WIDTH - 0.1), 0.33, z)
			kit.add_frustum(hub + out * 0.08, hub + out * 0.085, 0.215, 0.215, 24, true)
			kit.add_frustum(hub + out * 0.112, hub + out * 0.085, 0.226, 0.195, 24, false)
			kit.add_frustum(hub + out * 0.085, hub + out * 0.115, 0.06, 0.045, 12, true)
			for i: int in range(6):
				var spoke: Vector2 = Vector2.from_angle(TAU * float(i) / 6.0) * 0.2
				kit.add_beam(hub + out * 0.1, hub + out * 0.096 + Vector3(0.0, spoke.x, spoke.y), 0.045, 0.02)
	return kit.commit()


func _build_lamps() -> void:
	var front: MeshKit = MeshKit.new()
	var rear: MeshKit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		front.add_bevel_box(Vector3(side * 0.64, 0.575, -HALF_LENGTH - 0.005), Vector3(0.33, 0.15, 0.06), 0.025)
		rear.add_bevel_box(Vector3(side * 0.63, 0.68, HALF_LENGTH - 0.005), Vector3(0.4, 0.13, 0.05), 0.02)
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
		beam.position = Vector3(side * 0.64, 0.575, -HALF_LENGTH - 3.78)
		beam.rotation.x = PI * 0.5


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color if headlights_on else color.darkened(0.7)
	mat.roughness = 0.2
	mat.emission_enabled = headlights_on
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat
