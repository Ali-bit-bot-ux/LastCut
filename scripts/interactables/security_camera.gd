class_name SecurityCamera
extends SecurityCameraProp
## Sweeping CCTV camera: suspicion grows while an operative is in the sector, then guards are called.
## The node's -Z is the center of the sweep; `Head` turns around it.

signal state_changed(new_state: State, previous_state: State)
signal suspicion_changed(suspicion: float)
signal camera_alerted(target: Node3D)

enum State {
	IDLE = 0,
	SUSPICIOUS = 1,
	ALERT = 2,
	OFFLINE = 3,
}

const LED_BLINK_PERIOD: float = 0.9
const LED_ALERT_BLINK_PERIOD: float = 0.22
const LED_COLOR: Color = Color(1.0, 0.08, 0.05)
const CONE_COLOR_PARAM: StringName = &"beam_color"
const CONE_COLORS: Dictionary = {
	State.IDLE: Color(1.0, 0.3, 0.2, 0.06),
	State.SUSPICIOUS: Color(1.0, 0.75, 0.15, 0.20),
	State.ALERT: Color(1.0, 0.08, 0.05, 0.30),
}

@export var vision_range: float = 11.0
@export var vision_half_angle_deg: float = 26.0
@export var suspicion_to_alert_time: float = 2.2
@export var suspicion_decay_time: float = 1.6
@export var alarm_radius: float = 30.0
@export var sweep_half_angle_deg: float = 38.0
@export var sweep_period: float = 9.0
@export var track_speed_deg: float = 45.0

@onready var _head: Node3D = $Head as Node3D
@onready var _sight_ray: RayCast3D = $Head/SightRay as RayCast3D
@onready var _cone: MeshInstance3D = $Head/VisionCone as MeshInstance3D
@onready var _led: MeshInstance3D = $Head/StatusLed as MeshInstance3D

var _state: State = State.IDLE
var _suspicion: float = 0.0
var _target: PlayerCharacter = null
var _sweep_phase: float = 0.0
var _led_time: float = 0.0
var _led_lit: bool = true
var _led_material: StandardMaterial3D = null
var _cone_material: ShaderMaterial = null


func _ready() -> void:
	_led_material = StandardMaterial3D.new()
	_led.material_override = _led_material
	_cone_material = (_cone.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	_cone.material_override = _cone_material
	_fit_cone_to_sector()
	_apply_led(true)
	_apply_cone_color()


func _process(delta: float) -> void:
	if _state == State.OFFLINE:
		return
	var period: float = LED_ALERT_BLINK_PERIOD if _state == State.ALERT else LED_BLINK_PERIOD
	_led_time = fmod(_led_time + delta, period)
	var lit: bool = _led_time < period * 0.5
	if lit != _led_lit:
		_apply_led(lit)


func _physics_process(delta: float) -> void:
	if _state == State.OFFLINE:
		return
	_target = _find_visible_operative()
	_turn_head(delta)
	_update_suspicion(delta)


func get_state() -> State:
	return _state


func get_suspicion() -> float:
	return _suspicion


func get_head_yaw() -> float:
	return _head.rotation.y


func is_status_led_lit() -> bool:
	return _led_lit


func set_powered(enabled: bool) -> void:
	if enabled == is_powered:
		return
	is_powered = enabled
	_target = null
	_set_suspicion(0.0)
	_cone.visible = enabled
	_sight_ray.enabled = enabled
	_apply_led(enabled)
	_set_state(State.IDLE if enabled else State.OFFLINE)


func can_see(op: PlayerCharacter) -> bool:
	if not is_powered or op == null or not is_instance_valid(op) or op.is_downed() or op.is_dead():
		return false
	if op.should_be_ignored_by_guard_vision():
		return false
	var target_point: Vector3 = op.global_position + Vector3(0.0, op.get_eye_height(), 0.0)
	var offset: Vector3 = target_point - _sight_ray.global_position
	var distance: float = offset.length()
	if distance < 0.001 or distance > vision_range * op.get_visibility_range_multiplier():
		return false
	var forward: Vector3 = -_head.global_basis.z.normalized()
	if forward.dot(offset / distance) < cos(deg_to_rad(vision_half_angle_deg)):
		return false
	_sight_ray.target_position = _sight_ray.to_local(target_point)
	_sight_ray.force_raycast_update()
	return not _sight_ray.is_colliding() or _sight_ray.get_collider() == op


func _find_visible_operative() -> PlayerCharacter:
	for node: Node in get_tree().get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP):
		if node is PlayerCharacter and can_see(node as PlayerCharacter):
			return node as PlayerCharacter
	return null


func _turn_head(delta: float) -> void:
	var limit: float = deg_to_rad(sweep_half_angle_deg)
	if _target != null:
		var local_dir: Vector3 = to_local(_target.global_position)
		var desired: float = clampf(atan2(-local_dir.x, -local_dir.z), -limit, limit)
		_head.rotation.y = move_toward(_head.rotation.y, desired, deg_to_rad(track_speed_deg) * delta)
		# Resume sweeping from the tracked angle without a jump.
		if limit > 0.0:
			_sweep_phase = asin(clampf(_head.rotation.y / limit, -1.0, 1.0))
	elif _state == State.IDLE:
		_sweep_phase = fmod(_sweep_phase + TAU * delta / maxf(sweep_period, 0.1), TAU)
		_head.rotation.y = sin(_sweep_phase) * limit


func _update_suspicion(delta: float) -> void:
	if _target != null:
		_set_suspicion(_suspicion + delta / maxf(suspicion_to_alert_time, 0.05))
		if _suspicion >= 1.0 and _state != State.ALERT:
			_raise_alarm(_target)
		elif _state == State.IDLE:
			_set_state(State.SUSPICIOUS)
		return
	if _suspicion <= 0.0:
		return
	_set_suspicion(_suspicion - delta / maxf(suspicion_decay_time, 0.05))
	if _suspicion <= 0.0:
		_set_state(State.IDLE)


func _raise_alarm(target: PlayerCharacter) -> void:
	_set_state(State.ALERT)
	NoiseSystem.emit_noise(get_tree(), target.global_position, alarm_radius, target)
	camera_alerted.emit(target)


func _set_suspicion(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if clamped == _suspicion:
		return
	_suspicion = clamped
	suspicion_changed.emit(_suspicion)


func _set_state(new_state: State) -> void:
	if new_state == _state:
		return
	var previous: State = _state
	_state = new_state
	_apply_cone_color()
	state_changed.emit(new_state, previous)


## The drawn beam must show the real danger zone, so it is derived from the detection exports.
func _fit_cone_to_sector() -> void:
	var cone_mesh: CylinderMesh = _cone.mesh as CylinderMesh
	var radius_scale: float = tan(deg_to_rad(vision_half_angle_deg)) * vision_range / cone_mesh.bottom_radius
	_cone.scale = Vector3(radius_scale, vision_range / cone_mesh.height, radius_scale)
	_cone.position = Vector3(0.0, 0.0, -0.25 - vision_range * 0.5)


func _apply_cone_color() -> void:
	if CONE_COLORS.has(_state):
		_cone_material.set_shader_parameter(CONE_COLOR_PARAM, CONE_COLORS[_state])


func _apply_led(lit: bool) -> void:
	_led_lit = lit
	_led_material.albedo_color = LED_COLOR if lit else Color(0.12, 0.03, 0.03)
	_led_material.emission_enabled = lit
	_led_material.emission = LED_COLOR
	_led_material.emission_energy_multiplier = 5.0
