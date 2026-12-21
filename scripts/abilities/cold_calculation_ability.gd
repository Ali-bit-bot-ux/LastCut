class_name ColdCalculationAbility
extends CharacterAbility

const CLUE_GROUP: StringName = &"clue"
const TARGET_SATURATION: float = 0.05
const HIGHLIGHT_LAYER_BIT: int = 19
const HIGHLIGHT_LAYER_MASK: int = 1 << HIGHLIGHT_LAYER_BIT

@export var transition_duration: float = 0.25

var _base_saturation: float = 1.0
var _saturation_tween: Tween = null
var _fade_tween: Tween = null
var _clue_material: StandardMaterial3D = null
var _guard_material: StandardMaterial3D = null
var _ally_material: StandardMaterial3D = null
var _saved_overlays: Array[Dictionary] = []
var _proxy_nodes: Array[MeshInstance3D] = []
var _connected_guards: Array[GuardAI] = []
var _overlay_layer: CanvasLayer = null
var _overlay_container: SubViewportContainer = null
var _overlay_viewport: SubViewport = null
var _overlay_camera: Camera3D = null


func _init() -> void:
	_clue_material = _create_overlay_material(Color(1.65, 1.15, 0.08, 0.82))
	_guard_material = _create_overlay_material(Color(1.80, 0.12, 0.10, 0.85))
	_ally_material = _create_overlay_material(Color(0.60, 1.35, 1.75, 0.82))


