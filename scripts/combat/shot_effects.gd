class_name ShotEffects
extends RefCounted
## What a shot leaves in the air and on the walls. Used by the player, the partner and the guards.

const TRACER_SHADER: Shader = preload("res://resources/effects/tracer.gdshader")
const MUZZLE_SCENE: PackedScene = preload("res://scenes/effects/muzzle_burst.tscn")
const WALL_SCENE: PackedScene = preload("res://scenes/effects/wall_impact.tscn")
const BODY_SCENE: PackedScene = preload("res://scenes/effects/body_impact.tscn")
const PLAYER_TINT: Color = Color(1.0, 0.86, 0.5)
const PARTNER_TINT: Color = Color(0.7, 0.88, 1.0)
const GUARD_TINT: Color = Color(1.0, 0.6, 0.22)
const TRACER_WIDTH: float = 0.022
const TRACER_SEC: float = 0.1
const MIN_TRACER_LENGTH: float = 0.15
## Keeps marks from flickering inside of the wall.
const SURFACE_OFFSET: float = 0.006


static func spawn_tracer(parent: Node, from: Vector3, to: Vector3, tint: Color) -> void:
	var length: float = from.distance_to(to)
	if parent == null or length < MIN_TRACER_LENGTH:
		return
	var kit: MeshKit = MeshKit.new()
	var half: float = TRACER_WIDTH * 0.5
	for side: Vector3 in [Vector3(half, 0.0, 0.0), Vector3(0.0, half, 0.0)]:
		var back: Vector3 = Vector3(0.0, 0.0, length * 0.5)
		kit.add_quad(back - side, -back - side, -back + side, back + side, side.cross(Vector3.BACK).normalized())
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = TRACER_SHADER
	look.set_shader_parameter(&"tint", tint)
	look.set_shader_parameter(&"fade", 1.0)
	var tracer: MeshInstance3D = MeshInstance3D.new()
	tracer.mesh = kit.commit()
	tracer.material_override = look
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tracer)
	tracer.global_transform = Transform3D(MeshKit.basis_along(to - from), from.lerp(to, 0.5))
	var tween: Tween = tracer.create_tween()
	tween.tween_property(look, "shader_parameter/fade", 0.0, TRACER_SEC)
	tween.tween_callback(tracer.queue_free)


## For weapons seen from outside. The first person weapon has a flash of its own.
static func spawn_muzzle(parent: Node, at: Vector3, direction: Vector3) -> void:
	_spawn(MUZZLE_SCENE, parent, at, direction)


## `hit` is the result of a ray cast. An empty one leaves no trace.
static func spawn_impact(parent: Node, hit: Dictionary) -> void:
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"] as Vector3
	# A ray that starts inside of a shape reports no normal.
	if normal.is_zero_approx():
		normal = Vector3.UP
	var target: Object = hit.get("collider") as Object
	var scene: PackedScene = BODY_SCENE if target is CharacterBody3D else WALL_SCENE
	var effect: OneShotEffect = _spawn(scene, parent, (hit["position"] as Vector3) + normal * SURFACE_OFFSET, normal)
	# Doors open and cases are taken away; a hole would stay in the air.
	if effect != null and target is Interactable:
		effect.drop_mark()


static func _spawn(scene: PackedScene, parent: Node, at: Vector3, direction: Vector3) -> OneShotEffect:
	if parent == null or direction.is_zero_approx():
		return null
	var effect: OneShotEffect = scene.instantiate() as OneShotEffect
	effect.transform = Transform3D(MeshKit.basis_along(direction), at)
	if parent is Node3D:
		effect.transform = (parent as Node3D).global_transform.affine_inverse() * effect.transform
	parent.add_child(effect)
	return effect
