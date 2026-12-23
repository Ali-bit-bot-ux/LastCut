class_name PlayerCharacter
extends CharacterBody3D

const MAX_PITCH_RAD: float = deg_to_rad(85.0)
const DEFAULT_GRAVITY: float = 18.0
const JUMP_VELOCITY: float = 6.2
const STAND_HEAD_HEIGHT: float = 1.6
const CROUCH_HEAD_HEIGHT: float = 1.02
const STAND_CAPSULE_HEIGHT: float = 1.8
const CROUCH_CAPSULE_HEIGHT: float = 1.15
const CROUCH_SPEED_MULTIPLIER: float = 0.56
const CROUCH_NOISE_MULTIPLIER: float = 0.35
## Steps with a barely tilted stick.
const SLOW_NOISE_MULTIPLIER: float = 0.5
const CROUCH_VISIBILITY_MULTIPLIER: float = 0.62
const CROUCH_TRANSITION_DURATION: float = 0.16
const LEAN_DISTANCE: float = 0.42
const LEAN_ANGLE_RAD: float = deg_to_rad(12.0)
const LEAN_SPEED: float = 2.6
const OPERATIVE_GROUP: StringName = &"operative"
const REVIVE_RADIUS: float = 2.5

signal downed_entered(character: PlayerCharacter)
signal revived_completed(character: PlayerCharacter)
signal bleedout_expired(character: PlayerCharacter)
signal footstep_triggered(character: PlayerCharacter, noise_level: float)
signal damage_taken(character: PlayerCharacter, amount: float, current_hp: float, max_hp: float)
signal crouch_changed(is_crouching: bool)
signal jumped(character: PlayerCharacter)
signal landed(character: PlayerCharacter, impact_speed: float)

@export var profile: CharacterProfile
@export var look_sensitivity: float = 0.0028

@onready var _collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var _visual_root: Node3D = $VisualRoot as Node3D
@onready var _head_pivot: Node3D = $HeadPivot as Node3D
@onready var _camera_mount: Marker3D = $HeadPivot/CameraMount as Marker3D
@onready var _weapon_viewmodel: WeaponViewModel = get_node_or_null("HeadPivot/CameraMount/WeaponViewModel") as WeaponViewModel
@onready var _muzzle_flash_light: OmniLight3D = get_node_or_null("HeadPivot/MuzzleFlashLight") as OmniLight3D
@onready var _interaction_ray: RayCast3D = get_node_or_null("HeadPivot/InteractionRay") as RayCast3D
@onready var _lean_shape_cast: ShapeCast3D = get_node_or_null("LeanShapeCast") as ShapeCast3D
@onready var _ability_slot: Node = $AbilitySlot
@onready var _health_component: HealthComponent = get_node_or_null("HealthComponent") as HealthComponent
@onready var _combat_controller: CombatController = get_node_or_null("CombatController") as CombatController
@onready var _partner_nav_agent: NavigationAgent3D = get_node_or_null("PartnerNavAgent") as NavigationAgent3D
@onready var _partner_ai: PartnerAI = get_node_or_null("PartnerAI") as PartnerAI

var _is_active: bool = false
var _force_show_body: bool = false
var _head_pitch: float = 0.0
var _touch_move_input: Vector2 = Vector2.ZERO
## How far the stick is tilted. The keyboard always walks at full speed.
var _move_share: float = 1.0
var _ability: CharacterAbility = null
var _world_environment: WorldEnvironment = null
var _base_visual_pos: Vector3 = Vector3.ZERO
var _base_visual_rot: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _bob_prev_sin: float = 0.0
var _strafe_tilt_rad: float = 0.0
var _recoil_pitch_rad: float = 0.0
var _recoil_yaw_rad: float = 0.0
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_time_left: float = 0.0
var _muzzle_light_timer: float = 0.0
var _is_crouching: bool = false
var _crouch_tween: Tween = null
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _char_animator: CharacterAnimator = null
var _lean_direction: int = 0
var _lean_offset: float = 0.0


