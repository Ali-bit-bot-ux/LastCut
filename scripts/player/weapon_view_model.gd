class_name WeaponViewModel
extends Node3D

const BASE_POSITION: Vector3 = Vector3(0.135, -0.165, -0.42)
const MUZZLE_FLASH_DURATION: float = 0.05
const FLASH_SHADER: Shader = preload("res://resources/effects/muzzle_flash.gdshader")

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
			_muzzle_flash_mesh.mesh = _build_flash()
			var flash_mat: ShaderMaterial = ShaderMaterial.new()
			flash_mat.shader = FLASH_SHADER
			_muzzle_flash_mesh.material_override = flash_mat
			_muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_muzzle_flash_mesh.position = Vector3(0.0, 0.03, -0.32)
			_muzzle_flash_mesh.visible = false
			add_child(_muzzle_flash_mesh)


## Star across the barrel and two tongues of fire along it.
static func _build_flash() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var r: float = 0.11
	kit.add_quad(Vector3(-r, -r, 0.0), Vector3(r, -r, 0.0), Vector3(r, r, 0.0), Vector3(-r, r, 0.0), Vector3.BACK)
	for side: Vector3 in [Vector3(0.05, 0.0, 0.0), Vector3(0.0, 0.05, 0.0)]:
		var near: Vector3 = Vector3(0.0, 0.0, 0.1)
		var far: Vector3 = Vector3(0.0, 0.0, -0.2)
		kit.add_quad(near - side, far - side, far + side, near + side, side.cross(Vector3.BACK).normalized())
	return kit.commit()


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

	_has_suppressor = character_id == &"victor"
	PistolModel.build(_model_slot, _has_suppressor)
	var arms: MeshInstance3D = CharacterModelSetup.build_arms(character_id)
	if arms != null:
		_model_slot.add_child(arms)
	_slide_mesh = _model_slot.get_node("SlideMesh") as MeshInstance3D
	_slide_base_pos = _slide_mesh.position
	_muzzle_flash_mesh.position = PistolModel.get_muzzle_position(_has_suppressor)
	_muzzle_flash_mesh.scale = Vector3.ONE * (0.65 if _has_suppressor else 1.15)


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

