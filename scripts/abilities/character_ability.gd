class_name CharacterAbility
extends Node

signal state_changed(is_active: bool, status_text: String)
signal availability_changed(is_available: bool, hint_text: String)
signal feedback_triggered(message: String)

var is_active: bool = false

var _owner_node: Node3D = null
var _world_environment: WorldEnvironment = null


func setup(owner_node: Node3D, world_env: WorldEnvironment) -> void:
	_owner_node = owner_node
	_world_environment = world_env


func trigger() -> void:
	pass


func deactivate(_immediate: bool = false) -> void:
	is_active = false


func get_ability_name() -> String:
	return "Нет"


func get_status_text() -> String:
	return "ВКЛ" if is_active else "ВЫКЛ"


func is_target_available() -> bool:
	return false


func get_availability_hint() -> String:
	return ""

