extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D
var _world_env: WorldEnvironment


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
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


func _spawn_player(profile_path: String, active: bool) -> PlayerCharacter:
	var p: PlayerCharacter = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerCharacter
	_fixture_root.add_child(p)
	p.apply_profile(load(profile_path) as CharacterProfile, _world_env)
	p.set_active(active)
	return p


func _spawn_guard(variant: int = 0) -> GuardAI:
	var g: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	g.outfit_variant = variant
	g.patrol_speed = 0.0
	g.combat_enabled = false
	_fixture_root.add_child(g)
	return g


func test_right_hand_bone_attachment_and_pistol_variants_for_all_characters() -> void:
	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, false)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	var guard: GuardAI = _spawn_guard(0)
	await wait_process_frames(2)

	var cases: Array[Array] = [
		["Victor", victor.get_character_animator(), true],
		["Dan", dan.get_character_animator(), false],
		["Guard", guard.get_character_animator(), false],
	]

	for entry: Array in cases:
		var label: String = str(entry[0])
		var anim: CharacterAnimator = entry[1] as CharacterAnimator
		var expect_suppressor: bool = entry[2] as bool
		assert_not_null(anim, "%s must have CharacterAnimator." % label)

		var attach: BoneAttachment3D = anim.get_hand_attachment()
		assert_not_null(attach, "%s must have RightHand BoneAttachment3D." % label)
		assert_eq(attach.get_parent(), anim.get_skeleton(), "%s BoneAttachment3D must be child of Skeleton3D." % label)
		assert_true(attach.bone_name.contains("RightHand"), "%s attachment bone_name '%s' must contain 'RightHand'." % [label, attach.bone_name])
		assert_true(attach.get_bone_idx() != -1, "%s BoneAttachment3D bone_idx must be valid." % label)

		var pistol: Node3D = anim.get_hand_weapon()
		assert_not_null(pistol, "%s must mount HandPistol under BoneAttachment3D." % label)
		assert_eq(pistol.name, CharacterAnimator.HAND_WEAPON_NAME)
		assert_eq(pistol.get_parent(), attach)
		if label == "Guard":
			assert_false(pistol.visible, "Guard HandPistol must start hidden in PATROL/IDLE.")
		else:
			assert_true(pistol.visible, "Inactive %s HandPistol must start visible." % label)
		assert_eq(anim.has_hand_suppressor(), expect_suppressor, "%s suppressor flag mismatch." % label)

		var sup_node: Node = pistol.get_node_or_null("SuppressorMesh")
		if expect_suppressor:
			assert_not_null(sup_node, "Victor's HandPistol must include SuppressorMesh.")
		else:
			assert_eq(sup_node, null, "%s HandPistol must not include SuppressorMesh." % label)

	# Verify Pistol Aim orientation points the barrel forward along character -Z
	var g_anim: CharacterAnimator = guard.get_character_animator()
	g_anim.set_weapon_visible(true)
	g_anim.play_state(CharacterAnimator.ANIM_PISTOL, 0.0)
	var ap: AnimationPlayer = g_anim.get_animation_player()
	if ap != null:
		ap.advance(0.25)
	await wait_process_frames(2)

	var guard_pistol: Node3D = g_anim.get_hand_weapon()
	var gun_forward: Vector3 = -guard_pistol.global_transform.basis.z.normalized()
	var char_forward: Vector3 = -guard.global_transform.basis.z.normalized()
	var forward_dot: float = gun_forward.dot(char_forward)
	assert_gt(forward_dot, 0.85, "Guard HandPistol forward must align with character -Z during Pistol Aim (dot=%.3f)." % forward_dot)

	# Verify set_outfit_variant does not tint the pistol or lose guard uniform variant 1
	var frame_mesh: MeshInstance3D = guard_pistol.get_node_or_null("FrameMesh") as MeshInstance3D
	assert_not_null(frame_mesh)
	var frame_mat_before: StandardMaterial3D = frame_mesh.material_override as StandardMaterial3D
	assert_not_null(frame_mat_before)
	var frame_color_before: Color = frame_mat_before.albedo_color

	guard.set_outfit_variant(1)
	await wait_process_frames(1)

	assert_eq(frame_mesh.get_surface_override_material(0), null, "Guard outfit grading must not override HandPistol surface material.")
	var frame_mat_after: StandardMaterial3D = frame_mesh.material_override as StandardMaterial3D
	assert_true(frame_mat_after.albedo_color.is_equal_approx(frame_color_before), "HandPistol frame color must stay untouched on outfit change.")

	var ch18: MeshInstance3D = guard.get_visual_root().get_node_or_null("CharacterModel/Skeleton3D/Ch18") as MeshInstance3D
	assert_not_null(ch18)
	var ch18_mat: StandardMaterial3D = ch18.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(ch18_mat)
	assert_true(ch18_mat.albedo_color.is_equal_approx(Color(0.60, 0.75, 1.0, 1.0)), "Guard Ch18 must still get Variant 1 blue tint.")


