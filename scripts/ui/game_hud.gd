class_name GameHUD
extends CanvasLayer

signal switch_requested()
signal ability_requested()
signal interact_requested()
signal fire_requested()
signal reload_requested()
signal melee_requested()
signal restart_requested()
signal pause_requested()
signal resume_requested()
signal main_menu_requested()
signal move_vector_changed(vec: Vector2)
signal look_delta_received(delta: Vector2)
signal touch_hud_toggled(enabled: bool)

@export var auto_detect_touch: bool = true
@export var force_touch_hud_on_pc: bool = false

@onready var _character_name_label: Label = $RootControl/TopLeftPanel/VBox/CharacterNameLabel as Label
@onready var _stats_label: Label = $RootControl/TopLeftPanel/VBox/StatsLabel as Label
@onready var _ability_status_label: Label = $RootControl/TopLeftPanel/VBox/AbilityStatusLabel as Label
@onready var _health_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/HealthLabel") as Label
@onready var _ammo_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/AmmoLabel") as Label
@onready var _objective_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/ObjectiveLabel") as Label
@onready var _feedback_label: Label = $RootControl/FeedbackLabel as Label
@onready var _crosshair_label: Label = get_node_or_null("RootControl/CrosshairLabel") as Label
@onready var _damage_vignette: ColorRect = get_node_or_null("RootControl/DamageVignette") as ColorRect
@onready var _radio_panel: PanelContainer = get_node_or_null("RootControl/RadioPanel") as PanelContainer
@onready var _radio_speaker_label: Label = get_node_or_null("RootControl/RadioPanel/Margin/HBox/RadioSpeakerLabel") as Label
@onready var _radio_text_label: Label = get_node_or_null("RootControl/RadioPanel/Margin/HBox/RadioTextLabel") as Label
@onready var _interaction_prompt_label: Label = $RootControl/InteractionPromptLabel as Label
@onready var _toggle_touch_button: Button = $RootControl/ToggleTouchHudButton as Button
@onready var _pause_button: Button = get_node_or_null("RootControl/PauseButton") as Button
@onready var _touch_joystick: TouchJoystick = $RootControl/TouchJoystick as TouchJoystick
@onready var _touch_look_area: TouchLookArea = $RootControl/TouchLookArea as TouchLookArea
@onready var _interact_button: Button = $RootControl/ActionButtons/InteractButton as Button
@onready var _switch_button: Button = $RootControl/ActionButtons/SwitchCharacterButton as Button
@onready var _ability_button: Button = $RootControl/ActionButtons/AbilityButton as Button
@onready var _fire_button: Button = get_node_or_null("RootControl/CombatButtons/FireButton") as Button
@onready var _reload_button: Button = get_node_or_null("RootControl/CombatButtons/ReloadButton") as Button
@onready var _melee_button: Button = get_node_or_null("RootControl/CombatButtons/MeleeButton") as Button
@onready var _mission_end_panel: PanelContainer = get_node_or_null("RootControl/MissionEndPanel") as PanelContainer
@onready var _end_title_label: Label = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndTitleLabel") as Label
@onready var _end_summary_label: Label = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndSummaryLabel") as Label
@onready var _restart_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/RestartButton") as Button
@onready var _end_main_menu_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndMainMenuButton") as Button
@onready var _pause_panel: PanelContainer = get_node_or_null("RootControl/PausePanel") as PanelContainer
@onready var _resume_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/ResumeButton") as Button
@onready var _pause_restart_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/PauseRestartButton") as Button
@onready var _pause_main_menu_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/PauseMainMenuButton") as Button

var _touch_hud_enabled: bool = false
var _controls_locked: bool = false
var _has_interaction_target: bool = false
var _ability_highlighted: bool = false
var _ability_hint_text: String = ""
var _mission_end_visible: bool = false
var _mission_victory: bool = false
var _mission_summary_text: String = ""
var _pause_menu_visible: bool = false
var _bound_ability: CharacterAbility = null
var _bound_radio: RadioDialogueManager = null
var _feedback_tween: Tween = null
var _crosshair_tween: Tween = null
var _vignette_flash: float = 0.0
var _vignette_low_hp_ratio: float = 1.0
var _vignette_downed: bool = false
var _vignette_pulse_time: float = 0.0
var _vignette_intensity: float = 0.0