func _create_overlay_material(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 10
	mat.albedo_color = color
	return mat


func get_clue_highlight_material() -> StandardMaterial3D:
	return _clue_material


func get_guard_highlight_material() -> StandardMaterial3D:
	return _guard_material


func get_ally_highlight_material() -> StandardMaterial3D:
	return _ally_material


func get_overlay_layer() -> CanvasLayer:
	return _overlay_layer


func get_overlay_viewport() -> SubViewport:
	return _overlay_viewport


func get_overlay_camera() -> Camera3D:
	return _overlay_camera


func get_active_proxy_count() -> int:
	var count: int = 0
	for p: MeshInstance3D in _proxy_nodes:
		if is_instance_valid(p):
			count += 1
	return count


func setup(owner_node: Node3D, world_env: WorldEnvironment) -> void:
	super.setup(owner_node, world_env)
	if _world_environment != null and _world_environment.environment != null:
		_base_saturation = _world_environment.environment.adjustment_saturation


func _process(_delta: float) -> void:
	if is_active:
		_sync_overlay_camera()


func _exit_tree() -> void:
	deactivate(true)
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		_overlay_layer.queue_free()
	_overlay_layer = null
	_overlay_container = null
	_overlay_viewport = null
	_overlay_camera = null


func get_ability_name() -> String:
	return "Холодный расчёт"


func trigger() -> void:
	if is_active:
		deactivate(false)
	else:
		_activate()


func deactivate(immediate: bool = false) -> void:
	var was_active: bool = is_active
	var had_tween: bool = _saturation_tween != null and _saturation_tween.is_valid()
	is_active = false
	_restore_overlays()
	_kill_saturation_tween()
	_kill_fade_tween()
	_disable_color_overlay_pass()

	if _world_environment != null and _world_environment.environment != null and (was_active or had_tween):
		if immediate:
			_world_environment.environment.adjustment_saturation = _base_saturation
		else:
			_tween_saturation(_base_saturation)

	if was_active:
		state_changed.emit(false, get_status_text())


func _activate() -> void:
	is_active = true
	_ensure_color_overlay_pass()
	_exclude_highlight_layer_from_main_camera()
	_apply_overlays()
	_kill_saturation_tween()
	_kill_fade_tween()

	if _overlay_layer != null:
		_overlay_layer.visible = true
	if _overlay_viewport != null:
		_overlay_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sync_overlay_camera()
	if _overlay_container != null:
		_overlay_container.modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.tween_property(_overlay_container, "modulate:a", 1.0, maxf(transition_duration, 0.05))

	if _world_environment != null and _world_environment.environment != null:
		_world_environment.environment.adjustment_enabled = true
		_tween_saturation(TARGET_SATURATION)

	state_changed.emit(true, get_status_text())


func _apply_overlays() -> void:
	_restore_overlays()
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var visited_ids: Dictionary = {}
	_apply_category_overlay(tree.get_nodes_in_group(GuardAI.GUARD_GROUP), _guard_material, visited_ids)
	_apply_category_overlay(tree.get_nodes_in_group(PlayerCharacter.OPERATIVE_GROUP), _ally_material, visited_ids)
	_apply_category_overlay(tree.get_nodes_in_group(CLUE_GROUP), _clue_material, visited_ids)
	_apply_category_overlay(tree.get_nodes_in_group(Interactable.INTERACTABLE_GROUP), _clue_material, visited_ids)


func _apply_category_overlay(nodes: Array[Node], mat: StandardMaterial3D, visited_ids: Dictionary) -> void:
	for target_node: Node in nodes:
		if not is_instance_valid(target_node) or target_node == _owner_node:
			continue
		var owner_guard: GuardAI = null
		if target_node is GuardAI:
			owner_guard = target_node as GuardAI
			if owner_guard.is_neutralized():
				continue
			if not owner_guard.neutralized.is_connected(_on_guard_neutralized):
				owner_guard.neutralized.connect(_on_guard_neutralized)
				_connected_guards.append(owner_guard)
		var scope_node: Node = target_node
		var visual_root: Node = target_node.get_node_or_null("VisualRoot")
		if visual_root != null:
			scope_node = visual_root
		var geometries: Array[GeometryInstance3D] = []
		_collect_geometry_instances(scope_node, geometries)
		for geo: GeometryInstance3D in geometries:
			var inst_id: int = geo.get_instance_id()
			if visited_ids.has(inst_id):
				continue
			visited_ids[inst_id] = true
			var proxy_ref: MeshInstance3D = null
			var prev_overlay: Material = geo.material_overlay
			geo.material_overlay = mat
			if geo is MeshInstance3D:
				var mi: MeshInstance3D = geo as MeshInstance3D
				if mi.mesh != null:
					var proxy: MeshInstance3D = MeshInstance3D.new()
					proxy.name = "ColdCalcColorProxy"
					proxy.mesh = mi.mesh
					proxy.material_override = mat
					proxy.layers = HIGHLIGHT_LAYER_MASK
					proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if mi.skin != null and mi.skeleton != NodePath("") and mi.get_parent() != null:
						var skel_node: Node = mi.get_node_or_null(mi.skeleton)
						if skel_node is Skeleton3D:
							proxy.transform = mi.transform
							mi.get_parent().add_child(proxy, true)
							proxy.skin = mi.skin
							proxy.skeleton = proxy.get_path_to(skel_node)
						else:
							mi.add_child(proxy)
					else:
						mi.add_child(proxy)
					_proxy_nodes.append(proxy)
					proxy_ref = proxy
			_saved_overlays.append({
				"node": geo,
				"overlay": prev_overlay,
				"proxy": proxy_ref,
				"guard": owner_guard,
			})


func _on_guard_neutralized(guard: GuardAI, _silent: bool) -> void:
	if guard == null:
		return
	for i: int in range(_saved_overlays.size() - 1, -1, -1):
		var entry: Dictionary = _saved_overlays[i]
		if entry.get("guard") != guard:
			continue
		var proxy_var: Variant = entry.get("proxy")
		if proxy_var != null and is_instance_valid(proxy_var) and proxy_var is MeshInstance3D:
			var proxy: MeshInstance3D = proxy_var as MeshInstance3D
			_proxy_nodes.erase(proxy)
			proxy.queue_free()
		var node_var: Variant = entry.get("node")
		if node_var != null and is_instance_valid(node_var) and node_var is GeometryInstance3D:
			var geo: GeometryInstance3D = node_var as GeometryInstance3D
			var prev_var: Variant = entry.get("overlay")
			geo.material_overlay = prev_var as Material if prev_var is Material else null
		_saved_overlays.remove_at(i)
	if is_instance_valid(guard) and guard.neutralized.is_connected(_on_guard_neutralized):
		guard.neutralized.disconnect(_on_guard_neutralized)
	_connected_guards.erase(guard)


func _restore_overlays() -> void:
	for guard: GuardAI in _connected_guards:
		if is_instance_valid(guard) and guard.neutralized.is_connected(_on_guard_neutralized):
			guard.neutralized.disconnect(_on_guard_neutralized)
	_connected_guards.clear()
	for proxy: MeshInstance3D in _proxy_nodes:
		if is_instance_valid(proxy):
			proxy.queue_free()
	_proxy_nodes.clear()
	for entry: Dictionary in _saved_overlays:
		var node_variant: Variant = entry.get("node")
		if node_variant != null and is_instance_valid(node_variant) and node_variant is GeometryInstance3D:
			var geo: GeometryInstance3D = node_variant as GeometryInstance3D
			var prev_variant: Variant = entry.get("overlay")
			if prev_variant is Material:
				geo.material_overlay = prev_variant as Material
			else:
				geo.material_overlay = null
	_saved_overlays.clear()


func _collect_geometry_instances(node: Node, out_list: Array[GeometryInstance3D]) -> void:
	if node is GeometryInstance3D and not (node is Label3D) and not node.name.begins_with("ColdCalcColorProxy"):
		out_list.append(node as GeometryInstance3D)
	for child: Node in node.get_children():
		_collect_geometry_instances(child, out_list)


func _kill_saturation_tween() -> void:
	if _saturation_tween != null and _saturation_tween.is_valid():
		_saturation_tween.kill()
	_saturation_tween = null


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _ensure_color_overlay_pass() -> void:
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		return
	var host: Node = _owner_node if _owner_node != null and is_instance_valid(_owner_node) else self
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "ColdCalculationColorLayer"
	_overlay_layer.layer = 0
	_overlay_layer.visible = false
	host.add_child(_overlay_layer)

	_overlay_container = SubViewportContainer.new()
	_overlay_container.name = "ColorOverlayContainer"
	_overlay_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_container.stretch = true
	_overlay_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_overlay_container)

	_overlay_viewport = SubViewport.new()
	_overlay_viewport.name = "ColorOverlayViewport"
	_overlay_viewport.transparent_bg = true
	_overlay_viewport.own_world_3d = false
	_overlay_viewport.handle_input_locally = false
	_overlay_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_overlay_viewport.scaling_3d_scale = 0.75
	_overlay_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_overlay_container.add_child(_overlay_viewport)

	_overlay_camera = Camera3D.new()
	_overlay_camera.name = "ColorOverlayCamera"
	_overlay_camera.cull_mask = HIGHLIGHT_LAYER_MASK
	_overlay_camera.current = true
	var neutral_env: Environment = Environment.new()
	neutral_env.background_mode = Environment.BG_CLEAR_COLOR
	neutral_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	neutral_env.adjustment_enabled = false
	_overlay_camera.environment = neutral_env
	_overlay_viewport.add_child(_overlay_camera)


