class_name TrunkCash
extends BonusSafeInteractable
## The cleaners' black cash in a car trunk. Same rules as the safe; the lid opens upwards.
## Origin: ground under the trunk, rear bumper towards +Z.

const LID_OPEN_ANGLE_DEG: float = 68.0
const LID_OPEN_SEC: float = 0.35

@onready var _lid_pivot: Node3D = $LidPivot as Node3D

var _lid_open: bool = false


func _init() -> void:
	title = "Черная касса в багажнике"
	action_prompt = "Вскрыть"


func is_lid_open() -> bool:
	return _lid_open


func get_prompt_text(character: PlayerCharacter) -> String:
	if is_cracking():
		return "Вскрытие багажника: %d%%..." % int(_crack_elapsed / maxf(victor_crack_duration, 0.05) * 100.0)
	return super.get_prompt_text(character)


func _play_open_animation() -> void:
	_lid_open = true
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(
		_lid_pivot, "rotation:x", -deg_to_rad(LID_OPEN_ANGLE_DEG), LID_OPEN_SEC
	)
