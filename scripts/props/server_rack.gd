@tool
class_name ServerRack
extends PropBody
## Server cabinet facing +Z: perforated doors, units and status lights. Full-height cover.

const BODY: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const CYAN: StandardMaterial3D = preload("res://resources/props/mat_led_cyan.tres")
const GREEN: StandardMaterial3D = preload("res://resources/props/mat_led_green.tres")
const SIZE: Vector3 = Vector3(0.8, 2.1, 0.9)
const UNITS: int = 9

@export_range(0, 3, 1) var led_seed: int = 0:
	set(value):
		led_seed = value
		rebuild()


func _build() -> void:
	var body: ArrayMesh = MeshKit.get_cached("rack_body")
	if body == null:
		body = _create_body()
		MeshKit.store_cached("rack_body", body)
	add_mesh_part("BodyMesh", body, BODY)
	for is_cyan: bool in [true, false]:
		var key: String = "rack_led_%d_%s" % [led_seed, str(is_cyan)]
		var leds: ArrayMesh = MeshKit.get_cached(key)
		if leds == null:
			leds = _create_leds(is_cyan)
			MeshKit.store_cached(key, leds)
		add_mesh_part("Leds", leds, CYAN if is_cyan else GREEN).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, SIZE.y * 0.5, 0.0), SIZE)


static func _create_body() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, SIZE.y * 0.5, -0.03), Vector3(SIZE.x, SIZE.y, SIZE.z - 0.06))
	for x: float in [-1.0, 1.0]:
		kit.add_box(Vector3(x * (SIZE.x * 0.5 - 0.03), SIZE.y * 0.5, SIZE.z * 0.5 - 0.02), Vector3(0.06, SIZE.y, 0.05))
	for i: int in range(UNITS):
		var y: float = 0.2 + float(i) * 0.21
		kit.add_box(Vector3(0.0, y, SIZE.z * 0.5 - 0.045), Vector3(SIZE.x - 0.16, 0.16, 0.05))
		kit.add_box(Vector3(-0.24, y, SIZE.z * 0.5 - 0.01), Vector3(0.03, 0.1, 0.03))
	return kit.commit()


func _create_leds(is_cyan: bool) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 100 + led_seed
	var kit: MeshKit = MeshKit.new()
	for i: int in range(UNITS):
		var y: float = 0.2 + float(i) * 0.21
		for slot: int in range(7):
			var lit: float = rng.randf()
			var x: float = -0.1 + float(slot) * 0.055
			if (lit < 0.3) == is_cyan and lit < 0.75:
				kit.add_box(Vector3(x, y + 0.03 * signf(lit - 0.5), SIZE.z * 0.5 - 0.016), Vector3(0.022, 0.016, 0.012))
	return kit.commit()
