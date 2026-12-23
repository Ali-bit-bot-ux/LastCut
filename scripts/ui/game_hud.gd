class_name GameHUD
extends CanvasLayer

signal switch_requested()
signal ability_requested()
signal interact_requested()
signal fire_requested()
## Every frame while the touch fire button is held down.
signal fire_held()
signal reload_requested()
signal melee_requested()
signal jump_requested()
signal crouch_requested()
signal lean_requested(direction: int)
signal partner_order_requested()
signal restart_requested()
signal pause_requested()
signal resume_requested()
signal main_menu_requested()
signal next_chapter_requested()
signal map_toggled(is_open: bool)
signal move_vector_changed(vec: Vector2)
signal look_delta_received(delta: Vector2)
signal touch_hud_toggled(enabled: bool)

@export var auto_detect_touch: bool = true
@export var force_touch_hud_on_pc: bool = false
@export var show_debug_stats: bool = false
@export var hide_pc_hotkeys: bool = false

@onready var _character_name_label: Label = $RootControl/TopLeftPanel/VBox/CharacterNameLabel as Label
@onready var _stats_label: Label = $RootControl/TopLeftPanel/VBox/StatsLabel as Label
@onready var _ability_status_label: Label = $RootControl/TopLeftPanel/VBox/AbilityStatusLabel as Label
@onready var _partner_status_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/PartnerStatusLabel") as Label
@onready var _health_bar: ProgressBar = get_node_or_null("RootControl/TopLeftPanel/VBox/HealthBar") as ProgressBar
@onready var _health_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/HealthLabel") as Label
@onready var _ammo_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/MetaHBox/AmmoLabel") as Label
@onready var _alert_status_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/MetaHBox/AlertStatusLabel") as Label
@onready var _objective_label: Label = get_node_or_null("RootControl/TopLeftPanel/VBox/ObjectiveLabel") as Label
@onready var _controls_hint_label: Label = get_node_or_null("RootControl/ControlsHintLabel") as Label
@onready var _feedback_label: Label = $RootControl/FeedbackLabel as Label
@onready var _countdown_label: Label = get_node_or_null("RootControl/CountdownLabel") as Label
@onready var _crosshair_label: Label = get_node_or_null("RootControl/CrosshairLabel") as Label
@onready var _damage_vignette: ColorRect = get_node_or_null("RootControl/DamageVignette") as ColorRect
@onready var _radio_panel: PanelContainer = get_node_or_null("RootControl/RadioPanel") as PanelContainer
@onready var _radio_speaker_label: Label = get_node_or_null("RootControl/RadioPanel/Margin/HBox/RadioSpeakerLabel") as Label
@onready var _radio_text_label: Label = get_node_or_null("RootControl/RadioPanel/Margin/HBox/RadioTextLabel") as Label
@onready var _interaction_prompt_label: Label = $RootControl/InteractionPromptLabel as Label
@onready var _toggle_touch_button: Button = $RootControl/ToggleTouchHudButton as Button
@onready var _map_button: TouchActionButton = get_node_or_null("RootControl/MapButton") as TouchActionButton
@onready var _pause_button: TouchActionButton = get_node_or_null("RootControl/PauseButton") as TouchActionButton
@onready var _map_overlay_panel: PanelContainer = get_node_or_null("RootControl/MapOverlayPanel") as PanelContainer
@onready var _tactical_map_overlay: TacticalMapOverlay = get_node_or_null("RootControl/MapOverlayPanel/Margin/VBox/TacticalMapOverlay") as TacticalMapOverlay
@onready var _map_title_label: Label = get_node_or_null("RootControl/MapOverlayPanel/Margin/VBox/Header/MapTitleLabel") as Label
@onready var _close_map_button: TouchActionButton = get_node_or_null("RootControl/MapOverlayPanel/Margin/VBox/Header/CloseMapButton") as TouchActionButton
@onready var _touch_joystick: TouchJoystick = $RootControl/TouchJoystick as TouchJoystick
@onready var _touch_look_area: TouchLookArea = $RootControl/TouchLookArea as TouchLookArea
@onready var _action_buttons: Control = get_node_or_null("RootControl/ActionButtons") as Control
@onready var _interact_button: TouchActionButton = $RootControl/ActionButtons/InteractButton as TouchActionButton
@onready var _switch_button: TouchActionButton = $RootControl/ActionButtons/SwitchCharacterButton as TouchActionButton
@onready var _ability_button: TouchActionButton = $RootControl/ActionButtons/AbilityButton as TouchActionButton
@onready var _combat_buttons: Control = get_node_or_null("RootControl/CombatButtons") as Control
@onready var _fire_button: TouchActionButton = get_node_or_null("RootControl/CombatButtons/FireButton") as TouchActionButton
@onready var _reload_button: TouchActionButton = get_node_or_null("RootControl/CombatButtons/ReloadButton") as TouchActionButton
@onready var _melee_button: TouchActionButton = get_node_or_null("RootControl/CombatButtons/MeleeButton") as TouchActionButton
@onready var _movement_buttons: Control = get_node_or_null("RootControl/MovementButtons") as Control
@onready var _partner_order_button: TouchActionButton = get_node_or_null("RootControl/MovementButtons/PartnerOrderButton") as TouchActionButton
@onready var _jump_button: TouchActionButton = get_node_or_null("RootControl/MovementButtons/JumpButton") as TouchActionButton
@onready var _crouch_button: TouchActionButton = get_node_or_null("RootControl/MovementButtons/CrouchButton") as TouchActionButton
@onready var _lean_buttons: Control = get_node_or_null("RootControl/LeanButtons") as Control
@onready var _lean_left_button: TouchActionButton = get_node_or_null("RootControl/LeanButtons/LeanLeftButton") as TouchActionButton
@onready var _lean_right_button: TouchActionButton = get_node_or_null("RootControl/LeanButtons/LeanRightButton") as TouchActionButton
@onready var _mission_end_panel: PanelContainer = get_node_or_null("RootControl/MissionEndPanel") as PanelContainer
@onready var _end_title_label: Label = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndTitleLabel") as Label
@onready var _end_summary_label: Label = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndSummaryLabel") as Label
@onready var _next_chapter_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/NextChapterButton") as Button
@onready var _restart_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/RestartButton") as Button
@onready var _end_main_menu_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EndMainMenuButton") as Button
@onready var _pause_panel: PanelContainer = get_node_or_null("RootControl/PausePanel") as PanelContainer
@onready var _resume_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/ResumeButton") as Button
@onready var _pause_restart_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/PauseRestartButton") as Button
@onready var _pause_settings_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/PauseSettingsButton") as Button
@onready var _equipment_button: Button = get_node_or_null("RootControl/MissionEndPanel/Margin/VBox/EquipmentButton") as Button
@onready var _equipment_panel: EquipmentPanel = get_node_or_null("RootControl/EquipmentPanel") as EquipmentPanel
@onready var _settings_panel: SettingsPanel = get_node_or_null("RootControl/SettingsPanel") as SettingsPanel
@onready var _pause_main_menu_button: Button = get_node_or_null("RootControl/PausePanel/Margin/VBox/PauseMainMenuButton") as Button

