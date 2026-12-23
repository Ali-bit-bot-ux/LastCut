class_name PistolModel
extends RefCounted
## Service pistol of both heroes and of the guards, barrel towards -Z, origin between grip and slide.
## Victor carries a slim one with a suppressor, everyone else a heavier one with a compensator.

const STEEL_COLOR: Color = Color(0.21, 0.22, 0.245)
const BARREL_COLOR: Color = Color(0.4, 0.41, 0.43)
const GRIP_COLOR: Color = Color(0.09, 0.09, 0.1)
const VICTOR_FRAME_COLOR: Color = Color(0.25, 0.275, 0.3)
const HEAVY_FRAME_COLOR: Color = Color(0.34, 0.295, 0.25)
const GRIP_TILT: float = deg_to_rad(16.0)
## Meshes are shared by every pistol in the location and freed with the last one.
const CACHE_KEY: String = "pistol_%s_%s"


## Adds the parts to `parent`. The slide is a separate node because it moves with every shot.
static func build(parent: Node3D, has_suppressor: bool) -> void:
	var steel: StandardMaterial3D = _metal(STEEL_COLOR, 0.45, 0.38)
	var frame: StandardMaterial3D = _metal(VICTOR_FRAME_COLOR if has_suppressor else HEAVY_FRAME_COLOR, 0.25, 0.52)
	var grip: StandardMaterial3D = _metal(GRIP_COLOR, 0.0, 0.8)
	_add(parent, "FrameMesh", has_suppressor, _build_frame, frame)
	_add(parent, "GripMesh", has_suppressor, _build_grip, grip)
	_add(parent, "SlideMesh", has_suppressor, _build_slide, steel).position = get_slide_position()
	_add(parent, "BarrelMesh", has_suppressor, _build_barrel, _metal(BARREL_COLOR, 0.8, 0.3))
	if has_suppressor:
		_add(parent, "SuppressorMesh", true, _build_suppressor, _metal(STEEL_COLOR * 0.8, 0.45, 0.48))
	else:
		_add(parent, "BarrelShroudMesh", false, _build_compensator, steel)
	var dots: StandardMaterial3D = StandardMaterial3D.new()
	dots.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dots.albedo_color = Color(0.55, 0.95, 0.72) if has_suppressor else Color(1.0, 0.66, 0.3)
	_add(parent, "FrontSightMesh", has_suppressor, _build_sight_dots, dots)


static func get_slide_position() -> Vector3:
	return Vector3(0.0, 0.03, -0.045)


## Where the bullet leaves the barrel.
static func get_muzzle_position(has_suppressor: bool) -> Vector3:
	return Vector3(0.0, 0.03, -0.312 if has_suppressor else -0.186)


static func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(color, 1.0)
	mat.metallic = metallic
	mat.metallic_specular = 0.6
	mat.roughness = roughness
	mat.rim_enabled = true
	mat.rim = 0.35
	mat.rim_tint = 0.3
	return mat


static func _add(parent: Node3D, part_name: String, is_slim: bool, builder: Callable, material: Material) -> MeshInstance3D:
	var key: String = CACHE_KEY % [part_name, str(is_slim)]
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		var kit: MeshKit = MeshKit.new()
		builder.call(kit, 1.0 if is_slim else 1.14)
		mesh = kit.commit()
		MeshKit.store_cached(key, mesh)
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## `w` widens the heavy variant.
static func _build_frame(kit: MeshKit, w: float) -> void:
	kit.add_bevel_box(Vector3(0.0, 0.0045, -0.05), Vector3(0.0265 * w, 0.021, 0.168), 0.003)
	# Accessory rail under the barrel.
	for i: int in range(4):
		kit.add_bevel_box(Vector3(0.0, -0.0085, -0.088 - float(i) * 0.0115), Vector3(0.021 * w, 0.006, 0.0065), 0.001)
	# Beavertail over the hand.
	kit.add_bevel_box(Vector3(0.0, 0.0065, 0.036), Vector3(0.021 * w, 0.01, 0.02), 0.004, Basis(Vector3.RIGHT, -0.12))
	# Trigger guard.
	var guard: Array[Vector3] = [
		Vector3(0.0, -0.004, -0.071), Vector3(0.0, -0.022, -0.073), Vector3(0.0, -0.032, -0.063),
		Vector3(0.0, -0.035, -0.045), Vector3(0.0, -0.032, -0.028), Vector3(0.0, -0.026, -0.016),
	]
	for i: int in range(guard.size() - 1):
		kit.add_beam(guard[i], guard[i + 1] + (guard[i + 1] - guard[i]).normalized() * 0.0015, 0.0105 * w, 0.0042)
	# Trigger.
	kit.add_beam(Vector3(0.0, -0.004, -0.038), Vector3(0.0, -0.016, -0.0415), 0.0065, 0.0045)
	kit.add_beam(Vector3(0.0, -0.016, -0.0415), Vector3(0.0, -0.0255, -0.039), 0.0065, 0.004)
	for side: float in [-1.0, 1.0]:
		# Slide stop, takedown lever, pins.
		kit.add_bevel_box(Vector3(side * 0.0142 * w, 0.0085, -0.022), Vector3(0.0032, 0.0055, 0.03), 0.0014)
		kit.add_bevel_box(Vector3(side * 0.0142 * w, 0.0065, -0.062), Vector3(0.003, 0.006, 0.009), 0.0014)
		kit.add_frustum(Vector3(side * 0.012 * w, -0.0015, -0.012), Vector3(side * 0.0142 * w, -0.0015, -0.012), 0.0024, 0.0024, 8, true)


