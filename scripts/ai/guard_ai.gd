class_name GuardAI
extends CharacterBody3D

const GUARD_GROUP: StringName = &"guard"
const DEFAULT_GRAVITY: float = 18.0
const SUSPICION_BAR_WIDTH: float = 0.9
const SUSPICION_BAR_SLOTS: int = 8
## A path can end short of its goal when a door opened or closed while it was being built.
const REPATH_SEC: float = 0.5
const SKIP_WAYPOINT_SEC: float = 2.4

enum State {
	PATROL = 0,
	SUSPICIOUS = 1,
	DISTRACTED = 2,
	ALERT = 3,
	NEUTRALIZED = 4,
}

signal state_changed(new_state: State, previous_state: State)
signal suspicion_changed(suspicion: float)
signal alert_triggered(target: Node3D)
signal neutralized(guard: GuardAI, silent: bool)
signal shot_fired(target: PlayerCharacter, hit: bool, damage: float)

@export var patrol_speed: float = 2.4
@export var chase_speed: float = 3.4
@export var turn_speed: float = 7.0
@export var patrol_wait_time: float = 0.35
@export var vision_range: float = 9.0
@export var vision_half_angle_deg: float = 45.0
@export var suspicion_to_alert_time: float = 2.4
@export var suspicion_decay_time: float = 1.6
@export var distracted_front_range: float = 5.0
@export var distracted_front_half_angle_deg: float = 22.0
@export var max_health: float = 100.0
@export var preferred_fire_min_range: float = 6.0
@export var preferred_fire_max_range: float = 10.0
@export var max_combat_sight_range: float = 18.0
@export var fire_interval: float = 1.15
@export var shot_damage: float = 18.0
@export var shot_spread_deg: float = 4.0
@export var combat_enabled: bool = true
## Off during cutscenes: the guard keeps patrolling but does not see, hear, chase or shoot.
@export var perception_enabled: bool = true
@export var show_patrol_indicator: bool = false
@export_range(0, 2, 1) var outfit_variant: int = 0:
	set = set_outfit_variant
@export var patrol_waypoint_paths: Array[NodePath] = []

@onready var _visual_root: Node3D = $VisualRoot as Node3D
@onready var _collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D as NavigationAgent3D
@onready var _vision_ray: RayCast3D = $VisionRay as RayCast3D
@onready var _flashlight: SpotLight3D = get_node_or_null("Flashlight") as SpotLight3D
@onready var _state_indicator: Node3D = get_node_or_null("StateIndicator") as Node3D
@onready var _beacon_mesh: MeshInstance3D = get_node_or_null("StateIndicator/BeaconMesh") as MeshInstance3D
@onready var _suspicion_bar_bg: MeshInstance3D = get_node_or_null("StateIndicator/SuspicionBarBg") as MeshInstance3D
@onready var _suspicion_bar_fill: MeshInstance3D = get_node_or_null("StateIndicator/SuspicionBarFill") as MeshInstance3D
@onready var _state_label: Label3D = get_node_or_null("StateIndicator/StateLabel3D") as Label3D
@onready var _health_component: HealthComponent = get_node_or_null("HealthComponent") as HealthComponent

var _state: State = State.PATROL
var _patrol_points: Array[Vector3] = []
var _waypoint_index: int = 0
var _wait_timer: float = 0.0
var _suspicion_timer: float = 0.0
var _last_emitted_suspicion: float = 0.0
var _distraction_source: Node3D = null
var _distraction_time_left: float = 0.0
var _alert_target: Node3D = null
var _last_heard_position: Vector3 = Vector3.INF
var _investigated_point: Vector3 = Vector3.INF
var _fire_cooldown_timer: float = 0.25
var _last_displayed_second: int = -1
var _indicator_materials: Dictionary = {}
var _suspicion_fill_material: StandardMaterial3D = null
var _current_nav_target: Vector3 = Vector3.INF
var _last_nav_map_iteration: int = -1
var _silent_neutralize_pending: bool = false
var _char_animator: CharacterAnimator = null
var _nav_steering: NavSteering = NavSteering.new()
var _path_ended_time: float = 0.0