func _ready() -> void:
	_touch_look_area.register_excluded_control(_interact_button)
	_touch_look_area.register_excluded_control(_switch_button)
	_touch_look_area.register_excluded_control(_ability_button)
	_touch_look_area.register_excluded_control(_toggle_touch_button)
	if _fire_button != null:
		_touch_look_area.register_excluded_control(_fire_button)
		_fire_button.pressed.connect(_on_fire_button_pressed)
	if _reload_button != null:
		_touch_look_area.register_excluded_control(_reload_button)
		_reload_button.pressed.connect(_on_reload_button_pressed)
	if _melee_button != null:
		_touch_look_area.register_excluded_control(_melee_button)
		_melee_button.pressed.connect(_on_melee_button_pressed)
	if _restart_button != null:
		_touch_look_area.register_excluded_control(_restart_button)
		_restart_button.pressed.connect(_on_restart_button_pressed)
	if _end_main_menu_button != null:
		_touch_look_area.register_excluded_control(_end_main_menu_button)
		_end_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	if _pause_button != null:
		_touch_look_area.register_excluded_control(_pause_button)
		_pause_button.pressed.connect(_on_pause_button_pressed)
	if _resume_button != null:
		_touch_look_area.register_excluded_control(_resume_button)
		_resume_button.pressed.connect(_on_resume_button_pressed)
	if _pause_restart_button != null:
		_touch_look_area.register_excluded_control(_pause_restart_button)
		_pause_restart_button.pressed.connect(_on_restart_button_pressed)
	if _pause_main_menu_button != null:
		_touch_look_area.register_excluded_control(_pause_main_menu_button)
		_pause_main_menu_button.pressed.connect(_on_main_menu_button_pressed)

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


func _unhandled_input(event: InputEvent) -> void:
	if _pause_menu_visible and event.is_action_pressed(InputActions.RELEASE_MOUSE):
		resume_requested.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _vignette_flash > 0.0:
		_vignette_flash = maxf(_vignette_flash - delta * 2.1, 0.0)
	var base_pulse: float = 0.0
	if _vignette_downed:
		_vignette_pulse_time += delta * 5.2
		base_pulse = 0.45 + 0.25 * (0.5 + 0.5 * sin(_vignette_pulse_time))
	elif _vignette_low_hp_ratio < 0.35:
		_vignette_pulse_time += delta * 3.8
		var urgency: float = clampf((0.35 - _vignette_low_hp_ratio) / 0.35, 0.0, 1.0)
		base_pulse = (0.18 + 0.22 * (0.5 + 0.5 * sin(_vignette_pulse_time))) * (0.5 + 0.5 * urgency)
	else:
		_vignette_pulse_time = 0.0
	var target_intensity: float = maxf(_vignette_flash, base_pulse)
	if absf(target_intensity - _vignette_intensity) > 0.001:
		_vignette_intensity = target_intensity
		_apply_vignette_shader(_vignette_intensity)


func trigger_damage_vignette(strength: float = 0.85) -> void:
	_vignette_flash = maxf(_vignette_flash, clampf(strength, 0.0, 1.0))
	_vignette_intensity = maxf(_vignette_intensity, _vignette_flash)
	_apply_vignette_shader(_vignette_intensity)


func set_low_health_state(hp_ratio: float, is_downed: bool) -> void:
	_vignette_low_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
	_vignette_downed = is_downed
	if _vignette_downed:
		_vignette_intensity = maxf(_vignette_intensity, 0.45)
		_apply_vignette_shader(_vignette_intensity)
	elif _vignette_low_hp_ratio >= 0.35 and _vignette_flash <= 0.001:
		_vignette_intensity = 0.0
		_apply_vignette_shader(0.0)


func get_damage_vignette_intensity() -> float:
	return _vignette_intensity


func _apply_vignette_shader(value: float) -> void:
	if _damage_vignette == null:
		return
	var mat: ShaderMaterial = _damage_vignette.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("intensity", clampf(value, 0.0, 1.0))


