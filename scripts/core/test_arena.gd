class_name TestArena
extends Node3D

signal mission_failed(reason: String)

@onready var _world_environment: WorldEnvironment = $WorldEnvironment as WorldEnvironment
@onready var _switcher: CharacterSwitcher = $CharacterSwitcher as CharacterSwitcher
@onready var _hud: GameHUD = $GameHUD as GameHUD
@onready var _operative_one: PlayerCharacter = $Operatives/OperativeOne as PlayerCharacter
@onready var _operative_two: PlayerCharacter = $Operatives/OperativeTwo as PlayerCharacter
@onready var _navigation_region: NavigationRegion3D = get_node_or_null("NavigationRegion3D") as NavigationRegion3D
@onready var _guard: GuardAI = get_node_or_null("Guard") as GuardAI
@onready var _electric_panel: ElectricPanelInteractable = get_node_or_null("Interactables/ElectricPanel") as ElectricPanelInteractable
@onready var _security_camera: SecurityCameraProp = get_node_or_null("Interactables/SecurityCamera") as SecurityCameraProp
@onready var _jammed_door: JammedDoorInteractable = get_node_or_null("Interactables/JammedDoor") as JammedDoorInteractable
@onready var _target_case: TargetCaseInteractable = get_node_or_null("Interactables/TargetCase") as TargetCaseInteractable

var _is_headless: bool = false
var _mission_ended: bool = false


func _ready() -> void:
	InputActions.ensure_registered()
	_is_headless = DisplayServer.get_name() == "headless"

	if _operative_one != null:
		_operative_one.set_world_environment(_world_environment)
		if _operative_one.profile != null and _operative_one.get_ability() == null:
			_operative_one.apply_profile(_operative_one.profile, _world_environment)
	if _operative_two != null:
		_operative_two.set_world_environment(_world_environment)
		if _operative_two.profile != null and _operative_two.get_ability() == null:
			_operative_two.apply_profile(_operative_two.profile, _world_environment)

	_hud.switch_requested.connect(_on_switch_requested)
	_hud.ability_requested.connect(_on_ability_requested)
	_hud.interact_requested.connect(_on_interact_requested)
	_hud.move_vector_changed.connect(_on_move_vector_changed)
	_hud.look_delta_received.connect(_on_look_delta_received)
	_hud.touch_hud_toggled.connect(_on_touch_hud_toggled)

	_switcher.switch_started.connect(_on_switch_started)
	_switcher.switch_completed.connect(_on_switch_completed)

	_wire_interactable_feedback(_electric_panel)
	_wire_interactable_feedback(_jammed_door)
	_wire_interactable_feedback(_target_case)

	if _jammed_door != null:
		_jammed_door.interacted.connect(_on_jammed_door_opened)
	if _target_case != null:
		_target_case.objective_secured.connect(_on_objective_secured)
	if _guard != null:
		_guard.alert_triggered.connect(_on_guard_alert_triggered)

	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			op.downed_entered.connect(_on_operative_downed)
			op.revived_completed.connect(_on_operative_revived)
			op.bleedout_expired.connect(_on_operative_bleedout_expired)

	var roster: Array[PlayerCharacter] = [_operative_one, _operative_two]
	_switcher.setup(roster, 0)

	if not _is_headless and not _hud.is_touch_hud_enabled():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_setup_navigation.call_deferred()


func _process(_delta: float) -> void:
	if _hud == null or _switcher == null:
		return
	if _switcher.is_transitioning():
		_hud.set_interaction_prompt("", false)
		return

	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char == null:
		_hud.set_interaction_prompt("", false)
		return

	var focused: Interactable = active_char.find_focused_interactable()
	var revivable: PlayerCharacter = active_char.find_revivable_teammate()
	if revivable != null:
		_hud.set_interaction_prompt(active_char.get_revive_prompt_text(revivable), true)
	elif focused != null:
		_hud.set_interaction_prompt(focused.get_prompt_text(active_char), true)
	else:
		_hud.set_interaction_prompt("", false)


func _exit_tree() -> void:
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_TOUCH_HUD):
		_hud.toggle_touch_hud()
		return

	if event.is_action_pressed(InputActions.RELEASE_MOUSE):
		if not _is_headless:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return

	if event.is_action_pressed(InputActions.SWITCH_CHARACTER):
		_on_switch_requested()
		return

	if event.is_action_pressed(InputActions.USE_ABILITY):
		_on_ability_requested()
		return

	if event.is_action_pressed(InputActions.INTERACT):
		_on_interact_requested()
		return

	if _switcher.is_transitioning():
		return

	if event is InputEventMouseButton and not _hud.is_touch_hud_enabled() and not _is_headless:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _hud.is_touch_hud_enabled():
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var active_char: PlayerCharacter = _switcher.get_active_character()
		if active_char != null:
			active_char.apply_look_delta(motion.relative)


