class_name PartnerAI
extends Node

enum Order {
	FOLLOW = 0,
	HOLD = 1,
	MOVE_TO_POINT = 2,
	AUTO_BLUFF = 3,
}

enum RuntimeState {
	IDLE = 0,
	FOLLOWING = 1,
	HOLDING = 2,
	COMBAT_ASSIST = 3,
	DISABLED = 4,
	MOVING_TO_POINT = 5,
	WAITING_FOR_BLUFF = 6,
}

signal order_changed(new_order: Order)
signal state_changed(new_state: RuntimeState)
signal assist_fired(target: GuardAI, hit: bool, damage: float)
signal assist_melee_performed(target: GuardAI, damage: float)
signal tactical_point_reached(character: PlayerCharacter, point_label: String)
signal auto_bluff_triggered(character: PlayerCharacter, guard: GuardAI)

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
var _nav_steering: NavSteering = NavSteering.new()
var _order: Order = Order.FOLLOW
var _runtime_state: RuntimeState = RuntimeState.IDLE
var _is_following_move: bool = false
var _last_nav_target: Vector3 = Vector3.INF
var _last_nav_map_iteration: int = -1
var _combat_cooldown: float = 0.25
var _stand_retry_timer: float = 0.0
var _was_following_partner: bool = false
var _tactical_target: Vector3 = Vector3.INF
var _tactical_point_label: String = ""
var _tactical_point_arrived: bool = false
var _arrival_signal_sent: bool = false
var _auto_bluff_done: bool = false


func setup(owner_character: PlayerCharacter, nav_agent: NavigationAgent3D) -> void:
	_owner_char = owner_character
	_nav_agent = nav_agent
	if _nav_agent != null:
		_nav_agent.path_desired_distance = maxf(_nav_agent.path_desired_distance, 0.85)
		_nav_agent.target_desired_distance = maxf(_nav_agent.target_desired_distance, 0.85)


func set_order(new_order: Order) -> void:
	var prev_order: Order = _order
	_order = new_order
	if _order == Order.HOLD or _order == Order.FOLLOW:
		_clear_tactical_plan()
	if _order == Order.HOLD:
		_is_following_move = false
	if _owner_char != null and not _owner_char.is_active() and not _owner_char.is_downed() and not _owner_char.is_dead():
		if _runtime_state != RuntimeState.COMBAT_ASSIST:
			if _order == Order.HOLD:
				_set_runtime_state(RuntimeState.HOLDING)
			elif _order == Order.FOLLOW:
				_set_runtime_state(RuntimeState.FOLLOWING)
	if prev_order != _order:
		order_changed.emit(_order)


func toggle_order() -> Order:
	var next_order: Order = Order.HOLD if _order == Order.FOLLOW else Order.FOLLOW
	_clear_tactical_plan()
	set_order(next_order)
	return next_order


func assign_move_to_point(world_pos: Vector3, point_label: String = "") -> void:
	_tactical_target = world_pos
	_tactical_point_label = point_label
	_tactical_point_arrived = false
	_arrival_signal_sent = false
	_auto_bluff_done = false
	_is_following_move = false
	_last_nav_target = Vector3.INF
	_order = Order.MOVE_TO_POINT
	_set_runtime_state(RuntimeState.MOVING_TO_POINT)
	order_changed.emit(_order)


func assign_auto_bluff(world_pos: Vector3, point_label: String = "") -> void:
	if not _is_dan_operative():
		assign_move_to_point(world_pos, point_label)
		return
	_tactical_target = world_pos
	_tactical_point_label = point_label
	_tactical_point_arrived = false
	_arrival_signal_sent = false
	_auto_bluff_done = false
	_is_following_move = false
	_last_nav_target = Vector3.INF
	_order = Order.AUTO_BLUFF
	_set_runtime_state(RuntimeState.MOVING_TO_POINT)
	order_changed.emit(_order)


func get_tactical_target() -> Vector3:
	return _tactical_target


func has_reached_tactical_point() -> bool:
	return _tactical_point_arrived


