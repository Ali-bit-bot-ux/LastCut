class_name CharacterAnimator
extends Node

const ANIM_IDLE: StringName = &"idle"
const ANIM_WALK: StringName = &"walk"
const ANIM_CROUCH_WALK: StringName = &"crouch_walk"
const ANIM_TALK: StringName = &"talk"
const ANIM_PISTOL: StringName = &"pistol"
const ANIM_DIE: StringName = &"die"

const ANIMATION_PATHS: Dictionary = {
	&"idle": "res://assets/models/animations/Idle.fbx",
	&"walk": "res://assets/models/animations/Walking.fbx",
	&"crouch_walk": "res://assets/models/animations/Crouch Walking.fbx",
	&"talk": "res://assets/models/animations/Talking.fbx",
	&"pistol": "res://assets/models/animations/Pistol Aim.fbx",
	&"die": "res://assets/models/animations/Dying.fbx",
}

const LOOPING_ANIMS: Array[StringName] = [
	&"idle",
	&"walk",
	&"crouch_walk",
	&"talk",
	&"pistol",
]

@export var blend_time: float = 0.18

static var _raw_animations: Dictionary = {}
static var _retargeted_libraries: Dictionary = {}

var _anim_player: AnimationPlayer = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _current_state: StringName = &""


static func clear_cache() -> void:
	_raw_animations.clear()
	_retargeted_libraries.clear()


static func strip_mixamo_prefix(bone_name: String) -> String:
	if not bone_name.begins_with("mixamorig"):
		return bone_name
	var sep_idx: int = bone_name.find("_")
	var colon_idx: int = bone_name.find(":")
	var split_at: int = -1
	if sep_idx != -1 and colon_idx != -1:
		split_at = mini(sep_idx, colon_idx)
	elif sep_idx != -1:
		split_at = sep_idx
	elif colon_idx != -1:
		split_at = colon_idx
	if split_at != -1 and split_at + 1 < bone_name.length():
		return bone_name.substr(split_at + 1)
	return bone_name


func bind_to_model(model_root: Node3D) -> bool:
	if _model_root != null and is_instance_valid(_model_root) and _model_root.tree_exiting.is_connected(unbind):
		_model_root.tree_exiting.disconnect(unbind)

	_model_root = model_root
	_skeleton = _find_skeleton(model_root) if model_root != null else null
	_current_state = &""

	if _model_root == null or not is_instance_valid(_model_root) or _skeleton == null:
		unbind()
		return false

	_ensure_raw_animations_loaded()
	if _anim_player == null or not is_instance_valid(_anim_player):
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "CharacterAnimationPlayer"
		add_child(_anim_player)

	# Remove any existing libraries cleanly before rebinding
	for lib_name: StringName in _anim_player.get_animation_library_list():
		_anim_player.remove_animation_library(lib_name)

	if not _model_root.tree_exiting.is_connected(unbind):
		_model_root.tree_exiting.connect(unbind, CONNECT_ONE_SHOT)

	if _anim_player.is_inside_tree() and _model_root.is_inside_tree():
		_anim_player.root_node = _anim_player.get_path_to(_model_root)
	var skel_rel_path: String = str(_model_root.get_path_to(_skeleton))
	var cache_key: String = "%s|%s" % [skel_rel_path, _compute_skeleton_signature(_skeleton)]

	var lib: AnimationLibrary = _retargeted_libraries.get(cache_key) as AnimationLibrary
	if lib == null:
		lib = _build_retargeted_library(skel_rel_path, _skeleton)
		_retargeted_libraries[cache_key] = lib

	_anim_player.add_animation_library(&"", lib)
	_anim_player.active = true
	play_state(ANIM_IDLE, 0.0)
	return true


func unbind() -> void:
	if _model_root != null and is_instance_valid(_model_root) and _model_root.tree_exiting.is_connected(unbind):
		_model_root.tree_exiting.disconnect(unbind)
	_model_root = null
	_skeleton = null
	_current_state = &""
	if _anim_player != null and is_instance_valid(_anim_player):
		_anim_player.stop()
		_anim_player.active = false


func set_paused(paused: bool) -> void:
	if _anim_player != null and is_instance_valid(_anim_player):
		_anim_player.active = not paused


func play_state(anim_name: StringName, custom_blend: float = -1.0) -> void:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return
	if _model_root == null or not is_instance_valid(_model_root) or _skeleton == null or not is_instance_valid(_skeleton):
		unbind()
		return
	if not _anim_player.has_animation(anim_name):
		return
	if anim_name == _current_state and (_anim_player.is_playing() or anim_name == ANIM_DIE):
		return
	var blend: float = blend_time if custom_blend < 0.0 else maxf(custom_blend, 0.0)
	_current_state = anim_name
	_anim_player.play(anim_name, blend)