var _touch_controls: TouchControls = null
var _touch_hud_enabled: bool = false
var _controls_locked: bool = false
var _has_interaction_target: bool = false
var _ability_highlighted: bool = false
var _ability_hint_text: String = ""
var _mission_end_visible: bool = false
var _mission_victory: bool = false
var _mission_summary_text: String = ""
var _pause_menu_visible: bool = false
var _map_visible: bool = false
var _melee_highlighted: bool = false
var _crouch_active: bool = false
var _active_lean: int = 0
var _partner_status_text: String = ""
var _partner_is_hold: bool = false
var _partner_in_combat: bool = false
var _partner_is_downed: bool = false
var _hp_fill_style: StyleBoxFlat = null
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
	_touch_look_area.register_excluded_control(_toggle_touch_button)
	if _fire_button != null:
		_fire_button.pressed.connect(_on_fire_button_pressed)
		_fire_button.held.connect(_on_fire_button_held)
		_fire_button.look_dragged.connect(_on_look_dragged)
	_interact_button.look_dragged.connect(_on_look_dragged)
	if _reload_button != null:
		_reload_button.pressed.connect(_on_reload_button_pressed)
	if _melee_button != null:
		_melee_button.pressed.connect(_on_melee_button_pressed)
	if _partner_order_button != null:
		_partner_order_button.pressed.connect(_on_partner_order_button_pressed)
	if _jump_button != null:
		_jump_button.pressed.connect(_on_jump_button_pressed)
	if _crouch_button != null:
		_crouch_button.pressed.connect(_on_crouch_button_pressed)
	if _lean_left_button != null:
		_lean_left_button.pressed.connect(_on_lean_button_pressed.bind(-1))
	if _lean_right_button != null:
		_lean_right_button.pressed.connect(_on_lean_button_pressed.bind(1))
	if _next_chapter_button != null:
		_touch_look_area.register_excluded_control(_next_chapter_button)
		_next_chapter_button.pressed.connect(_on_next_chapter_button_pressed)
	if _restart_button != null:
		_touch_look_area.register_excluded_control(_restart_button)
		_restart_button.pressed.connect(_on_restart_button_pressed)
	if _end_main_menu_button != null:
		_touch_look_area.register_excluded_control(_end_main_menu_button)
		_end_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	if _pause_button != null:
		_touch_look_area.register_excluded_control(_pause_button)
		_pause_button.pressed.connect(_on_pause_button_pressed)
	if _map_button != null:
		_touch_look_area.register_excluded_control(_map_button)
		_map_button.pressed.connect(_on_map_button_pressed)
	if _close_map_button != null:
		_touch_look_area.register_excluded_control(_close_map_button)
		_close_map_button.pressed.connect(_on_close_map_button_pressed)
	if _resume_button != null:
		_touch_look_area.register_excluded_control(_resume_button)
		_resume_button.pressed.connect(_on_resume_button_pressed)
	if _pause_restart_button != null:
		_touch_look_area.register_excluded_control(_pause_restart_button)
		_pause_restart_button.pressed.connect(_on_restart_button_pressed)
	if _pause_settings_button != null and _settings_panel != null:
		_touch_look_area.register_excluded_control(_pause_settings_button)
		_pause_settings_button.pressed.connect(_settings_panel.open)
	if _equipment_button != null and _equipment_panel != null:
		_touch_look_area.register_excluded_control(_equipment_button)
		_equipment_button.pressed.connect(_equipment_panel.open)
	if _pause_main_menu_button != null:
		_touch_look_area.register_excluded_control(_pause_main_menu_button)
		_pause_main_menu_button.pressed.connect(_on_main_menu_button_pressed)

	_touch_joystick.joystick_updated.connect(_on_joystick_updated)
	_touch_look_area.look_dragged.connect(_on_look_dragged)
	_interact_button.pressed.connect(_on_interact_button_pressed)
	_switch_button.pressed.connect(_on_switch_button_pressed)
	_ability_button.pressed.connect(_on_ability_button_pressed)
	_toggle_touch_button.pressed.connect(_on_toggle_touch_button_pressed)

	if _health_bar != null:
		var existing_fill: StyleBox = _health_bar.get_theme_stylebox("fill")
		if existing_fill is StyleBoxFlat:
			_hp_fill_style = (existing_fill as StyleBoxFlat).duplicate() as StyleBoxFlat
			_health_bar.add_theme_stylebox_override("fill", _hp_fill_style)

	_setup_touch_controls()
	var detected_touch: bool = false
	if auto_detect_touch:
		detected_touch = OS.has_feature("android") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	var is_mobile_os: bool = OS.has_feature("android") or OS.has_feature("mobile")
	set_show_debug_stats(show_debug_stats)
	set_hide_pc_hotkeys(hide_pc_hotkeys or is_mobile_os)
	# On a phone there is nothing to switch to.
	_toggle_touch_button.visible = not is_mobile_os
	set_touch_hud_enabled(force_touch_hud_on_pc or detected_touch)
	set_alert_status(0)


