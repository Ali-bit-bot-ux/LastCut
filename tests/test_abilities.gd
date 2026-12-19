extends TestCase

const CLUE_SCENE_PATH: String = "res://scenes/clue_object.tscn"

var _fixture_root: Node3D
var _world_env: WorldEnvironment
var _owner_node: Node3D
var _feedback_messages: Array[String] = []


func before_each() -> void:
	_feedback_messages.clear()
	_fixture_root = Node3D.new()
	add_child(_fixture_root)

	_owner_node = Node3D.new()
	_fixture_root.add_child(_owner_node)

	_world_env = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	_world_env.environment = env
	_fixture_root.add_child(_world_env)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null
	_world_env = null
	_owner_node = null


func _spawn_clue(pos: Vector3) -> Node3D:
	var scene: PackedScene = load(CLUE_SCENE_PATH) as PackedScene
	assert_not_null(scene, "clue_object.tscn must exist.")
	var clue: Node3D = scene.instantiate() as Node3D
	clue.position = pos
	_fixture_root.add_child(clue)
	return clue


func _find_first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_first_mesh(child)
		if found != null:
			return found
	return null


func _on_feedback(message: String) -> void:
	_feedback_messages.append(message)


func test_factory_creates_expected_abilities() -> void:
	var cold: CharacterAbility = AbilityFactory.create_ability(AbilityTypes.Type.COLD_CALCULATION)
	var stub: CharacterAbility = AbilityFactory.create_ability(AbilityTypes.Type.TACTICAL_PULSE_STUB)
	var none_ability: CharacterAbility = AbilityFactory.create_ability(AbilityTypes.Type.NONE)

	assert_true(cold is ColdCalculationAbility, "COLD_CALCULATION must create ColdCalculationAbility.")
	assert_true(stub is StubPulseAbility, "TACTICAL_PULSE_STUB must create StubPulseAbility.")
	assert_eq(none_ability, null, "NONE must return null.")

	if cold != null:
		cold.free()
	if stub != null:
		stub.free()


func test_cold_calculation_toggle_saturation_and_see_through_overlay() -> void:
	var clue_a: Node3D = _spawn_clue(Vector3(2.0, 0.5, 0.0))
	var clue_b: Node3D = _spawn_clue(Vector3(-2.0, 0.5, 0.0))
	assert_true(clue_a.is_in_group(&"clue"), "Clue A must be in group 'clue'.")
	assert_true(clue_b.is_in_group(&"clue"), "Clue B must be in group 'clue'.")

	var mesh_a: MeshInstance3D = _find_first_mesh(clue_a)
	var mesh_b: MeshInstance3D = _find_first_mesh(clue_b)
	assert_not_null(mesh_a, "Clue A must contain a MeshInstance3D.")
	assert_not_null(mesh_b, "Clue B must contain a MeshInstance3D.")

	var ability: ColdCalculationAbility = AbilityFactory.create_ability(AbilityTypes.Type.COLD_CALCULATION) as ColdCalculationAbility
	ability.transition_duration = 0.12
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)

	# Toggle ON
	ability.trigger()
	assert_true(ability.is_active, "Ability must become active immediately on toggle ON.")
	var overlay: StandardMaterial3D = mesh_a.material_overlay as StandardMaterial3D
	assert_not_null(overlay, "Clue A must receive material_overlay.")
	if overlay != null:
		assert_true(overlay.no_depth_test, "Highlight overlay must render through walls (no_depth_test).")
	assert_not_null(mesh_b.material_overlay, "Clue B must receive material_overlay.")

	await wait_seconds(0.22)
	assert_approx(_world_env.environment.adjustment_saturation, 0.05, 0.02, "Saturation must tween to 0.05.")

	# Toggle OFF
	ability.trigger()
	assert_false(ability.is_active, "Ability must become inactive immediately on toggle OFF.")
	assert_eq(mesh_a.material_overlay, null, "Clue A overlay must be cleared.")
	assert_eq(mesh_b.material_overlay, null, "Clue B overlay must be cleared.")

	await wait_seconds(0.22)
	assert_approx(_world_env.environment.adjustment_saturation, 1.0, 0.02, "Saturation must restore to 1.0.")


func test_deactivate_mid_tween_cancels_cleanly() -> void:
	var clue: Node3D = _spawn_clue(Vector3(1.0, 0.5, 1.0))
	var mesh: MeshInstance3D = _find_first_mesh(clue)

	var ability: ColdCalculationAbility = ColdCalculationAbility.new()
	ability.transition_duration = 0.25
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)

	ability.trigger()
	await wait_seconds(0.06)
	ability.deactivate(false)

	assert_false(ability.is_active, "Ability must deactivate mid-tween.")
	assert_eq(mesh.material_overlay, null, "Overlay must clear immediately on deactivate.")

	await wait_seconds(0.36)
	assert_approx(_world_env.environment.adjustment_saturation, 1.0, 0.02, "Saturation must finish restored at 1.0.")


func test_freed_clue_while_active_does_not_crash() -> void:
	var clue_keep: Node3D = _spawn_clue(Vector3(0.0, 0.5, 0.0))
	var clue_remove: Node3D = _spawn_clue(Vector3(3.0, 0.5, 0.0))
	var mesh_keep: MeshInstance3D = _find_first_mesh(clue_keep)

	var ability: ColdCalculationAbility = ColdCalculationAbility.new()
	ability.transition_duration = 0.1
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)

	ability.trigger()
	assert_not_null(mesh_keep.material_overlay)

	clue_remove.free()
	await wait_process_frames(1)

	ability.deactivate(true)
	assert_false(ability.is_active)
	assert_eq(mesh_keep.material_overlay, null, "Remaining clue overlay must clear cleanly.")
	assert_approx(_world_env.environment.adjustment_saturation, 1.0, 0.01)


func test_stub_pulse_ability_emits_feedback() -> void:
	var ability: StubPulseAbility = AbilityFactory.create_ability(AbilityTypes.Type.TACTICAL_PULSE_STUB) as StubPulseAbility
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)
	ability.feedback_triggered.connect(_on_feedback)

	ability.trigger()
	assert_gt(float(_feedback_messages.size()), 0.0, "StubPulseAbility must emit feedback_triggered.")
	if not _feedback_messages.is_empty():
		assert_false(_feedback_messages[0].is_empty(), "Feedback message must be non-empty.")


func test_cold_calculation_with_no_clues_does_not_error() -> void:
	var ability: ColdCalculationAbility = ColdCalculationAbility.new()
	ability.transition_duration = 0.08
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)

	ability.trigger()
	assert_true(ability.is_active)
	await wait_seconds(0.14)
	assert_approx(_world_env.environment.adjustment_saturation, 0.05, 0.02)

	ability.deactivate(true)
	assert_false(ability.is_active)
	assert_approx(_world_env.environment.adjustment_saturation, 1.0, 0.01)


func test_inactive_deactivate_does_not_clobber_saturation() -> void:
	var ability: ColdCalculationAbility = ColdCalculationAbility.new()
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)

	_world_env.environment.adjustment_saturation = 0.35
	ability.deactivate(true)
	assert_approx(_world_env.environment.adjustment_saturation, 0.35, 0.001, "Inactive immediate deactivate must not overwrite saturation.")