func _ready() -> void:
	if not is_in_group(GUARD_GROUP):
		add_to_group(GUARD_GROUP)
	if _vision_ray != null:
		_vision_ray.add_exception(self)
	if _nav_agent != null:
		_nav_agent.path_desired_distance = maxf(_nav_agent.path_desired_distance, 0.9)
		_nav_agent.target_desired_distance = maxf(_nav_agent.target_desired_distance, 0.9)
	if _health_component != null:
		_health_component.configure(max_health, false, 0.1)
		_health_component.depleted.connect(_on_health_depleted)

	if _visual_root != null and _visual_root.get_node_or_null(CharacterModelSetup.MODEL_NODE_NAME) == null:
		var model_root: Node3D = CharacterModelSetup.install_model(
			_visual_root,
			CharacterModelSetup.GUARD_MODEL_PATH,
			CharacterModelSetup.GUARD_HEIGHT,
			&"guard",
			outfit_variant
		)
		if model_root != null:
			_ensure_character_animator().bind_to_model(model_root, false)
			_update_character_animation()
	elif _visual_root != null:
		var existing_model: Node3D = _visual_root.get_node_or_null(CharacterModelSetup.MODEL_NODE_NAME) as Node3D
		if existing_model != null:
			_ensure_character_animator().bind_to_model(existing_model, false)
			_update_character_animation()

	if _patrol_points.is_empty():
		_load_waypoints_from_paths()

	_apply_indicator_visuals()


func set_outfit_variant(variant: int) -> void:
	var clamped: int = posmod(variant, 3)
	if clamped == outfit_variant and is_inside_tree():
		return
	outfit_variant = clamped
	if is_inside_tree() and _visual_root != null:
		var model_root: Node3D = _visual_root.get_node_or_null(CharacterModelSetup.MODEL_NODE_NAME) as Node3D
		if model_root != null:
			CharacterModelSetup.apply_noir_materials(model_root, &"guard", outfit_variant)


func _physics_process(delta: float) -> void:
	if _state == State.NEUTRALIZED:
		velocity = Vector3.ZERO
		_update_character_animation()
		return

	if not is_on_floor():
		velocity.y -= DEFAULT_GRAVITY * delta
	else:
		velocity.y = 0.0

	match _state:
		State.PATROL:
			_process_patrol(delta)
		State.SUSPICIOUS:
			_process_suspicious(delta)
		State.DISTRACTED:
			_process_distracted(delta)
		State.ALERT:
			_process_alert(delta)

	move_and_slide()
	_update_character_animation()


func get_character_animator() -> CharacterAnimator:
	return _char_animator


func _ensure_character_animator() -> CharacterAnimator:
	if _char_animator == null or not is_instance_valid(_char_animator):
		_char_animator = get_node_or_null("CharacterAnimator") as CharacterAnimator
	if _char_animator == null:
		_char_animator = CharacterAnimator.new()
		_char_animator.name = "CharacterAnimator"
		add_child(_char_animator)
	return _char_animator


func _update_character_animation() -> void:
	if _char_animator == null or not is_instance_valid(_char_animator):
		return
	if not _char_animator.is_bound_valid():
		_char_animator.unbind()
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	_char_animator.set_weapon_visible(_state == State.ALERT)
	match _state:
		State.NEUTRALIZED:
			_char_animator.play_state(CharacterAnimator.ANIM_DIE)
		State.ALERT:
			_char_animator.play_state(CharacterAnimator.ANIM_WALK if horiz_speed > 0.35 else CharacterAnimator.ANIM_PISTOL)
		State.DISTRACTED:
			_char_animator.play_state(CharacterAnimator.ANIM_TALK)
		_:
			_char_animator.play_state(CharacterAnimator.ANIM_WALK if horiz_speed > 0.25 else CharacterAnimator.ANIM_IDLE)


func set_patrol_points(points: Array[Vector3]) -> void:
	_patrol_points = points.duplicate()
	_waypoint_index = 0
	_wait_timer = 0.0
	_last_nav_map_iteration = -1
	if _nav_agent != null and not _patrol_points.is_empty():
		_current_nav_target = _patrol_points[0]
		_nav_agent.target_position = _current_nav_target