func _ready() -> void:
	InputActions.ensure_registered()
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	if not is_in_group(OPERATIVE_GROUP):
		add_to_group(OPERATIVE_GROUP)
	if _collision_shape != null and _collision_shape.shape != null:
		_collision_shape.shape = _collision_shape.shape.duplicate()
	if _interaction_ray != null:
		_interaction_ray.add_exception(self)
	if _visual_root != null:
		_base_visual_pos = _visual_root.position
		_base_visual_rot = _visual_root.rotation
		_update_visual_visibility()
	if _health_component != null:
		_health_component.downed.connect(_on_health_downed)
		_health_component.revived.connect(_on_health_revived)
		_health_component.depleted.connect(_on_health_depleted)
	if _combat_controller != null:
		_combat_controller.setup(self)
	if _partner_ai != null:
		_partner_ai.setup(self, _partner_nav_agent)
	if profile != null and _ability == null:
		apply_profile(profile, _world_environment)
	elif profile != null and _health_component != null:
		_health_component.configure(profile.max_health, true, 30.0)


func _exit_tree() -> void:
	if _crouch_tween != null and _crouch_tween.is_valid():
		_crouch_tween.kill()
	_crouch_tween = null


func _physics_process(delta: float) -> void:
	var on_floor_before: bool = is_on_floor()
	if not on_floor_before:
		velocity.y -= DEFAULT_GRAVITY * delta
		_last_air_vy = velocity.y
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if _is_active and not is_downed() and not is_dead():
		var move_vec: Vector2 = _get_combined_move_input()
		var base_speed: float = profile.move_speed if profile != null else 5.0
		_move_share = clampf(move_vec.length(), 0.0, 1.0) if move_vec.length_squared() > 0.0001 else 1.0
		var move_speed: float = base_speed * (CROUCH_SPEED_MULTIPLIER if _is_crouching else 1.0) * _move_share
		var direction: Vector3 = (global_transform.basis * Vector3(move_vec.x, 0.0, move_vec.y))
		direction.y = 0.0
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	elif not is_downed() and not is_dead() and _partner_ai != null:
		var ai_vel: Vector2 = _partner_ai.compute_partner_velocity(delta)
		velocity.x = ai_vel.x
		velocity.z = ai_vel.y
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	_update_lean(delta)
	_update_character_animation()

	var on_floor_now: bool = is_on_floor()
	if on_floor_now and not _was_on_floor and _last_air_vy < -3.0:
		var impact: float = absf(_last_air_vy)
		_last_air_vy = 0.0
		apply_screen_shake(0.22, 0.10)
		landed.emit(self, impact)
	elif on_floor_now:
		_last_air_vy = 0.0
	_was_on_floor = on_floor_now


