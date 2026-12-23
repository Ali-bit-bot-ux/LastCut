class_name CombatController
extends Node

signal ammo_changed(mag_ammo: int, mag_capacity: int, reserve_ammo: int, is_reloading: bool)
signal weapon_fired(hit_target: Node, hit_position: Vector3, spread_deg: float)
signal dry_fire_attempted()
signal reload_started(duration: float)
signal reload_completed(mag_ammo: int, reserve_ammo: int)
signal melee_performed(hit_guard: GuardAI, was_stealth_knockout: bool, damage_dealt: float)

@export var mag_capacity: int = 8
@export var initial_reserve_ammo: int = 24
@export var fire_damage: float = 38.0
@export var fire_range: float = 40.0
@export var fire_cooldown: float = 0.25
@export var reload_duration: float = 1.4
@export var max_spread_deg: float = 7.5
@export var aim_assist_half_angle_deg: float = 6.0
@export var aim_assist_strength: float = 0.72
## Thumbs are less precise than a mouse: the cone of help is this much wider on a touch screen.
@export var touch_assist_scale: float = 1.5
@export var gunshot_noise_radius: float = 18.0
@export var melee_range: float = 2.2
@export var melee_cooldown: float = 0.4
@export var melee_half_angle_deg: float = 60.0

var _owner_char: PlayerCharacter = null
var _mag_ammo: int = 8
var _reserve_ammo: int = 24
var _is_reloading: bool = false
var _reload_timer: float = 0.0
var _fire_cooldown_timer: float = 0.0
var _melee_cooldown_timer: float = 0.0
var _mouse_assist_angle_deg: float = 0.0


func _ready() -> void:
	_mouse_assist_angle_deg = aim_assist_half_angle_deg
	_mag_ammo = mag_capacity
	_reserve_ammo = initial_reserve_ammo
	emit_ammo_state()


func _process(delta: float) -> void:
	if _fire_cooldown_timer > 0.0:
		_fire_cooldown_timer = maxf(_fire_cooldown_timer - delta, 0.0)
	if _melee_cooldown_timer > 0.0:
		_melee_cooldown_timer = maxf(_melee_cooldown_timer - delta, 0.0)

	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()


func setup(owner_character: PlayerCharacter) -> void:
	_owner_char = owner_character
	emit_ammo_state()


func get_mag_ammo() -> int:
	return _mag_ammo


func get_reserve_ammo() -> int:
	return _reserve_ammo


func is_reloading() -> bool:
	return _is_reloading


func get_current_spread_deg() -> float:
	var stability: float = 0.8
	if _owner_char != null and _owner_char.profile != null:
		stability = clampf(_owner_char.profile.aim_stability, 0.0, 1.0)
	return maxf(max_spread_deg * (1.0 - stability), 0.15)


func emit_ammo_state() -> void:
	ammo_changed.emit(_mag_ammo, mag_capacity, _reserve_ammo, _is_reloading)


func apply_loadout_modifiers(reserve_multiplier: float, noise_radius_override: float = -1.0) -> void:
	_reserve_ammo = maxi(int(roundf(float(initial_reserve_ammo) * maxf(reserve_multiplier, 0.0))), 0)
	if noise_radius_override > 0.0:
		gunshot_noise_radius = noise_radius_override
	emit_ammo_state()


## Also fills the magazine: it is meant for the start of a mission.
func set_magazine_capacity(capacity: int) -> void:
	mag_capacity = maxi(capacity, 1)
	_mag_ammo = mag_capacity
	emit_ammo_state()


func cancel_reload() -> void:
	if not _is_reloading:
		return
	_is_reloading = false
	_reload_timer = 0.0
	if _owner_char != null and _owner_char.get_weapon_viewmodel() != null:
		_owner_char.get_weapon_viewmodel().cancel_reload_animation()
	emit_ammo_state()


func set_touch_assist(enabled: bool) -> void:
	aim_assist_half_angle_deg = _mouse_assist_angle_deg * (touch_assist_scale if enabled else 1.0)


## True while the crosshair is next to a guard who can be hit.
func has_target_in_sight() -> bool:
	if _owner_char == null or not _owner_char.is_active() or _owner_char.get_world_3d() == null:
		return false
	var forward: Vector3 = _owner_char.get_shoot_forward()
	return _find_assist_direction(_owner_char.get_shoot_origin(), forward, _collect_operative_rids()) != forward


func try_reload() -> bool:
	if _owner_char == null or not _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return false
	if _is_reloading or _mag_ammo >= mag_capacity or _reserve_ammo <= 0:
		return false
	_is_reloading = true
	_reload_timer = maxf(reload_duration, 0.05)
	if _owner_char.get_weapon_viewmodel() != null:
		_owner_char.get_weapon_viewmodel().play_reload_animation(_reload_timer)
	reload_started.emit(_reload_timer)
	var audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_RELOAD, -6.0)
	emit_ammo_state()
	return true