func _clear_tactical_plan() -> void:
	_tactical_target = Vector3.INF
	_tactical_point_label = ""
	_tactical_point_arrived = false
	_arrival_signal_sent = false
	_auto_bluff_done = false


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
	_was_following_partner = false
	_combat_cooldown = 0.25
	_stand_retry_timer = 0.0
	var had_tactical: bool = (_order == Order.MOVE_TO_POINT or _order == Order.AUTO_BLUFF)
	_clear_tactical_plan()
	if had_tactical:
		_order = Order.FOLLOW
		order_changed.emit(_order)
	_set_runtime_state(RuntimeState.DISABLED)


func notify_active_state_changed(is_active: bool) -> void:
	if is_active:
		_is_following_move = false
		_was_following_partner = false
		_stand_retry_timer = 0.0
		if _order == Order.MOVE_TO_POINT or _order == Order.AUTO_BLUFF:
			_order = Order.FOLLOW
			_clear_tactical_plan()
			order_changed.emit(_order)
		_set_runtime_state(RuntimeState.IDLE)


func is_bluff_hold_active() -> bool:
	return _find_my_distracted_guard() != null


func get_hud_status_text() -> String:
	if _owner_char != null and (_owner_char.is_downed() or _owner_char.is_dead()):
		return "Напарник: Ранен"
	if _runtime_state == RuntimeState.COMBAT_ASSIST:
		return "Напарник: В бою"
	if _runtime_state == RuntimeState.MOVING_TO_POINT:
		return "Напарник: Идет к точке"
	if _runtime_state == RuntimeState.WAITING_FOR_BLUFF:
		return "Напарник: Ждет патруль"
	if get_effective_order() == Order.HOLD:
		return "Напарник: Ждет"
	return "Напарник: За мной"


func should_ignore_for_guard_vision() -> bool:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return false
	if _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return false
	if _find_active_leader() == null and not (_was_following_partner and _is_switcher_transitioning()):
		return false
	var is_moving_on_plan: bool = (
		(_order == Order.MOVE_TO_POINT or _order == Order.AUTO_BLUFF)
		and not _tactical_point_arrived
	)
	if get_effective_order() != Order.FOLLOW and not is_moving_on_plan:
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
		_combat_cooldown = maxf(_combat_cooldown - delta, 0.0)
		if not _is_switcher_transitioning():
			_was_following_partner = false
		_set_runtime_state(RuntimeState.IDLE)
		return Vector2.ZERO

	var combat_target: GuardAI = _find_combat_assist_target()
	if combat_target != null:
		_was_following_partner = false
		return _process_combat_assist(combat_target, delta)
	_combat_cooldown = maxf(_combat_cooldown - delta, 0.0)

	if is_bluff_hold_active():
		_is_following_move = false
		_was_following_partner = false
		_set_runtime_state(RuntimeState.HOLDING)
		return Vector2.ZERO

	if _order == Order.MOVE_TO_POINT or _order == Order.AUTO_BLUFF:
		_was_following_partner = not _tactical_point_arrived
		return _process_tactical_plan(delta)

	if get_effective_order() == Order.HOLD:
		_is_following_move = false
		_was_following_partner = false
		_set_runtime_state(RuntimeState.HOLDING)
		return Vector2.ZERO

	_was_following_partner = true
	_set_runtime_state(RuntimeState.FOLLOWING)

	if _owner_char.is_crouching() != leader.is_crouching():
		if leader.is_crouching():
			_stand_retry_timer = 0.0
			_owner_char.set_crouching(true)
		else:
			_stand_retry_timer -= delta
			if _stand_retry_timer <= 0.0:
				var stood_up: bool = _owner_char.set_crouching(false)
				_stand_retry_timer = 0.0 if stood_up else 0.2
	else:
		_stand_retry_timer = 0.0

	var offset: Vector3 = leader.global_position - _owner_char.global_position
	var horiz_dist: float = Vector2(offset.x, offset.z).length()
	var vert_diff: float = absf(offset.y)

	if horiz_dist > follow_max_distance or vert_diff > 2.2:
		_is_following_move = true
	elif horiz_dist < follow_min_distance and vert_diff <= 1.8:
		_is_following_move = false

	if not _is_following_move:
		return Vector2.ZERO

	return _steer_nav_toward(leader.global_position, delta)


