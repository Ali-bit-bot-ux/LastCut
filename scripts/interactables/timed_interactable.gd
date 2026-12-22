class_name TimedInteractable
extends Interactable
## Interaction that takes time: the character has to stay close until it ends.
## With `hack_duration` of zero it behaves like a plain Interactable.

signal hack_started(character: PlayerCharacter, duration: float)
signal hack_progress(ratio: float)
signal hack_cancelled()

const LEAVE_MARGIN: float = 0.8

@export_range(0.0, 20.0, 0.1) var hack_duration: float = 0.0
@export var progress_label: String = "Взлом"

var _hacker: PlayerCharacter = null
var _hack_elapsed: float = 0.0


func _process(delta: float) -> void:
	if _hacker == null:
		return
	if not _can_continue(_hacker):
		_hacker = null
		hack_cancelled.emit()
		return
	_hack_elapsed += delta
	hack_progress.emit(get_hack_ratio())
	if _hack_elapsed >= hack_duration:
		var character: PlayerCharacter = _hacker
		_hacker = null
		super.try_interact(character)


func is_hacking() -> bool:
	return _hacker != null


func get_hack_ratio() -> float:
	return clampf(_hack_elapsed / maxf(hack_duration, 0.05), 0.0, 1.0)


func get_prompt_text(character: PlayerCharacter) -> String:
	if is_hacking():
		return "%s: %d%%..." % [progress_label, int(get_hack_ratio() * 100.0)]
	var text: String = super.get_prompt_text(character)
	if hack_duration > 0.0 and can_interact(character):
		text += " (%.1f с)" % hack_duration
	return text


func try_interact(character: PlayerCharacter) -> bool:
	if hack_duration <= 0.0 or not can_interact(character):
		return super.try_interact(character)
	if is_hacking():
		return false
	_hacker = character
	_hack_elapsed = 0.0
	hack_started.emit(character, hack_duration)
	return true


func _can_continue(character: PlayerCharacter) -> bool:
	return (
		is_instance_valid(character)
		and character.is_active()
		and not character.is_downed()
		and not character.is_dead()
		and can_interact(character)
		and character.global_position.distance_to(get_focus_position()) <= interact_distance + LEAVE_MARGIN
	)
