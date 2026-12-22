class_name EvidenceFolder
extends TargetCaseInteractable
## The Broker's contracts and accounts on his desk. Origin: surface of the desk.


var _blocker: String = ""


func _init() -> void:
	title = "Компромат на Брокера"
	action_prompt = "Забрать"
	interact_distance = 2.6


## A non-empty reason forbids taking the folder (the scene needs both heroes on their feet).
func set_blocker(reason: String) -> void:
	_blocker = reason


func can_interact(character: PlayerCharacter) -> bool:
	return _blocker.is_empty() and super.can_interact(character)


func get_denial_reason() -> String:
	return _blocker if not _blocker.is_empty() else super.get_denial_reason()


func _on_interact(character: PlayerCharacter) -> void:
	visible = false
	super._on_interact(character)
