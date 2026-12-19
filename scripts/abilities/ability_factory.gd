class_name AbilityFactory
extends RefCounted


static func create_ability(ability_type: AbilityTypes.Type) -> CharacterAbility:
	match ability_type:
		AbilityTypes.Type.COLD_CALCULATION:
			return ColdCalculationAbility.new()
		AbilityTypes.Type.TACTICAL_PULSE_STUB:
			return StubPulseAbility.new()
		_:
			return null