func _process_tactical_plan(delta: float) -> Vector2:
	if _tactical_target == Vector3.INF:
		_order = Order.HOLD
		_set_runtime_state(RuntimeState.HOLDING)
		return Vector2.ZERO

	if not _tactical_point_arrived:
		var offset: Vector3 = _tactical_target - _owner_char.global_position
		var horiz_dist: float = Vector2(offset.x, offset.z).length()
		var vert_diff: float = absf(offset.y)
		if horiz_dist <= 1.15 and vert_diff <= 1.5:
			_tactical_point_arrived = true
			if _order == Order.MOVE_TO_POINT:
				_order = Order.HOLD
				_was_following_partner = false
				_set_runtime_state(RuntimeState.HOLDING)
				order_changed.emit(Order.HOLD)
				if not _arrival_signal_sent:
					_arrival_signal_sent = true
					tactical_point_reached.emit(_owner_char, _tactical_point_label)
				return Vector2.ZERO
			elif not _arrival_signal_sent:
				var immediate_bluff: BluffAbility = _owner_char.get_ability() as BluffAbility
				var has_immediate_target: bool = (immediate_bluff != null and immediate_bluff.has_available_target())
				if not has_immediate_target:
					_arrival_signal_sent = true
					tactical_point_reached.emit(_owner_char, _tactical_point_label)
		else:
			_set_runtime_state(RuntimeState.MOVING_TO_POINT)
			return _steer_nav_toward(_tactical_target, delta)

	if _order == Order.AUTO_BLUFF and not _auto_bluff_done:
		_set_runtime_state(RuntimeState.WAITING_FOR_BLUFF)
		var bluff: BluffAbility = _owner_char.get_ability() as BluffAbility
		if bluff != null and bluff.has_available_target():
			bluff.trigger()
			var distracted_guard: GuardAI = _find_my_distracted_guard()
			if distracted_guard != null:
				_auto_bluff_done = true
				_arrival_signal_sent = true
				_order = Order.HOLD
				_was_following_partner = false
				_set_runtime_state(RuntimeState.HOLDING)
				order_changed.emit(Order.HOLD)
				auto_bluff_triggered.emit(_owner_char, distracted_guard)
		return Vector2.ZERO

	_set_runtime_state(RuntimeState.HOLDING)
	return Vector2.ZERO


func _find_my_distracted_guard() -> GuardAI:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return null
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized():
			continue
		if guard.get_state() == GuardAI.State.DISTRACTED and guard.get_distraction_source() == _owner_char:
			return guard
	return null


func _steer_nav_toward(goal_pos: Vector3, delta: float) -> Vector2:
	if _nav_agent == null:
		return Vector2.ZERO
	var nav_map: RID = _nav_agent.get_navigation_map()
	var map_iteration: int = NavigationServer3D.map_get_iteration_id(nav_map) if nav_map.is_valid() else 0
	if map_iteration <= 0:
		return Vector2.ZERO

	if _last_nav_target == Vector3.INF or _last_nav_target.distance_to(goal_pos) > 0.25 or map_iteration != _last_nav_map_iteration:
		_last_nav_target = goal_pos
		_last_nav_map_iteration = map_iteration
		_nav_agent.target_position = goal_pos

	var next_pos: Vector3 = _nav_agent.get_next_path_position()
	var move_dir: Vector3 = next_pos - _owner_char.global_position
	move_dir.y = 0.0
	if move_dir.length_squared() <= 0.0025:
		return Vector2.ZERO

	move_dir = move_dir.normalized()
	_face_direction(move_dir, delta)
	var base_speed: float = _owner_char.profile.move_speed if _owner_char.profile != null else 5.0
	var move_speed: float = base_speed * (PlayerCharacter.CROUCH_SPEED_MULTIPLIER if _owner_char.is_crouching() else 1.0)
	var walk_dir: Vector3 = _nav_steering.steer(_owner_char.global_position, move_dir, move_speed, delta)
	return Vector2(walk_dir.x, walk_dir.z) * move_speed