func apply_distraction(source: Node3D, duration: float = 15.0) -> bool:
	if _state == State.ALERT or _state == State.NEUTRALIZED or source == null or not is_instance_valid(source):
		return false
	_distraction_source = source
	_distraction_time_left = maxf(duration, 0.1)
	_suspicion_timer = 0.0
	_alert_target = null
	_last_displayed_second = -1
	velocity.x = 0.0
	velocity.z = 0.0
	_set_state(State.DISTRACTED)
	_emit_suspicion_if_changed()
	return true


func get_health() -> HealthComponent:
	return _health_component


func is_neutralized() -> bool:
	return _state == State.NEUTRALIZED


func take_damage(amount: float, source: Node = null, alert_on_survive: bool = true) -> float:
	if _state == State.NEUTRALIZED or _health_component == null:
		return 0.0
	var applied: float = _health_component.take_damage(amount, source)
	if applied > 0.0 and _state != State.NEUTRALIZED and alert_on_survive:
		var source_node: Node3D = source as Node3D if source is Node3D else null
		hear_noise(source_node.global_position if source_node != null else global_position, source_node)
	return applied


func neutralize_silently(source: Node = null) -> void:
	if _state == State.NEUTRALIZED:
		return
	_silent_neutralize_pending = true
	if _health_component != null and not _health_component.is_dead():
		_health_component.take_damage(_health_component.get_max_health() + 10.0, source)
	else:
		_on_health_depleted()


func hear_noise(noise_origin: Vector3, instigator: Node3D = null) -> void:
	if _state == State.NEUTRALIZED or not perception_enabled:
		return
	_last_heard_position = noise_origin
	if instigator is PlayerCharacter and is_instance_valid(instigator):
		var op: PlayerCharacter = instigator as PlayerCharacter
		if not op.is_downed() and not op.is_dead():
			_alert_target = op
	if _alert_target == null or not is_instance_valid(_alert_target):
		_alert_target = _find_nearest_standing_operative()

	_distraction_time_left = 0.0
	_distraction_source = null
	_suspicion_timer = suspicion_to_alert_time
	var was_alert: bool = (_state == State.ALERT)
	_set_state(State.ALERT)
	_emit_suspicion_if_changed()
	if not was_alert:
		_fire_cooldown_timer = minf(_fire_cooldown_timer, fire_interval * 0.5)
		alert_triggered.emit(_alert_target)


## Turns towards a quiet noise with the given share of suspicion. Never raises the alarm by itself.
func investigate_noise(noise_origin: Vector3, suspicion: float = 0.35) -> bool:
	if not perception_enabled or (_state != State.PATROL and _state != State.SUSPICIOUS):
		return false
	_investigated_point = noise_origin
	_suspicion_timer = maxf(_suspicion_timer, suspicion_to_alert_time * clampf(suspicion, 0.05, 0.9))
	velocity.x = 0.0
	velocity.z = 0.0
	_set_state(State.SUSPICIOUS)
	_update_indicator_label()
	_emit_suspicion_if_changed()
	return true


func get_state() -> State:
	return _state


func get_suspicion() -> float:
	if _state == State.NEUTRALIZED:
		return 0.0
	if _state == State.ALERT:
		return 1.0
	return clampf(_suspicion_timer / maxf(suspicion_to_alert_time, 0.05), 0.0, 1.0)


func get_visual_root() -> Node3D:
	return _visual_root


func get_flashlight() -> SpotLight3D:
	return _flashlight


func is_indicator_visible() -> bool:
	return _state_indicator != null and _state_indicator.visible


func get_distraction_source() -> Node3D:
	return _distraction_source


func get_distraction_time_left() -> float:
	return _distraction_time_left


func get_state_indicator_text() -> String:
	return _state_label.text if _state_label != null else ""


func get_alert_target() -> Node3D:
	return _alert_target