func _process(delta: float) -> void:
	if _muzzle_light_timer > 0.0:
		_muzzle_light_timer = maxf(_muzzle_light_timer - delta, 0.0)
		if _muzzle_light_timer <= 0.0 and _muzzle_flash_light != null:
			_muzzle_flash_light.visible = false

	if not _is_active or is_downed() or is_dead():
		return

	var move_vec: Vector2 = _get_combined_move_input()
	var move_mag: float = minf(move_vec.length(), 1.0)
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_moving: bool = is_on_floor() and (move_mag > 0.08 or horiz_speed > 0.25)

	if is_moving:
		_bob_weight = lerpf(_bob_weight, maxf(move_mag, 0.5), clampf(delta * 10.0, 0.0, 1.0))
		var speed_factor: float = clampf((profile.move_speed if profile != null else 5.0) / 5.0, 0.7, 1.5)
		_bob_phase += delta * 11.0 * speed_factor * maxf(_move_share, 0.5)
		var cur_sin: float = sin(_bob_phase)
		if cur_sin < -0.85 and _bob_prev_sin >= -0.85:
			footstep_triggered.emit(self, get_effective_noise_level())
		_bob_prev_sin = cur_sin
	else:
		_bob_weight = lerpf(_bob_weight, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_bob_prev_sin = sin(_bob_phase)

	var bob_amp: float = 0.6 if _is_crouching else 1.0
	var bob_y: float = sin(_bob_phase) * 0.042 * _bob_weight * bob_amp
	var bob_x: float = cos(_bob_phase * 0.5) * 0.022 * _bob_weight * bob_amp

	var target_tilt: float = -move_vec.x * deg_to_rad(2.2)
	_strafe_tilt_rad = lerpf(_strafe_tilt_rad, target_tilt, clampf(delta * 10.0, 0.0, 1.0))

	_recoil_pitch_rad = lerpf(_recoil_pitch_rad, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	_recoil_yaw_rad = lerpf(_recoil_yaw_rad, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	if absf(_recoil_pitch_rad) < 0.0001:
		_recoil_pitch_rad = 0.0
	if absf(_recoil_yaw_rad) < 0.0001:
		_recoil_yaw_rad = 0.0

	var shake_pos: Vector3 = Vector3.ZERO
	var shake_roll: float = 0.0
	if _shake_time_left > 0.0:
		_shake_time_left = maxf(_shake_time_left - delta, 0.0)
		var norm: float = _shake_time_left / maxf(_shake_duration, 0.01)
		var amp: float = _shake_intensity * norm
		shake_pos = Vector3(
			randf_range(-1.0, 1.0) * 0.045 * amp,
			randf_range(-1.0, 1.0) * 0.045 * amp,
			0.0
		)
		shake_roll = randf_range(-1.0, 1.0) * deg_to_rad(1.4) * amp

	if _camera_mount != null:
		_camera_mount.position = Vector3(bob_x, bob_y, 0.0) + shake_pos
		_camera_mount.rotation = Vector3(_recoil_pitch_rad, _recoil_yaw_rad, _strafe_tilt_rad + shake_roll)
	if _weapon_viewmodel != null:
		_weapon_viewmodel.set_walk_motion(is_moving, _bob_phase, _is_crouching)


func apply_profile(new_profile: CharacterProfile, world_env: WorldEnvironment = null) -> void:
	profile = new_profile
	if world_env != null:
		_world_environment = world_env

	if _ability != null and is_instance_valid(_ability):
		_ability.deactivate(true)
		_ability.queue_free()
		_ability = null

	if profile == null:
		return

	if _health_component != null:
		_health_component.configure(profile.max_health, true, 30.0)
	_install_character_model(profile)
	if _weapon_viewmodel != null:
		_weapon_viewmodel.configure_for_operative(profile.character_id)

	var created_ability: CharacterAbility = AbilityFactory.create_ability(profile.ability_type)
	if created_ability != null and _ability_slot != null:
		_ability = created_ability
		_ability_slot.add_child(_ability)
		_ability.setup(self, _world_environment)


func set_world_environment(world_env: WorldEnvironment) -> void:
	_world_environment = world_env
	if _ability != null and is_instance_valid(_ability):
		_ability.setup(self, _world_environment)


func set_active(active: bool) -> void:
	_is_active = active
	_update_visual_visibility()
	if _weapon_viewmodel != null:
		_weapon_viewmodel.visible = active and not is_downed() and not is_dead()
	if _partner_ai != null:
		_partner_ai.notify_active_state_changed(active)
	if not active:
		if _combat_controller != null:
			_combat_controller.cancel_reload()
		if _weapon_viewmodel != null:
			_weapon_viewmodel.reset_immediate()
		_touch_move_input = Vector2.ZERO
		velocity.x = 0.0
		velocity.z = 0.0
		_reset_camera_feel()
	_update_character_animation()


func get_health() -> HealthComponent:
	return _health_component


func get_combat() -> CombatController:
	return _combat_controller


func get_partner_ai() -> PartnerAI:
	return _partner_ai


func should_be_ignored_by_guard_vision() -> bool:
	return _partner_ai != null and _partner_ai.should_ignore_for_guard_vision()


func get_shoot_origin() -> Vector3:
	if _head_pivot != null:
		return _head_pivot.global_position
	return global_position + Vector3(0.0, 1.5, 0.0)


func get_shoot_forward() -> Vector3:
	if _head_pivot != null:
		return -_head_pivot.global_transform.basis.z.normalized()
	return -global_transform.basis.z.normalized()


func try_fire_weapon() -> bool:
	if _combat_controller == null:
		return false
	return _combat_controller.try_fire()


func try_reload_weapon() -> bool:
	if _combat_controller == null:
		return false
	return _combat_controller.try_reload()


func try_melee_attack() -> bool:
	if _combat_controller == null:
		return false
	return _combat_controller.try_melee()


func take_damage(amount: float, source: Node = null) -> float:
	if _health_component == null:
		return 0.0
	var applied: float = _health_component.take_damage(amount, source)
	if applied > 0.0:
		apply_screen_shake(0.65, 0.25)
		damage_taken.emit(self, applied, _health_component.get_current_health(), _health_component.get_max_health())
	return applied


func apply_recoil_kick(pitch_deg: float, yaw_deg: float = 0.0) -> void:
	_recoil_pitch_rad = minf(_recoil_pitch_rad + deg_to_rad(absf(pitch_deg)), deg_to_rad(8.0))
	_recoil_yaw_rad = clampf(_recoil_yaw_rad + deg_to_rad(yaw_deg), deg_to_rad(-4.0), deg_to_rad(4.0))
	if _camera_mount != null:
		_camera_mount.rotation.x = _recoil_pitch_rad
		_camera_mount.rotation.y = _recoil_yaw_rad


func trigger_muzzle_flash_light(duration: float = 0.05) -> void:
	_muzzle_light_timer = maxf(duration, 0.01)
	if _muzzle_flash_light != null:
		_muzzle_flash_light.visible = true


func apply_screen_shake(intensity: float, duration: float = 0.22) -> void:
	var current_amp: float = 0.0
	if _shake_time_left > 0.0 and _shake_duration > 0.001:
		current_amp = _shake_intensity * (_shake_time_left / _shake_duration)
	var next_dur: float = maxf(duration, 0.05)
	_shake_intensity = maxf(current_amp, intensity)
	_shake_duration = maxf(_shake_time_left, next_dur)
	_shake_time_left = _shake_duration


func get_camera_mount_offset() -> Vector3:
	return _camera_mount.position if _camera_mount != null else Vector3.ZERO


func get_camera_mount_rotation_offset() -> Vector3:
	return _camera_mount.rotation if _camera_mount != null else Vector3.ZERO


func get_muzzle_flash_light() -> OmniLight3D:
	return _muzzle_flash_light


func get_shake_remaining() -> float:
	return _shake_time_left


func get_recoil_pitch() -> float:
	return _recoil_pitch_rad


func is_crouching() -> bool:
	return _is_crouching


func toggle_crouch() -> bool:
	return set_crouching(not _is_crouching)


func set_crouching(crouch: bool, immediate: bool = false) -> bool:
	if crouch == _is_crouching and not immediate:
		return true
	if not crouch and not immediate and not _can_stand_up():
		return false

	_is_crouching = crouch
	var target_head_y: float = CROUCH_HEAD_HEIGHT if crouch else STAND_HEAD_HEIGHT
	var target_cap_h: float = CROUCH_CAPSULE_HEIGHT if crouch else STAND_CAPSULE_HEIGHT

	if _crouch_tween != null and _crouch_tween.is_valid():
		_crouch_tween.kill()
	_crouch_tween = null

	if immediate:
		if _head_pivot != null:
			_head_pivot.position.y = target_head_y
		_apply_capsule_height(target_cap_h)
	else:
		_crouch_tween = create_tween()
		_crouch_tween.set_parallel(true)
		_crouch_tween.set_trans(Tween.TRANS_CUBIC)
		_crouch_tween.set_ease(Tween.EASE_OUT)
		if _head_pivot != null:
			_crouch_tween.tween_property(_head_pivot, "position:y", target_head_y, CROUCH_TRANSITION_DURATION)
		var start_h: float = _get_capsule_height()
		_crouch_tween.tween_method(_apply_capsule_height, start_h, target_cap_h, CROUCH_TRANSITION_DURATION)

	crouch_changed.emit(_is_crouching)
	return true


## Latched lean used by the touch HUD: -1 left, 0 upright, 1 right. Z / X lean while held.
func set_lean_direction(direction: int) -> void:
	if not _is_active or is_downed() or is_dead():
		_lean_direction = 0
		return
	_lean_direction = clampi(direction, -1, 1)


func get_lean_direction() -> int:
	return _lean_direction


## Signed sideways head shift in meters (right is positive).
func get_lean_offset() -> float:
	return _lean_offset


func get_lean_roll() -> float:
	return _head_pivot.rotation.z if _head_pivot != null else 0.0


func _update_lean(delta: float) -> void:
	var wanted: float = 0.0
	if _is_active and not is_downed() and not is_dead():
		var held: float = Input.get_axis(InputActions.LEAN_LEFT, InputActions.LEAN_RIGHT)
		if absf(held) > 0.1:
			_lean_direction = 0
		wanted = clampf(held if absf(held) > 0.1 else float(_lean_direction), -1.0, 1.0)
	if is_zero_approx(wanted) and is_zero_approx(_lean_offset):
		return
	var next_offset: float = move_toward(_lean_offset, wanted * LEAN_DISTANCE, LEAN_SPEED * _get_lean_ease(wanted) * delta)
	var free_distance: float = _get_free_lean_distance(signf(next_offset))
	_apply_lean(clampf(next_offset, -free_distance, free_distance))


## Slows the last part of the movement so the camera settles instead of stopping dead.
func _get_lean_ease(wanted: float) -> float:
	var remaining: float = absf(wanted * LEAN_DISTANCE - _lean_offset) / LEAN_DISTANCE
	return clampf(remaining * 2.0, 0.15, 1.0)


## Sweeps a head-sized sphere from the body axis, so the camera can never end up inside geometry.
func _get_free_lean_distance(side: float) -> float:
	if _lean_shape_cast == null or is_zero_approx(side):
		return LEAN_DISTANCE
	_lean_shape_cast.position.y = _head_pivot.position.y
	_lean_shape_cast.collision_mask = collision_mask
	_lean_shape_cast.target_position = Vector3(side * LEAN_DISTANCE, 0.0, 0.0)
	_lean_shape_cast.force_shapecast_update()
	if not _lean_shape_cast.is_colliding():
		return LEAN_DISTANCE
	return LEAN_DISTANCE * _lean_shape_cast.get_closest_collision_safe_fraction()


func _apply_lean(offset: float) -> void:
	_lean_offset = offset
	if _head_pivot != null:
		_head_pivot.position.x = offset
		_head_pivot.rotation.z = -offset / LEAN_DISTANCE * LEAN_ANGLE_RAD


func try_jump() -> bool:
	if not _is_active or is_downed() or is_dead():
		return false
	if not is_on_floor() or not _was_on_floor:
		return false
	if _is_crouching:
		if not set_crouching(false):
			return false
	velocity.y = JUMP_VELOCITY
	_was_on_floor = false
	_last_air_vy = JUMP_VELOCITY
	jumped.emit(self)
	return true


func get_effective_noise_level() -> float:
	var base: float = profile.noise_level if profile != null else 0.5
	var tilt_noise: float = lerpf(SLOW_NOISE_MULTIPLIER, 1.0, _move_share) if _is_active else 1.0
	return base * (CROUCH_NOISE_MULTIPLIER if _is_crouching else 1.0) * tilt_noise


func get_visibility_range_multiplier() -> float:
	return CROUCH_VISIBILITY_MULTIPLIER if _is_crouching else 1.0


func get_eye_height() -> float:
	if _head_pivot != null:
		return clampf(_head_pivot.position.y - 0.2, 0.72, 1.45)
	return 0.82 if _is_crouching else 1.35


func _get_capsule_height() -> float:
	if _collision_shape != null and _collision_shape.shape is CapsuleShape3D:
		return (_collision_shape.shape as CapsuleShape3D).height
	return STAND_CAPSULE_HEIGHT


func _apply_capsule_height(height_val: float) -> void:
	if _collision_shape == null or not (_collision_shape.shape is CapsuleShape3D):
		return
	var cap: CapsuleShape3D = _collision_shape.shape as CapsuleShape3D
	cap.height = maxf(height_val, cap.radius * 2.0 + 0.05)
	_collision_shape.position.y = cap.height * 0.5


func _can_stand_up() -> bool:
	if get_world_3d() == null:
		return true
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var base: Vector3 = global_position
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(0.24, 0.0, 0.0),
		Vector3(-0.24, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.24),
		Vector3(0.0, 0.0, -0.24),
	]
	var from_y: float = base.y + CROUCH_CAPSULE_HEIGHT - 0.1
	var to_y: float = base.y + STAND_CAPSULE_HEIGHT + 0.04
	var exclude: Array[RID] = [get_rid()]
	for off: Vector3 in offsets:
		var from_pt: Vector3 = Vector3(base.x + off.x, from_y, base.z + off.z)
		var to_pt: Vector3 = Vector3(base.x + off.x, to_y, base.z + off.z)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pt, to_pt, collision_mask, exclude)
		var hit: Dictionary = space_state.intersect_ray(query)
		if not hit.is_empty():
			return false
	return true


func is_downed() -> bool:
	return _health_component != null and _health_component.is_downed()


func is_dead() -> bool:
	return _health_component != null and _health_component.is_dead()


func get_bleedout_remaining() -> float:
	return _health_component.get_bleedout_remaining() if _health_component != null else 0.0


func revive() -> bool:
	if _health_component == null:
		return false
	return _health_component.revive()


func is_active() -> bool:
	return _is_active


func get_visual_root() -> Node3D:
	return _visual_root


func is_visual_body_visible() -> bool:
	if _visual_root == null:
		return false
	return _visual_root.visible


func set_force_show_body(force_show: bool) -> void:
	_force_show_body = force_show
	_update_visual_visibility()


func _update_visual_visibility() -> void:
	if _visual_root != null:
		var show_body: bool = _force_show_body or (not _is_active) or is_downed() or is_dead()
		_visual_root.visible = show_body
		if _char_animator != null and is_instance_valid(_char_animator):
			_char_animator.set_paused(not show_body)


func get_character_id() -> StringName:
	if profile == null:
		return &""
	return profile.character_id


func set_touch_move_input(vec: Vector2) -> void:
	if not _is_active or is_downed() or is_dead():
		_touch_move_input = Vector2.ZERO
		return
	_touch_move_input = vec.limit_length(1.0)


func apply_look_delta(delta_pixels: Vector2) -> void:
	if not _is_active or is_downed() or is_dead():
		return
	rotate_y(-delta_pixels.x * look_sensitivity)
	_head_pitch = clampf(_head_pitch - delta_pixels.y * look_sensitivity, -MAX_PITCH_RAD, MAX_PITCH_RAD)
	if _head_pivot != null:
		_head_pivot.rotation.x = _head_pitch
	# The head is off-axis while leaning, so a turn alone could swing it into a wall before the next tick.
	if not is_zero_approx(_lean_offset):
		var free_distance: float = _get_free_lean_distance(signf(_lean_offset))
		_apply_lean(clampf(_lean_offset, -free_distance, free_distance))
	if _weapon_viewmodel != null:
		_weapon_viewmodel.apply_look_sway(delta_pixels)


func trigger_ability() -> void:
	if not _is_active or is_downed() or is_dead():
		return
	if _ability != null and is_instance_valid(_ability):
		_ability.trigger()


func deactivate_ability(immediate: bool = false) -> void:
	if _ability != null and is_instance_valid(_ability):
		_ability.deactivate(immediate)


func find_focused_interactable() -> Interactable:
	if not _is_active or is_downed() or is_dead():
		return null

	if _interaction_ray != null:
		_interaction_ray.force_raycast_update()
		if _interaction_ray.is_colliding():
			var collider: Object = _interaction_ray.get_collider()
			if collider is Interactable:
				var ray_target: Interactable = collider as Interactable
				var eye_pos: Vector3 = _head_pivot.global_position if _head_pivot != null else global_position
				if ray_target.is_available() and eye_pos.distance_to(ray_target.get_focus_position()) <= ray_target.interact_distance + 0.35:
					return ray_target

	var tree: SceneTree = get_tree()
	if tree == null or _head_pivot == null:
		return null

	var origin: Vector3 = _head_pivot.global_position
	var look_forward: Vector3 = -_head_pivot.global_transform.basis.z.normalized()
	var best_target: Interactable = null
	var best_dist: float = INF

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var exclude_rids: Array[RID] = [get_rid()]
	for op_node: Node in tree.get_nodes_in_group(OPERATIVE_GROUP):
		if op_node is CollisionObject3D and op_node != self:
			exclude_rids.append((op_node as CollisionObject3D).get_rid())

	var nodes: Array[Node] = tree.get_nodes_in_group(Interactable.INTERACTABLE_GROUP)
	for node: Node in nodes:
		if not (node is Interactable) or not is_instance_valid(node):
			continue
		var item: Interactable = node as Interactable
		if not item.is_available():
			continue
		var target_pos: Vector3 = item.get_focus_position()
		var offset: Vector3 = target_pos - origin
		var dist: float = offset.length()
		if dist > item.interact_distance or dist < 0.001:
			continue
		var dir: Vector3 = offset / dist
		if look_forward.dot(dir) >= 0.45 and dist < best_dist:
			if space_state != null:
				var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_pos, collision_mask, exclude_rids)
				var hit: Dictionary = space_state.intersect_ray(query)
				if not hit.is_empty() and hit.get("collider") != item:
					continue
			best_dist = dist
			best_target = item

	return best_target


