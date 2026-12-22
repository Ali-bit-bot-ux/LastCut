extends TestCase

const PLAYER_SCENE_PATH: String = "res://scenes/player_character.tscn"
const COMMANDER_SCENE_PATH: String = "res://scenes/commander_guard.tscn"
const PHONE_SCENE_PATH: String = "res://scenes/commander_phone.tscn"
const TRUNK_SCENE_PATH: String = "res://scenes/trunk_cash.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	_fixture_root.add_child(floor_body)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _spawn(path: String, pos: Vector3) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	node.position = pos
	_fixture_root.add_child(node)
	return node


func _spawn_operative(number: int, pos: Vector3) -> PlayerCharacter:
	var op: PlayerCharacter = _spawn(PLAYER_SCENE_PATH, pos) as PlayerCharacter
	op.apply_profile(load("res://resources/character_%d_profile.tres" % number) as CharacterProfile)
	op.set_active(true)
	return op


func test_commander_is_tougher_and_visibly_marked() -> void:
	var commander: CommanderGuard = _spawn(COMMANDER_SCENE_PATH, Vector3.ZERO) as CommanderGuard
	commander.patrol_speed = 0.0
	assert_not_null(commander)
	assert_gt(commander.get_health().get_max_health(), 150.0)
	assert_true(commander.is_marker_visible())
	assert_true(commander.get_accent_count() >= 2, "Commander needs a beret and an armband.")
	commander.take_damage(120.0)
	assert_false(commander.is_neutralized(), "Regular guards die at 100 HP, the commander does not.")
	commander.neutralize_silently()
	assert_true(commander.is_neutralized())
	assert_false(commander.is_marker_visible())


func test_phone_is_unavailable_until_dropped() -> void:
	var phone: CommanderPhone = _spawn(PHONE_SCENE_PATH, Vector3.ZERO) as CommanderPhone
	var victor: PlayerCharacter = _spawn_operative(1, Vector3(0.0, 0.0, 1.5))
	var secured: Array[bool] = []
	phone.objective_secured.connect(func(_c: PlayerCharacter) -> void: secured.append(true))
	assert_false(phone.visible)
	assert_false(phone.is_available())
	assert_false(phone.try_interact(victor))
	assert_eq(phone.get_prompt_text(victor), "")

	phone.drop_at(Vector3(0.0, 0.0, 0.4))
	await wait_physics_frames(3)
	assert_true(phone.visible)
	assert_true(phone.is_available())
	assert_eq(victor.find_focused_interactable(), phone, "The phone on the floor must be reachable without looking straight down.")
	assert_true(phone.try_interact(victor))
	assert_eq(secured.size(), 1)
	assert_true(phone.is_secured())
	assert_false(phone.is_available())


func test_trunk_cash_follows_the_safe_rules() -> void:
	var trunk: TrunkCash = _spawn(TRUNK_SCENE_PATH, Vector3.ZERO) as TrunkCash
	var victor: PlayerCharacter = _spawn_operative(1, Vector3(0.0, 0.0, 1.8))
	var results: Array[bool] = []
	trunk.bonus_loot_secured.connect(func(_c: PlayerCharacter, amount: int, loud: bool) -> void:
		assert_gt(float(amount), 25000.0, "Standing in the headlights must pay more than the default safe.")
		results.append(loud)
	)
	trunk.victor_crack_duration = 0.2
	assert_true(trunk.try_interact(victor))
	assert_true(trunk.get_prompt_text(victor).contains("агажник"))
	assert_false(trunk.is_lid_open())
	await wait_seconds(0.35)
	assert_eq(results, [false] as Array[bool])
	assert_true(trunk.is_lid_open())

	var trunk2: TrunkCash = _spawn(TRUNK_SCENE_PATH, Vector3(10.0, 0.0, 0.0)) as TrunkCash
	var dan: PlayerCharacter = _spawn_operative(2, Vector3(10.0, 0.0, 1.8))
	trunk2.bonus_loot_secured.connect(func(_c: PlayerCharacter, _a: int, loud: bool) -> void: results.append(loud))
	assert_true(trunk2.try_interact(dan))
	assert_eq(results, [false, true] as Array[bool])
