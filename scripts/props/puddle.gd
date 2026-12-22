@tool
class_name Puddle
extends Node3D
## Flat irregular water patch with faded edges; low roughness catches the amber lamps.

const WATER: StandardMaterial3D = preload("res://resources/props/mat_puddle.tres")
const SEGMENTS: int = 28

@export var size: Vector2 = Vector2(2.4, 1.6):
	set(value):
		size = value
		_rebuild()
@export var shape_seed: int = 1:
	set(value):
		shape_seed = value
		_rebuild()


# Unowned child: the generated mesh is never saved into scenes.
var _surface: MeshInstance3D = null


func _ready() -> void:
	_rebuild()


func get_water_material() -> StandardMaterial3D:
	return _surface.material_override as StandardMaterial3D if _surface != null else null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _surface == null:
		_surface = MeshInstance3D.new()
		_surface.name = "Surface"
		_surface.material_override = WATER
		_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_surface)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = shape_seed
	var phase_a: float = rng.randf() * TAU
	var phase_b: float = rng.randf() * TAU
	var solid: Color = Color(1.0, 1.0, 1.0, 1.0)
	var clear: Color = Color(1.0, 1.0, 1.0, 0.0)
	var kit: MeshKit = MeshKit.new()
	var rim: Array[Vector3] = []
	for i: int in range(SEGMENTS):
		var angle: float = TAU * float(i) / float(SEGMENTS)
		var radius: float = 0.8 + 0.14 * sin(angle * 3.0 + phase_a) + 0.09 * sin(angle * 5.0 + phase_b)
		rim.append(Vector3(cos(angle) * size.x * 0.5, 0.0, sin(angle) * size.y * 0.5) * radius)
	for i: int in range(SEGMENTS):
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % SEGMENTS]
		var inner_a: Vector3 = a * 0.82
		var inner_b: Vector3 = b * 0.82
		var zero: Vector2 = Vector2.ZERO
		kit.add_triangle(Vector3.ZERO, inner_a, inner_b, Vector3.UP, zero, zero, zero, solid, solid, solid)
		kit.add_triangle(inner_a, a, b, Vector3.UP, zero, zero, zero, solid, clear, clear)
		kit.add_triangle(inner_a, b, inner_b, Vector3.UP, zero, zero, zero, solid, clear, solid)
	_surface.mesh = kit.commit()