func _setup_touch_controls() -> void:
	_touch_controls = TouchControls.new()
	_touch_controls.name = "TouchControls"
	add_child(_touch_controls)
	_touch_controls.setup($RootControl as Control, _touch_joystick, _touch_look_area, {
		TouchLayout.FIRE: _fire_button,
		TouchLayout.JUMP: _jump_button,
		TouchLayout.CROUCH: _crouch_button,
		TouchLayout.RELOAD: _reload_button,
		TouchLayout.MELEE: _melee_button,
		TouchLayout.INTERACT: _interact_button,
		TouchLayout.ABILITY: _ability_button,
		TouchLayout.SWITCH: _switch_button,
		TouchLayout.PARTNER: _partner_order_button,
		TouchLayout.LEAN_LEFT: _lean_left_button,
		TouchLayout.LEAN_RIGHT: _lean_right_button,
	})
	_touch_controls.pin([$RootControl/TopLeftPanel as Control, _map_button, _pause_button, _toggle_touch_button])
	_touch_controls.center_captions([_radio_panel, _interaction_prompt_label])
	_touch_controls.add_text_buttons([_map_button, _pause_button, _close_map_button])
	_touch_controls.cover_with(_map_overlay_panel)


func get_touch_buttons() -> Array[TouchActionButton]:
	return _touch_controls.get_buttons()


