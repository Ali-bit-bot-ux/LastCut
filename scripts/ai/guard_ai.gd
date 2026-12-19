class_name GuardAI
extends CharacterBody3D

const GUARD_GROUP: StringName = &"guard"
const DEFAULT_GRAVITY: float = 18.0
const SUSPICION_BAR_WIDTH: float = 0.9
const SUSPICION_BAR_SLOTS: int = 8

enum State {
	PATROL = 0,
	SUSPICIOUS = 1,
	DISTRACTED = 2,
	ALERT = 3,
}

signal state_changed(new_state: State, previous_state: State)
signal suspicion_changed(suspicion: float)
signal alert_triggered(target: Node3D)

@export var patrol_speed: float = 2.4
@export var turn_speed: float = 7.0
@export var patrol_wait_time: float = 0.35
@export var vision_range: float = 9.0
@export var vision_half_angle_deg: float = 45.0
@export var suspicion_to_alert_time: float = 2.4
@export var suspicion_decay_time: float = 1.6
@export var distracted_front_range: float = 5.0
@export var distracted_front_half_angle_deg: float = 22.0
@export var patrol_waypoint_paths: Array[NodePath] = []

@onready var _visual_root: Node3D = $VisualRoot as Node3D
@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D as NavigationAgent3D
@onready var _vision_ray: RayCast3D = $VisionRay as RayCast3D
@onready var _beacon_mesh: MeshInstance3D = get_node_or_null("StateIndicator/BeaconMesh") as MeshInstance3D
@onready var _suspicion_bar_bg: MeshInstance3D = get_node_or_null("StateIndicator/SuspicionBarBg") as MeshInstance3D
@onready var _suspicion_bar_fill: MeshInstance3D = get_node_or_null("StateIndicator/SuspicionBarFill") as MeshInstance3D
@onready var _state_label: Label3D = get_node_or_null("StateIndicator/StateLabel3D") as Label3D

var _state: State = State.PATROL
var _patrol_points: Array[Vector3] = []
var _waypoint_index: int = 0
var _wait_timer: float = 0.0
var _suspicion_timer: float = 0.0
var _last_emitted_suspicion: float = 0.0
var _distraction_source: Node3D = null
var _distraction_time_left: float = 0.0
var _alert_target: Node3D = null
var _last_displayed_second: int = -1
var _indicator_materials: Dictionary = {}
var _suspicion_fill_material: StandardMaterial3D = null
var _current_nav_target: Vector3 = Vector3.INF
var _last_nav_map_iteration: int = -1


func _ready() -> void:
	if not is_in_group(GUARD_GROUP):
		add_to_group(GUARD_GROUP)
	if _vision_ray != null:
		_vision_ray.add_exception(self)
	if _nav_agent != null:
		_nav_agent.path_desired_distance = maxf(_nav_agent.path_desired_distance, 0.9)
		_nav_agent.target_desired_distance = maxf(_nav_agent.target_desired_distance, 0.9)

	if _patrol_points.is_empty():
		_load_waypoints_from_paths()

	_apply_indicator_visuals()


func _physics_process(delta: float) -> void:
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


func set_patrol_points(points: Array[Vector3]) -> void:
	_patrol_points = points.duplicate()
	_waypoint_index = 0
	_wait_timer = 0.0
	_last_nav_map_iteration = -1
	if _nav_agent != null and not _patrol_points.is_empty():
		_current_nav_target = _patrol_points[0]
		_nav_agent.target_position = _current_nav_target


func apply_distraction(source: Node3D, duration: float = 15.0) -> bool:
	if _state == State.ALERT or source == null or not is_instance_valid(source):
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


func get_state() -> State:
	return _state


func get_suspicion() -> float:
	if _state == State.ALERT:
		return 1.0
	return clampf(_suspicion_timer / maxf(suspicion_to_alert_time, 0.05), 0.0, 1.0)


func get_visual_root() -> Node3D:
	return _visual_root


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
	if horiz_dist <= 0.55:
		_waypoint_index = (_waypoint_index + 1) % _patrol_points.size()
		_wait_timer = patrol_wait_time
		if _nav_agent != null:
			_current_nav_target = _patrol_points[_waypoint_index]
			_nav_agent.target_position = _current_nav_target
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
			var move_dir: Vector3 = next_pos - global_position
			move_dir.y = 0.0
			if move_dir.length_squared() > 0.0025:
				move_dir = move_dir.normalized()
				velocity.x = move_dir.x * patrol_speed
				velocity.z = move_dir.z * patrol_speed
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
		velocity.x = fallback_dir.x * patrol_speed
		velocity.z = fallback_dir.z * patrol_speed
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
		_suspicion_timer -= delta * (suspicion_to_alert_time / maxf(suspicion_decay_time, 0.05))
		if _suspicion_timer <= 0.0:
			_suspicion_timer = 0.0
			_alert_target = null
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
	velocity.x = 0.0
	velocity.z = 0.0
	if _alert_target != null and is_instance_valid(_alert_target):
		_face_position(_alert_target.global_position, delta)


func _find_visible_operative(max_range: float, half_angle_deg: float, ignored_node: Node3D) -> PlayerCharacter:
	var tree: SceneTree = get_tree()
	if tree == null or _vision_ray == null:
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
		var target_eye: Vector3 = op.global_position + Vector3(0.0, 1.35, 0.0)
		var to_target: Vector3 = target_eye - eye_origin
		var dist: float = to_target.length()
		if dist > max_range or dist < 0.001:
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
	_update_suspicion_bar()


func _load_waypoints_from_paths() -> void:
	var loaded: Array[Vector3] = []
	for path: NodePath in patrol_waypoint_paths:
		var node: Node = get_node_or_null(path)
		if node is Node3D:
			loaded.append((node as Node3D).global_position)
	if not loaded.is_empty():
		set_patrol_points(loaded)
