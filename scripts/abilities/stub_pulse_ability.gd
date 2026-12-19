class_name StubPulseAbility
extends CharacterAbility

var _activation_count: int = 0


func get_ability_name() -> String:
	return "Тактический импульс (заглушка)"


func get_status_text() -> String:
	return "ГОТОВ"


func trigger() -> void:
	_activation_count += 1
	var message: String = "Тактический импульс (заглушка) #%d" % _activation_count
	feedback_triggered.emit(message)
	state_changed.emit(false, "ИМПУЛЬС #%d" % _activation_count)


func deactivate(_immediate: bool = false) -> void:
	is_active = false