func _exit_tree() -> void:
	_unbind_ability()
	_unbind_radio()
	_kill_feedback_tween()
	_kill_crosshair_tween()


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
	if _fire_button != null:
		_fire_button.disabled = locked
	if _reload_button != null:
		_reload_button.disabled = locked
	if _melee_button != null:
		_melee_button.disabled = locked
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


func flash_crosshair(hit_enemy: bool) -> void:
	if _crosshair_label == null:
		return
	_kill_crosshair_tween()
	_crosshair_label.text = "×" if hit_enemy else "+"
	_crosshair_label.modulate = Color(1.0, 0.25, 0.2, 1.0) if hit_enemy else Color(1.0, 0.88, 0.35, 1.0)
	_crosshair_tween = create_tween()
	_crosshair_tween.tween_interval(0.14)
	_crosshair_tween.tween_callback(func() -> void:
		if _crosshair_label != null and is_instance_valid(_crosshair_label):
			_crosshair_label.text = "+"
			_crosshair_label.modulate = Color(1.0, 1.0, 1.0, 0.85)
	)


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


func get_fire_button() -> Button:
	return _fire_button


func get_reload_button() -> Button:
	return _reload_button


func get_melee_button() -> Button:
	return _melee_button


func get_restart_button() -> Button:
	return _restart_button


func get_pause_button() -> Button:
	return _pause_button


func get_resume_button() -> Button:
	return _resume_button


func get_pause_restart_button() -> Button:
	return _pause_restart_button


func get_pause_main_menu_button() -> Button:
	return _pause_main_menu_button


func set_pause_menu_visible(visible_state: bool, keep_locked: bool = false) -> void:
	_pause_menu_visible = visible_state
	if _pause_panel != null:
		_pause_panel.visible = visible_state
	if _pause_button != null:
		_pause_button.disabled = visible_state or _mission_end_visible
	set_controls_locked(visible_state or _mission_end_visible or keep_locked)


func is_pause_menu_visible() -> bool:
	return _pause_menu_visible


func set_health_status(current_hp: float, max_hp: float, ally_downed_text: String = "") -> void:
	if _health_label == null:
		return
	var text: String = "HP: %d / %d" % [ceili(maxf(current_hp, 0.0)), int(roundf(max_hp))]
	if not ally_downed_text.is_empty():
		text += " | %s" % ally_downed_text
	_health_label.text = text
	var ratio: float = current_hp / maxf(max_hp, 1.0)
	if ratio > 0.5:
		_health_label.modulate = Color(0.48, 0.95, 0.56, 1.0)
	elif ratio > 0.25:
		_health_label.modulate = Color(1.0, 0.85, 0.28, 1.0)
	else:
		_health_label.modulate = Color(1.0, 0.32, 0.28, 1.0)


func set_ammo_status(mag_ammo: int, mag_capacity: int, reserve_ammo: int, is_reloading: bool) -> void:
	if _ammo_label == null:
		return
	if is_reloading:
		_ammo_label.text = "Патроны: перезарядка... (запас: %d)" % reserve_ammo
	else:
		_ammo_label.text = "Патроны: %d / %d (запас: %d)" % [mag_ammo, mag_capacity, reserve_ammo]


func set_objective_text(text: String) -> void:
	if _objective_label != null:
		_objective_label.text = text


func set_melee_highlighted(highlighted: bool) -> void:
	if _melee_button == null:
		return
	if highlighted:
		_melee_button.modulate = Color(1.0, 0.72, 0.32, 1.0)
		_melee_button.text = "[V] Удар / Оглушить"
	else:
		_melee_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_melee_button.text = "[V] Ближний бой"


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
	if _pause_panel != null:
		_pause_panel.visible = false
	_pause_menu_visible = false
	if _pause_button != null:
		_pause_button.disabled = true
	set_controls_locked(true)
	if _mission_end_panel != null:
		_mission_end_panel.visible = true
	if _end_title_label != null:
		_end_title_label.text = "МИССИЯ ПРОВАЛЕНА"
		_end_title_label.modulate = Color(1.0, 0.32, 0.28, 1.0)
	if _end_summary_label != null:
		_end_summary_label.text = reason
	show_feedback("МИССИЯ ПРОВАЛЕНА: %s" % reason, 0.0)