func _find_combat_assist_target() -> GuardAI:
	if _owner_char == null or not is_instance_valid(_owner_char) or _owner_char.get_world_3d() == null:
		return null
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return null

	var origin: Vector3 = _owner_char.get_shoot_origin()
	var space_state: PhysicsDirectSpaceState3D = _owner_char.get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = _collect_operative_rids()

	var best_guard: GuardAI = null
	var best_dist: float = combat_range + 0.001
	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized() or guard.get_state() != GuardAI.State.ALERT:
			continue
		var dist: float = _owner_char.global_position.distance_to(guard.global_position)
		if dist > combat_range or dist >= best_dist:
			continue
		var target_pt: Vector3 = guard.global_position + Vector3(0.0, 1.25, 0.0)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_pt, _owner_char.collision_mask, exclude_rids)
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == guard:
			best_dist = dist
			best_guard = guard
	return best_guard


func _process_combat_assist(target: GuardAI, delta: float) -> Vector2:
	var entering: bool = (_runtime_state != RuntimeState.COMBAT_ASSIST)
	_set_runtime_state(RuntimeState.COMBAT_ASSIST)
	_is_following_move = false
	if entering:
		_combat_cooldown = maxf(_combat_cooldown, 0.15)

	var flat_to_target: Vector3 = target.global_position - _owner_char.global_position
	flat_to_target.y = 0.0
	var horiz_dist: float = flat_to_target.length()
	if horiz_dist > 0.001:
		_face_direction(flat_to_target / horiz_dist, delta)

	_combat_cooldown -= delta
	if _combat_cooldown > 0.0:
		return Vector2.ZERO

	var is_dan: bool = _is_dan_operative()
	var dist_3d: float = target.global_position.distance_to(_owner_char.global_position)
	var vert_diff: float = absf(target.global_position.y - _owner_char.global_position.y)
	if is_dan and dist_3d < dan_melee_range and vert_diff <= 1.8:
		_combat_cooldown = maxf(dan_melee_interval, 0.15)
		_perform_assist_melee(target)
	else:
		var interval: float = dan_fire_interval if is_dan else victor_fire_interval
		var spread_deg: float = dan_spread_deg if is_dan else victor_spread_deg
		_combat_cooldown = maxf(interval, 0.15)
		_perform_assist_fire(target, spread_deg)
	return Vector2.ZERO


func _is_dan_operative() -> bool:
	if _owner_char == null:
		return false
	if _owner_char.get_character_id() == &"dan":
		return true
	if _owner_char.profile != null and _owner_char.profile.ability_type == AbilityTypes.Type.BLUFF:
		return true
	return false


func _perform_assist_melee(target: GuardAI) -> void:
	if _owner_char == null or target == null or not is_instance_valid(target) or target.is_neutralized():
		return
	var dmg: float = _owner_char.profile.melee_damage if _owner_char.profile != null else 35.0
	var applied: float = target.take_damage(dmg, _owner_char, true)
	var audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_MELEE_HIT, -7.0)
	assist_melee_performed.emit(target, applied)