func _process_patrol(delta: float) -> void:
	var seen_op: PlayerCharacter = _find_visible_operative(vision_range, vision_half_angle_deg, null)
	if seen_op != null:
		_suspicion_timer = minf(delta, suspicion_to_alert_time)
		_alert_target = seen_op
		velocity.x = 0.0
		velocity.z = 0.0
		_set_state(State.SUSPICIOUS)
		_emit_suspicion_if_changed()
		return

	if _patrol_points.is_empty() or patrol_speed <= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if _wait_timer > 0.0:
		_wait_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var target_point: Vector3 = _patrol_points[_waypoint_index]
	var horiz_dist: float = Vector2(target_point.x - global_position.x, target_point.z - global_position.z).length()
	if horiz_dist <= 0.55 or _path_ended_time >= SKIP_WAYPOINT_SEC:
		_path_ended_time = 0.0
		_waypoint_index = (_waypoint_index + 1) % _patrol_points.size()
		_wait_timer = patrol_wait_time
		if _nav_agent != null:
			_current_nav_target = _patrol_points[_waypoint_index]
			_nav_agent.target_position = _current_nav_target
		velocity.x = 0.0
		velocity.z = 0.0
		return

	_steer_toward_point(target_point, patrol_speed, delta)


## Called while the goal is still ahead: a finished path means it was built for another state of the doors.
func _refresh_ended_path(target_point: Vector3, delta: float) -> void:
	if not _nav_agent.is_navigation_finished():
		_path_ended_time = 0.0
		return
	var before: float = _path_ended_time
	_path_ended_time += delta
	if floori(before / REPATH_SEC) != floori(_path_ended_time / REPATH_SEC):
		_nav_agent.target_position = target_point


