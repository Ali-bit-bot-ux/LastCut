class_name HeistPlanData
extends Resource

enum PartnerInstruction {
	FOLLOW = 0,
	MOVE_TO_POINT = 1,
	AUTO_BLUFF = 2,
}

enum Approach {
	SILENT = 0,
	LOUD = 1,
}

@export var starting_character_id: StringName = &"victor"
@export var partner_instruction: PartnerInstruction = PartnerInstruction.FOLLOW
@export var target_point_id: StringName = &""
@export var target_point_label: String = ""
@export var target_point_position: Vector3 = Vector3.ZERO
@export var approach: Approach = Approach.SILENT


func get_partner_character_id() -> StringName:
	return &"dan" if starting_character_id == &"victor" else &"victor"


func is_auto_bluff_allowed() -> bool:
	return get_partner_character_id() == &"dan"


func sanitize() -> void:
	if starting_character_id != &"victor" and starting_character_id != &"dan":
		starting_character_id = &"victor"
	if partner_instruction == PartnerInstruction.AUTO_BLUFF and not is_auto_bluff_allowed():
		partner_instruction = PartnerInstruction.FOLLOW