## Margins hidden by a notch, in pixels of the interface.
func set_safe_insets(left: float, right: float) -> void:
	_touch_controls.set_safe_insets(left, right)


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
		_character_name_label.text = profile.display_name
		_stats_label.text = "Скорость: %.1f | Шум: %.2f | Стаб.: %.2f | Ближний: %.0f | HP: %.0f" % [
			profile.move_speed,
			profile.noise_level,
			profile.aim_stability,
			profile.melee_damage,
			profile.max_health,
		]
	else:
		_character_name_label.text = "—"
		_stats_label.text = ""

	_bound_ability = ability
	if _bound_ability != null and is_instance_valid(_bound_ability):
		_bound_ability.state_changed.connect(_on_ability_state_changed)
		_bound_ability.availability_changed.connect(_on_ability_availability_changed)
		_bound_ability.feedback_triggered.connect(_on_ability_feedback_triggered)
		_apply_ability_availability(_bound_ability.is_target_available(), _bound_ability.get_availability_hint())
	else:
		_apply_ability_availability(false, "")
		_ability_button.text = _format_hotkey_label("Q", "Способность")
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
	_touch_controls.set_touch_mode(enabled)
	_update_controls_hint()
	if _movement_buttons != null:
		_movement_buttons.visible = enabled
	if _combat_buttons != null:
		_combat_buttons.visible = enabled
	if _action_buttons != null:
		_action_buttons.visible = enabled
	if _lean_buttons != null:
		_lean_buttons.visible = enabled
	if _toggle_touch_button != null:
		_toggle_touch_button.text = _format_hotkey_label("F1", "Тач-HUD: %s" % ("ВКЛ" if enabled else "ВЫКЛ"))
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
	if _partner_order_button != null:
		_partner_order_button.disabled = locked or _partner_is_downed
	if _jump_button != null:
		_jump_button.disabled = locked
	if _crouch_button != null:
		_crouch_button.disabled = locked
	if _lean_left_button != null:
		_lean_left_button.disabled = locked
	if _lean_right_button != null:
		_lean_right_button.disabled = locked
	if _map_button != null:
		_map_button.disabled = locked or _pause_menu_visible or _mission_end_visible
	if _touch_joystick != null:
		_touch_joystick.set_locked(locked)
	if _touch_look_area != null:
		_touch_look_area.set_locked(locked)
	if locked:
		_touch_controls.release_all()
	for button: TouchActionButton in get_touch_buttons():
		button.queue_redraw()


func set_interaction_prompt(text: String, has_target: bool) -> void:
	_has_interaction_target = has_target
	var display_text: String = _strip_leading_hotkey(text) if hide_pc_hotkeys else text
	if _interaction_prompt_label != null:
		_interaction_prompt_label.text = display_text
		_interaction_prompt_label.visible = not display_text.is_empty()
	if _interact_button != null:
		_interact_button.disabled = _controls_locked or not has_target
		_interact_button.caption = _get_verb(text) if has_target else ""


func set_show_debug_stats(enabled: bool) -> void:
	show_debug_stats = enabled
	if _stats_label != null:
		_stats_label.visible = enabled