func _steer_toward_point(target_point: Vector3, speed: float, delta: float) -> void:
	if speed <= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if _nav_agent != null:
		var nav_map: RID = _nav_agent.get_navigation_map()
		var map_iteration: int = NavigationServer3D.map_get_iteration_id(nav_map) if nav_map.is_valid() else 0
		if map_iteration > 0:
			if not _current_nav_target.is_equal_approx(target_point) or map_iteration != _last_nav_map_iteration:
				_current_nav_target = target_point
				_last_nav_map_iteration = map_iteration
				_nav_agent.target_position = target_point
			var next_pos: Vector3 = _nav_agent.get_next_path_position()
			_refresh_ended_path(target_point, delta)
			var move_dir: Vector3 = next_pos - global_position
			move_dir.y = 0.0
			if move_dir.length_squared() > 0.0025:
				move_dir = move_dir.normalized()
				var walk_dir: Vector3 = _nav_steering.steer(global_position, move_dir, speed, delta)
				velocity.x = walk_dir.x * speed
				velocity.z = walk_dir.z * speed
				_face_direction(move_dir, delta)
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			return

	# Fallback direct steering ONLY while nav map warms up (never when map is valid)
	var fallback_dir: Vector3 = target_point - global_position
	fallback_dir.y = 0.0
	if fallback_dir.length_squared() > 0.0025:
		fallback_dir = fallback_dir.normalized()
		velocity.x = fallback_dir.x * speed
		velocity.z = fallback_dir.z * speed
		_face_direction(fallback_dir, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _process_suspicious(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0

	var seen_op: PlayerCharacter = _find_visible_operative(vision_range, vision_half_angle_deg, null)
	if seen_op != null:
		_alert_target = seen_op
		_investigated_point = Vector3.INF
		_face_position(seen_op.global_position, delta)
		_suspicion_timer = minf(_suspicion_timer + delta, suspicion_to_alert_time)
		if _suspicion_timer >= suspicion_to_alert_time:
			_set_state(State.ALERT)
			_emit_suspicion_if_changed()
			alert_triggered.emit(seen_op)
		else:
			_update_indicator_label()
			_emit_suspicion_if_changed()
	else:
		if _investigated_point != Vector3.INF:
			_face_position(_investigated_point, delta)
		_suspicion_timer -= delta * (suspicion_to_alert_time / maxf(suspicion_decay_time, 0.05))
		if _suspicion_timer <= 0.0:
			_suspicion_timer = 0.0
			_alert_target = null
			_investigated_point = Vector3.INF
			_set_state(State.PATROL)
			_emit_suspicion_if_changed()
		else:
			_update_indicator_label()
			_emit_suspicion_if_changed()


func _process_distracted(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0

	if _distraction_source == null or not is_instance_valid(_distraction_source):
		_distraction_time_left = 0.0
		_distraction_source = null
		_set_state(State.PATROL)
		return

	_face_position(_distraction_source.global_position, delta)
	_distraction_time_left -= delta
	var whole_sec: int = ceili(maxf(_distraction_time_left, 0.0))
	if whole_sec != _last_displayed_second:
		_last_displayed_second = whole_sec
		_update_indicator_label()

	# Only notice a DIFFERENT operative walking straight into the narrow front gaze cone
	var intruder: PlayerCharacter = _find_visible_operative(
		distracted_front_range,
		distracted_front_half_angle_deg,
		_distraction_source
	)
	if intruder != null:
		_alert_target = intruder
		_suspicion_timer = suspicion_to_alert_time
		_distraction_time_left = 0.0
		_distraction_source = null
		_set_state(State.ALERT)
		_emit_suspicion_if_changed()
		alert_triggered.emit(intruder)
		return

	if _distraction_time_left <= 0.0:
		_distraction_time_left = 0.0
		_distraction_source = null
		_set_state(State.PATROL)


func _process_alert(delta: float) -> void:
	if not perception_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var target_op: PlayerCharacter = _alert_target as PlayerCharacter if _alert_target is PlayerCharacter else null
	if target_op == null or not is_instance_valid(target_op) or target_op.is_downed() or target_op.is_dead():
		target_op = _find_nearest_standing_operative()
		_alert_target = target_op

	if target_op == null:
		velocity.x = 0.0
		velocity.z = 0.0
		if _last_heard_position != Vector3.INF:
			var dist_to_noise: float = Vector2(_last_heard_position.x - global_position.x, _last_heard_position.z - global_position.z).length()
			if dist_to_noise > 1.2:
				_steer_toward_point(_last_heard_position, chase_speed, delta)
		return

	var has_los: bool = _has_clear_shot_to(target_op)
	var horiz_dist: float = Vector2(target_op.global_position.x - global_position.x, target_op.global_position.z - global_position.z).length()

	if not has_los or horiz_dist > preferred_fire_max_range:
		_steer_toward_point(target_op.global_position, chase_speed, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_face_position(target_op.global_position, delta)

	if combat_enabled and has_los and horiz_dist <= max_combat_sight_range:
		_fire_cooldown_timer -= delta
		if _fire_cooldown_timer <= 0.0:
			_fire_cooldown_timer = maxf(fire_interval, 0.15)
			_fire_at_target(target_op)


func _find_nearest_standing_operative() -> PlayerCharacter:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best_op: PlayerCharacter = null
	var best_dist: float = INF
	for node: Node in tree.get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP):
		if not (node is PlayerCharacter) or not is_instance_valid(node):
			continue
		var op: PlayerCharacter = node as PlayerCharacter
		if op.is_downed() or op.is_dead():
			continue
		var d: float = global_position.distance_to(op.global_position)
		if d < best_dist:
			best_dist = d
			best_op = op
	return best_op


func _has_clear_shot_to(op: PlayerCharacter) -> bool:
	if _vision_ray == null or op == null or not is_instance_valid(op):
		return false
	var origin: Vector3 = _vision_ray.global_position
	var target_pt: Vector3 = op.global_position + Vector3(0.0, op.get_eye_height() - 0.1, 0.0)
	if origin.distance_to(target_pt) > max_combat_sight_range:
		return false
	_vision_ray.target_position = _vision_ray.to_local(target_pt)
	_vision_ray.force_raycast_update()
	if not _vision_ray.is_colliding():
		return true
	return _vision_ray.get_collider() == op


func _fire_at_target(target_op: PlayerCharacter) -> void:
	if _vision_ray == null or get_world_3d() == null:
		return
	var origin: Vector3 = _vision_ray.global_position
	var aim_point: Vector3 = target_op.global_position + Vector3(0.0, 1.25, 0.0)
	var base_dir: Vector3 = (aim_point - origin).normalized()
	var spread_rad: float = deg_to_rad(maxf(shot_spread_deg, 0.0))
	var shot_dir: Vector3 = base_dir
	if spread_rad > 0.0001:
		var yaw_off: float = randf_range(-spread_rad, spread_rad)
		var pitch_off: float = randf_range(-spread_rad * 0.6, spread_rad * 0.6)
		var right_axis: Vector3 = base_dir.cross(Vector3.UP)
		if right_axis.length_squared() < 0.0001:
			right_axis = Vector3.RIGHT
		else:
			right_axis = right_axis.normalized()
		shot_dir = base_dir.rotated(Vector3.UP, yaw_off).rotated(right_axis, pitch_off).normalized()

	var end_point: Vector3 = origin + shot_dir * max_combat_sight_range
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end_point, collision_mask, [get_rid()])
	var hit: Dictionary = space_state.intersect_ray(query)

	var hit_pos: Vector3 = end_point
	var did_hit: bool = false
	var applied_damage: float = 0.0
	if not hit.is_empty():
		var pos_var: Variant = hit.get("position")
		if pos_var is Vector3:
			hit_pos = pos_var as Vector3
		var collider_var: Variant = hit.get("collider")
		if collider_var is PlayerCharacter:
			var hit_op: PlayerCharacter = collider_var as PlayerCharacter
			if not hit_op.is_downed() and not hit_op.is_dead():
				applied_damage = hit_op.take_damage(shot_damage, self)
				did_hit = applied_damage > 0.0

	_spawn_tracer(origin, hit_pos)
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_GUNSHOT, -9.0, 0.94)
	shot_fired.emit(target_op, did_hit, applied_damage)


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var seg: Vector3 = to_pos - from_pos
	var length: float = seg.length()
	if length < 0.1:
		return

	var tracer: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.035, 0.035, length)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.65, 0.2, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = mat
	tracer.mesh = box
	parent_node.add_child(tracer)
	tracer.global_position = from_pos.lerp(to_pos, 0.5)
	var up_vec: Vector3 = Vector3.FORWARD if absf(seg.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	tracer.look_at(to_pos, up_vec)

	var tw: Tween = tracer.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.08)
	tw.tween_callback(tracer.queue_free)


