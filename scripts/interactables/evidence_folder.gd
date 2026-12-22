class_name EvidenceFolder
extends TargetCaseInteractable
## The Broker's contracts and accounts on his desk. Origin: surface of the desk.


func _init() -> void:
	title = "Компромат на Брокера"
	action_prompt = "Забрать"
	interact_distance = 2.6


func _on_interact(character: PlayerCharacter) -> void:
	visible = false
	super._on_interact(character)
