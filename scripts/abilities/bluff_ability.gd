class_name BluffAbility
extends CharacterAbility

@export var bluff_radius: float = 4.0
@export var bluff_duration: float = 15.0

var _distracted_guard: GuardAI = null
var _last_reported_sec: int = -1


func _process(_delta: float) -> void:
	if _distracted_guard == null or not is_instance_valid(_distracted_guard):
		if is_active:
			is_active = false
			_distracted_guard = null
			_last_reported_sec = -1
			state_changed.emit(false, get_status_text())
		return

	if _distracted_guard.get_state() != GuardAI.State.DISTRACTED:
		is_active = false
		_distracted_guard = null
		_last_reported_sec = -1
		state_changed.emit(false, get_status_text())
		return

	var whole_sec: int = ceili(maxf(_distracted_guard.get_distraction_time_left(), 0.0))
	if whole_sec != _last_reported_sec:
		_last_reported_sec = whole_sec
		state_changed.emit(true, get_status_text())


func get_ability_name() -> String:
	return "Блеф"


func get_status_text() -> String:
	if _distracted_guard != null and is_instance_valid(_distracted_guard) and _distracted_guard.get_state() == GuardAI.State.DISTRACTED:
		var sec: int = ceili(maxf(_distracted_guard.get_distraction_time_left(), 0.0))
		return "АКТИВЕН (%d с)" % sec
	return "ГОТОВ"


func trigger() -> void:
	if _owner_node == null or not is_instance_valid(_owner_node):
		return

	var target_guard: GuardAI = _find_nearest_bluffable_guard()
	if target_guard == null:
		var fail_msg: String = "Блеф: нет охранника в радиусе %.0f м (или уже тревога)" % bluff_radius
		feedback_triggered.emit(fail_msg)
		state_changed.emit(is_active, get_status_text())
		return

	var applied: bool = target_guard.apply_distraction(_owner_node, bluff_duration)
	if not applied:
		feedback_triggered.emit("Блеф не сработал: охранник в тревоге")
		return

	_distracted_guard = target_guard
	is_active = true
	_last_reported_sec = ceili(bluff_duration)
	var ok_msg: String = "Блеф: охранник отвлечён на %.0f с" % bluff_duration
	feedback_triggered.emit(ok_msg)
	state_changed.emit(true, get_status_text())


func deactivate(_immediate: bool = false) -> void:
	# CRITICAL: Do NOT cancel the guard's DISTRACTED state when switching off Dan!
	# The distraction runs autonomously on GuardAI until its timer expires or ALERT fires.
	pass


func _find_nearest_bluffable_guard() -> GuardAI:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	var owner_pos: Vector3 = _owner_node.global_position
	var best_guard: GuardAI = null
	var best_dist: float = bluff_radius + 0.001

	var guards: Array[Node] = tree.get_nodes_in_group(GuardAI.GUARD_GROUP)
	for node: Node in guards:
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.get_state() == GuardAI.State.ALERT:
			continue
		var dist: float = owner_pos.distance_to(guard.global_position)
		if dist <= bluff_radius and dist < best_dist:
			best_dist = dist
			best_guard = guard

	return best_guard

