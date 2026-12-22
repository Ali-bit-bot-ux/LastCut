@tool
class_name DisplayCase
extends PropBody
## Auction vitrine: wooden pedestal, glass hood and one antique. Works as cover.

enum Exhibit {
	VASE = 0,
	MASK = 1,
	BUST = 2,
	CROWN = 3,
}

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_panel_wood.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const MARBLE: StandardMaterial3D = preload("res://resources/props/mat_marble.tres")
const GLASS: StandardMaterial3D = preload("res://resources/props/mat_glass_clean.tres")
const PEDESTAL_HEIGHT: float = 0.95
const GLASS_HEIGHT: float = 0.75
const WIDTH: float = 0.9

@export var exhibit: Exhibit = Exhibit.VASE:
	set(value):
		exhibit = value
		rebuild()


func _build() -> void:
	add_mesh_part("PedestalMesh", _cached("case_pedestal", _create_pedestal), WOOD)
	add_mesh_part("TrimMesh", _cached("case_trim", _create_trim), GOLD)
	add_mesh_part("GlassMesh", _cached("case_glass", _create_glass), GLASS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var is_stone: bool = exhibit == Exhibit.BUST or exhibit == Exhibit.VASE
	add_mesh_part("ExhibitMesh", _cached("case_exhibit_%d" % exhibit, _create_exhibit), MARBLE if is_stone else GOLD)
	var height: float = PEDESTAL_HEIGHT + GLASS_HEIGHT
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(WIDTH, height, WIDTH))


func _cached(key: String, factory: Callable) -> ArrayMesh:
	var mesh: ArrayMesh = MeshKit.get_cached(key)
	if mesh == null:
		mesh = factory.call() as ArrayMesh
		MeshKit.store_cached(key, mesh)
	return mesh


static func _create_pedestal() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, 0.06, 0.0), Vector3(WIDTH, 0.12, WIDTH))
	kit.add_box(Vector3(0.0, 0.5, 0.0), Vector3(WIDTH - 0.14, 0.78, WIDTH - 0.14))
	kit.add_box(Vector3(0.0, PEDESTAL_HEIGHT - 0.04, 0.0), Vector3(WIDTH, 0.08, WIDTH))
	return kit.commit()


static func _create_trim() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var half: float = WIDTH * 0.5 - 0.02
	var top: float = PEDESTAL_HEIGHT + GLASS_HEIGHT
	for x: float in [-half, half]:
		for z: float in [-half, half]:
			kit.add_box(Vector3(x, PEDESTAL_HEIGHT + GLASS_HEIGHT * 0.5, z), Vector3(0.025, GLASS_HEIGHT, 0.025))
	for side: float in [-1.0, 1.0]:
		for y: float in [PEDESTAL_HEIGHT + 0.012, top - 0.012]:
			kit.add_box(Vector3(0.0, y, side * half), Vector3(WIDTH - 0.02, 0.025, 0.025))
			kit.add_box(Vector3(side * half, y, 0.0), Vector3(0.025, 0.025, WIDTH - 0.02))
	# Engraved plate.
	kit.add_box(Vector3(0.0, 0.72, WIDTH * 0.5 - 0.065), Vector3(0.26, 0.1, 0.02))
	return kit.commit()


static func _create_glass() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, PEDESTAL_HEIGHT + GLASS_HEIGHT * 0.5, 0.0), Vector3(WIDTH - 0.05, GLASS_HEIGHT - 0.02, WIDTH - 0.05))
	return kit.commit()


func _create_exhibit() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var base: Vector3 = Vector3(0.0, PEDESTAL_HEIGHT, 0.0)
	match exhibit:
		Exhibit.VASE:
			_add_profile(kit, base, PackedVector2Array([
				Vector2(0.09, 0.0), Vector2(0.07, 0.05), Vector2(0.17, 0.2), Vector2(0.18, 0.3), Vector2(0.08, 0.43), Vector2(0.12, 0.5),
			]))
		Exhibit.BUST:
			_add_profile(kit, base, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.09, 0.08), Vector2(0.19, 0.18), Vector2(0.07, 0.28), Vector2(0.06, 0.32)]))
			_add_profile(kit, base + Vector3(0.0, 0.32, 0.0), PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.1, 0.08), Vector2(0.1, 0.16), Vector2(0.03, 0.24)]))
		Exhibit.MASK:
			kit.add_beam(base, base + Vector3(0.0, 0.2, 0.0), 0.03, 0.03)
			for side: float in [-1.0, 1.0]:
				kit.add_box(base + Vector3(side * 0.07, 0.36, 0.0), Vector3(0.15, 0.34, 0.05), Basis(Vector3.UP, side * 0.35))
			kit.add_box(base + Vector3(0.0, 0.34, 0.06), Vector3(0.05, 0.16, 0.06))
		Exhibit.CROWN:
			kit.add_frustum(base + Vector3(0.0, 0.1, 0.0), base + Vector3(0.0, 0.2, 0.0), 0.15, 0.16, 12, false)
			kit.add_frustum(base, base + Vector3(0.0, 0.1, 0.0), 0.2, 0.17, 12, true)
			for i: int in range(6):
				var angle: float = TAU * float(i) / 6.0
				var foot: Vector3 = base + Vector3(cos(angle) * 0.155, 0.2, sin(angle) * 0.155)
				kit.add_frustum(foot, foot + Vector3(0.0, 0.14, 0.0), 0.045, 0.004, 4, false)
	return kit.commit()


static func _add_profile(kit: MeshKit, base: Vector3, profile: PackedVector2Array) -> void:
	for i: int in range(profile.size() - 1):
		var low: Vector2 = profile[i]
		var high: Vector2 = profile[i + 1]
		kit.add_frustum(base + Vector3(0.0, low.y, 0.0), base + Vector3(0.0, high.y, 0.0), low.x, high.x, 12, false)