func _on_health_depleted() -> void:
	if _state == State.NEUTRALIZED:
		return
	var was_silent: bool = _silent_neutralize_pending
	_silent_neutralize_pending = false
	velocity = Vector3.ZERO
	_distraction_source = null
	_distraction_time_left = 0.0
	_suspicion_timer = 0.0
	if _collision_shape != null:
		_collision_shape.disabled = true
	if _vision_ray != null:
		_vision_ray.enabled = false
	if _flashlight != null:
		_flashlight.visible = false
	if _state_indicator != null:
		_state_indicator.visible = false
	if _visual_root != null and (_char_animator == null or not _char_animator.has_animation(CharacterAnimator.ANIM_DIE)):
		_visual_root.rotation.x = deg_to_rad(85.0)
		_visual_root.position.y = 0.25
	_set_state(State.NEUTRALIZED)
	_update_character_animation()
	_emit_suspicion_if_changed()
	neutralized.emit(self, was_silent)


func _find_visible_operative(max_range: float, half_angle_deg: float, ignored_node: Node3D) -> PlayerCharacter:
	var tree: SceneTree = get_tree()
	if tree == null or _vision_ray == null or not perception_enabled:
		return null

	var eye_origin: Vector3 = _vision_ray.global_position
	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	else:
		forward = forward.normalized()

	var cos_limit: float = cos(deg_to_rad(half_angle_deg))
	var operatives: Array[Node] = tree.get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP)

	for node: Node in operatives:
		if not (node is PlayerCharacter) or not is_instance_valid(node):
			continue
		if ignored_node != null and node == ignored_node:
			continue
		var op: PlayerCharacter = node as PlayerCharacter
		if op.is_downed() or op.is_dead():
			continue
		if op.should_be_ignored_by_guard_vision():
			continue
		var target_eye: Vector3 = op.global_position + Vector3(0.0, op.get_eye_height(), 0.0)
		var to_target: Vector3 = target_eye - eye_origin
		var dist: float = to_target.length()
		var effective_range: float = max_range * op.get_visibility_range_multiplier()
		if dist > effective_range or dist < 0.001:
			continue

		var flat_dir: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
		if flat_dir.length_squared() > 0.0001:
			flat_dir = flat_dir.normalized()
			if forward.dot(flat_dir) < cos_limit:
				continue

		_vision_ray.target_position = _vision_ray.to_local(target_eye)
		_vision_ray.force_raycast_update()
		if not _vision_ray.is_colliding():
			return op
		var collider: Object = _vision_ray.get_collider()
		if collider == op:
			return op

	return null


func _face_position(target_world_pos: Vector3, delta: float) -> void:
	var dir: Vector3 = target_world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		_face_direction(dir.normalized(), delta)


