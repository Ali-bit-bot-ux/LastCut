class_name TestArena
extends Node3D

@onready var _world_environment: WorldEnvironment = $WorldEnvironment as WorldEnvironment
@onready var _switcher: CharacterSwitcher = $CharacterSwitcher as CharacterSwitcher
@onready var _hud: GameHUD = $GameHUD as GameHUD
@onready var _operative_one: PlayerCharacter = $Operatives/OperativeOne as PlayerCharacter
@onready var _operative_two: PlayerCharacter = $Operatives/OperativeTwo as PlayerCharacter

var _is_headless: bool = false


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
	_hud.move_vector_changed.connect(_on_move_vector_changed)
	_hud.look_delta_received.connect(_on_look_delta_received)
	_hud.touch_hud_toggled.connect(_on_touch_hud_toggled)

	_switcher.switch_started.connect(_on_switch_started)
	_switcher.switch_completed.connect(_on_switch_completed)

	var roster: Array[PlayerCharacter] = [_operative_one, _operative_two]
	_switcher.setup(roster, 0)

	if not _is_headless and not _hud.is_touch_hud_enabled():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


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


func _on_switch_requested() -> void:
	_switcher.switch_to_next()


func _on_ability_requested() -> void:
	if _switcher.is_transitioning():
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.trigger_ability()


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

