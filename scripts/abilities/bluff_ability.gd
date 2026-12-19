class_name BluffAbility
extends CharacterAbility

const AVAILABILITY_HINT: String = "Блеф доступен"

@export var bluff_radius: float = 7.0
@export var bluff_duration: float = 15.0

var _distracted_guard: GuardAI = null
var _last_reported_sec: int = -1
var _target_available: bool = false


func _process(_delta: float) -> void:
	_refresh_availability()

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


func has_available_target() -> bool:
	return _find_nearest_bluffable_guard() != null


func is_target_available() -> bool:
	return has_available_target()


func get_availability_hint() -> String:
	return AVAILABILITY_HINT if is_target_available() else ""


func trigger() -> void:
	if _owner_node == null or not is_instance_valid(_owner_node):
		return

	var target_guard: GuardAI = _find_nearest_bluffable_guard()
	if target_guard == null:
		var fail_msg: String
		if is_active:
			fail_msg = "Блеф уже активен или нет нового охранника в радиусе %.0f м" % bluff_radius
		else:
			fail_msg = "Блеф: нет охранника в радиусе %.0f м (или уже тревога)" % bluff_radius
		feedback_triggered.emit(fail_msg)
		state_changed.emit(is_active, get_status_text())
		_refresh_availability()
		return

	var applied: bool = target_guard.apply_distraction(_owner_node, bluff_duration)
	if not applied:
		feedback_triggered.emit("Блеф не сработал: охранник в тревоге")
		_refresh_availability()
		return

	_distracted_guard = target_guard
	is_active = true
	_last_reported_sec = ceili(bluff_duration)
	var ok_msg: String = "Блеф: охранник отвлечён на %.0f с" % bluff_duration
	feedback_triggered.emit(ok_msg)
	state_changed.emit(true, get_status_text())
	_refresh_availability()


func deactivate(_immediate: bool = false) -> void:
	# CRITICAL: Do NOT cancel the guard's DISTRACTED state when switching off Dan!
	# The distraction runs autonomously on GuardAI until its timer expires or ALERT fires.
	pass


func _refresh_availability() -> void:
	var now_available: bool = has_available_target()
	if now_available != _target_available:
		_target_available = now_available
		availability_changed.emit(_target_available, AVAILABILITY_HINT if _target_available else "")


func _is_guard_bluffable(guard: GuardAI) -> bool:
	if guard == null or not is_instance_valid(guard):
		return false
	var st: GuardAI.State = guard.get_state()
	return st == GuardAI.State.PATROL or st == GuardAI.State.SUSPICIOUS


func _find_nearest_bluffable_guard() -> GuardAI:
	if _owner_node == null or not is_instance_valid(_owner_node):
		return null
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
		if not _is_guard_bluffable(guard):
			continue
		var dist: float = owner_pos.distance_to(guard.global_position)
		if dist <= bluff_radius and dist < best_dist:
			best_dist = dist
			best_guard = guard

	return best_guard

