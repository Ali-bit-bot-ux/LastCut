class_name NoiseSystem
extends RefCounted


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