func find_revivable_teammate() -> PlayerCharacter:
	if not _is_active or is_downed() or is_dead():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	var best_ally: PlayerCharacter = null
	var best_dist: float = REVIVE_RADIUS + 0.001
	var ops: Array[Node] = tree.get_nodes_in_group(OPERATIVE_GROUP)
	for node: Node in ops:
		if not (node is PlayerCharacter) or node == self or not is_instance_valid(node):
			continue
		var ally: PlayerCharacter = node as PlayerCharacter
		if not ally.is_downed() or ally.is_dead():
			continue
		var dist: float = global_position.distance_to(ally.global_position)
		if dist <= REVIVE_RADIUS and dist < best_dist:
			best_dist = dist
			best_ally = ally
	return best_ally


func get_revive_prompt_text(ally: PlayerCharacter) -> String:
	if ally == null or not is_instance_valid(ally):
		return ""
	var ally_name: String = ally.profile.display_name if ally.profile != null else "Напарник"
	var sec: int = ceili(maxf(ally.get_bleedout_remaining(), 0.0))
	return "[E] Поднять: %s (%d с)" % [ally_name, sec]


func try_revive_teammate() -> bool:
	var ally: PlayerCharacter = find_revivable_teammate()
	if ally == null:
		return false
	return ally.revive()


