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
	var bluff: CharacterAbility = AbilityFactory.create_ability(AbilityTypes.Type.BLUFF)
	var none_ability: CharacterAbility = AbilityFactory.create_ability(AbilityTypes.Type.NONE)

	assert_true(cold is ColdCalculationAbility, "COLD_CALCULATION must create ColdCalculationAbility.")
	assert_true(bluff is BluffAbility, "BLUFF must create BluffAbility.")
	assert_eq(none_ability, null, "NONE must return null.")

	if cold != null:
		cold.free()
	if bluff != null:
		bluff.free()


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
	# One long frame on a busy machine can use up the timer before the tween has moved.
	var deadline_ms: int = Time.get_ticks_msec() + 1000
	while _world_env.environment.adjustment_saturation > 0.07 and Time.get_ticks_msec() < deadline_ms:
		await wait_process_frames(1)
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


func test_bluff_ability_without_guard_emits_feedback() -> void:
	var ability: BluffAbility = AbilityFactory.create_ability(AbilityTypes.Type.BLUFF) as BluffAbility
	_owner_node.add_child(ability)
	ability.setup(_owner_node, _world_env)
	ability.feedback_triggered.connect(_on_feedback)

	ability.trigger()
	assert_gt(float(_feedback_messages.size()), 0.0, "BluffAbility must emit feedback_triggered.")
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
	# One long frame on a busy machine can use up the timer before the tween has moved.
	var deadline_ms: int = Time.get_ticks_msec() + 1000
	while _world_env.environment.adjustment_saturation > 0.07 and Time.get_ticks_msec() < deadline_ms:
		await wait_process_frames(1)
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


func test_cold_calculation_highlights_clues_interactables_guards_and_ally_by_color() -> void:
	var player_scene: PackedScene = load("res://scenes/player_character.tscn") as PackedScene
	var guard_scene: PackedScene = load("res://scenes/guard.tscn") as PackedScene
	var door_scene: PackedScene = load("res://scenes/jammed_door.tscn") as PackedScene
	var panel_scene: PackedScene = load("res://scenes/electric_panel.tscn") as PackedScene
	assert_not_null(door_scene, "jammed_door.tscn must exist.")
	assert_not_null(panel_scene, "electric_panel.tscn must exist.")
	var p1: CharacterProfile = load("res://resources/character_1_profile.tres") as CharacterProfile
	var p2: CharacterProfile = load("res://resources/character_2_profile.tres") as CharacterProfile

	var victor: PlayerCharacter = player_scene.instantiate() as PlayerCharacter
	victor.position = Vector3(0.0, 0.0, 4.0)
	_fixture_root.add_child(victor)
	victor.apply_profile(p1, _world_env)
	victor.set_active(false)

	var dan: PlayerCharacter = player_scene.instantiate() as PlayerCharacter
	dan.position = Vector3(4.0, 0.0, 4.0)
	_fixture_root.add_child(dan)
	dan.apply_profile(p2, _world_env)
	dan.set_active(false)

	var guard: GuardAI = guard_scene.instantiate() as GuardAI
	guard.position = Vector3(0.0, 0.0, -3.0)
	_fixture_root.add_child(guard)

	var clue: Node3D = _spawn_clue(Vector3(-3.0, 0.5, 0.0))
	var door: Interactable = door_scene.instantiate() as Interactable
	door.position = Vector3(3.0, 0.0, -3.0)
	_fixture_root.add_child(door)

	var panel: Interactable = panel_scene.instantiate() as Interactable
	panel.position = Vector3(-3.0, 1.3, -3.0)
	_fixture_root.add_child(panel)

	var clue_mesh: MeshInstance3D = _find_first_mesh(clue)
	var door_mesh: MeshInstance3D = _find_first_mesh(door)
	var panel_mesh: MeshInstance3D = _find_first_mesh(panel)
	var guard_mesh: MeshInstance3D = _find_first_mesh(guard.get_visual_root())
	var guard_label: Label3D = guard.get_node_or_null("StateIndicator/StateLabel3D") as Label3D
	var dan_mesh: MeshInstance3D = _find_first_mesh(dan.get_visual_root())
	var victor_mesh: MeshInstance3D = _find_first_mesh(victor.get_visual_root())

	assert_not_null(clue_mesh)
	assert_not_null(door_mesh)
	assert_not_null(panel_mesh)
	assert_not_null(guard_mesh)
	assert_not_null(guard_label)
	assert_not_null(dan_mesh)
	assert_not_null(victor_mesh)
	assert_true(panel.is_in_group(&"clue") and panel.is_in_group(&"interactable"), "ElectricPanel must be dual-group.")

	var ability: ColdCalculationAbility = victor.get_ability() as ColdCalculationAbility
	assert_not_null(ability)
	ability.transition_duration = 0.08
	ability.trigger()

	# Clues & interactables -> amber / yellow
	for m: MeshInstance3D in [clue_mesh, door_mesh, panel_mesh]:
		var mat: StandardMaterial3D = m.material_overlay as StandardMaterial3D
		assert_not_null(mat, "Clue/interactable must receive overlay.")
		if mat != null:
			assert_true(mat.no_depth_test)
			var c: Color = mat.albedo_color
			assert_true(c.r > 0.8 and c.g > 0.5 and c.r > c.b * 3.0 and c.g > c.b * 2.0, "Clue/interactable overlay must be amber/yellow, got: %s" % str(c))

	# Guard -> red, and Label3D stays clean
	var g_mat: StandardMaterial3D = guard_mesh.material_overlay as StandardMaterial3D
	assert_not_null(g_mat, "Guard VisualRoot must receive overlay.")
	if g_mat != null:
		assert_true(g_mat.no_depth_test)
		var gc: Color = g_mat.albedo_color
		assert_true(gc.r > 0.8 and gc.r > gc.g * 3.0 and gc.r > gc.b * 3.0, "Guard overlay must be red, got: %s" % str(gc))
	assert_eq(guard_label.material_overlay, null, "Guard StateLabel3D must not receive material_overlay.")

	# Inactive teammate Dan -> cold cyan/white; active owner Victor -> NOT highlighted
	var a_mat: StandardMaterial3D = dan_mesh.material_overlay as StandardMaterial3D
	assert_not_null(a_mat, "Teammate VisualRoot must receive overlay.")
	if a_mat != null:
		assert_true(a_mat.no_depth_test)
		var ac: Color = a_mat.albedo_color
		assert_true(ac.b > ac.r and ac.g > ac.r and ac.b > 0.8, "Ally overlay must be cold cyan/white, got: %s" % str(ac))
	assert_eq(victor_mesh.material_overlay, null, "Active owner Victor must not be highlighted.")

	# Distinct material instances per category
	assert_ne(clue_mesh.material_overlay, guard_mesh.material_overlay)
	assert_ne(clue_mesh.material_overlay, dan_mesh.material_overlay)
	assert_ne(guard_mesh.material_overlay, dan_mesh.material_overlay)

	# Deactivate clears every overlay cleanly (including dual-group panel)
	ability.deactivate(true)
	for m: MeshInstance3D in [clue_mesh, door_mesh, panel_mesh, guard_mesh, dan_mesh, victor_mesh]:
		assert_eq(m.material_overlay, null, "All overlays must clear cleanly on deactivate.")

