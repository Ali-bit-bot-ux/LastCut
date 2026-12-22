class_name NoiseSystem
extends RefCounted


## Quiet noises do not travel through a floor slab.
const QUIET_NOISE_MAX_HEIGHT: float = 2.6


## Behind a wall a quiet noise carries only this share of its radius.
const WALL_SHARE: float = 0.5
const EAR_HEIGHT: float = 1.2


## Quiet noise (steps, a creaking door): nearby guards turn and look, but nobody raises the alarm.
## `through_walls` is for a noise made by the wall itself, like a kicked door.
static func draw_attention(tree: SceneTree, origin: Vector3, radius: float, suspicion: float, through_walls: bool = false) -> int:
	if tree == null or radius <= 0.0:
		return 0
	var noticed: int = 0
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI):
			continue
		var guard: GuardAI = node as GuardAI
		var offset: Vector3 = guard.global_position - origin
		if absf(offset.y) > QUIET_NOISE_MAX_HEIGHT or offset.length() > radius:
			continue
		if not through_walls and offset.length() > radius * WALL_SHARE and _is_behind_wall(tree, origin, guard):
			continue
		if guard.investigate_noise(origin, suspicion):
			noticed += 1
	return noticed


static func _is_behind_wall(tree: SceneTree, origin: Vector3, guard: GuardAI) -> bool:
	var characters: Array[RID] = []
	for group: StringName in [GuardAI.GUARD_GROUP, PlayerCharacter.OPERATIVE_GROUP]:
		for node: Node in tree.get_nodes_in_group(group):
			if node is CollisionObject3D:
				characters.append((node as CollisionObject3D).get_rid())
	var lift: Vector3 = Vector3(0.0, EAR_HEIGHT, 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin + lift, guard.global_position + lift, 0xFFFFFFFF, characters)
	return not guard.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func emit_noise(tree: SceneTree, origin: Vector3, radius: float, instigator: Node3D = null) -> int:
	if tree == null or radius <= 0.0:
		return 0

	var alerted_count: int = 0
	var guards: Array[Node] = tree.get_nodes_in_group(GuardAI.GUARD_GROUP)
	for node: Node in guards:
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized():
			continue
		if origin.distance_to(guard.global_position) <= radius:
			guard.hear_noise(origin, instigator)
			alerted_count += 1
	return alerted_count