func show_mission_complete(is_silent: bool, primary_value: int, bonus_secured: bool, bonus_value: int) -> void:
	_mission_end_visible = true
	_mission_victory = true
	var style_text: String = "Тихо" if is_silent else "С боем"
	var bonus_text: String = "$%d" % bonus_value if bonus_secured else "Не взят"
	var total: int = primary_value + (bonus_value if bonus_secured else 0)
	_mission_summary_text = "Стиль: %s\nОсновная цель: $%d\nБонусный куш: %s\nИтого: $%d" % [
		style_text,
		primary_value,
		bonus_text,
		total,
	]
	if _pause_panel != null:
		_pause_panel.visible = false
	_pause_menu_visible = false
	if _pause_button != null:
		_pause_button.disabled = true
	set_controls_locked(true)
	if _mission_end_panel != null:
		_mission_end_panel.visible = true
	if _end_title_label != null:
		_end_title_label.text = "ОГРАБЛЕНИЕ ЗАВЕРШЕНО"
		_end_title_label.modulate = Color(0.35, 0.95, 0.55, 1.0)
	if _end_summary_label != null:
		_end_summary_label.text = _mission_summary_text
	show_feedback("Эвакуация успешна! (%s)" % style_text, 0.0)


func is_mission_end_visible() -> bool:
	return _mission_end_visible


func is_mission_victory() -> bool:
	return _mission_victory


func get_mission_summary_text() -> String:
	return _mission_summary_text


func bind_radio_manager(manager: RadioDialogueManager) -> void:
	_unbind_radio()
	_bound_radio = manager
	if _bound_radio != null and is_instance_valid(_bound_radio):
		_bound_radio.line_started.connect(_on_radio_line_started)
		_bound_radio.queue_completed.connect(_on_radio_queue_completed)


func show_radio_line(speaker_name: String, text: String, accent_color: Color) -> void:
	if _radio_panel == null:
		return
	_radio_panel.visible = true
	if _radio_speaker_label != null:
		_radio_speaker_label.text = "%s:" % speaker_name
		_radio_speaker_label.modulate = accent_color
	if _radio_text_label != null:
		_radio_text_label.text = text


func hide_radio_line() -> void:
	if _radio_panel != null:
		_radio_panel.visible = false


func is_radio_visible() -> bool:
	return _radio_panel != null and _radio_panel.visible


func get_radio_speaker_text() -> String:
	return _radio_speaker_label.text if _radio_speaker_label != null else ""


func get_radio_body_text() -> String:
	return _radio_text_label.text if _radio_text_label != null else ""


func _unbind_radio() -> void:
	if _bound_radio != null and is_instance_valid(_bound_radio):
		if _bound_radio.line_started.is_connected(_on_radio_line_started):
			_bound_radio.line_started.disconnect(_on_radio_line_started)
		if _bound_radio.queue_completed.is_connected(_on_radio_queue_completed):
			_bound_radio.queue_completed.disconnect(_on_radio_queue_completed)
	_bound_radio = null


func _on_radio_line_started(_speaker_id: StringName, speaker_name: String, text: String, accent_color: Color) -> void:
	show_radio_line(speaker_name, text, accent_color)


func _on_radio_queue_completed() -> void:
	hide_radio_line()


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


func _kill_crosshair_tween() -> void:
	if _crosshair_tween != null and _crosshair_tween.is_valid():
		_crosshair_tween.kill()
	_crosshair_tween = null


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


func _on_fire_button_pressed() -> void:
	fire_requested.emit()


func _on_reload_button_pressed() -> void:
	reload_requested.emit()


func _on_melee_button_pressed() -> void:
	melee_requested.emit()


func _on_restart_button_pressed() -> void:
	restart_requested.emit()


func _on_pause_button_pressed() -> void:
	pause_requested.emit()


func _on_resume_button_pressed() -> void:
	resume_requested.emit()


func _on_main_menu_button_pressed() -> void:
	main_menu_requested.emit()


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