func is_debug_stats_visible() -> bool:
	return _stats_label != null and _stats_label.visible


func set_hide_pc_hotkeys(hidden: bool) -> void:
	hide_pc_hotkeys = hidden
	_update_controls_hint()
	_refresh_button_labels()


func _update_controls_hint() -> void:
	if _controls_hint_label != null:
		_controls_hint_label.visible = not hide_pc_hotkeys and not _touch_hud_enabled


func are_pc_hotkeys_hidden() -> bool:
	return hide_pc_hotkeys


func set_alert_status(level: int) -> void:
	if _alert_status_label == null:
		return
	match level:
		2:
			_alert_status_label.text = "■ ТРЕВОГА"
			_alert_status_label.modulate = Color(1.0, 0.28, 0.24, 1.0)
		1:
			_alert_status_label.text = "▲ ПОДОЗРЕНИЕ"
			_alert_status_label.modulate = Color(1.0, 0.82, 0.24, 1.0)
		_:
			_alert_status_label.text = "● СКРЫТНО"
			_alert_status_label.modulate = Color(0.45, 0.88, 0.62, 1.0)


func get_alert_status_text() -> String:
	return _alert_status_label.text if _alert_status_label != null else ""


func get_health_bar() -> ProgressBar:
	return _health_bar


func get_ammo_text() -> String:
	return _ammo_label.text if _ammo_label != null else ""


func get_map_button() -> Button:
	return _map_button


func get_tactical_map_overlay() -> TacticalMapOverlay:
	return _tactical_map_overlay


func set_tactical_map_visible(visible_state: bool) -> void:
	if visible_state and (_pause_menu_visible or _mission_end_visible):
		return
	_map_visible = visible_state
	if _map_overlay_panel != null:
		_map_overlay_panel.visible = visible_state
	map_toggled.emit(visible_state)


func set_map_title(location: String) -> void:
	if _map_title_label != null:
		_map_title_label.text = "ПЛАН ОБЪЕКТА — %s" % location.to_upper()


func get_map_title() -> String:
	return _map_title_label.text if _map_title_label != null else ""


func toggle_tactical_map() -> void:
	set_tactical_map_visible(not _map_visible)


func is_tactical_map_visible() -> bool:
	return _map_visible


func update_tactical_map(data: Dictionary) -> void:
	if _tactical_map_overlay != null:
		_tactical_map_overlay.set_map_data(data)


func _format_hotkey_label(key_label: String, action_label: String) -> String:
	if hide_pc_hotkeys:
		return action_label
	return "[%s] %s" % [key_label, action_label]


func _strip_leading_hotkey(text: String) -> String:
	if text.begins_with("["):
		var close_idx: int = text.find("]")
		if close_idx != -1 and close_idx + 1 < text.length():
			return text.substr(close_idx + 1).strip_edges()
	return text


## "[E] Взломать: Серверная" -> "Взломать".
func _get_verb(prompt: String) -> String:
	return _strip_leading_hotkey(prompt).get_slice(" ", 0).trim_suffix(":").trim_suffix(",")


func _refresh_button_labels() -> void:
	if _fire_button != null:
		_fire_button.text = _format_hotkey_label("LMB", "Огонь")
	if _reload_button != null:
		_reload_button.text = _format_hotkey_label("R", "Перезарядка")
	if _interact_button != null:
		_interact_button.text = _format_hotkey_label("E", "Взаимодействовать")
	if _switch_button != null:
		_switch_button.text = _format_hotkey_label("TAB", "Сменить персонажа")
	if _pause_button != null:
		_pause_button.text = _format_hotkey_label("ESC", "Пауза")
	if _map_button != null:
		_map_button.text = _format_hotkey_label("M", "План")
	if _partner_order_button != null:
		_partner_order_button.text = _format_hotkey_label("G", "Ждать" if _partner_is_hold else "За мной")
	if _jump_button != null:
		_jump_button.text = _format_hotkey_label("SPACE", "Прыжок")
	if _crouch_button != null:
		_crouch_button.text = _format_hotkey_label("C", "Присед: ВКЛ" if _crouch_active else "Присед")
	if _lean_left_button != null:
		_lean_left_button.text = _format_hotkey_label("Z", "◄ Наклон")
	if _lean_right_button != null:
		_lean_right_button.text = _format_hotkey_label("X", "Наклон ►")
	if _toggle_touch_button != null:
		_toggle_touch_button.text = _format_hotkey_label("F1", "Тач-HUD: %s" % ("ВКЛ" if _touch_hud_enabled else "ВЫКЛ"))
	set_melee_highlighted(_melee_highlighted)
	_apply_ability_availability(_ability_highlighted, _ability_hint_text)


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


