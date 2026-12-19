class_name TargetCaseInteractable
extends Interactable

signal objective_secured(character: PlayerCharacter)

@onready var _collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var _case_mesh: MeshInstance3D = get_node_or_null("CaseMesh") as MeshInstance3D

var _secured: bool = false


func _init() -> void:
	title = "Целевой кейс"
	action_prompt = "Забрать"
	required_character_id = &""
	interact_distance = 2.6
	one_shot = true


func is_secured() -> bool:
	return _secured


func _on_interact(character: PlayerCharacter) -> void:
	_secured = true
	if _collision_shape != null:
		_collision_shape.disabled = true
	if _case_mesh != null:
		_case_mesh.visible = false
	objective_secured.emit(character)

