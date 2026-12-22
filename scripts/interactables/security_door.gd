class_name SecurityDoorInteractable
extends TimedInteractable
## Electronic sliding door. Victor hacks it open; the building can slam and lock it again.
## Origin: middle of the doorway at floor level, the wall runs along X.

signal door_toggled(is_open: bool)

const SLIDE_SEC: float = 0.45
const LEAF_SHIFT: float = 0.94
const LOCKED_COLOR: Color = Color(1.0, 0.16, 0.1)
const OPEN_COLOR: Color = Color(0.2, 1.0, 0.45)

@onready var _blocker: CollisionShape3D = $BlockerCollision as CollisionShape3D
@onready var _left_leaf: Node3D = $LeftLeaf as Node3D
@onready var _right_leaf: Node3D = $RightLeaf as Node3D
@onready var _lamp: MeshInstance3D = $StatusLamp as MeshInstance3D

@export var starts_open: bool = false

var _is_open: bool = false
var _lock_reason: String = ""
var _tween: Tween = null


func _init() -> void:
	title = "Электронный замок"
	action_prompt = "Взломать"
	required_character_id = &"victor"
	required_character_hint = "Требуется Виктор"
	interact_distance = 2.6
	hack_duration = 3.0
	one_shot = true


func _ready() -> void:
	super._ready()
	if starts_open:
		_completed = true
		_apply_state(true, false)
	else:
		_paint_lamp()


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func is_open() -> bool:
	return _is_open


func open() -> void:
	_lock_reason = ""
	_completed = true
	_apply_state(true, true)


## Shuts the door for good until open() or release_lock() is called.
func close_and_lock(reason: String) -> void:
	_lock_reason = reason
	_completed = false
	_apply_state(false, true)


## The door stays shut but can be hacked again.
func release_lock() -> void:
	_lock_reason = ""


func can_interact(character: PlayerCharacter) -> bool:
	return _lock_reason.is_empty() and super.can_interact(character)


func get_denial_reason() -> String:
	return _lock_reason if not _lock_reason.is_empty() else super.get_denial_reason()


func _on_interact(_character: PlayerCharacter) -> void:
	_apply_state(true, true)


func _apply_state(opened: bool, animated: bool) -> void:
	var changed: bool = opened != _is_open
	_is_open = opened
	# Often called from inside a physics callback.
	_blocker.set_deferred(&"disabled", opened)
	var shift: float = LEAF_SHIFT if opened else 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animated:
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_left_leaf, "position:x", -shift, SLIDE_SEC)
		_tween.tween_property(_right_leaf, "position:x", shift, SLIDE_SEC)
	else:
		_left_leaf.position.x = -shift
		_right_leaf.position.x = shift
	_paint_lamp()
	if changed:
		door_toggled.emit(opened)


func _paint_lamp() -> void:
	var color: Color = OPEN_COLOR if _is_open else LOCKED_COLOR
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	_lamp.material_override = mat