func _face_direction(flat_dir: Vector3, delta: float) -> void:
	var desired_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _set_state(new_state: State) -> void:
	if _state == new_state:
		return
	var previous: State = _state
	_state = new_state
	_apply_indicator_visuals()
	_update_character_animation()
	state_changed.emit(new_state, previous)


func _get_state_label_and_color() -> Array[Variant]:
	match _state:
		State.PATROL:
			return ["PATROL", Color(0.25, 0.9, 0.45, 1.0)]
		State.SUSPICIOUS:
			var ratio: float = get_suspicion()
			var pct: int = clampi(int(roundf(ratio * 100.0)), 0, 100)
			return ["SUSPICIOUS [%s] %d%%" % [_format_suspicion_bar(ratio), pct], Color(1.0, 0.82, 0.18, 1.0)]
		State.DISTRACTED:
			var sec: int = ceili(maxf(_distraction_time_left, 0.0))
			return ["DISTRACTED (%ds)" % sec, Color(0.28, 0.82, 1.0, 1.0)]
		State.ALERT:
			return ["ALERT", Color(1.0, 0.22, 0.2, 1.0)]
		State.NEUTRALIZED:
			return ["NEUTRALIZED", Color(0.55, 0.55, 0.55, 1.0)]
	return ["PATROL", Color(0.25, 0.9, 0.45, 1.0)]


func _format_suspicion_bar(ratio: float) -> String:
	var filled: int = clampi(int(roundf(ratio * float(SUSPICION_BAR_SLOTS))), 0, SUSPICION_BAR_SLOTS)
	return "█".repeat(filled) + "░".repeat(SUSPICION_BAR_SLOTS - filled)


func _emit_suspicion_if_changed() -> void:
	var current: float = get_suspicion()
	if absf(current - _last_emitted_suspicion) > 0.0005:
		_last_emitted_suspicion = current
		suspicion_changed.emit(current)


func _update_suspicion_bar() -> void:
	var show_bar: bool = (_state == State.SUSPICIOUS)
	if _suspicion_bar_bg != null:
		_suspicion_bar_bg.visible = show_bar
	if _suspicion_bar_fill != null:
		_suspicion_bar_fill.visible = show_bar
		if show_bar:
			var ratio: float = get_suspicion()
			_suspicion_bar_fill.scale.x = maxf(ratio, 0.01)
			_suspicion_bar_fill.position.x = -SUSPICION_BAR_WIDTH * 0.5 * (1.0 - ratio)
			if _suspicion_fill_material == null:
				_suspicion_fill_material = StandardMaterial3D.new()
				_suspicion_fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_suspicion_bar_fill.material_override = _suspicion_fill_material
			_suspicion_fill_material.albedo_color = Color(1.0, 0.85, 0.18, 1.0).lerp(Color(1.0, 0.25, 0.18, 1.0), ratio)


func _update_indicator_label() -> void:
	if _state_label != null:
		var info: Array[Variant] = _get_state_label_and_color()
		_state_label.text = str(info[0])
		_state_label.modulate = info[1] as Color
	_update_suspicion_bar()


func _apply_indicator_visuals() -> void:
	var info: Array[Variant] = _get_state_label_and_color()
	var label_text: String = str(info[0])
	var color: Color = info[1] as Color

	if _state_label != null:
		_state_label.text = label_text
		_state_label.modulate = color
	if _beacon_mesh != null:
		var mat: StandardMaterial3D = _indicator_materials.get(_state) as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = color
			_indicator_materials[_state] = mat
		_beacon_mesh.material_override = mat
	if _state_indicator != null:
		var is_active_alert_state: bool = (
			_state == State.SUSPICIOUS
			or _state == State.DISTRACTED
			or _state == State.ALERT
		)
		_state_indicator.visible = is_active_alert_state or (show_patrol_indicator and _state == State.PATROL)
	_update_suspicion_bar()


func _load_waypoints_from_paths() -> void:
	var loaded: Array[Vector3] = []
	for path: NodePath in patrol_waypoint_paths:
		var node: Node = get_node_or_null(path)
		if node is Node3D:
			loaded.append((node as Node3D).global_position)
	if not loaded.is_empty():
		set_patrol_points(loaded)
