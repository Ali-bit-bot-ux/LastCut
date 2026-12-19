class_name ColdCalculationAbility
extends CharacterAbility

const CLUE_GROUP: StringName = &"clue"
const TARGET_SATURATION: float = 0.05

@export var transition_duration: float = 0.25

var _base_saturation: float = 1.0
var _saturation_tween: Tween = null
var _clue_material: StandardMaterial3D = null
var _guard_material: StandardMaterial3D = null
var _ally_material: StandardMaterial3D = null
var _saved_overlays: Array[Dictionary] = []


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


func setup(owner_node: Node3D, world_env: WorldEnvironment) -> void:
	super.setup(owner_node, world_env)
	if _world_environment != null and _world_environment.environment != null:
		_base_saturation = _world_environment.environment.adjustment_saturation


func _exit_tree() -> void:
	deactivate(true)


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

	if _world_environment != null and _world_environment.environment != null and (was_active or had_tween):
		if immediate:
			_world_environment.environment.adjustment_saturation = _base_saturation
		else:
			_tween_saturation(_base_saturation)

	if was_active:
		state_changed.emit(false, get_status_text())


func _activate() -> void:
	is_active = true
	_apply_overlays()
	_kill_saturation_tween()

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
		if target_node is GuardAI and (target_node as GuardAI).is_neutralized():
			continue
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
			_saved_overlays.append({
				"node": geo,
				"overlay": geo.material_overlay,
			})
			geo.material_overlay = mat


func _restore_overlays() -> void:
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
	if node is GeometryInstance3D and not (node is Label3D):
		out_list.append(node as GeometryInstance3D)
	for child: Node in node.get_children():
		_collect_geometry_instances(child, out_list)


func _kill_saturation_tween() -> void:
	if _saturation_tween != null and _saturation_tween.is_valid():
		_saturation_tween.kill()
	_saturation_tween = null


func _tween_saturation(target: float) -> void:
	if _world_environment == null or _world_environment.environment == null:
		return
	var env: Environment = _world_environment.environment
	_saturation_tween = create_tween()
	_saturation_tween.set_trans(Tween.TRANS_SINE)
	_saturation_tween.set_ease(Tween.EASE_IN_OUT)
	_saturation_tween.tween_property(env, "adjustment_saturation", target, transition_duration)

