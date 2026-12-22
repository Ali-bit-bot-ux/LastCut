class_name NoiseSystem
extends RefCounted


## Quiet noises do not travel through a floor slab.
const QUIET_NOISE_MAX_HEIGHT: float = 2.6


## Quiet noise (steps, a creaking door): nearby guards turn and look, but nobody raises the alarm.
static func draw_attention(tree: SceneTree, origin: Vector3, radius: float, suspicion: float) -> int:
	if tree == null or radius <= 0.0:
		return 0
	var noticed: int = 0
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI):
			continue
		var guard: GuardAI = node as GuardAI
		var offset: Vector3 = guard.global_position - origin
		if absf(offset.y) <= QUIET_NOISE_MAX_HEIGHT and offset.length() <= radius and guard.investigate_noise(origin, suspicion):
			noticed += 1
	return noticed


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