func _disable_color_overlay_pass() -> void:
	if _overlay_viewport != null and is_instance_valid(_overlay_viewport):
		_overlay_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		_overlay_layer.visible = false


func _exclude_highlight_layer_from_main_camera() -> void:
	var main_vp: Viewport = get_viewport()
	if main_vp == null:
		return
	var main_cam: Camera3D = main_vp.get_camera_3d()
	if main_cam != null and is_instance_valid(main_cam):
		main_cam.cull_mask = main_cam.cull_mask & ~HIGHLIGHT_LAYER_MASK


func _sync_overlay_camera() -> void:
	if _overlay_camera == null or not is_instance_valid(_overlay_camera):
		return
	var main_vp: Viewport = get_viewport()
	if main_vp == null:
		return
	var main_cam: Camera3D = main_vp.get_camera_3d()
	if main_cam == null or not is_instance_valid(main_cam) or main_cam == _overlay_camera:
		return
	_overlay_camera.global_transform = main_cam.global_transform
	_overlay_camera.fov = main_cam.fov
	_overlay_camera.near = main_cam.near
	_overlay_camera.far = main_cam.far


func _tween_saturation(target: float) -> void:
	if _world_environment == null or _world_environment.environment == null:
		return
	var env: Environment = _world_environment.environment
	_saturation_tween = create_tween()
	_saturation_tween.set_trans(Tween.TRANS_SINE)
	_saturation_tween.set_ease(Tween.EASE_IN_OUT)
	_saturation_tween.tween_property(env, "adjustment_saturation", target, transition_duration)

