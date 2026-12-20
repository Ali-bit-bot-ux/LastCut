class_name PartnerAI
extends Node

enum Order {
	FOLLOW = 0,
	HOLD = 1,
}

enum RuntimeState {
	IDLE = 0,
	FOLLOWING = 1,
	HOLDING = 2,
	COMBAT_ASSIST = 3,
	DISABLED = 4,
}

signal order_changed(new_order: Order)
signal state_changed(new_state: RuntimeState)
signal assist_fired(target: GuardAI, hit: bool, damage: float)
signal assist_melee_performed(target: GuardAI, damage: float)

@export var follow_min_distance: float = 3.0
@export var follow_max_distance: float = 3.8
@export var turn_speed: float = 8.0
@export var combat_range: float = 14.0
@export var dan_melee_range: float = 3.0
@export var victor_fire_interval: float = 1.1
@export var dan_fire_interval: float = 0.9
@export var dan_melee_interval: float = 0.85
@export var victor_spread_deg: float = 0.8
@export var dan_spread_deg: float = 4.5
@export var damage_multiplier: float = 0.6

var _owner_char: PlayerCharacter = null
var _nav_agent: NavigationAgent3D = null
var _order: Order = Order.FOLLOW
var _runtime_state: RuntimeState = RuntimeState.IDLE
var _is_following_move: bool = false
var _last_nav_target: Vector3 = Vector3.INF
var _last_nav_map_iteration: int = -1
var _combat_cooldown: float = 0.25


func setup(owner_character: PlayerCharacter, nav_agent: NavigationAgent3D) -> void:
	_owner_char = owner_character
	_nav_agent = nav_agent
	if _nav_agent != null:
		_nav_agent.path_desired_distance = maxf(_nav_agent.path_desired_distance, 0.85)
		_nav_agent.target_desired_distance = maxf(_nav_agent.target_desired_distance, 0.85)


func set_order(new_order: Order) -> void:
	if _order == new_order:
		return
	_order = new_order
	if _order == Order.HOLD:
		_is_following_move = false
	order_changed.emit(_order)


func toggle_order() -> Order:
	var next_order: Order = Order.HOLD if _order == Order.FOLLOW else Order.FOLLOW
	set_order(next_order)
	return next_order


func get_order() -> Order:
	return _order


func get_effective_order() -> Order:
	if is_bluff_hold_active():
		return Order.HOLD
	return _order


func get_runtime_state() -> RuntimeState:
	return _runtime_state


func notify_disabled() -> void:
	_is_following_move = false
	_combat_cooldown = 0.25
	_set_runtime_state(RuntimeState.DISABLED)


func notify_active_state_changed(is_active: bool) -> void:
	if is_active:
		_is_following_move = false
		_combat_cooldown = 0.25
		_set_runtime_state(RuntimeState.IDLE)


func is_bluff_hold_active() -> bool:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return false
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized():
			continue
		if guard.get_state() == GuardAI.State.DISTRACTED and guard.get_distraction_source() == _owner_char:
			return true
	return false


func get_hud_status_text() -> String:
	if _owner_char != null and (_owner_char.is_downed() or _owner_char.is_dead()):
		return "Напарник: Ранен"
	if _runtime_state == RuntimeState.COMBAT_ASSIST:
		return "Напарник: В бою"
	if get_effective_order() == Order.HOLD:
		return "Напарник: Ждет"
	return "Напарник: За мной"


func should_ignore_for_guard_vision() -> bool:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return false
	if _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return false
	if _find_active_leader() == null:
		return false
	if get_effective_order() != Order.FOLLOW:
		return false
	if is_bluff_hold_active():
		return false
	if _has_any_alert_guard():
		return false
	return true


