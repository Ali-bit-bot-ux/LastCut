class_name WeaponViewModel
extends Node3D

const BASE_POSITION: Vector3 = Vector3(0.21, -0.19, -0.34)
const MUZZLE_FLASH_DURATION: float = 0.05

var _model_slot: Node3D = null
var _muzzle_flash_mesh: MeshInstance3D = null
var _slide_mesh: MeshInstance3D = null
var _slide_base_pos: Vector3 = Vector3.ZERO
var _has_suppressor: bool = false
var _sway_offset: Vector3 = Vector3.ZERO
var _sway_rot: Vector3 = Vector3.ZERO
var _walk_offset: Vector3 = Vector3.ZERO
var _kick_offset_z: float = 0.0
var _kick_pitch_rad: float = 0.0
var _slide_kick_z: float = 0.0
var _reload_offset: Vector3 = Vector3.ZERO
var _reload_rot: Vector3 = Vector3.ZERO
var _flash_timer: float = 0.0
var _reload_tween: Tween = null
var _is_reload_animating: bool = false


func _ready() -> void:
	position = BASE_POSITION
	_ensure_slots()


func _exit_tree() -> void:
	cancel_reload_animation()


func _ensure_slots() -> void:
	if _model_slot == null or not is_instance_valid(_model_slot):
		_model_slot = get_node_or_null("ModelSlot") as Node3D
		if _model_slot == null:
			_model_slot = Node3D.new()
			_model_slot.name = "ModelSlot"
			add_child(_model_slot)
	if _muzzle_flash_mesh == null or not is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh = get_node_or_null("MuzzleFlashMesh") as MeshInstance3D
		if _muzzle_flash_mesh == null:
			_muzzle_flash_mesh = MeshInstance3D.new()
			_muzzle_flash_mesh.name = "MuzzleFlashMesh"
			var flash_mesh: SphereMesh = SphereMesh.new()
			flash_mesh.radius = 0.048
			flash_mesh.height = 0.096
			var flash_mat: StandardMaterial3D = StandardMaterial3D.new()
			flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flash_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.96)
			flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			flash_mesh.material = flash_mat
			_muzzle_flash_mesh.mesh = flash_mesh
			_muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_muzzle_flash_mesh.position = Vector3(0.0, 0.03, -0.32)
			_muzzle_flash_mesh.visible = false
			add_child(_muzzle_flash_mesh)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		if _flash_timer <= 0.0 and _muzzle_flash_mesh != null and is_instance_valid(_muzzle_flash_mesh):
			_muzzle_flash_mesh.visible = false

	var sway_decay: float = clampf(delta * 9.5, 0.0, 1.0)
	_sway_offset = _sway_offset.lerp(Vector3.ZERO, sway_decay)
	_sway_rot = _sway_rot.lerp(Vector3.ZERO, sway_decay)

	var kick_decay: float = clampf(delta * 16.0, 0.0, 1.0)
	_kick_offset_z = lerpf(_kick_offset_z, 0.0, kick_decay)
	_kick_pitch_rad = lerpf(_kick_pitch_rad, 0.0, kick_decay)
	_slide_kick_z = lerpf(_slide_kick_z, 0.0, clampf(delta * 20.0, 0.0, 1.0))

	if _slide_mesh != null and is_instance_valid(_slide_mesh):
		_slide_mesh.position = _slide_base_pos + Vector3(0.0, 0.0, _slide_kick_z)

	position = BASE_POSITION + _sway_offset + _walk_offset + _reload_offset + Vector3(0.0, 0.0, _kick_offset_z)
	rotation = _sway_rot + _reload_rot + Vector3(_kick_pitch_rad, 0.0, 0.0)


func configure_for_operative(character_id: StringName) -> void:
	_ensure_slots()
	_slide_mesh = null
	for child: Node in _model_slot.get_children():
		child.free()

	var is_victor: bool = (character_id == &"victor")
	_has_suppressor = is_victor

	var dark_metal: StandardMaterial3D = StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.11, 0.12, 0.14, 1.0)
	dark_metal.metallic = 0.72
	dark_metal.roughness = 0.34

	var grip_mat: StandardMaterial3D = StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.07, 0.07, 0.08, 1.0)
	grip_mat.roughness = 0.85

	var frame_mat: StandardMaterial3D = StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.17, 0.19, 0.21, 1.0) if is_victor else Color(0.22, 0.20, 0.19, 1.0)
	frame_mat.metallic = 0.58
	frame_mat.roughness = 0.42

	# Receiver / Frame
	var frame_size: Vector3 = Vector3(0.042, 0.044, 0.19) if is_victor else Vector3(0.056, 0.058, 0.21)
	_add_box("FrameMesh", frame_size, Vector3(0.0, 0.0, -0.04), frame_mat)

	# Grip
	var grip_size: Vector3 = Vector3(0.038, 0.11, 0.055) if is_victor else Vector3(0.048, 0.125, 0.068)
	var grip: MeshInstance3D = _add_box("GripMesh", grip_size, Vector3(0.0, -0.065, 0.032), grip_mat)
	grip.rotation.x = deg_to_rad(14.0)

	# Slide (animated on fire kickback)
	var slide_size: Vector3 = Vector3(0.044, 0.036, 0.185) if is_victor else Vector3(0.058, 0.048, 0.205)
	_slide_base_pos = Vector3(0.0, 0.034, -0.04)
	_slide_mesh = _add_box("SlideMesh", slide_size, _slide_base_pos, dark_metal)

	# Front sight dot
	var sight_mat: StandardMaterial3D = StandardMaterial3D.new()
	sight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sight_mat.albedo_color = Color(0.75, 0.88, 0.92, 0.9) if is_victor else Color(1.0, 0.72, 0.35, 0.9)
	_add_box("FrontSightMesh", Vector3(0.008, 0.01, 0.012), Vector3(0.0, 0.058, -0.12), sight_mat)

	if is_victor:
		# Sleek cylindrical suppressor for Victor
		var sup_mesh: CylinderMesh = CylinderMesh.new()
		sup_mesh.top_radius = 0.02
		sup_mesh.bottom_radius = 0.02
		sup_mesh.height = 0.18
		var sup: MeshInstance3D = MeshInstance3D.new()
		sup.name = "SuppressorMesh"
		sup.mesh = sup_mesh
		sup.material_override = dark_metal
		sup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sup.position = Vector3(0.0, 0.03, -0.22)
		sup.rotation.x = PI * 0.5
		_model_slot.add_child(sup)
		if _muzzle_flash_mesh != null:
			_muzzle_flash_mesh.position = Vector3(0.0, 0.03, -0.34)
			_muzzle_flash_mesh.scale = Vector3(0.65, 0.65, 0.65)
	else:
		# Heavy ported barrel shroud for Dan
		_add_box("BarrelShroudMesh", Vector3(0.054, 0.042, 0.09), Vector3(0.0, 0.024, -0.175), dark_metal)
		if _muzzle_flash_mesh != null:
			_muzzle_flash_mesh.position = Vector3(0.0, 0.03, -0.26)
			_muzzle_flash_mesh.scale = Vector3(1.15, 1.15, 1.15)


