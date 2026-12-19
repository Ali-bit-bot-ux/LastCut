class_name Interactable
extends StaticBody3D

const INTERACTABLE_GROUP: StringName = &"interactable"

signal interacted(character: PlayerCharacter)
signal interaction_denied(character: PlayerCharacter, reason: String)
signal state_changed(is_completed: bool)

@export var title: String = "Объект"
@export var action_prompt: String = "Взаимодействовать"
@export var required_character_id: StringName = &""
@export var required_character_hint: String = ""
@export var interact_distance: float = 2.6
@export var one_shot: bool = true

var _completed: bool = false


func _ready() -> void:
	if not is_in_group(INTERACTABLE_GROUP):
		add_to_group(INTERACTABLE_GROUP)


func is_available() -> bool:
	return not (one_shot and _completed)


func is_completed() -> bool:
	return _completed


func can_interact(character: PlayerCharacter) -> bool:
	if not is_available() or character == null:
		return false
	if required_character_id == &"":
		return true
	return character.get_character_id() == required_character_id


func get_denial_reason() -> String:
	if not required_character_hint.is_empty():
		return required_character_hint
	return "Недоступно для этого персонажа"


func get_focus_position() -> Vector3:
	for child: Node in get_children():
		if child is CollisionShape3D:
			var col: CollisionShape3D = child as CollisionShape3D
			if not col.disabled:
				return col.global_position
	return global_position


func get_prompt_text(character: PlayerCharacter) -> String:
	if not is_available():
		return ""
	if can_interact(character):
		return "[E] %s: %s" % [action_prompt, title]
	return "%s (%s)" % [title, get_denial_reason()]


func try_interact(character: PlayerCharacter) -> bool:
	if not is_available() or character == null:
		return false
	if not can_interact(character):
		interaction_denied.emit(character, get_denial_reason())
		return false
	if one_shot:
		_completed = true
	_on_interact(character)
	interacted.emit(character)
	state_changed.emit(_completed)
	return true


func _on_interact(_character: PlayerCharacter) -> void:
	pass