func is_bound_valid() -> bool:
	return _model_root != null and is_instance_valid(_model_root) and _skeleton != null and is_instance_valid(_skeleton)


func get_current_state() -> StringName:
	return _current_state


func has_animation(anim_name: StringName) -> bool:
	return _anim_player != null and is_instance_valid(_anim_player) and _anim_player.has_animation(anim_name)


func get_animation(anim_name: StringName) -> Animation:
	if not has_animation(anim_name):
		return null
	return _anim_player.get_animation(anim_name)


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func get_skeleton() -> Skeleton3D:
	return _skeleton


static func _ensure_raw_animations_loaded() -> void:
	for anim_key_var: Variant in ANIMATION_PATHS.keys():
		var anim_key: StringName = anim_key_var as StringName
		if _raw_animations.has(anim_key):
			continue
		var path: String = str(ANIMATION_PATHS[anim_key])
		var scene_res: PackedScene = load(path) as PackedScene
		if scene_res == null:
			push_warning("CharacterAnimator: failed to load '%s'." % path)
			continue
		var temp_root: Node = scene_res.instantiate()
		var extracted: Animation = _extract_first_animation(temp_root)
		temp_root.free()
		if extracted != null:
			_raw_animations[anim_key] = extracted


static func _extract_first_animation(root_node: Node) -> Animation:
	if root_node == null:
		return null
	if root_node is AnimationPlayer:
		var ap: AnimationPlayer = root_node as AnimationPlayer
		var list: PackedStringArray = ap.get_animation_list()
		for anim_name: String in list:
			if anim_name == "RESET":
				continue
			var anim: Animation = ap.get_animation(anim_name)
			if anim != null:
				return anim.duplicate(true) as Animation
	for child: Node in root_node.get_children():
		var found: Animation = _extract_first_animation(child)
		if found != null:
			return found
	return null


static func _build_retargeted_library(skel_rel_path: String, skeleton: Skeleton3D) -> AnimationLibrary:
	var canonical_map: Dictionary = {}
	for i: int in range(skeleton.get_bone_count()):
		var full_name: String = skeleton.get_bone_name(i)
		canonical_map[strip_mixamo_prefix(full_name)] = full_name

	var lib: AnimationLibrary = AnimationLibrary.new()
	for anim_key_var: Variant in _raw_animations.keys():
		var anim_key: StringName = anim_key_var as StringName
		var raw_anim: Animation = _raw_animations[anim_key] as Animation
		if raw_anim == null:
			continue
		var is_looping: bool = LOOPING_ANIMS.has(anim_key)
		var cloned: Animation = raw_anim.duplicate(true) as Animation
		cloned.loop_mode = Animation.LOOP_LINEAR if is_looping else Animation.LOOP_NONE

		for t: int in range(cloned.get_track_count() - 1, -1, -1):
			var raw_path: NodePath = cloned.track_get_path(t)
			var sub_count: int = raw_path.get_subname_count()
			if sub_count <= 0:
				cloned.remove_track(t)
				continue
			var source_bone: String = str(raw_path.get_subname(0))
			var canonical: String = strip_mixamo_prefix(source_bone)
			if not canonical_map.has(canonical):
				cloned.remove_track(t)
				continue
			var target_bone: String = str(canonical_map[canonical])
			cloned.track_set_path(t, NodePath("%s:%s" % [skel_rel_path, target_bone]))

			# Lock horizontal XZ root motion on looping animations (e.g. Crouch Walking has 1.29m drift).
			if is_looping and canonical == "Hips" and cloned.track_get_type(t) == Animation.TYPE_POSITION_3D:
				var kcount: int = cloned.track_get_key_count(t)
				if kcount > 0:
					var base_pos: Vector3 = cloned.track_get_key_value(t, 0) as Vector3
					for k: int in range(kcount):
						var cur_pos: Vector3 = cloned.track_get_key_value(t, k) as Vector3
						cloned.track_set_key_value(t, k, Vector3(base_pos.x, cur_pos.y, base_pos.z))

		lib.add_animation(anim_key, cloned)
	return lib


static func _compute_skeleton_signature(skeleton: Skeleton3D) -> String:
	var count: int = skeleton.get_bone_count()
	var names: PackedStringArray = PackedStringArray()
	names.resize(count)
	for i: int in range(count):
		names[i] = skeleton.get_bone_name(i)
	return "%d:%s" % [count, "\n".join(names).md5_text()]


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