static func _build_grip(kit: MeshKit, w: float) -> void:
	var down: Basis = Basis(Vector3.RIGHT, GRIP_TILT)
	var top: Vector3 = Vector3(0.0, -0.002, 0.012)
	var sections: Array[PackedVector3Array] = []
	# Height below the frame, half width, half depth, forward shift: palm swell and a flared foot.
	for ring: Vector4 in [
		Vector4(0.0, 0.0128, 0.0235, 0.0), Vector4(0.014, 0.0132, 0.0225, 0.001), Vector4(0.032, 0.0146, 0.0232, -0.0012),
		Vector4(0.052, 0.0152, 0.0242, -0.0018), Vector4(0.072, 0.0145, 0.0238, 0.0), Vector4(0.092, 0.0142, 0.0246, 0.0014),
		Vector4(0.1, 0.0152, 0.0262, 0.0014),
	]:
		var section: PackedVector3Array = PackedVector3Array()
		for i: int in range(16):
			var angle: float = TAU * float(i) / 16.0
			# Superellipse: between a rectangle and an oval.
			var x: float = signf(cos(angle)) * pow(absf(cos(angle)), 0.62) * ring.y * w
			var z: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.62) * ring.z + ring.w
			section.append(top + down * Vector3(x, -ring.x, z))
		sections.append(section)
	kit.add_loft(sections, true, 60.0)
	# Checkered side panels.
	for side: float in [-1.0, 1.0]:
		for row: int in range(9):
			for column: int in range(4):
				var at: Vector3 = Vector3(side * 0.0142 * w, -0.024 - float(row) * 0.0066, (float(column) - 1.5) * 0.0074 - 0.001)
				kit.add_box(top + down * at, Vector3(0.0022, 0.004, 0.0046), down)
	# Ribbed back strap and the foot of the magazine.
	for row: int in range(10):
		kit.add_box(top + down * Vector3(0.0, -0.022 - float(row) * 0.0066, 0.0225), Vector3(0.016 * w, 0.0028, 0.0026), down)
	kit.add_bevel_box(top + down * Vector3(0.0, -0.1035, 0.0), Vector3(0.0285 * w, 0.0085, 0.054), 0.003, down)


## Origin in the middle of the slide.
static func _build_slide(kit: MeshKit, w: float) -> void:
	var half: float = 0.0135 * w
	var profile: Array[Vector2] = [
		Vector2(-half, -0.0125), Vector2(-half, 0.006), Vector2(-half * 0.72, 0.0135), Vector2(half * 0.72, 0.0135),
		Vector2(half, 0.006), Vector2(half, -0.0125),
	]
	var sections: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(-0.0935, 0.86), Vector2(-0.0895, 1.0), Vector2(0.0895, 1.0), Vector2(0.0925, 0.9)]:
		var section: PackedVector3Array = PackedVector3Array()
		for point: Vector2 in profile:
			section.append(Vector3(point.x * cut.y, point.y * cut.y, cut.x))
		sections.append(section)
	kit.add_loft(sections, true, 20.0)
	for face: int in [0, sections.size() - 1]:
		for i: int in range(1, profile.size() - 1):
			kit.add_triangle(sections[face][0], sections[face][i], sections[face][i + 1], Vector3.FORWARD if face == 0 else Vector3.BACK)
	# Cocking serrations at both ends.
	for side: float in [-1.0, 1.0]:
		for i: int in range(7):
			kit.add_bevel_box(Vector3(side * half, -0.0035, 0.045 + float(i) * 0.0062), Vector3(0.0018, 0.0165, 0.0032), 0.0008, Basis(Vector3.RIGHT, -0.12))
		for i: int in range(4):
			kit.add_bevel_box(Vector3(side * half, -0.0035, -0.082 + float(i) * 0.0062), Vector3(0.0018, 0.0165, 0.0032), 0.0008, Basis(Vector3.RIGHT, -0.12))
	# Rear sight with a notch, front sight, extractor.
	for side: float in [-1.0, 1.0]:
		kit.add_bevel_box(Vector3(side * 0.0066, 0.0178, 0.079), Vector3(0.0062, 0.0075, 0.0085), 0.0012)
	kit.add_bevel_box(Vector3(0.0, 0.0148, 0.079), Vector3(0.0192, 0.0034, 0.0115), 0.001)
	kit.add_bevel_box(Vector3(0.0, 0.0172, -0.082), Vector3(0.0036, 0.0078, 0.0085), 0.001)
	kit.add_bevel_box(Vector3(half, 0.003, 0.012), Vector3(0.0018, 0.0032, 0.017), 0.0008)


