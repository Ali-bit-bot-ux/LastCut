class_name CommanderPhone
extends TargetCaseInteractable
## Primary objective of chapter 2. Does not exist for the player until the commander drops it.

const CLUE_GROUP: StringName = &"clue"

var _dropped: bool = false


func _init() -> void:
	title = "Телефон командира"
	action_prompt = "Забрать"
	interact_distance = 2.8


func _ready() -> void:
	super._ready()
	visible = false
	_collision_shape.disabled = true


func is_available() -> bool:
	return _dropped and super.is_available()


func is_dropped() -> bool:
	return _dropped


func drop_at(floor_position: Vector3) -> void:
	if _dropped:
		return
	_dropped = true
	global_position = floor_position
	visible = true
	# Bodies are often neutralized from inside a physics callback.
	_collision_shape.set_deferred(&"disabled", false)
	add_to_group(CLUE_GROUP)


func _on_interact(character: PlayerCharacter) -> void:
	super._on_interact(character)
	visible = false
