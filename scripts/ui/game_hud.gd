class_name GameHUD
extends CanvasLayer

signal switch_requested()
signal ability_requested()
signal interact_requested()
signal move_vector_changed(vec: Vector2)
signal look_delta_received(delta: Vector2)
signal touch_hud_toggled(enabled: bool)

@export var auto_detect_touch: bool = true
@export var force_touch_hud_on_pc: bool = false

@onready var _character_name_label: Label = $RootControl/TopLeftPanel/VBox/CharacterNameLabel as Label
@onready var _stats_label: Label = $RootControl/TopLeftPanel/VBox/StatsLabel as Label
@onready var _ability_status_label: Label = $RootControl/TopLeftPanel/VBox/AbilityStatusLabel as Label
@onready var _feedback_label: Label = $RootControl/FeedbackLabel as Label
@onready var _interaction_prompt_label: Label = $RootControl/InteractionPromptLabel as Label
@onready var _toggle_touch_button: Button = $RootControl/ToggleTouchHudButton as Button
@onready var _touch_joystick: TouchJoystick = $RootControl/TouchJoystick as TouchJoystick
@onready var _touch_look_area: TouchLookArea = $RootControl/TouchLookArea as TouchLookArea
@onready var _interact_button: Button = $RootControl/ActionButtons/InteractButton as Button
@onready var _switch_button: Button = $RootControl/ActionButtons/SwitchCharacterButton as Button
@onready var _ability_button: Button = $RootControl/ActionButtons/AbilityButton as Button

var _touch_hud_enabled: bool = false
var _controls_locked: bool = false
var _has_interaction_target: bool = false
var _ability_highlighted: bool = false
var _ability_hint_text: String = ""
var _mission_end_visible: bool = false
var _mission_victory: bool = false
var _mission_summary_text: String = ""
var _bound_ability: CharacterAbility = null
var _feedback_tween: Tween = null


func _ready() -> void:
	_touch_look_area.register_excluded_control(_interact_button)
	_touch_look_area.register_excluded_control(_switch_button)
	_touch_look_area.register_excluded_control(_ability_button)
	_touch_look_area.register_excluded_control(_toggle_touch_button)

	_touch_joystick.joystick_updated.connect(_on_joystick_updated)
	_touch_look_area.look_dragged.connect(_on_look_dragged)
	_interact_button.pressed.connect(_on_interact_button_pressed)
	_switch_button.pressed.connect(_on_switch_button_pressed)
	_ability_button.pressed.connect(_on_ability_button_pressed)
	_toggle_touch_button.pressed.connect(_on_toggle_touch_button_pressed)

	var detected_touch: bool = false
	if auto_detect_touch:
		detected_touch = OS.has_feature("android") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	set_touch_hud_enabled(force_touch_hud_on_pc or detected_touch)


func _exit_tree() -> void:
	_unbind_ability()
	_kill_feedback_tween()


func bind_character(profile: CharacterProfile, ability: CharacterAbility) -> void:
	_unbind_ability()

	if profile != null:
		_character_name_label.text = "Оперативник: %s" % profile.display_name
		_stats_label.text = "Скорость: %.1f | Шум: %.2f | Стаб.: %.2f | Ближний: %.0f | HP: %.0f" % [
			profile.move_speed,
			profile.noise_level,
			profile.aim_stability,
			profile.melee_damage,
			profile.max_health,
		]
	else:
		_character_name_label.text = "Оперативник: —"
		_stats_label.text = ""

	_bound_ability = ability
	if _bound_ability != null and is_instance_valid(_bound_ability):
		_bound_ability.state_changed.connect(_on_ability_state_changed)
		_bound_ability.availability_changed.connect(_on_ability_availability_changed)
		_bound_ability.feedback_triggered.connect(_on_ability_feedback_triggered)
		_apply_ability_availability(_bound_ability.is_target_available(), _bound_ability.get_availability_hint())
	else:
		_apply_ability_availability(false, "")
		_ability_button.text = "[Q] Способность"
		_ability_status_label.text = "Способность: нет"


func set_touch_hud_enabled(enabled: bool) -> void:
	_touch_hud_enabled = enabled
	if _touch_joystick != null:
		_touch_joystick.visible = enabled
		if not enabled:
			_touch_joystick.reset()
	if _touch_look_area != null:
		_touch_look_area.visible = enabled
		if not enabled:
			_touch_look_area.reset()
	if _toggle_touch_button != null:
		_toggle_touch_button.text = "[F1] Тач-HUD: %s" % ("ВКЛ" if enabled else "ВЫКЛ")
	touch_hud_toggled.emit(enabled)


func toggle_touch_hud() -> void:
	set_touch_hud_enabled(not _touch_hud_enabled)


func is_touch_hud_enabled() -> bool:
	return _touch_hud_enabled


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if _interact_button != null:
		_interact_button.disabled = locked or not _has_interaction_target
	if _switch_button != null:
		_switch_button.disabled = locked
	if _ability_button != null:
		_ability_button.disabled = locked
	if _touch_joystick != null:
		_touch_joystick.set_locked(locked)
	if _touch_look_area != null:
		_touch_look_area.set_locked(locked)