func test_guard_and_partner_contextual_weapon_visibility() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(30.0, 1.0, 30.0)
	floor_shape.shape = floor_box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_fixture_root.add_child(floor_body)

	var victor: PlayerCharacter = _spawn_player(PROFILE_1_PATH, true)
	victor.position = Vector3(-1.5, 0.0, 0.0)
	var dan: PlayerCharacter = _spawn_player(PROFILE_2_PATH, false)
	dan.position = Vector3(1.5, 0.0, 0.0)
	var guard: GuardAI = _spawn_guard(0)
	guard.position = Vector3(1.5, 0.0, -4.0)
	await wait_physics_frames(2)

	var g_anim: CharacterAnimator = guard.get_character_animator()
	var d_anim: CharacterAnimator = dan.get_character_animator()

	# Inactive Dan shows pistol while idle, walking and crouching
	assert_true(d_anim.is_weapon_visible(), "Inactive Dan pistol must be visible while idle.")
	dan.velocity = Vector3(0.0, 0.0, -2.0)
	dan.set_crouching(true, true)
	dan._update_character_animation()
	assert_eq(d_anim.get_current_state(), CharacterAnimator.ANIM_CROUCH_WALK)
	assert_true(d_anim.is_weapon_visible(), "Inactive Dan pistol must be visible while crouch-walking.")
	dan.set_crouching(false, true)
	dan.velocity = Vector3.ZERO
	dan._update_character_animation()

	# Guard visibility across states
	assert_false(g_anim.is_weapon_visible(), "Guard pistol must be hidden in PATROL.")
	guard.apply_distraction(dan, 6.0)
	await wait_physics_frames(2)
	assert_false(g_anim.is_weapon_visible(), "Guard pistol must be hidden in DISTRACTED.")

	# Inactive Dan during Bluff (talk) must NOT wave pistol
	assert_eq(d_anim.get_current_state(), CharacterAnimator.ANIM_TALK)
	assert_false(d_anim.is_weapon_visible(), "Dan pistol must be hidden during Bluff (talk).")

	# Alert -> Guard shows pistol; inactive Dan enters COMBAT_ASSIST -> shows pistol
	guard.hear_noise(dan.global_position, victor)
	await wait_physics_frames(4)
	assert_true(g_anim.is_weapon_visible(), "Guard pistol must be visible in ALERT.")
	assert_eq(d_anim.get_current_state(), CharacterAnimator.ANIM_PISTOL)
	assert_true(d_anim.is_weapon_visible(), "Inactive Dan pistol must be visible in COMBAT_ASSIST.")

	# Downed Dan hides pistol
	dan.take_damage(500.0, null)
	await wait_physics_frames(2)
	assert_false(d_anim.is_weapon_visible(), "Downed Dan pistol must be hidden.")

	# Neutralized guard hides pistol
	guard.neutralize_silently(null)
	await wait_physics_frames(2)
	assert_false(g_anim.is_weapon_visible(), "Neutralized guard pistol must be hidden.")

	# Switch to Dan so Victor becomes inactive partner and test Victor idle/crouch/COMBAT_ASSIST -> visible / DOWNED -> hidden
	dan.revive()
	dan.set_active(true)
	victor.set_active(false)
	var v_anim: CharacterAnimator = victor.get_character_animator()
	assert_true(v_anim.is_weapon_visible(), "Inactive Victor pistol must be visible immediately after switching away.")
	victor.velocity = Vector3(0.0, 0.0, -2.0)
	victor.set_crouching(true, true)
	victor._update_character_animation()
	assert_eq(v_anim.get_current_state(), CharacterAnimator.ANIM_CROUCH_WALK)
	assert_true(v_anim.is_weapon_visible(), "Inactive Victor pistol must be visible while crouch-walking.")
	victor.set_crouching(false, true)
	victor.velocity = Vector3.ZERO

	var guard2: GuardAI = _spawn_guard(2)
	guard2.position = Vector3(0.0, 0.0, -5.0)
	await wait_physics_frames(2)
	guard2.hear_noise(victor.global_position, dan)
	await wait_physics_frames(4)
	assert_eq(v_anim.get_current_state(), CharacterAnimator.ANIM_PISTOL)
	assert_true(v_anim.is_weapon_visible(), "Inactive Victor pistol must be visible in COMBAT_ASSIST.")

	victor.take_damage(500.0, null)
	await wait_physics_frames(2)
	assert_false(v_anim.is_weapon_visible(), "Downed Victor pistol must be hidden.")


