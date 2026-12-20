extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn_operative(profile_path: String, pos: Vector3) -> PlayerCharacter:
	var scene: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	var op: PlayerCharacter = scene.instantiate() as PlayerCharacter
	op.position = pos
	_fixture_root.add_child(op)
	var profile: CharacterProfile = load(profile_path) as CharacterProfile
	op.apply_profile(profile, null)
	return op


func test_viewmodel_silhouettes_slot_and_visibility() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3.ZERO)
	var dan: PlayerCharacter = _spawn_operative(PROFILE_2_PATH, Vector3(4.0, 0.0, 0.0))

	var v_vm: WeaponViewModel = victor.get_weapon_viewmodel()
	var d_vm: WeaponViewModel = dan.get_weapon_viewmodel()
	assert_not_null(v_vm, "PlayerCharacter must expose WeaponViewModel.")
	assert_not_null(d_vm, "PlayerCharacter must expose WeaponViewModel.")
	assert_not_null(v_vm.get_model_slot(), "WeaponViewModel must expose ModelSlot for future .glb.")
	assert_true(v_vm.has_suppressor(), "Victor viewmodel must have a suppressor.")
	assert_false(d_vm.has_suppressor(), "Dan viewmodel must be unsuppressed heavier pistol.")
	assert_not_null(v_vm.get_model_slot().get_node_or_null("SuppressorMesh"))
	assert_eq(d_vm.get_model_slot().get_node_or_null("SuppressorMesh"), null)

	# Visibility tracks active & standing state
	victor.set_active(false)
	assert_false(v_vm.visible, "Inactive operative viewmodel must be hidden.")
	victor.set_active(true)
	assert_true(v_vm.visible, "Active standing operative viewmodel must be visible.")
	victor.take_damage(100.0)
	assert_true(victor.is_downed())
	assert_false(v_vm.visible, "Downed operative viewmodel must hide.")
	victor.revive()
	assert_true(v_vm.visible, "Revived active operative viewmodel must reappear.")


func test_viewmodel_sway_kick_muzzle_flash_reload_and_slot_swap_safety() -> void:
	var victor: PlayerCharacter = _spawn_operative(PROFILE_1_PATH, Vector3.ZERO)
	victor.set_active(true)
	var vm: WeaponViewModel = victor.get_weapon_viewmodel()

	# Sway reacts to look delta and decays back
	victor.apply_look_delta(Vector2(60.0, -30.0))
	assert_gt(vm.get_sway_offset().length(), 0.01, "Look delta must induce weapon sway.")
	await wait_seconds(0.35)
	assert_lt(vm.get_sway_offset().length(), 0.008, "Weapon sway must settle back to neutral.")

	# Fire kickback + muzzle flash auto-hide
	var combat: CombatController = victor.get_combat()
	combat.fire_cooldown = 0.0
	combat.reload_duration = 0.25
	assert_true(victor.try_fire_weapon(), "Initial shot must succeed.")
	assert_gt(vm.get_kick_offset(), 0.02, "Firing must kick WeaponViewModel backward.")
	assert_true(vm.get_muzzle_flash_mesh().visible, "MuzzleFlashMesh must flash immediately on shot.")
	await wait_seconds(0.1)
	assert_false(vm.get_muzzle_flash_mesh().visible, "MuzzleFlashMesh must turn off after ~0.05s.")

	# Reload animation starts and completes
	assert_true(victor.try_reload_weapon(), "Reload 1 must succeed.")
	assert_true(vm.is_reload_animating(), "Reloading must trigger WeaponViewModel reload tween.")
	await wait_seconds(0.36)
	assert_false(vm.is_reload_animating(), "Reload animation must finish cleanly.")

	# Cancelling reload on deactivation stops tween
	assert_true(victor.try_fire_weapon(), "Shot before cancelled reload must succeed.")
	assert_true(victor.try_reload_weapon(), "Reload 2 must succeed.")
	assert_true(vm.is_reload_animating(), "Reload 2 must start viewmodel tween.")
	victor.set_active(false)
	assert_false(vm.is_reload_animating(), "Deactivating operative must cancel reload animation.")

	# Swapping out ModelSlot children (future .glb) must not crash
	for child: Node in vm.get_model_slot().get_children():
		child.free()
	await wait_process_frames(1)
	victor.set_active(true)
	assert_true(victor.try_fire_weapon(), "Shot after ModelSlot clear must succeed.")
	assert_true(victor.try_reload_weapon(), "Reload after ModelSlot clear must succeed.")
	await wait_seconds(0.05)
	vm.reset_immediate()