func try_fire() -> bool:
	if _owner_char == null or not _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return false
	if _is_reloading or _fire_cooldown_timer > 0.0:
		return false
	if _mag_ammo <= 0:
		dry_fire_attempted.emit()
		return false
	if _owner_char.get_world_3d() == null:
		return false

	_mag_ammo -= 1
	_fire_cooldown_timer = maxf(fire_cooldown, 0.0)
	emit_ammo_state()

	var origin: Vector3 = _owner_char.get_shoot_origin()
	var base_forward: Vector3 = _owner_char.get_shoot_forward()
	var exclude_rids: Array[RID] = _collect_operative_rids()
	var assisted_dir: Vector3 = _apply_aim_assist(origin, base_forward, exclude_rids)

	var spread_deg: float = 0.0
	if max_spread_deg > 0.0:
		spread_deg = get_current_spread_deg()
	var shot_dir: Vector3 = assisted_dir
	if spread_deg > 0.001:
		var spread_rad: float = deg_to_rad(spread_deg)
		var yaw_off: float = randf_range(-spread_rad, spread_rad)
		var pitch_off: float = randf_range(-spread_rad, spread_rad)
		var right_axis: Vector3 = assisted_dir.cross(Vector3.UP)
		if right_axis.length_squared() < 0.0001:
			right_axis = Vector3.RIGHT
		else:
			right_axis = right_axis.normalized()
		shot_dir = assisted_dir.rotated(Vector3.UP, yaw_off).rotated(right_axis, pitch_off).normalized()

	var end_point: Vector3 = origin + shot_dir * fire_range
	var space_state: PhysicsDirectSpaceState3D = _owner_char.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end_point, _owner_char.collision_mask, exclude_rids)
	var hit: Dictionary = space_state.intersect_ray(query)

	var hit_target: Node = null
	var hit_pos: Vector3 = end_point
	if not hit.is_empty():
		var pos_var: Variant = hit.get("position")
		if pos_var is Vector3:
			hit_pos = pos_var as Vector3
		var col_var: Variant = hit.get("collider")
		if col_var is Node:
			hit_target = col_var as Node
			if col_var is GuardAI:
				(col_var as GuardAI).take_damage(fire_damage, _owner_char, true)

	var cam_right: Vector3 = base_forward.cross(Vector3.UP)
	if cam_right.length_squared() < 0.0001:
		cam_right = Vector3.RIGHT
	else:
		cam_right = cam_right.normalized()
	var cam_up: Vector3 = cam_right.cross(base_forward).normalized()
	var hit_dist: float = origin.distance_to(hit_pos)
	var forward_offset: float = minf(0.45, maxf(hit_dist - 0.05, 0.05))
	var muzzle_pos: Vector3 = origin + cam_right * 0.18 - cam_up * 0.14 + shot_dir * forward_offset

	_spawn_tracer(muzzle_pos, hit_pos)
	_spawn_flash_sphere(muzzle_pos, 0.075, Color(1.0, 0.9, 0.42, 0.95), 0.06)
	if not hit.is_empty():
		var hit_guard: bool = hit_target is GuardAI
		var spark_color: Color = Color(1.0, 0.25, 0.18, 0.95) if hit_guard else Color(1.0, 0.88, 0.45, 0.92)
		_spawn_flash_sphere(hit_pos, 0.09 if hit_guard else 0.065, spark_color, 0.14)

	var aim_stab: float = _owner_char.profile.aim_stability if _owner_char.profile != null else 0.75
	var kick_pitch: float = lerpf(2.8, 1.35, clampf(aim_stab, 0.0, 1.0))
	_owner_char.apply_recoil_kick(kick_pitch, randf_range(-0.45, 0.45))
	_owner_char.trigger_muzzle_flash_light(0.05)
	if _owner_char.get_weapon_viewmodel() != null:
		_owner_char.get_weapon_viewmodel().play_fire_kick(lerpf(1.35, 0.85, clampf(aim_stab, 0.0, 1.0)))

	var fire_audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
	if fire_audio != null:
		var shot_id: StringName = AudioManager.SFX_GUNSHOT_SILENCED if _owner_char.get_character_id() == &"victor" else AudioManager.SFX_GUNSHOT
		fire_audio.play_sfx(shot_id, -4.0)
	NoiseSystem.emit_noise(_owner_char.get_tree(), origin, gunshot_noise_radius, _owner_char)
	weapon_fired.emit(hit_target, hit_pos, spread_deg)
	return true


func find_melee_target() -> GuardAI:
	if _owner_char == null or not _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return null
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null:
		return null

	var origin: Vector3 = _owner_char.global_position
	var look_flat: Vector3 = _owner_char.get_shoot_forward()
	look_flat.y = 0.0
	if look_flat.length_squared() < 0.0001:
		look_flat = Vector3.FORWARD
	else:
		look_flat = look_flat.normalized()

	var cos_limit: float = cos(deg_to_rad(melee_half_angle_deg))
	var best_guard: GuardAI = null
	var best_dist: float = melee_range + 0.001

	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized():
			continue
		var offset: Vector3 = guard.global_position - origin
		offset.y = 0.0
		var dist: float = offset.length()
		if dist > melee_range or dist < 0.001:
			continue
		var dir: Vector3 = offset / dist
		if look_flat.dot(dir) >= cos_limit and dist < best_dist:
			best_dist = dist
			best_guard = guard

	return best_guard


