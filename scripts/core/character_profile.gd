class_name CharacterProfile
extends Resource

@export var character_id: StringName = &""
@export var display_name: String = "Operative"
@export_range(0.5, 20.0, 0.1) var move_speed: float = 5.0
@export_range(0.0, 1.0, 0.05) var noise_level: float = 0.5
@export_range(0.0, 1.0, 0.05) var aim_stability: float = 0.8
@export_range(0.0, 200.0, 1.0) var melee_damage: float = 25.0
@export_range(1.0, 500.0, 1.0) var max_health: float = 100.0
@export var ability_type: AbilityTypes.Type = AbilityTypes.Type.NONE