func set_interaction_prompt(text: String, has_target: bool) -> void:
	_has_interaction_target = has_target
	if _interaction_prompt_label != null:
		_interaction_prompt_label.text = text
		_interaction_prompt_label.visible = not text.is_empty()
	if _interact_button != null:
		_interact_button.disabled = _controls_locked or not has_target


func show_feedback(message: String, duration: float = 2.0) -> void:
	if _feedback_label == null:
		return
	_kill_feedback_tween()
	_feedback_label.text = message
	_feedback_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_feedback_label.visible = not message.is_empty()
	if not message.is_empty() and duration > 0.0:
		_feedback_tween = create_tween()
		_feedback_tween.tween_interval(duration)
		_feedback_tween.tween_property(_feedback_label, "modulate:a", 0.0, 0.35)


func get_virtual_joystick() -> TouchJoystick:
	return _touch_joystick


func get_touch_look_area() -> TouchLookArea:
	return _touch_look_area


func get_interact_button() -> Button:
	return _interact_button


func get_interaction_prompt_text() -> String:
	return _interaction_prompt_label.text if _interaction_prompt_label != null else ""


func get_switch_button() -> Button:
	return _switch_button


func get_ability_button() -> Button:
	return _ability_button


func is_ability_highlighted() -> bool:
	return _ability_highlighted


func get_ability_hint_text() -> String:
	return _ability_hint_text


func get_character_name_text() -> String:
	return _character_name_label.text if _character_name_label != null else ""


func get_feedback_text() -> String:
	return _feedback_label.text if _feedback_label != null else ""


func show_mission_failed(reason: String) -> void:
	_mission_end_visible = true
	_mission_victory = false
	_mission_summary_text = reason
	set_controls_locked(true)
	show_feedback("МИССИЯ ПРОВАЛЕНА: %s" % reason, 0.0)


func is_mission_end_visible() -> bool:
	return _mission_end_visible


func is_mission_victory() -> bool:
	return _mission_victory


func get_mission_summary_text() -> String:
	return _mission_summary_text


func _unbind_ability() -> void:
	if _bound_ability != null and is_instance_valid(_bound_ability):
		if _bound_ability.state_changed.is_connected(_on_ability_state_changed):
			_bound_ability.state_changed.disconnect(_on_ability_state_changed)
		if _bound_ability.availability_changed.is_connected(_on_ability_availability_changed):
			_bound_ability.availability_changed.disconnect(_on_ability_availability_changed)
		if _bound_ability.feedback_triggered.is_connected(_on_ability_feedback_triggered):
			_bound_ability.feedback_triggered.disconnect(_on_ability_feedback_triggered)
	_bound_ability = null
	_ability_highlighted = false
	_ability_hint_text = ""
	if _ability_button != null:
		_ability_button.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _kill_feedback_tween() -> void:
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = null


func _on_joystick_updated(vector: Vector2) -> void:
	move_vector_changed.emit(vector)


func _on_look_dragged(relative: Vector2) -> void:
	look_delta_received.emit(relative)


func _on_interact_button_pressed() -> void:
	interact_requested.emit()


func _on_switch_button_pressed() -> void:
	switch_requested.emit()


func _on_ability_button_pressed() -> void:
	ability_requested.emit()


func _on_toggle_touch_button_pressed() -> void:
	toggle_touch_hud()


func _apply_ability_availability(is_available: bool, hint_text: String) -> void:
	_ability_highlighted = is_available
	_ability_hint_text = hint_text if is_available else ""
	if _ability_button != null:
		if is_available:
			_ability_button.modulate = Color(1.0, 0.92, 0.35, 1.0)
			var abil_name: String = _bound_ability.get_ability_name() if _bound_ability != null else "Способность"
			_ability_button.text = "[Q] %s — %s" % [abil_name, hint_text] if not hint_text.is_empty() else "[Q] %s" % abil_name
		else:
			_ability_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
			var abil_name: String = _bound_ability.get_ability_name() if _bound_ability != null else "Способность"
			_ability_button.text = "[Q] %s" % abil_name
	_update_ability_status_label()


func _update_ability_status_label(status_override: String = "") -> void:
	if _ability_status_label == null or _bound_ability == null or not is_instance_valid(_bound_ability):
		return
	var status_text: String = status_override if not status_override.is_empty() else _bound_ability.get_status_text()
	if _ability_highlighted and not _bound_ability.is_active and not _ability_hint_text.is_empty():
		_ability_status_label.text = "Способность: %s (%s • %s)" % [
			_bound_ability.get_ability_name(),
			status_text,
			_ability_hint_text,
		]
	else:
		_ability_status_label.text = "Способность: %s (%s)" % [
			_bound_ability.get_ability_name(),
			status_text,
		]


func _on_ability_state_changed(_is_active: bool, status_text: String) -> void:
	_update_ability_status_label(status_text)


func _on_ability_availability_changed(is_available: bool, hint_text: String) -> void:
	_apply_ability_availability(is_available, hint_text)


func _on_ability_feedback_triggered(message: String) -> void:
	show_feedback(message, 2.2)

