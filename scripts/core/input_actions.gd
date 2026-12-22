class_name InputActions
extends RefCounted

const MOVE_FORWARD: StringName = &"move_forward"
const MOVE_BACK: StringName = &"move_back"
const MOVE_LEFT: StringName = &"move_left"
const MOVE_RIGHT: StringName = &"move_right"
const SWITCH_CHARACTER: StringName = &"switch_character"
const USE_ABILITY: StringName = &"use_ability"
const INTERACT: StringName = &"interact"
const FIRE_WEAPON: StringName = &"fire_weapon"
const RELOAD_WEAPON: StringName = &"reload_weapon"
const MELEE_ATTACK: StringName = &"melee_attack"
const CROUCH: StringName = &"crouch"
const JUMP: StringName = &"jump"
const LEAN_LEFT: StringName = &"lean_left"
const LEAN_RIGHT: StringName = &"lean_right"
const PARTNER_ORDER: StringName = &"partner_order"
const TOGGLE_MAP: StringName = &"toggle_map"
const TOGGLE_TOUCH_HUD: StringName = &"toggle_touch_hud"
const RELEASE_MOUSE: StringName = &"release_mouse"


static func ensure_registered() -> void:
	_bind_key(MOVE_FORWARD, KEY_W)
	_bind_key(MOVE_BACK, KEY_S)
	_bind_key(MOVE_LEFT, KEY_A)
	_bind_key(MOVE_RIGHT, KEY_D)
	_bind_key(SWITCH_CHARACTER, KEY_TAB)
	_bind_key(USE_ABILITY, KEY_Q)
	_unbind_key(USE_ABILITY, KEY_E)
	_bind_key(INTERACT, KEY_E)
	_bind_mouse_button(FIRE_WEAPON, MOUSE_BUTTON_LEFT)
	_bind_key(RELOAD_WEAPON, KEY_R)
	_bind_key(MELEE_ATTACK, KEY_V)
	_bind_key(CROUCH, KEY_CTRL)
	_bind_key(CROUCH, KEY_C)
	_bind_key(JUMP, KEY_SPACE)
	_bind_key(LEAN_LEFT, KEY_Z)
	_bind_key(LEAN_RIGHT, KEY_X)
	_bind_key(PARTNER_ORDER, KEY_G)
	_bind_key(TOGGLE_MAP, KEY_M)
	_bind_key(TOGGLE_TOUCH_HUD, KEY_F1)
	_bind_key(RELEASE_MOUSE, KEY_ESCAPE)


static func _bind_key(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	var existing_events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for event: InputEvent in existing_events:
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.physical_keycode == keycode or key_event.keycode == keycode:
				key_event.device = -1
				return

	var new_event: InputEventKey = InputEventKey.new()
	new_event.device = -1
	new_event.physical_keycode = keycode
	new_event.keycode = keycode
	InputMap.action_add_event(action_name, new_event)


static func _bind_mouse_button(action_name: StringName, button_index: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	var existing_events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for event: InputEvent in existing_events:
		if event is InputEventMouseButton:
			var mb_event: InputEventMouseButton = event as InputEventMouseButton
			if mb_event.button_index == button_index:
				mb_event.device = -1
				return

	var new_event: InputEventMouseButton = InputEventMouseButton.new()
	new_event.device = -1
	new_event.button_index = button_index
	InputMap.action_add_event(action_name, new_event)


static func _unbind_key(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		return
	var existing_events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for event: InputEvent in existing_events:
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.physical_keycode == keycode or key_event.keycode == keycode:
				InputMap.action_erase_event(action_name, event)
