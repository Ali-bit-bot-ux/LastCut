extends TestCase

const PROFILE_1_PATH: String = "res://resources/character_1_profile.tres"
const PROFILE_2_PATH: String = "res://resources/character_2_profile.tres"


func test_character_profile_properties_round_trip() -> void:
	var profile: CharacterProfile = CharacterProfile.new()
	profile.character_id = &"test_op"
	profile.display_name = "Test Operative"
	profile.move_speed = 5.5
	profile.noise_level = 0.35
	profile.aim_stability = 0.88
	profile.melee_damage = 32.5
	profile.max_health = 115.0
	profile.ability_type = AbilityTypes.Type.COLD_CALCULATION

	assert_eq(profile.character_id, &"test_op")
	assert_eq(profile.display_name, "Test Operative")
	assert_approx(profile.move_speed, 5.5, 0.001)
	assert_approx(profile.noise_level, 0.35, 0.001)
	assert_approx(profile.aim_stability, 0.88, 0.001)
	assert_approx(profile.melee_damage, 32.5, 0.001)
	assert_approx(profile.max_health, 115.0, 0.001)
	assert_eq(profile.ability_type, AbilityTypes.Type.COLD_CALCULATION)


func test_operative_profiles_load_and_differ() -> void:
	var res_1: Resource = load(PROFILE_1_PATH)
	var res_2: Resource = load(PROFILE_2_PATH)
	assert_not_null(res_1, "Character 1 profile resource must exist.")
	assert_not_null(res_2, "Character 2 profile resource must exist.")
	if res_1 == null or res_2 == null:
		return

	assert_true(res_1 is CharacterProfile, "Character 1 resource must be CharacterProfile.")
	assert_true(res_2 is CharacterProfile, "Character 2 resource must be CharacterProfile.")

	var profile_1: CharacterProfile = res_1 as CharacterProfile
	var profile_2: CharacterProfile = res_2 as CharacterProfile

	assert_eq(profile_1.character_id, &"victor", "Character 1 must have character_id 'victor'.")
	assert_eq(profile_2.character_id, &"dan", "Character 2 must have character_id 'dan'.")
	assert_eq(profile_1.display_name, "Виктор", "Character 1 must be named Виктор.")
	assert_eq(profile_2.display_name, "Дэн", "Character 2 must be named Дэн.")
	assert_gt(profile_1.move_speed, 0.0, "Character 1 move_speed must be positive.")
	assert_gt(profile_2.move_speed, 0.0, "Character 2 move_speed must be positive.")
	assert_gt(profile_1.max_health, 0.0, "Character 1 max_health must be positive.")
	assert_gt(profile_2.max_health, 0.0, "Character 2 max_health must be positive.")

	assert_eq(profile_1.ability_type, AbilityTypes.Type.COLD_CALCULATION)
	assert_eq(profile_2.ability_type, AbilityTypes.Type.BLUFF)
	assert_ne(profile_1.move_speed, profile_2.move_speed, "Operatives must have distinct move_speed.")
	assert_ne(profile_1.ability_type, profile_2.ability_type, "Operatives must have distinct abilities.")
	assert_approx(profile_1.max_health, 75.0, 0.01, "Victor must have 75 max_health.")
	assert_approx(profile_2.max_health, 120.0, 0.01, "Dan must have 120 max_health.")
	assert_gt(profile_1.aim_stability, profile_2.aim_stability, "Victor must have higher aim_stability than Dan.")
	assert_true(profile_2.melee_damage >= 50.0, "Dan must have strong melee_damage (>= 50).")
	assert_gt(profile_2.melee_damage, profile_1.melee_damage, "Dan melee_damage must exceed Victor.")