func get_partner_order_button() -> Button:
	return _partner_order_button


func get_partner_status_text() -> String:
	return _partner_status_label.text if _partner_status_label != null else ""


func set_partner_status(status_text: String, is_hold: bool, in_combat: bool = false, is_downed: bool = false) -> void:
	if (
		_partner_status_text == status_text
		and _partner_is_hold == is_hold
		and _partner_in_combat == in_combat
		and _partner_is_downed == is_downed
	):
		return
	_partner_status_text = status_text
	_partner_is_hold = is_hold
	_partner_in_combat = in_combat
	_partner_is_downed = is_downed

	if _partner_status_label != null:
		_partner_status_label.text = status_text
		if is_downed:
			_partner_status_label.modulate = Color(1.0, 0.36, 0.32, 1.0)
		elif in_combat:
			_partner_status_label.modulate = Color(1.0, 0.56, 0.28, 1.0)
		elif is_hold:
			_partner_status_label.modulate = Color(1.0, 0.85, 0.34, 1.0)
		else:
			_partner_status_label.modulate = Color(0.68, 0.88, 1.0, 0.94)

	if _partner_order_button != null:
		_partner_order_button.disabled = _controls_locked or is_downed
		_partner_order_button.text = _format_hotkey_label("G", "Ждать" if is_hold else "За мной")
		_partner_order_button.modulate = Color(1.0, 0.88, 0.48, 1.0) if is_hold else Color(1.0, 1.0, 1.0, 1.0)
		_partner_order_button.set_icon(TouchIcons.HOLD if is_hold else TouchIcons.FOLLOW)
		_partner_order_button.caption = "Ждать" if is_hold else "За мной"


func get_jump_button() -> Button:
	return _jump_button


func get_crouch_button() -> Button:
	return _crouch_button


func set_crouch_active(active: bool) -> void:
	if _crouch_active == active:
		return
	_crouch_active = active
	if _crouch_button != null:
		_crouch_button.text = _format_hotkey_label("C", "Присед: ВКЛ" if active else "Присед")
		_crouch_button.modulate = Color(0.65, 0.92, 1.0, 1.0) if active else Color(1.0, 1.0, 1.0, 1.0)
		_crouch_button.set_active_look(active)


func get_lean_left_button() -> Button:
	return _lean_left_button


func get_lean_right_button() -> Button:
	return _lean_right_button


func get_active_lean() -> int:
	return _active_lean


func set_lean_active(direction: int) -> void:
	if _active_lean == direction:
		return
	_active_lean = direction
	var active_color: Color = Color(0.65, 0.92, 1.0, 1.0)
	if _lean_left_button != null:
		_lean_left_button.modulate = active_color if direction < 0 else Color.WHITE
		_lean_left_button.set_active_look(direction < 0)
	if _lean_right_button != null:
		_lean_right_button.modulate = active_color if direction > 0 else Color.WHITE
		_lean_right_button.set_active_look(direction > 0)


func get_restart_button() -> Button:
	return _restart_button


func get_pause_button() -> Button:
	return _pause_button


func get_resume_button() -> Button:
	return _resume_button


func get_pause_restart_button() -> Button:
	return _pause_restart_button


func get_pause_settings_button() -> Button:
	return _pause_settings_button


func get_settings_panel() -> SettingsPanel:
	return _settings_panel


func get_equipment_button() -> Button:
	return _equipment_button


func get_equipment_panel() -> EquipmentPanel:
	return _equipment_panel


func get_pause_main_menu_button() -> Button:
	return _pause_main_menu_button


