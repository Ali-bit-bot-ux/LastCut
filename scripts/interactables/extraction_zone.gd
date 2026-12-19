class_name ExtractionZone
extends Area3D

signal extraction_triggered(character: PlayerCharacter)
signal unlocked()

@onready var _beacon_ring: MeshInstance3D = get_node_or_null("BeaconRing") as MeshInstance3D

var _unlocked: bool = false
var _triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_visuals()


func unlock() -> void:
	if _unlocked:
		return
	_unlocked = true
	_update_visuals()
	unlocked.emit()
	_check_overlapping_operatives()


func is_unlocked() -> bool:
	return _unlocked


func _on_body_entered(body: Node3D) -> void:
	if not _unlocked or _triggered:
		return
	if body is PlayerCharacter:
		var op: PlayerCharacter = body as PlayerCharacter
		if not op.is_downed() and not op.is_dead():
			_triggered = true
			extraction_triggered.emit(op)


func _check_overlapping_operatives() -> void:
	if not _unlocked or _triggered:
		return
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerCharacter:
			var op: PlayerCharacter = body as PlayerCharacter
			if not op.is_downed() and not op.is_dead():
				_triggered = true
				extraction_triggered.emit(op)
				return


func _update_visuals() -> void:
	if _beacon_ring != null:
		_beacon_ring.visible = _unlocked

