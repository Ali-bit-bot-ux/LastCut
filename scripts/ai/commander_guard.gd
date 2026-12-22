class_name CommanderGuard
extends GuardAI
## Leader of the cleaners: tougher, red beret and armband, a marker above the head.

const ACCENT_COLOR: Color = Color(0.72, 0.05, 0.05)
const MARKER_COLOR: Color = Color(1.0, 0.24, 0.16)
const MARKER_HEIGHT: float = 2.35

var _marker: MeshInstance3D = null
var _accents: Array[Node3D] = []


func _ready() -> void:
	super._ready()
	_build_marker()
	_build_accents()
	neutralized.connect(func(_guard: GuardAI, _silent: bool) -> void: _marker.visible = false)


func is_marker_visible() -> bool:
	return _marker != null and _marker.visible


func get_accent_count() -> int:
	return _accents.size()


func _build_marker() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.add_frustum(Vector3.ZERO, Vector3(0.0, 0.11, 0.0), 0.002, 0.09, 4, true)
	kit.add_frustum(Vector3(0.0, 0.11, 0.0), Vector3(0.0, 0.2, 0.0), 0.09, 0.002, 4, true)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = MARKER_COLOR
	_marker = MeshInstance3D.new()
	_marker.name = "CommanderMarker"
	_marker.mesh = kit.commit()
	_marker.material_override = mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position.y = MARKER_HEIGHT
	add_child(_marker)


func _build_accents() -> void:
	var animator: CharacterAnimator = get_character_animator()
	var skeleton: Skeleton3D = animator.get_skeleton() if animator != null else null
	if skeleton == null:
		return
	var beret: MeshKit = MeshKit.new()
	# Wide enough to swallow the uniform cap of the Security model.
	beret.add_frustum(Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.17, 0.0), 0.135, 0.165, 16, true)
	beret.add_frustum(Vector3(0.0, 0.17, 0.0), Vector3(0.02, 0.235, 0.0), 0.165, 0.1, 16, true)
	_attach_accent(skeleton, "Head", beret.commit())
	var armband: MeshKit = MeshKit.new()
	armband.add_frustum(Vector3(0.0, 0.08, 0.0), Vector3(0.0, 0.17, 0.0), 0.085, 0.08, 12, false)
	_attach_accent(skeleton, "LeftArm", armband.commit())


func _attach_accent(skeleton: Skeleton3D, bone: String, mesh: ArrayMesh) -> void:
	for i: int in range(skeleton.get_bone_count()):
		if CharacterAnimator.strip_mixamo_prefix(skeleton.get_bone_name(i)) != bone:
			continue
		var attachment: BoneAttachment3D = BoneAttachment3D.new()
		attachment.name = "Commander%s" % bone
		attachment.bone_name = skeleton.get_bone_name(i)
		skeleton.add_child(attachment)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = ACCENT_COLOR
		mat.roughness = 0.85
		mat.emission_enabled = true
		mat.emission = ACCENT_COLOR
		mat.emission_energy_multiplier = 0.25
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = mat
		attachment.add_child(part)
		_accents.append(attachment)
		return