## Bright steel: chamber in the ejection port and the crown at the front.
static func _build_barrel(kit: MeshKit, w: float) -> void:
	var slide: Vector3 = get_slide_position()
	kit.add_bevel_box(slide + Vector3(0.0044 * w, 0.0088, -0.014), Vector3(0.0165 * w, 0.0102, 0.034), 0.0012)
	kit.add_frustum(slide + Vector3(0.0, 0.0, -0.08), slide + Vector3(0.0, 0.0, -0.0985), 0.0074, 0.0074, 16, true)


static func _build_suppressor(kit: MeshKit, _w: float) -> void:
	var at: Vector3 = Vector3(0.0, 0.03, 0.0)
	# Distance along the barrel and radius: grip ring, tube with grooves, rounded mouth, bore.
	var profile: Array[Vector2] = [
		Vector2(0.142, 0.0095), Vector2(0.144, 0.0155), Vector2(0.156, 0.0155), Vector2(0.1575, 0.0145), Vector2(0.16, 0.0145),
		Vector2(0.162, 0.0165), Vector2(0.272, 0.0165), Vector2(0.274, 0.0155), Vector2(0.277, 0.0155), Vector2(0.279, 0.0165),
		Vector2(0.303, 0.0165), Vector2(0.308, 0.0145), Vector2(0.308, 0.0062), Vector2(0.29, 0.0056),
	]
	_add_turned(kit, at, profile, 20)


static func _build_compensator(kit: MeshKit, w: float) -> void:
	var at: Vector3 = Vector3(0.0, 0.03, 0.0)
	kit.add_bevel_box(at + Vector3(0.0, -0.0005, -0.1605), Vector3(0.0262 * w, 0.0245, 0.041), 0.004)
	for i: int in range(2):
		kit.add_bevel_box(at + Vector3(0.0, 0.0118, -0.152 - float(i) * 0.0145), Vector3(0.0185 * w, 0.004, 0.0042), 0.001)
	_add_turned(kit, at, [Vector2(0.18, 0.0108), Vector2(0.185, 0.0098), Vector2(0.185, 0.0062), Vector2(0.17, 0.0056)] as Array[Vector2], 16)


## Turned part along the barrel; `profile` is (distance forward, radius).
static func _add_turned(kit: MeshKit, at: Vector3, profile: Array[Vector2], sides: int) -> void:
	for i: int in range(profile.size() - 1):
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		if absf(a.x - b.x) < 0.0005:
			for j: int in range(sides):
				var from: Vector2 = Vector2.from_angle(TAU * float(j) / float(sides))
				var to: Vector2 = Vector2.from_angle(TAU * float(j + 1) / float(sides))
				var center: Vector3 = at + Vector3(0.0, 0.0, -a.x)
				kit.add_quad(
					center + Vector3(from.x, from.y, 0.0) * a.y, center + Vector3(to.x, to.y, 0.0) * a.y,
					center + Vector3(to.x, to.y, 0.0) * b.y, center + Vector3(from.x, from.y, 0.0) * b.y, Vector3.FORWARD
				)
		else:
			kit.add_frustum(at + Vector3(0.0, 0.0, -a.x), at + Vector3(0.0, 0.0, -b.x), a.y, b.y, sides, false)


## Three luminous dots seen by the shooter.
static func _build_sight_dots(kit: MeshKit, _w: float) -> void:
	var slide: Vector3 = get_slide_position()
	for spot: Vector3 in [Vector3(-0.0066, 0.0182, 0.0834), Vector3(0.0066, 0.0182, 0.0834), Vector3(0.0, 0.0185, -0.0775)]:
		kit.add_frustum(slide + spot, slide + spot + Vector3(0.0, 0.0, 0.0006), 0.0011, 0.0011, 8, true)