func test_android_landscape_project_settings_and_touch_hud_non_overlapping_layout() -> void:
	assert_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "mobile")
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items")
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect")), "expand")
	var orient_val: Variant = ProjectSettings.get_setting("display/window/handheld/orientation")
	assert_eq(orient_val as int, 0, "Android handheld orientation must be Landscape (0).")

	var cfg_file: FileAccess = FileAccess.open("res://project.godot", FileAccess.READ)
	assert_not_null(cfg_file, "project.godot must be readable.")
	var cfg_text: String = cfg_file.get_as_text()
	cfg_file.close()
	assert_true(cfg_text.contains("window/handheld/orientation=0"), "project.godot must explicitly persist window/handheld/orientation=0.")

	var control_paths: Array[String] = [
		"RootControl/TopLeftPanel",
		"RootControl/MapButton",
		"RootControl/PauseButton",
		"RootControl/ToggleTouchHudButton",
		"RootControl/TouchJoystick",
		"RootControl/MovementButtons/PartnerOrderButton",
		"RootControl/MovementButtons/JumpButton",
		"RootControl/MovementButtons/CrouchButton",
		"RootControl/CombatButtons/FireButton",
		"RootControl/CombatButtons/ReloadButton",
		"RootControl/CombatButtons/MeleeButton",
		"RootControl/ActionButtons/InteractButton",
		"RootControl/ActionButtons/AbilityButton",
		"RootControl/ActionButtons/SwitchCharacterButton",
		"RootControl/LeanButtons/LeanLeftButton",
		"RootControl/LeanButtons/LeanRightButton",
		"RootControl/RadioPanel",
		"RootControl/InteractionPromptLabel",
	]

	var original_size: Vector2i = get_tree().root.size
	for vp_size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		get_tree().root.size = vp_size
		var hud: GameHUD = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as GameHUD
		_fixture_root.add_child(hud)
		hud.set_hide_pc_hotkeys(true)
		hud.set_touch_hud_enabled(false)
		await wait_process_frames(1)
		assert_false(hud.get_virtual_joystick().is_visible_in_tree(), "TouchJoystick must be hidden when touch-HUD is off.")
		assert_false(hud.get_touch_look_area().is_visible_in_tree(), "TouchLookArea must be hidden when touch-HUD is off.")
		for hidden_path: String in [
			"RootControl/MovementButtons/PartnerOrderButton",
			"RootControl/MovementButtons/JumpButton",
			"RootControl/MovementButtons/CrouchButton",
			"RootControl/CombatButtons/FireButton",
			"RootControl/CombatButtons/ReloadButton",
			"RootControl/CombatButtons/MeleeButton",
			"RootControl/ActionButtons/InteractButton",
			"RootControl/ActionButtons/AbilityButton",
			"RootControl/ActionButtons/SwitchCharacterButton",
			"RootControl/LeanButtons/LeanLeftButton",
			"RootControl/LeanButtons/LeanRightButton",
		]:
			var hc: Control = hud.get_node_or_null(hidden_path) as Control
			assert_not_null(hc)
			assert_false(hc.is_visible_in_tree(), "'%s' must be hidden when touch-HUD is off." % hidden_path.get_file())
		for keep_path: String in [
			"RootControl/TopLeftPanel",
			"RootControl/CrosshairLabel",
			"RootControl/MapButton",
			"RootControl/PauseButton",
			"RootControl/ToggleTouchHudButton",
		]:
			var kc: Control = hud.get_node_or_null(keep_path) as Control
			assert_not_null(kc)
			assert_true(kc.is_visible_in_tree(), "'%s' must stay visible when touch-HUD is off." % keep_path.get_file())

		hud.set_touch_hud_enabled(true)
		await wait_process_frames(2)

		var vp_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(float(vp_size.x), float(vp_size.y)))
		var look_area: TouchLookArea = hud.get_touch_look_area()
		var rects: Dictionary = {}

		for path: String in control_paths:
			var ctrl: Control = hud.get_node_or_null(path) as Control
			assert_not_null(ctrl, "HUD missing control '%s'." % path)
			var r: Rect2 = ctrl.get_global_rect()
			rects[path] = r
			assert_true(
				vp_rect.encloses(r),
				"At %s, '%s' (%s) must fit inside viewport %s." % [str(vp_size), path.get_file(), str(r), str(vp_rect)]
			)
			if ctrl is Button:
				assert_true(
					r.size.y >= 48.0,
					"At %s, button '%s' height %.1f must be >= 48px for Android touch." % [str(vp_size), path.get_file(), r.size.y]
				)
				assert_true(
					look_area._is_point_excluded(r.get_center()),
					"Button '%s' must be excluded from TouchLookArea." % path.get_file()
				)

		var keys: Array = rects.keys()
		for i: int in range(keys.size()):
			for j: int in range(i + 1, keys.size()):
				var ka: String = str(keys[i])
				var kb: String = str(keys[j])
				var ra: Rect2 = rects[ka] as Rect2
				var rb: Rect2 = rects[kb] as Rect2
				assert_false(
					ra.intersects(rb),
					"At %s, '%s' (%s) overlaps '%s' (%s)." % [str(vp_size), ka.get_file(), str(ra), kb.get_file(), str(rb)]
				)

		hud.queue_free()
		await wait_process_frames(1)

	get_tree().root.size = original_size