func set_pause_menu_visible(visible_state: bool, keep_locked: bool = false) -> void:
	_pause_menu_visible = visible_state
	if visible_state and _map_visible:
		set_tactical_map_visible(false)
	if _pause_panel != null:
		_pause_panel.visible = visible_state
	if not visible_state and _settings_panel != null:
		_settings_panel.close()
	if _pause_button != null:
		_pause_button.disabled = visible_state or _mission_end_visible
	if _map_button != null:
		_map_button.disabled = visible_state or _mission_end_visible or keep_locked
	set_controls_locked(visible_state or _mission_end_visible or keep_locked)


func is_pause_menu_visible() -> bool:
	return _pause_menu_visible


func set_health_status(current_hp: float, max_hp: float, ally_downed_text: String = "") -> void:
	var clamped_hp: float = maxf(current_hp, 0.0)
	var safe_max: float = maxf(max_hp, 1.0)
	var ratio: float = clampf(clamped_hp / safe_max, 0.0, 1.0)
	if _health_bar != null:
		_health_bar.max_value = safe_max
		_health_bar.value = clamped_hp
		var fill_color: Color = Color(0.42, 0.88, 0.56, 1.0)
		if ratio <= 0.25:
			fill_color = Color(0.95, 0.24, 0.2, 1.0)
		elif ratio <= 0.5:
			fill_color = Color(1.0, 0.82, 0.24, 1.0)
		if _hp_fill_style != null:
			_hp_fill_style.bg_color = fill_color
		else:
			_health_bar.modulate = fill_color
	if _health_label == null:
		return
	var text: String = "HP %d / %d" % [ceili(clamped_hp), int(roundf(safe_max))]
	if not ally_downed_text.is_empty():
		text += "  •  %s" % ally_downed_text
	_health_label.text = text
	if ratio > 0.5:
		_health_label.modulate = Color(0.72, 0.94, 0.78, 0.95)
	elif ratio > 0.25:
		_health_label.modulate = Color(1.0, 0.85, 0.28, 1.0)
	else:
		_health_label.modulate = Color(1.0, 0.32, 0.28, 1.0)


func set_ammo_status(mag_ammo: int, _mag_capacity: int, reserve_ammo: int, is_reloading: bool) -> void:
	if _ammo_label == null:
		return
	if is_reloading:
		_ammo_label.text = "… / %d" % reserve_ammo
	else:
		_ammo_label.text = "%d / %d" % [mag_ammo, reserve_ammo]
	if _reload_button != null:
		# The rounds left are where the thumb is, not only in the corner.
		_reload_button.caption = "…" if is_reloading else "%d/%d" % [mag_ammo, reserve_ammo]


func set_objective_text(text: String) -> void:
	if _objective_label != null:
		_objective_label.text = text


## Shows "ПОДПИСЬ 1:05". A negative number of seconds hides the countdown.
func set_countdown(caption: String, seconds_left: float, color: Color = Color(1.0, 0.42, 0.34)) -> void:
	if _countdown_label == null:
		return
	_countdown_label.visible = seconds_left >= 0.0
	if not _countdown_label.visible:
		return
	var whole: int = ceili(seconds_left)
	_countdown_label.text = "%s %d:%02d" % [caption, floori(float(whole) / 60.0), whole % 60]
	_countdown_label.add_theme_color_override("font_color", color)


func hide_countdown() -> void:
	set_countdown("", -1.0)


func get_countdown_text() -> String:
	return _countdown_label.text if _countdown_label != null and _countdown_label.visible else ""


func set_melee_highlighted(highlighted: bool) -> void:
	_melee_highlighted = highlighted
	if _melee_button == null:
		return
	_melee_button.set_active_look(highlighted)
	if highlighted:
		_melee_button.modulate = Color(1.0, 0.72, 0.32, 1.0)
		_melee_button.text = _format_hotkey_label("V", "Удар / Оглушить")
	else:
		_melee_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_melee_button.text = _format_hotkey_label("V", "Ближний бой")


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
	if _map_visible:
		set_tactical_map_visible(false)
	if _pause_panel != null:
		_pause_panel.visible = false
	_pause_menu_visible = false
	if _pause_button != null:
		_pause_button.disabled = true
	if _map_button != null:
		_map_button.disabled = true
	set_controls_locked(true)
	if _mission_end_panel != null:
		_mission_end_panel.visible = true
	if _end_title_label != null:
		_end_title_label.text = "МИССИЯ ПРОВАЛЕНА"
		_end_title_label.modulate = Color(1.0, 0.32, 0.28, 1.0)
	if _end_summary_label != null:
		_end_summary_label.text = reason
	show_feedback("МИССИЯ ПРОВАЛЕНА: %s" % reason, 0.0)


