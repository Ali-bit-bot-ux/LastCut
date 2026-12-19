class_name JammedDoorInteractable
extends Interactable

@onready var _blocker_collision: CollisionShape3D = $BlockerCollision as CollisionShape3D
@onready var _door_pivot: Node3D = $DoorPivot as Node3D

var _is_open: bool = false
var _door_tween: Tween = null


func _init() -> void:
	title = "Заклинившая дверь"
	action_prompt = "Выбить / открыть"
	required_character_id = &"dan"
	required_character_hint = "Требуется Дэн"
	interact_distance = 2.8
	one_shot = true


func _exit_tree() -> void:
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = null


func is_open() -> bool:
	return _is_open


func _on_interact(_character: PlayerCharacter) -> void:
	_is_open = true
	if _blocker_collision != null:
		_blocker_collision.disabled = true
	if _door_pivot != null:
		if _door_tween != null and _door_tween.is_valid():
			_door_tween.kill()
		_door_tween = create_tween()
		_door_tween.set_trans(Tween.TRANS_CUBIC)
		_door_tween.set_ease(Tween.EASE_OUT)
		_door_tween.tween_property(_door_pivot, "rotation:y", deg_to_rad(95.0), 0.28)

