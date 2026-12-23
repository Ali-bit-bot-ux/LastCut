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

const HAND_ATTACHMENT_NAME: String = "RightHandAttachment"
const HAND_WEAPON_NAME: String = "HandPistol"
const HAND_PISTOL_LOCAL_POS: Vector3 = Vector3(0.055, 0.095, 0.028)
const HAND_PISTOL_LOCAL_BASIS: Basis = Basis(
	Vector3(0.0, 0.0, -1.0),
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.0, -1.0, 0.0)
)

@export var blend_time: float = 0.18

static var _raw_animations: Dictionary = {}
static var _retargeted_libraries: Dictionary = {}

var _anim_player: AnimationPlayer = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _current_state: StringName = &""
var _hand_attachment: BoneAttachment3D = null
var _hand_weapon: Node3D = null
var _has_hand_suppressor: bool = false
var _is_paused: bool = false
var _sleeps_offscreen: bool = false
var _is_on_screen: bool = true
var _screen_notifier: VisibleOnScreenNotifier3D = null


static func clear_cache() -> void:
	_raw_animations.clear()
	_retargeted_libraries.clear()


## Prepares the animations of a character before it is needed: about 0.1 s each on a PC.
static func warm_up(model_scene: PackedScene) -> bool:
	if model_scene == null:
		return false
	var model: Node = model_scene.instantiate()
	var skeleton: Skeleton3D = _find_skeleton(model)
	if skeleton != null:
		_ensure_raw_animations_loaded()
		_get_library(model, skeleton)
	model.free()
	return skeleton != null


static func get_prepared_count() -> int:
	return _retargeted_libraries.size()


static func _get_library(model_root: Node, skeleton: Skeleton3D) -> AnimationLibrary:
	var skel_rel_path: String = str(model_root.get_path_to(skeleton))
	var cache_key: String = "%s|%s" % [skel_rel_path, _compute_skeleton_signature(skeleton)]
	var lib: AnimationLibrary = _retargeted_libraries.get(cache_key) as AnimationLibrary
	if lib == null:
		lib = _build_retargeted_library(skel_rel_path, skeleton)
		_retargeted_libraries[cache_key] = lib
	return lib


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


func bind_to_model(model_root: Node3D, has_suppressor: bool = false) -> bool:
	if _model_root != null and is_instance_valid(_model_root) and _model_root.tree_exiting.is_connected(unbind):
		_model_root.tree_exiting.disconnect(unbind)

	_model_root = model_root
	_skeleton = _find_skeleton(model_root) if model_root != null else null
	_current_state = &""

	if _model_root == null or not is_instance_valid(_model_root) or _skeleton == null:
		unbind()
		return false

	_setup_hand_weapon(_skeleton, has_suppressor)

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
	_anim_player.add_animation_library(&"", _get_library(_model_root, _skeleton))
	_is_paused = false
	_is_on_screen = true
	_watch_visibility()
	_update_active()
	play_state(ANIM_IDLE, 0.0)
	if _anim_player.is_inside_tree():
		# The first pose is set at once, even if the character falls asleep before the next frame.
		_anim_player.advance(0.0)
	return true


func unbind() -> void:
	if _model_root != null and is_instance_valid(_model_root) and _model_root.tree_exiting.is_connected(unbind):
		_model_root.tree_exiting.disconnect(unbind)
	_model_root = null
	_skeleton = null
	_current_state = &""
	_hand_attachment = null
	_hand_weapon = null
	_has_hand_suppressor = false
	if _anim_player != null and is_instance_valid(_anim_player):
		_anim_player.stop()
		_anim_player.active = false


func set_weapon_visible(visible_state: bool) -> void:
	if _hand_weapon != null and is_instance_valid(_hand_weapon):
		_hand_weapon.visible = visible_state


func is_weapon_visible() -> bool:
	return _hand_weapon != null and is_instance_valid(_hand_weapon) and _hand_weapon.visible


func get_hand_attachment() -> BoneAttachment3D:
	return _hand_attachment


func get_hand_weapon() -> Node3D:
	return _hand_weapon


func has_hand_suppressor() -> bool:
	return _has_hand_suppressor


func _setup_hand_weapon(skeleton: Skeleton3D, has_suppressor: bool) -> void:
	_hand_attachment = null
	_hand_weapon = null
	_has_hand_suppressor = has_suppressor
	if skeleton == null or not is_instance_valid(skeleton):
		return

	var stale: Node = skeleton.get_node_or_null(HAND_ATTACHMENT_NAME)
	if stale != null:
		skeleton.remove_child(stale)
		stale.free()

	var bone_name: String = _find_right_hand_bone_name(skeleton)
	if bone_name.is_empty():
		return

	var attach: BoneAttachment3D = BoneAttachment3D.new()
	attach.name = HAND_ATTACHMENT_NAME
	attach.bone_name = bone_name
	skeleton.add_child(attach)

	var pistol: Node3D = CharacterModelSetup.build_hand_pistol(has_suppressor)
	pistol.name = HAND_WEAPON_NAME
	pistol.position = HAND_PISTOL_LOCAL_POS
	pistol.basis = HAND_PISTOL_LOCAL_BASIS
	pistol.visible = false
	attach.add_child(pistol)

	_hand_attachment = attach
	_hand_weapon = pistol


static func _find_right_hand_bone_name(skeleton: Skeleton3D) -> String:
	var fallback: String = ""
	for i: int in range(skeleton.get_bone_count()):
		var bn: String = skeleton.get_bone_name(i)
		if strip_mixamo_prefix(bn) == "RightHand":
			return bn
		if fallback.is_empty() and bn.contains("RightHand"):
			if (
				not bn.contains("Thumb")
				and not bn.contains("Index")
				and not bn.contains("Middle")
				and not bn.contains("Ring")
				and not bn.contains("Pinky")
			):
				fallback = bn
	return fallback


func set_paused(paused: bool) -> void:
	_is_paused = paused
	_update_active()


## Moving 60 bones of a guard behind a wall costs as much as of a visible one.
## Only for presets without character shadows: a frozen shadow would give the trick away.
func set_sleeps_offscreen(enabled: bool) -> void:
	_sleeps_offscreen = enabled
	_update_active()


func set_on_screen(on_screen: bool) -> void:
	_is_on_screen = on_screen
	_update_active()


func is_animating() -> bool:
	return _anim_player != null and is_instance_valid(_anim_player) and _anim_player.active


## A falling body always finishes falling, or it would be found standing.
func _update_active() -> void:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return
	var is_asleep: bool = _sleeps_offscreen and not _is_on_screen and _current_state != ANIM_DIE
	_anim_player.active = is_bound_valid() and not _is_paused and not is_asleep


func _watch_visibility() -> void:
	if _screen_notifier != null and is_instance_valid(_screen_notifier):
		_screen_notifier.queue_free()
	_screen_notifier = VisibleOnScreenNotifier3D.new()
	_screen_notifier.aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 2.4, 1.8))
	_screen_notifier.screen_entered.connect(set_on_screen.bind(true))
	_screen_notifier.screen_exited.connect(set_on_screen.bind(false))
	_model_root.add_child(_screen_notifier)
	_sleep_if_never_seen(_screen_notifier)


## The notifier reports only changes: whoever starts out of sight has to be asked.
func _sleep_if_never_seen(notifier: VisibleOnScreenNotifier3D) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	for _i: int in range(3):
		await get_tree().process_frame
	if is_instance_valid(notifier) and notifier == _screen_notifier and notifier.is_inside_tree():
		set_on_screen(notifier.is_on_screen())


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
	_update_active()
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