func get_next_chapter_button() -> Button:
	return _next_chapter_button


## Empty title hides the button.
func set_next_chapter_title(title: String) -> void:
	if _next_chapter_button == null:
		return
	_next_chapter_button.visible = not title.is_empty()
	_next_chapter_button.text = "Следующая глава: %s" % title


## `campaign_cash` below zero means the run is not part of the campaign.
func show_mission_complete(
	is_silent: bool, primary_value: int, bonus_secured: bool, bonus_value: int,
	campaign_cash: int = -1, title: String = "ОГРАБЛЕНИЕ ЗАВЕРШЕНО"
) -> void:
	_mission_end_visible = true
	_mission_victory = true
	var style_text: String = "Тихо" if is_silent else "С боем"
	var bonus_text: String = "$%d" % bonus_value if bonus_secured else "Не взят"
	var total: int = primary_value + (bonus_value if bonus_secured else 0)
	var primary_text: String = "$%d" % primary_value if primary_value > 0 else "Выполнена"
	_mission_summary_text = "Стиль: %s\nОсновная цель: %s\nБонусный куш: %s\nИтого: $%d" % [
		style_text,
		primary_text,
		bonus_text,
		total,
	]
	if _equipment_button != null:
		_equipment_button.visible = campaign_cash >= 0
	if campaign_cash >= 0:
		_mission_summary_text += "\nВсего в кампании: $%d" % campaign_cash
	if _map_visible:
		set_tactical_map_visible(false)
	if _pause_panel != null:
		_pause_panel.visible = false
	_pause_menu_visible = false
	if _pause_button != null:
		_pause_button.disabled = true
	if _map_button != null:
		_map_button.disabled = true
	set_controls_locked(true)
	if _mission_end_panel != null:
		_mission_end_panel.visible = true
	if _end_title_label != null:
		_end_title_label.text = title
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
	if not _controls_locked:
		look_delta_received.emit(relative)


func _on_interact_button_pressed() -> void:
	interact_requested.emit()


func _on_switch_button_pressed() -> void:
	switch_requested.emit()


func _on_ability_button_pressed() -> void:
	ability_requested.emit()


func _on_fire_button_pressed() -> void:
	fire_requested.emit()


func _on_fire_button_held() -> void:
	fire_held.emit()


func _on_reload_button_pressed() -> void:
	reload_requested.emit()


func _on_melee_button_pressed() -> void:
	melee_requested.emit()


func _on_jump_button_pressed() -> void:
	jump_requested.emit()


func _on_crouch_button_pressed() -> void:
	crouch_requested.emit()


func _on_lean_button_pressed(direction: int) -> void:
	lean_requested.emit(direction)


func _on_partner_order_button_pressed() -> void:
	partner_order_requested.emit()


func _on_restart_button_pressed() -> void:
	restart_requested.emit()


func _on_next_chapter_button_pressed() -> void:
	next_chapter_requested.emit()


func _on_pause_button_pressed() -> void:
	pause_requested.emit()


func _on_map_button_pressed() -> void:
	toggle_tactical_map()


func _on_close_map_button_pressed() -> void:
	set_tactical_map_visible(false)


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
			var label_body: String = "%s — %s" % [abil_name, hint_text] if not hint_text.is_empty() else abil_name
			_ability_button.text = _format_hotkey_label("Q", label_body)
		else:
			_ability_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
			var abil_name: String = _bound_ability.get_ability_name() if _bound_ability != null else "Способность"
			_ability_button.text = _format_hotkey_label("Q", abil_name)
		_ability_button.set_active_look(is_available)
		_ability_button.set_icon(TouchIcons.TALK if _bound_ability is BluffAbility else TouchIcons.EYE)
		_ability_button.caption = "Блеф" if _bound_ability is BluffAbility else "Расчёт"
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