func compute_partner_velocity(delta: float) -> Vector2:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return Vector2.ZERO
	if _owner_char.is_downed() or _owner_char.is_dead():
		_is_following_move = false
		_set_runtime_state(RuntimeState.DISABLED)
		return Vector2.ZERO
	if _owner_char.is_active():
		_is_following_move = false
		_set_runtime_state(RuntimeState.IDLE)
		return Vector2.ZERO

	var leader: PlayerCharacter = _find_active_leader()
	if leader == null:
		_is_following_move = false
		_combat_cooldown = 0.25
		_set_runtime_state(RuntimeState.IDLE)
		return Vector2.ZERO

	var combat_target: GuardAI = _find_combat_assist_target()
	if combat_target != null:
		return _process_combat_assist(combat_target, delta)
	_combat_cooldown = 0.25

	if get_effective_order() == Order.HOLD:
		_is_following_move = false
		_set_runtime_state(RuntimeState.HOLDING)
		return Vector2.ZERO

	_set_runtime_state(RuntimeState.FOLLOWING)

	if _owner_char.is_crouching() != leader.is_crouching():
		_owner_char.set_crouching(leader.is_crouching())

	var offset: Vector3 = leader.global_position - _owner_char.global_position
	var horiz_dist: float = Vector2(offset.x, offset.z).length()
	var vert_diff: float = absf(offset.y)

	if horiz_dist > follow_max_distance or vert_diff > 2.2:
		_is_following_move = true
	elif horiz_dist < follow_min_distance and vert_diff <= 1.8:
		_is_following_move = false

	if not _is_following_move:
		return Vector2.ZERO

	if _nav_agent == null:
		return Vector2.ZERO
	var nav_map: RID = _nav_agent.get_navigation_map()
	var map_iteration: int = NavigationServer3D.map_get_iteration_id(nav_map) if nav_map.is_valid() else 0
	if map_iteration <= 0:
		return Vector2.ZERO

	var leader_pos: Vector3 = leader.global_position
	if _last_nav_target == Vector3.INF or _last_nav_target.distance_to(leader_pos) > 0.25 or map_iteration != _last_nav_map_iteration:
		_last_nav_target = leader_pos
		_last_nav_map_iteration = map_iteration
		_nav_agent.target_position = leader_pos

	var next_pos: Vector3 = _nav_agent.get_next_path_position()
	var move_dir: Vector3 = next_pos - _owner_char.global_position
	move_dir.y = 0.0
	if move_dir.length_squared() <= 0.0025:
		return Vector2.ZERO

	move_dir = move_dir.normalized()
	_face_direction(move_dir, delta)
	var base_speed: float = _owner_char.profile.move_speed if _owner_char.profile != null else 5.0
	var move_speed: float = base_speed * (PlayerCharacter.CROUCH_SPEED_MULTIPLIER if _owner_char.is_crouching() else 1.0)
	return Vector2(move_dir.x, move_dir.z) * move_speed


func _find_combat_assist_target() -> GuardAI:
	# Implemented in Step 44 (COMBAT_ASSIST).
	return null


func _process_combat_assist(_target: GuardAI, _delta: float) -> Vector2:
	# Implemented in Step 44 (COMBAT_ASSIST).
	return Vector2.ZERO


func _find_active_leader() -> PlayerCharacter:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return null
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP):
		if not (node is PlayerCharacter) or not is_instance_valid(node) or node == _owner_char:
			continue
		var op: PlayerCharacter = node as PlayerCharacter
		if op.is_active() and not op.is_downed() and not op.is_dead():
			return op
	return null


func _has_any_alert_guard() -> bool:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return false
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if not guard.is_neutralized() and guard.get_state() == GuardAI.State.ALERT:
			return true
	return false


func _face_direction(flat_dir: Vector3, delta: float) -> void:
	if _owner_char == null or flat_dir.length_squared() <= 0.0001:
		return
	var desired_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	_owner_char.rotation.y = lerp_angle(_owner_char.rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _set_runtime_state(new_state: RuntimeState) -> void:
	if _runtime_state == new_state:
		return
	_runtime_state = new_state
	state_changed.emit(_runtime_state)