func try_interact_or_revive() -> bool:
	if try_revive_teammate():
		return true
	return try_interact_focused()


func try_interact_focused() -> bool:
	var target: Interactable = find_focused_interactable()
	if target == null:
		return false
	return target.try_interact(self)


func get_ability() -> CharacterAbility:
	return _ability


func get_camera_mount() -> Marker3D:
	return _camera_mount


func get_weapon_viewmodel() -> WeaponViewModel:
	return _weapon_viewmodel


func get_camera_global_transform() -> Transform3D:
	if _camera_mount != null:
		return _camera_mount.global_transform
	return global_transform


func get_head_pitch() -> float:
	return _head_pitch


func _get_combined_move_input() -> Vector2:
	var keyboard_vec: Vector2 = Input.get_vector(
		InputActions.MOVE_LEFT,
		InputActions.MOVE_RIGHT,
		InputActions.MOVE_FORWARD,
		InputActions.MOVE_BACK
	)
	var combined: Vector2 = keyboard_vec + _touch_move_input
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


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
	if _visual_root != null and not _visual_root.visible and not is_downed() and not is_dead():
		_char_animator.set_weapon_visible(false)
		return
	if is_downed() or is_dead():
		_char_animator.set_weapon_visible(false)
		_char_animator.play_state(CharacterAnimator.ANIM_DIE)
		return
	if _partner_ai != null and _partner_ai.get_runtime_state() == PartnerAI.RuntimeState.COMBAT_ASSIST:
		_char_animator.set_weapon_visible(true)
		_char_animator.play_state(CharacterAnimator.ANIM_PISTOL)
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var bluff_active: bool = (
		(_partner_ai != null and _partner_ai.is_bluff_hold_active())
		or (_ability is BluffAbility and (_ability as BluffAbility).is_active)
	)
	if bluff_active and horiz_speed <= 0.25:
		_char_animator.set_weapon_visible(false)
		_char_animator.play_state(CharacterAnimator.ANIM_TALK)
		return
	_char_animator.set_weapon_visible(true)
	if horiz_speed > 0.25:
		_char_animator.play_state(CharacterAnimator.ANIM_CROUCH_WALK if _is_crouching else CharacterAnimator.ANIM_WALK)
	else:
		_char_animator.play_state(CharacterAnimator.ANIM_IDLE)