func try_melee() -> bool:
	if _owner_char == null or not _owner_char.is_active() or _owner_char.is_downed() or _owner_char.is_dead():
		return false
	if _melee_cooldown_timer > 0.0:
		return false

	var guard: GuardAI = find_melee_target()
	_melee_cooldown_timer = maxf(melee_cooldown, 0.0)
	if guard == null:
		melee_performed.emit(null, false, 0.0)
		return false

	var guard_forward: Vector3 = -guard.global_transform.basis.z
	guard_forward.y = 0.0
	guard_forward = guard_forward.normalized() if guard_forward.length_squared() > 0.0001 else Vector3.FORWARD
	var attacker_to_guard: Vector3 = guard.global_position - _owner_char.global_position
	attacker_to_guard.y = 0.0
	attacker_to_guard = attacker_to_guard.normalized() if attacker_to_guard.length_squared() > 0.0001 else guard_forward

	# Behind guard and guard is not in ALERT -> silent 1-hit knockout for either operative
	var is_behind: bool = guard_forward.dot(attacker_to_guard) > 0.15
	if is_behind and guard.get_state() != GuardAI.State.ALERT:
		var remaining_hp: float = guard.get_health().get_current_health() if guard.get_health() != null else 100.0
		guard.neutralize_silently(_owner_char)
		_owner_char.apply_screen_shake(0.55, 0.18)
		var stealth_audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
		if stealth_audio != null:
			stealth_audio.play_sfx(AudioManager.SFX_MELEE_HIT, -5.0, 0.92)
		melee_performed.emit(guard, true, remaining_hp)
		return true

	var dmg: float = _owner_char.profile.melee_damage if _owner_char.profile != null else 25.0
	var applied: float = guard.take_damage(dmg, _owner_char, true)
	_owner_char.apply_screen_shake(0.55, 0.18)
	var melee_audio: AudioManager = AudioManager.get_instance(_owner_char.get_tree())
	if melee_audio != null:
		melee_audio.play_sfx(AudioManager.SFX_MELEE_HIT, -5.0)
	melee_performed.emit(guard, false, applied)
	return true


func _finish_reload() -> void:
	_is_reloading = false
	_reload_timer = 0.0
	var needed: int = mag_capacity - _mag_ammo
	var loaded: int = mini(needed, _reserve_ammo)
	_mag_ammo += loaded
	_reserve_ammo -= loaded
	reload_completed.emit(_mag_ammo, _reserve_ammo)
	emit_ammo_state()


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


func _apply_aim_assist(origin: Vector3, base_dir: Vector3, exclude_rids: Array[RID]) -> Vector3:
	if _owner_char == null or aim_assist_strength <= 0.0:
		return base_dir
	var best_dir: Vector3 = _find_assist_direction(origin, base_dir, exclude_rids)
	if best_dir == base_dir:
		return base_dir
	return base_dir.lerp(best_dir, clampf(aim_assist_strength, 0.0, 1.0)).normalized()


## Direction to the visible guard closest to the crosshair, or `base_dir` when there is none.
func _find_assist_direction(origin: Vector3, base_dir: Vector3, exclude_rids: Array[RID]) -> Vector3:
	var tree: SceneTree = _owner_char.get_tree()
	if tree == null or _owner_char.get_world_3d() == null:
		return base_dir

	var space_state: PhysicsDirectSpaceState3D = _owner_char.get_world_3d().direct_space_state
	var cos_limit: float = cos(deg_to_rad(aim_assist_half_angle_deg))
	var best_dot: float = cos_limit
	var best_dir: Vector3 = base_dir

	for node: Node in tree.get_nodes_in_group(GuardAI.GUARD_GROUP):
		if not (node is GuardAI) or not is_instance_valid(node):
			continue
		var guard: GuardAI = node as GuardAI
		if guard.is_neutralized():
			continue
		var aim_pt: Vector3 = guard.global_position + Vector3(0.0, 1.25, 0.0)
		var to_guard: Vector3 = aim_pt - origin
		var dist: float = to_guard.length()
		if dist > fire_range or dist < 0.1:
			continue
		var dir_to_guard: Vector3 = to_guard / dist
		var dot: float = base_dir.dot(dir_to_guard)
		if dot > best_dot:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, aim_pt, _owner_char.collision_mask, exclude_rids)
			var hit: Dictionary = space_state.intersect_ray(query)
			if hit.is_empty() or hit.get("collider") == guard:
				best_dot = dot
				best_dir = dir_to_guard

	return best_dir


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3) -> void:
	if _owner_char == null or _owner_char.get_parent() == null:
		return
	var seg: Vector3 = to_pos - from_pos
	var length: float = seg.length()
	if length < 0.15:
		return

	var tracer: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.032, 0.032, length)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.45, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = mat
	tracer.mesh = box
	_owner_char.get_parent().add_child(tracer)
	tracer.global_position = from_pos.lerp(to_pos, 0.5)
	var up_vec: Vector3 = Vector3.FORWARD if absf(seg.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	tracer.look_at(to_pos, up_vec)

	var tw: Tween = tracer.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.11)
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

