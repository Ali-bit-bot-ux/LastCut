class_name PlayerCharacter
extends CharacterBody3D

const MAX_PITCH_RAD: float = deg_to_rad(85.0)
const DEFAULT_GRAVITY: float = 18.0
const OPERATIVE_GROUP: StringName = &"operative"

@export var profile: CharacterProfile
@export var look_sensitivity: float = 0.0028

@onready var _visual_root: Node3D = $VisualRoot as Node3D
@onready var _head_pivot: Node3D = $HeadPivot as Node3D
@onready var _camera_mount: Marker3D = $HeadPivot/CameraMount as Marker3D
@onready var _interaction_ray: RayCast3D = get_node_or_null("HeadPivot/InteractionRay") as RayCast3D
@onready var _ability_slot: Node = $AbilitySlot

var _is_active: bool = false
var _head_pitch: float = 0.0
var _touch_move_input: Vector2 = Vector2.ZERO
var _ability: CharacterAbility = null
var _world_environment: WorldEnvironment = null


func _ready() -> void:
	InputActions.ensure_registered()
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	if not is_in_group(OPERATIVE_GROUP):
		add_to_group(OPERATIVE_GROUP)
	if _interaction_ray != null:
		_interaction_ray.add_exception(self)
	if _visual_root != null:
		_visual_root.visible = not _is_active
	if profile != null and _ability == null:
		apply_profile(profile, _world_environment)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= DEFAULT_GRAVITY * delta
	else:
		velocity.y = 0.0

	if _is_active:
		var move_vec: Vector2 = _get_combined_move_input()
		var move_speed: float = profile.move_speed if profile != null else 5.0
		var direction: Vector3 = (global_transform.basis * Vector3(move_vec.x, 0.0, move_vec.y))
		direction.y = 0.0
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()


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

	_apply_operative_tint(profile.ability_type)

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
	if _visual_root != null:
		_visual_root.visible = not active
	if not active:
		_touch_move_input = Vector2.ZERO
		velocity.x = 0.0
		velocity.z = 0.0


func is_active() -> bool:
	return _is_active


func get_visual_root() -> Node3D:
	return _visual_root


func is_visual_body_visible() -> bool:
	if _visual_root == null:
		return false
	return _visual_root.visible


func get_character_id() -> StringName:
	if profile == null:
		return &""
	return profile.character_id


func set_touch_move_input(vec: Vector2) -> void:
	if not _is_active:
		_touch_move_input = Vector2.ZERO
		return
	_touch_move_input = vec.limit_length(1.0)


func apply_look_delta(delta_pixels: Vector2) -> void:
	if not _is_active:
		return
	rotate_y(-delta_pixels.x * look_sensitivity)
	_head_pitch = clampf(_head_pitch - delta_pixels.y * look_sensitivity, -MAX_PITCH_RAD, MAX_PITCH_RAD)
	if _head_pivot != null:
		_head_pivot.rotation.x = _head_pitch


func trigger_ability() -> void:
	if not _is_active:
		return
	if _ability != null and is_instance_valid(_ability):
		_ability.trigger()


func deactivate_ability(immediate: bool = false) -> void:
	if _ability != null and is_instance_valid(_ability):
		_ability.deactivate(immediate)


func find_focused_interactable() -> Interactable:
	if not _is_active:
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


func try_interact_focused() -> bool:
	var target: Interactable = find_focused_interactable()
	if target == null:
		return false
	return target.try_interact(self)


func get_ability() -> CharacterAbility:
	return _ability


func get_camera_mount() -> Marker3D:
	return _camera_mount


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


func _apply_operative_tint(ability_type: AbilityTypes.Type) -> void:
	if _visual_root == null:
		return
	var body_mesh: MeshInstance3D = _visual_root.get_node_or_null("BodyMesh") as MeshInstance3D
	if body_mesh == null or not is_instance_valid(body_mesh):
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	match ability_type:
		AbilityTypes.Type.COLD_CALCULATION:
			mat.albedo_color = Color(0.22, 0.52, 0.68, 1.0)
		AbilityTypes.Type.BLUFF:
			mat.albedo_color = Color(0.72, 0.28, 0.24, 1.0)
		_:
			mat.albedo_color = Color(0.55, 0.55, 0.58, 1.0)
	mat.roughness = 0.55
	body_mesh.material_override = mat
