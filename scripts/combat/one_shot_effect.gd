class_name OneShotEffect
extends Node3D
## Burst of particles that removes itself. A mark on the wall, if there is one, stays longer and fades out.

@export var lifetime: float = 1.0
## Seconds the "Mark" child stays on the wall.
@export var mark_lifetime: float = 0.0


func _ready() -> void:
	for child: Node in get_children():
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = true
	var tween: Tween = create_tween()
	var mark: MeshInstance3D = get_node_or_null("Mark") as MeshInstance3D
	if mark != null and mark_lifetime > 0.0:
		var look: ShaderMaterial = (mark.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		look.set_shader_parameter(&"fade", 1.0)
		mark.material_override = look
		mark.rotate_object_local(Vector3.BACK, randf() * TAU)
		tween.tween_interval(mark_lifetime)
		tween.tween_property(look, "shader_parameter/fade", 0.0, 1.5)
	else:
		tween.tween_interval(lifetime)
	tween.tween_callback(queue_free)


func drop_mark() -> void:
	var mark: Node3D = get_node_or_null("Mark") as Node3D
	if mark != null:
		mark.visible = false