func _install_character_model(target_profile: CharacterProfile) -> void:
	if _visual_root == null or target_profile == null:
		return
	if _char_animator != null and is_instance_valid(_char_animator):
		_char_animator.unbind()
	var is_dan: bool = target_profile.character_id == &"dan" or target_profile.ability_type == AbilityTypes.Type.BLUFF
	var model_path: String = CharacterModelSetup.DAN_MODEL_PATH if is_dan else CharacterModelSetup.VICTOR_MODEL_PATH
	var target_h: float = CharacterModelSetup.DAN_HEIGHT if is_dan else CharacterModelSetup.VICTOR_HEIGHT
	var char_kind: StringName = &"dan" if is_dan else &"victor"
	var model_root: Node3D = CharacterModelSetup.install_model(_visual_root, model_path, target_h, char_kind, 0)
	if model_root != null:
		_ensure_character_animator().bind_to_model(model_root, not is_dan)
		_update_character_animation()


func _reset_camera_feel() -> void:
	_lean_direction = 0
	_apply_lean(0.0)
	_bob_phase = 0.0
	_bob_weight = 0.0
	_bob_prev_sin = 0.0
	_strafe_tilt_rad = 0.0
	_recoil_pitch_rad = 0.0
	_recoil_yaw_rad = 0.0
	_shake_intensity = 0.0
	_shake_duration = 0.0
	_shake_time_left = 0.0
	_muzzle_light_timer = 0.0
	if _muzzle_flash_light != null:
		_muzzle_flash_light.visible = false
	if _camera_mount != null:
		_camera_mount.transform = Transform3D.IDENTITY