func get_hud() -> GameHUD:
	return _hud


func get_switcher() -> CharacterSwitcher:
	return _switcher


func get_world_environment() -> WorldEnvironment:
	return _world_environment


func get_navigation_region() -> NavigationRegion3D:
	return _navigation_region


func get_guard() -> GuardAI:
	return _guard


func get_electric_panel() -> ElectricPanelInteractable:
	return _electric_panel


func get_security_camera() -> SecurityCameraProp:
	return _security_camera


func get_jammed_door() -> JammedDoorInteractable:
	return _jammed_door


func get_target_case() -> TargetCaseInteractable:
	return _target_case


func _setup_navigation() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	await tree.physics_frame
	if not is_inside_tree() or _navigation_region == null:
		return
	NavMeshBuilder.bake_region_from_colliders(_navigation_region, self)


func _wire_interactable_feedback(item: Interactable) -> void:
	if item != null:
		item.interaction_denied.connect(_on_interaction_denied)


func _on_switch_requested() -> void:
	_switcher.switch_to_next()


func _on_ability_requested() -> void:
	if _switcher.is_transitioning():
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.trigger_ability()


func _on_interact_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.try_interact_or_revive()


func _on_move_vector_changed(vec: Vector2) -> void:
	if _switcher.is_transitioning():
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.set_touch_move_input(vec)


func _on_look_delta_received(delta: Vector2) -> void:
	if _switcher.is_transitioning():
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.apply_look_delta(delta)


func _on_touch_hud_toggled(enabled: bool) -> void:
	if _is_headless:
		return
	if enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_switch_started(_from_char: PlayerCharacter, to_char: PlayerCharacter, mode: CharacterSwitcher.TransitionMode) -> void:
	_hud.set_controls_locked(true)
	var label: String = "Быстрый переход" if mode == CharacterSwitcher.TransitionMode.DIRECT_SHORT else "Обзорный перелёт"
	var target_name: String = to_char.profile.display_name if to_char != null and to_char.profile != null else "…"
	_hud.show_feedback("%s -> %s" % [label, target_name], 0.8)


func _on_switch_completed(active_char: PlayerCharacter, _active_index: int) -> void:
	_hud.set_controls_locked(false)
	if active_char != null:
		_hud.bind_character(active_char.profile, active_char.get_ability())


func _on_interaction_denied(_character: PlayerCharacter, reason: String) -> void:
	_hud.show_feedback(reason, 2.0)


func _on_jammed_door_opened(_character: PlayerCharacter) -> void:
	_hud.show_feedback("Дверь открыта — проход в хранилище свободен", 2.0)
	_setup_navigation.call_deferred()


func _on_objective_secured(character: PlayerCharacter) -> void:
	var op_name: String = character.profile.display_name if character != null and character.profile != null else "Оперативник"
	_hud.show_feedback("Целевой кейс забран (%s)!" % op_name, 3.0)


func _on_guard_alert_triggered(_target: Node3D) -> void:
	_hud.show_feedback("ТРЕВОГА: охранник заметил оперативника!", 2.5)


func _on_operative_downed(character: PlayerCharacter) -> void:
	if _mission_ended:
		return
	var op_name: String = character.profile.display_name if character != null and character.profile != null else "Оперативник"
	if _are_all_operatives_downed():
		_trigger_mission_failed("Оба оперативника ранены!")
	else:
		_hud.show_feedback("%s ранен! Поднимите напарника (30 с)" % op_name, 3.0)


func _on_operative_revived(character: PlayerCharacter) -> void:
	var op_name: String = character.profile.display_name if character != null and character.profile != null else "Оперативник"
	_hud.show_feedback("%s снова в строю (50%% HP)!" % op_name, 2.0)


func _on_operative_bleedout_expired(character: PlayerCharacter) -> void:
	if _mission_ended:
		return
	var op_name: String = character.profile.display_name if character != null and character.profile != null else "Оперативник"
	_trigger_mission_failed("Истекло время спасения: %s" % op_name)


func _are_all_operatives_downed() -> bool:
	var standing_count: int = 0
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null and not op.is_downed() and not op.is_dead():
			standing_count += 1
	return standing_count == 0


func _trigger_mission_failed(reason: String) -> void:
	if _mission_ended:
		return
	_mission_ended = true
	if _hud != null:
		_hud.show_mission_failed(reason)
	mission_failed.emit(reason)