func _add_box(node_name: String, box_size: Vector3, local_pos: Vector3, mat: Material) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = local_pos
	_model_slot.add_child(mi)
	return mi


func apply_look_sway(delta_pixels: Vector2) -> void:
	_sway_offset.x = clampf(_sway_offset.x - delta_pixels.x * 0.00045, -0.045, 0.045)
	_sway_offset.y = clampf(_sway_offset.y + delta_pixels.y * 0.00038, -0.035, 0.035)
	_sway_rot.y = clampf(_sway_rot.y - delta_pixels.x * 0.0009, -0.09, 0.09)
	_sway_rot.x = clampf(_sway_rot.x - delta_pixels.y * 0.0007, -0.07, 0.07)


func set_walk_motion(is_moving: bool, bob_phase: float, is_crouching: bool) -> void:
	if not is_moving:
		_walk_offset = _walk_offset.lerp(Vector3.ZERO, 0.18)
		return
	var amp: float = 0.55 if is_crouching else 1.0
	_walk_offset = Vector3(
		cos(bob_phase * 0.5) * 0.012 * amp,
		absf(sin(bob_phase * 0.5)) * -0.014 * amp,
		0.0
	)


func play_fire_kick(strength: float = 1.0) -> void:
	var s: float = clampf(strength, 0.5, 2.0)
	_kick_offset_z = minf(_kick_offset_z + 0.055 * s, 0.095)
	_kick_pitch_rad = minf(_kick_pitch_rad + deg_to_rad(7.5 * s), deg_to_rad(14.0))
	_slide_kick_z = minf(_slide_kick_z + 0.045, 0.055)
	_flash_timer = MUZZLE_FLASH_DURATION
	if _muzzle_flash_mesh != null and is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = true
		_muzzle_flash_mesh.rotation.z = randf_range(0.0, TAU)


func play_reload_animation(duration: float) -> void:
	cancel_reload_animation()
	var safe_dur: float = maxf(duration, 0.12)
	var down_time: float = safe_dur * 0.35
	var hold_time: float = safe_dur * 0.30
	var up_time: float = safe_dur * 0.35

	_is_reload_animating = true
	_reload_tween = create_tween()
	_reload_tween.tween_property(self, "_reload_offset", Vector3(0.02, -0.18, 0.04), down_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_reload_tween.parallel().tween_property(self, "_reload_rot", Vector3(deg_to_rad(-28.0), deg_to_rad(12.0), deg_to_rad(-16.0)), down_time)
	_reload_tween.tween_interval(hold_time)
	_reload_tween.tween_property(self, "_reload_offset", Vector3.ZERO, up_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reload_tween.parallel().tween_property(self, "_reload_rot", Vector3.ZERO, up_time)
	_reload_tween.finished.connect(func() -> void:
		_is_reload_animating = false
		_reload_tween = null
	)


func cancel_reload_animation() -> void:
	if _reload_tween != null and _reload_tween.is_valid():
		_reload_tween.kill()
	_reload_tween = null
	_is_reload_animating = false
	_reload_offset = Vector3.ZERO
	_reload_rot = Vector3.ZERO


func reset_immediate() -> void:
	cancel_reload_animation()
	_sway_offset = Vector3.ZERO
	_sway_rot = Vector3.ZERO
	_walk_offset = Vector3.ZERO
	_kick_offset_z = 0.0
	_kick_pitch_rad = 0.0
	_slide_kick_z = 0.0
	_flash_timer = 0.0
	if _muzzle_flash_mesh != null and is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = false
	if _slide_mesh != null and is_instance_valid(_slide_mesh):
		_slide_mesh.position = _slide_base_pos
	position = BASE_POSITION
	rotation = Vector3.ZERO


func get_model_slot() -> Node3D:
	_ensure_slots()
	return _model_slot


func has_suppressor() -> bool:
	return _has_suppressor


func get_sway_offset() -> Vector3:
	return _sway_offset


func get_kick_offset() -> float:
	return _kick_offset_z


func is_reload_animating() -> bool:
	return _is_reload_animating


func get_muzzle_flash_mesh() -> MeshInstance3D:
	_ensure_slots()
	return _muzzle_flash_mesh