func _on_health_downed(_bleedout_seconds: float) -> void:
	deactivate_ability(false)
	if _combat_controller != null:
		_combat_controller.cancel_reload()
	if _partner_ai != null:
		_partner_ai.notify_disabled()
	if _weapon_viewmodel != null:
		_weapon_viewmodel.reset_immediate()
		_weapon_viewmodel.visible = false
	if _can_stand_up():
		set_crouching(false, true)
	_reset_camera_feel()
	_touch_move_input = Vector2.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	if _visual_root != null:
		_visual_root.visible = true
		if _char_animator == null or not _char_animator.has_animation(CharacterAnimator.ANIM_DIE):
			_visual_root.rotation = Vector3(_base_visual_rot.x, _base_visual_rot.y, deg_to_rad(75.0))
			_visual_root.position = Vector3(_base_visual_pos.x, _base_visual_pos.y - 0.45, _base_visual_pos.z)
	_update_character_animation()
	downed_entered.emit(self)


func _on_health_revived(_current_hp: float) -> void:
	if _visual_root != null:
		_visual_root.rotation = _base_visual_rot
		_visual_root.position = _base_visual_pos
		_update_visual_visibility()
	if _char_animator != null and is_instance_valid(_char_animator) and _char_animator.is_bound_valid():
		_char_animator.play_state(CharacterAnimator.ANIM_IDLE, 0.0)
	_update_character_animation()
	if _weapon_viewmodel != null:
		_weapon_viewmodel.visible = _is_active
	revived_completed.emit(self)


func _on_health_depleted() -> void:
	bleedout_expired.emit(self)
