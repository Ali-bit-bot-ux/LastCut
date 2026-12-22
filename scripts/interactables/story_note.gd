class_name StoryNote
extends Interactable
## Optional document with a hidden story detail. The chapter decides what is said about it.

const CLUE_GROUP: StringName = &"clue"

@export var note_id: StringName = &""

@onready var _mark: Node3D = $Mark as Node3D


func _init() -> void:
	title = "Документ"
	action_prompt = "Прочитать"
	interact_distance = 2.4


func _ready() -> void:
	super._ready()
	add_to_group(CLUE_GROUP)


func _on_interact(_character: PlayerCharacter) -> void:
	_mark.visible = false