func _perform_assist_fire(target: GuardAI, spread_deg: float) -> void:
	if _owner_char == null or target == null or not is_instance_valid(target) or _owner_char.get_world_3d() == null:
		return
	var origin: Vector3 = _owner_char.get_shoot_origin()
	var aim_pt: Vector3 = target.global_position + Vector3(0.0, 1.25, 0.0)
	var base_dir: Vector3 = (aim_pt - origin).normalized()
	var shot_dir: Vector3 = base_dir
	if spread_deg > 0.001:
		var spread_rad: float = deg_to_rad(spread_deg)
		var yaw_off: float = randf_range(-spread_rad, spread_rad)
		var pitch_off: float = randf_range(-spread_rad * 0.65, spread_rad * 0.65)
		var right_axis: Vector3 = base_dir.cross(Vector3.UP)
		right_axis = Vector3.RIGHT if right_axis.length_squared() < 0.0001 else right_axis.normalized()
		shot_dir = base_dir.rotated(Vector3.UP, yaw_off).rotated(right_axis, pitch_off).normalized()

	var end_point: Vector3 = origin + shot_dir * (combat_range + 4.0)
	var exclude_rids: Array[RID] = _collect_operative_rids()
	var space_state: PhysicsDirectSpaceState3D = _owner_char.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end_point, _owner_char.collision_mask, exclude_rids)
	var hit: Dictionary = space_state.intersect_ray(query)

	var cc: CombatController = _owner_char.get_combat()
	var base_fire_damage: float = cc.fire_damage if cc != null else 38.0
	var shot_damage: float = base_fire_damage * damage_multiplier
	var hit_pos: Vector3 = end_point
	var did_hit: bool = false
	var applied_damage: float = 0.0
	var hit_guard: bool = false

	if not hit.is_empty():
		var pos_var: Variant = hit.get("position")
		if pos_var is Vector3:
			hit_pos = pos_var as Vector3
		var col_var: Variant = hit.get("collider")
		if col_var is GuardAI:
			hit_guard = true
			var g: GuardAI = col_var as GuardAI
			if not g.is_neutralized():
				applied_damage = g.take_damage(shot_damage, _owner_char, true)
				did_hit = applied_damage > 0.0

	var forward_offset: float = minf(0.45, maxf(origin.distance_to(hit_pos) - 0.05, 0.05))
	var muzzle_pos: Vector3 = origin + shot_dir * forward_offset
	_spawn_tracer(muzzle_pos, hit_pos)
	_spawn_flash_sphere(muzzle_pos, 0.07, Color(1.0, 0.88, 0.42, 0.95), 0.06)
	if not hit.is_empty():
		var spark_color: Color = Color(1.0, 0.25, 0.18, 0.95) if hit_guard else Color(1.0, 0.88, 0.45, 0.9)
		_spawn_flash_sphere(hit_pos, 0.085 if hit_guard else 0.06, spark_color, 0.12)
	_owner_char.trigger_muzzle_flash_light(0.05)

	var audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
	if audio != null:
		var partner_shot_id: StringName = AudioManager.SFX_GUNSHOT if _is_dan_operative() else AudioManager.SFX_GUNSHOT_SILENCED
		audio.play_sfx(partner_shot_id, -8.0, 1.03 if not _is_dan_operative() else 0.95)
	assist_fired.emit(target, did_hit, applied_damage)


func _collect_operative_rids() -> Array[RID]:
	var rids: Array[RID] = []
	if _owner_char == null:
		return rids
	rids.append(_owner_char.get_rid())
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return rids
	for node: Node in tree.get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP):
		if node is CollisionObject3D and is_instance_valid(node) and node != _owner_char:
			rids.append((node as CollisionObject3D).get_rid())
	return rids


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	if _owner_char == null or _owner_char.get_parent() == null:
		return
	var seg: Vector3 = to_pos - from_pos
	var length: float = seg.length()
	if length < 0.15:
		return

	var tracer: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.03, 0.03, length)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.92, 1.0, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = mat
	tracer.mesh = box
	_owner_char.get_parent().add_child(tracer)
	tracer.global_position = from_pos.lerp(to_pos, 0.5)
	var up_vec: Vector3 = Vector3.FORWARD if absf(seg.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	tracer.look_at(to_pos, up_vec)

	var tw: Tween = tracer.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.1)
	tw.tween_callback(tracer.queue_free)


func _spawn_flash_sphere(world_pos: Vector3, radius: float, color: Color, duration: float) -> void:
	if _owner_char == null or _owner_char.get_parent() == null:
		return
	var fx: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = mat
	fx.mesh = sphere
	_owner_char.get_parent().add_child(fx)
	fx.global_position = world_pos

	var tw: Tween = fx.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_callback(fx.queue_free)


func _is_switcher_transitioning() -> bool:
	if _owner_char == null or not is_instance_valid(_owner_char):
		return false
	var tree: SceneTree = _owner_char.get_tree()
	if tree != null and tree.current_scene is TestArena:
		var sw: CharacterSwitcher = (tree.current_scene as TestArena).get_switcher()
		if sw != null:
			return sw.is_transitioning()
	# Fallback when a TestArena is instanced under a test fixture node
	var p: Node = _owner_char.get_parent()
	while p != null:
		if p is TestArena:
			var sw: CharacterSwitcher = (p as TestArena).get_switcher()
			return sw != null and sw.is_transitioning()
		p = p.get_parent()
	return false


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

