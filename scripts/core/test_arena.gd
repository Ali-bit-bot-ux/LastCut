class_name TestArena
extends Node3D

const PRIMARY_LOOT_VALUE: int = 100000
const ALERT_STING_COOLDOWN_MS: int = 500
## The view turns slower while a guard is next to the crosshair (touch only).
const AIM_FRICTION: float = 0.6

signal mission_failed(reason: String)
signal mission_completed(is_silent: bool, primary_value: int, bonus_secured: bool, bonus_value: int)
signal navigation_baked()
signal next_chapter_requested(scene_path: String)

@export var auto_change_scene: bool = true

@onready var _world_environment: WorldEnvironment = $WorldEnvironment as WorldEnvironment
@onready var _switcher: CharacterSwitcher = $CharacterSwitcher as CharacterSwitcher
@onready var _hud: GameHUD = $GameHUD as GameHUD
@onready var _operative_one: PlayerCharacter = $Operatives/OperativeOne as PlayerCharacter
@onready var _operative_two: PlayerCharacter = $Operatives/OperativeTwo as PlayerCharacter
@onready var _navigation_region: NavigationRegion3D = get_node_or_null("NavigationRegion3D") as NavigationRegion3D
@onready var _radio_manager: RadioDialogueManager = get_node_or_null("RadioDialogueManager") as RadioDialogueManager
@onready var _electric_panel: ElectricPanelInteractable = get_node_or_null("Interactables/ElectricPanel") as ElectricPanelInteractable
@onready var _security_camera: SecurityCameraProp = get_node_or_null("Interactables/SecurityCamera") as SecurityCameraProp
@onready var _jammed_door: JammedDoorInteractable = get_node_or_null("Interactables/JammedDoor") as JammedDoorInteractable
@onready var _target_case: TargetCaseInteractable = get_node_or_null("Interactables/TargetCase") as TargetCaseInteractable
@onready var _bonus_safe: BonusSafeInteractable = get_node_or_null("Interactables/BonusSafe") as BonusSafeInteractable
@onready var _extraction_zone: ExtractionZone = get_node_or_null("ExtractionZone") as ExtractionZone

var _guards: Array[GuardAI] = []
var _security_cameras: Array[SecurityCamera] = []
var _is_headless: bool = false
var _navigation_ready: bool = false
var _nav_bake_generation: int = 0
var _mission_ended: bool = false
var _is_paused: bool = false
var _went_loud: bool = false
var _last_alert_sting_ms: int = -ALERT_STING_COOLDOWN_MS
var _primary_secured: bool = false
var _bonus_secured: bool = false
var _bonus_value: int = 0
var _lethal_takedowns: int = 0
## Fixed at extraction, so the save and the summary cannot disagree.
var _finished_silently: bool = false
var _adaptive_resolution: AdaptiveResolution = null


func _ready() -> void:
	InputActions.ensure_registered()
	_is_headless = DisplayServer.get_name() == "headless"
	if _world_environment != null and _world_environment.environment != null:
		# A restarted location shares its resources with the old one, so changes go to a copy.
		_world_environment.environment = _world_environment.environment.duplicate() as Environment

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
	_hud.fire_requested.connect(_on_fire_requested)
	_hud.fire_held.connect(_on_fire_held)
	_hud.reload_requested.connect(_on_reload_requested)
	_hud.melee_requested.connect(_on_melee_requested)
	_hud.jump_requested.connect(_on_jump_requested)
	_hud.crouch_requested.connect(_on_crouch_requested)
	_hud.lean_requested.connect(_on_lean_requested)
	_hud.partner_order_requested.connect(_on_partner_order_requested)
	_hud.restart_requested.connect(_on_restart_requested)
	_hud.pause_requested.connect(_on_pause_requested)
	_hud.resume_requested.connect(_on_resume_requested)
	_hud.main_menu_requested.connect(_on_main_menu_requested)
	_hud.next_chapter_requested.connect(_on_next_chapter_requested)
	_hud.map_toggled.connect(_on_map_toggled)
	_hud.move_vector_changed.connect(_on_move_vector_changed)
	_hud.look_delta_received.connect(_on_look_delta_received)
	_hud.touch_hud_toggled.connect(_on_touch_hud_toggled)
	if _radio_manager != null:
		_hud.bind_radio_manager(_radio_manager)

	_switcher.switch_started.connect(_on_switch_started)
	_switcher.switch_completed.connect(_on_switch_completed)

	_security_cameras.clear()
	_collect_cameras_recursive(self, _security_cameras)
	for camera: SecurityCamera in _security_cameras:
		camera.camera_alerted.connect(_on_camera_alerted)
	_wire_interactable_feedback(_electric_panel)
	_wire_interactable_feedback(_jammed_door)
	_wire_interactable_feedback(_target_case)
	_wire_interactable_feedback(_bonus_safe)

	if _jammed_door != null:
		_jammed_door.interacted.connect(_on_jammed_door_opened)
	if _target_case != null:
		_target_case.objective_secured.connect(_on_objective_secured)
	if _bonus_safe != null:
		_bonus_safe.bonus_loot_secured.connect(_on_bonus_loot_secured)
		_bonus_safe.cracking_cancelled.connect(_on_bonus_safe_cancelled)
	if _extraction_zone != null:
		_extraction_zone.extraction_triggered.connect(_on_extraction_triggered)
	_guards.clear()
	_collect_guards_recursive(self, _guards)
	for guard: GuardAI in _guards:
		_connect_guard(guard)

	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			op.downed_entered.connect(_on_operative_downed)
			op.revived_completed.connect(_on_operative_revived)
			op.bleedout_expired.connect(_on_operative_bleedout_expired)
			op.damage_taken.connect(_on_operative_damage_taken)
			op.footstep_triggered.connect(_on_operative_footstep)
			op.landed.connect(_on_operative_landed)
			var cc: CombatController = op.get_combat()
			if cc != null:
				cc.weapon_fired.connect(_on_operative_weapon_fired)
				cc.dry_fire_attempted.connect(_on_operative_dry_fire)
			var ai: PartnerAI = op.get_partner_ai()
			if ai != null:
				ai.tactical_point_reached.connect(_on_partner_tactical_point_reached)
				ai.auto_bluff_triggered.connect(_on_partner_auto_bluff_triggered)

	var roster: Array[PlayerCharacter] = [_operative_one, _operative_two]
	_switcher.setup(roster, 0)
	_apply_touch_assist(_hud.is_touch_hud_enabled())

	if not _is_headless and not _hud.is_touch_hud_enabled():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_setup_navigation.call_deferred()
	_adaptive_resolution = AdaptiveResolution.new()
	_adaptive_resolution.name = "AdaptiveResolution"
	add_child(_adaptive_resolution)
	var settings: GameSettings = GameSettings.get_instance(get_tree())
	if settings != null:
		settings.graphics_changed.connect(_apply_graphics)
		_apply_graphics()


func _apply_graphics() -> void:
	if is_inside_tree():
		GraphicsPreset.apply(self, GameSettings.get_instance(get_tree()).graphics)
		_adaptive_resolution.reset()


func scale_mouse_delta(delta: Vector2) -> Vector2:
	return delta * GameSettings.get_instance(get_tree()).mouse_sensitivity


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

	_refresh_active_hud_stats(active_char)
	_refresh_alert_status()
	if _hud.is_tactical_map_visible():
		_push_tactical_map_data()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_TOUCH_HUD):
		_hud.toggle_touch_hud()
		return

	if event.is_action_pressed(InputActions.TOGGLE_MAP):
		if not _is_paused and not _mission_ended:
			_hud.toggle_tactical_map()
		return

	if event.is_action_pressed(InputActions.RELEASE_MOUSE):
		if _hud != null and _hud.is_tactical_map_visible():
			_hud.set_tactical_map_visible(false)
			return
		if not _mission_ended:
			_set_paused(not _is_paused)
		elif not _is_headless:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return

	if _hud != null and _hud.is_tactical_map_visible():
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

	if event.is_action_pressed(InputActions.RELOAD_WEAPON):
		_on_reload_requested()
		return

	if event.is_action_pressed(InputActions.MELEE_ATTACK):
		_on_melee_requested()
		return

	if event.is_action_pressed(InputActions.JUMP):
		_on_jump_requested()
		return

	if event.is_action_pressed(InputActions.CROUCH):
		_on_crouch_requested()
		return

	if event.is_action_pressed(InputActions.PARTNER_ORDER):
		_on_partner_order_requested()
		return

	if _switcher.is_transitioning() or _mission_ended:
		return

	if event.is_action_pressed(InputActions.FIRE_WEAPON) and not _hud.is_touch_hud_enabled() and not _is_headless:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			_on_fire_requested()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _hud.is_touch_hud_enabled():
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var active_char: PlayerCharacter = _switcher.get_active_character()
		if active_char != null:
			active_char.apply_look_delta(scale_mouse_delta(motion.relative))


func get_hud() -> GameHUD:
	return _hud


func get_switcher() -> CharacterSwitcher:
	return _switcher


func get_world_environment() -> WorldEnvironment:
	return _world_environment


func get_navigation_region() -> NavigationRegion3D:
	return _navigation_region


func is_navigation_ready() -> bool:
	return _navigation_ready


func get_guard() -> GuardAI:
	return _guards[0] if not _guards.is_empty() else null


func get_guards() -> Array[GuardAI]:
	return _guards


func get_radio_manager() -> RadioDialogueManager:
	return _radio_manager


func get_electric_panel() -> ElectricPanelInteractable:
	return _electric_panel


func get_security_camera() -> SecurityCameraProp:
	return _security_camera


func get_security_cameras() -> Array[SecurityCamera]:
	return _security_cameras


func get_jammed_door() -> JammedDoorInteractable:
	return _jammed_door


func get_target_case() -> TargetCaseInteractable:
	return _target_case


func get_bonus_safe() -> BonusSafeInteractable:
	return _bonus_safe


func get_extraction_zone() -> ExtractionZone:
	return _extraction_zone


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-16.0, -16.0), Vector2(16.0, 16.0)]


## True once the run is no longer silent (shots, alarms, loud safe).
func is_loud() -> bool:
	return _went_loud


func is_chapter_1_map() -> bool:
	return false


## Campaign chapter number; 0 means the run does not count (test arena).
func get_chapter_number() -> int:
	return 0


func get_primary_loot_value() -> int:
	return PRIMARY_LOOT_VALUE


func _get_mission_complete_title() -> String:
	return "ОГРАБЛЕНИЕ ЗАВЕРШЕНО"


func _on_map_toggled(is_open: bool) -> void:
	if is_open:
		_push_tactical_map_data()
	if not _is_headless:
		var touch_on: bool = _hud != null and _hud.is_touch_hud_enabled()
		if is_open or _is_paused or _mission_ended or touch_on:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _refresh_alert_status() -> void:
	if _hud == null:
		return
	var highest: int = 0
	for g: GuardAI in _guards:
		if g == null or not is_instance_valid(g) or g.is_neutralized():
			continue
		var st: GuardAI.State = g.get_state()
		if st == GuardAI.State.ALERT:
			highest = 2
			break
		elif st == GuardAI.State.SUSPICIOUS:
			highest = maxi(highest, 1)
	for camera: SecurityCamera in _security_cameras:
		match camera.get_state():
			SecurityCamera.State.ALERT:
				highest = 2
			SecurityCamera.State.SUSPICIOUS:
				highest = maxi(highest, 1)
	_hud.set_alert_status(highest)


func _push_tactical_map_data() -> void:
	if _hud == null:
		return
	var bounds: Array[Vector2] = get_tactical_map_bounds()
	var active_char: PlayerCharacter = _switcher.get_active_character() if _switcher != null else null
	var data: Dictionary = {
		"bounds_min": bounds[0] if bounds.size() > 0 else Vector2(-22.0, -22.0),
		"bounds_max": bounds[1] if bounds.size() > 1 else Vector2(22.0, 22.0),
		"is_chapter_1": is_chapter_1_map(),
		"active_id": active_char.get_character_id() if active_char != null else &"",
		"extraction_unlocked": _extraction_zone != null and _extraction_zone.is_unlocked(),
		"target_secured": _primary_secured,
		"bonus_secured": _bonus_secured,
	}
	if _operative_one != null:
		data["victor_pos"] = _operative_one.global_position
	if _operative_two != null:
		data["dan_pos"] = _operative_two.global_position
	if _target_case != null:
		data["target_pos"] = _get_objective_position()
	if _bonus_safe != null:
		data["safe_pos"] = _bonus_safe.global_position
	if _extraction_zone != null:
		data["extraction_pos"] = _extraction_zone.global_position
	data.merge(_get_map_style())
	_hud.update_tactical_map(data)


## Extra keys for both maps: "schematic", "safe_label" (see MapSchematic).
func _get_map_style() -> Dictionary:
	return {}


func _get_objective_position() -> Vector3:
	return _target_case.global_position if _target_case != null else Vector3.ZERO


func _setup_navigation() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_nav_bake_generation += 1
	var my_gen: int = _nav_bake_generation
	_navigation_ready = false
	await tree.process_frame
	if my_gen != _nav_bake_generation or not is_inside_tree() or _navigation_region == null:
		return
	await tree.physics_frame
	if my_gen != _nav_bake_generation or not is_inside_tree() or _navigation_region == null:
		return
	var baked_ok: bool = false
	for _attempt: int in range(6):
		NavMeshBuilder.bake_region_from_colliders(_navigation_region, self)
		if _navigation_region.navigation_mesh != null and _navigation_region.navigation_mesh.get_polygon_count() > 0:
			baked_ok = true
			break
		await tree.process_frame
		if my_gen != _nav_bake_generation or not is_inside_tree() or _navigation_region == null:
			return
	if baked_ok:
		_navigation_ready = true
		navigation_baked.emit()
	else:
		push_warning("TestArena: NavMesh bake produced 0 polygons after 6 attempts.")


func _wire_interactable_feedback(item: Interactable) -> void:
	if item != null:
		item.interaction_denied.connect(_on_interaction_denied)


func _on_switch_requested() -> void:
	if _mission_ended:
		return
	_switcher.switch_to_next()


func _on_ability_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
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


func _on_fire_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.try_fire_weapon()


## The thumb stays on the button: go on shooting, but do not click an empty gun forever.
func _on_fire_held() -> void:
	var active_char: PlayerCharacter = _switcher.get_active_character()
	var combat: CombatController = active_char.get_combat() if active_char != null else null
	if combat != null and combat.get_mag_ammo() + combat.get_reserve_ammo() > 0:
		_on_fire_requested()


func _on_reload_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.try_reload_weapon()


func _on_melee_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.try_melee_attack()


func _on_jump_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.try_jump()


func _on_crouch_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.toggle_crouch()


func _on_lean_requested(direction: int) -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.set_lean_direction(0 if active_char.get_lean_direction() == direction else direction)


func _get_inactive_partner() -> PlayerCharacter:
	if _switcher == null:
		return null
	var active_char: PlayerCharacter = _switcher.get_active_character()
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null and op != active_char:
			return op
	return null


func _on_partner_order_requested() -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var partner: PlayerCharacter = _get_inactive_partner()
	if partner == null or partner.is_downed() or partner.is_dead():
		return
	var ai: PartnerAI = partner.get_partner_ai()
	if ai == null:
		return
	if ai.is_bluff_hold_active():
		var partner_name: String = partner.profile.display_name if partner.profile != null else "Напарник"
		_hud.show_feedback("%s держит Блеф — дождитесь окончания отвлечения" % partner_name, 2.0)
		return
	var new_order: PartnerAI.Order = ai.toggle_order()
	var order_label: String = "Ждать" if new_order == PartnerAI.Order.HOLD else "За мной"
	_hud.show_feedback("Приказ напарнику: %s" % order_label, 1.4)
	_refresh_partner_hud_status()


func apply_heist_plan(plan: HeistPlanData) -> void:
	if plan == null:
		return
	plan.sanitize()

	var start_index: int = 1 if plan.starting_character_id == &"dan" else 0
	var roster: Array[PlayerCharacter] = [_operative_one, _operative_two]
	_switcher.setup(roster, start_index)

	var is_silent: bool = (plan.approach == HeistPlanData.Approach.SILENT)
	var reserve_mult: float = 0.7 if is_silent else 1.3
	if _operative_one != null:
		var cc1: CombatController = _operative_one.get_combat()
		if cc1 != null:
			cc1.apply_loadout_modifiers(reserve_mult, 4.5 if is_silent else 18.0)
	if _operative_two != null:
		var cc2: CombatController = _operative_two.get_combat()
		if cc2 != null:
			cc2.apply_loadout_modifiers(reserve_mult, 18.0)
		var hc2: HealthComponent = _operative_two.get_health()
		if hc2 != null and _operative_two.profile != null:
			var bonus_hp: float = 0.0 if is_silent else 25.0
			hc2.configure(_operative_two.profile.max_health + bonus_hp, true, 30.0)

	var partner: PlayerCharacter = _get_inactive_partner()
	if partner != null and partner.get_partner_ai() != null:
		var partner_ai: PartnerAI = partner.get_partner_ai()
		match plan.partner_instruction:
			HeistPlanData.PartnerInstruction.MOVE_TO_POINT:
				partner_ai.assign_move_to_point(plan.target_point_position, plan.target_point_label)
			HeistPlanData.PartnerInstruction.AUTO_BLUFF:
				partner_ai.assign_auto_bluff(plan.target_point_position, plan.target_point_label)
			_:
				partner_ai.set_order(PartnerAI.Order.FOLLOW)

	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null and _hud != null:
		_refresh_active_hud_stats(active_char)
	_refresh_partner_hud_status()


func _on_partner_tactical_point_reached(character: PlayerCharacter, _point_label: String) -> void:
	if _mission_ended or _radio_manager == null or character == null:
		return
	var speaker: StringName = RadioDialogueManager.SPEAKER_DAN if character.get_character_id() == &"dan" else RadioDialogueManager.SPEAKER_VICTOR
	_radio_manager.enqueue_line(speaker, "Я на месте, жду сигнала.", 2.8)


func _on_partner_auto_bluff_triggered(character: PlayerCharacter, _guard: GuardAI) -> void:
	if _mission_ended or _radio_manager == null or character == null:
		return
	var speaker: StringName = RadioDialogueManager.SPEAKER_DAN if character.get_character_id() == &"dan" else RadioDialogueManager.SPEAKER_VICTOR
	_radio_manager.enqueue_line(speaker, "Я его занял, давай, двигай!", 3.2)


func _refresh_partner_hud_status() -> void:
	if _hud == null:
		return
	var partner: PlayerCharacter = _get_inactive_partner()
	if partner == null:
		return
	var ai: PartnerAI = partner.get_partner_ai()
	if ai == null:
		return
	var is_down: bool = partner.is_downed() or partner.is_dead()
	var is_hold: bool = (ai.get_effective_order() == PartnerAI.Order.HOLD)
	var in_combat: bool = (ai.get_runtime_state() == PartnerAI.RuntimeState.COMBAT_ASSIST)
	_hud.set_partner_status(ai.get_hud_status_text(), is_hold, in_combat, is_down)


func _on_restart_requested() -> void:
	if get_tree() != null:
		LoadingScreen.change_scene(get_tree(), scene_file_path, ChapterCatalog.get_title(get_chapter_number()))


func _on_pause_requested() -> void:
	if not _mission_ended:
		_set_paused(true)


func _on_resume_requested() -> void:
	_set_paused(false)


func _on_main_menu_requested() -> void:
	if get_tree() != null:
		get_tree().paused = false
		# The menu shows 2D only: back to the full resolution.
		get_viewport().scaling_3d_scale = 1.0
		get_tree().change_scene_to_file(MainMenu.MAIN_MENU_SCENE_PATH)


func _set_paused(paused: bool) -> void:
	_is_paused = paused
	if get_tree() != null:
		get_tree().paused = paused
	var keep_locked: bool = _switcher != null and _switcher.is_transitioning()
	if _hud != null:
		_hud.set_pause_menu_visible(paused, keep_locked)
	if not _is_headless:
		var touch_on: bool = _hud != null and _hud.is_touch_hud_enabled()
		if paused or touch_on:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _connect_guard(guard: GuardAI) -> void:
	guard.alert_triggered.connect(_on_guard_alert_triggered)
	guard.neutralized.connect(_on_guard_neutralized)


func _collect_cameras_recursive(node: Node, out_list: Array[SecurityCamera]) -> void:
	if node is SecurityCamera:
		out_list.append(node as SecurityCamera)
	for child: Node in node.get_children():
		_collect_cameras_recursive(child, out_list)


func _collect_guards_recursive(node: Node, out_list: Array[GuardAI]) -> void:
	if node is GuardAI:
		out_list.append(node as GuardAI)
	for child: Node in node.get_children():
		_collect_guards_recursive(child, out_list)


func _on_move_vector_changed(vec: Vector2) -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		active_char.set_touch_move_input(vec)


func _on_look_delta_received(delta: Vector2) -> void:
	if _switcher.is_transitioning() or _mission_ended:
		return
	var active_char: PlayerCharacter = _switcher.get_active_character()
	if active_char != null:
		var combat: CombatController = active_char.get_combat()
		var friction: float = AIM_FRICTION if combat != null and combat.has_target_in_sight() else 1.0
		active_char.apply_look_delta(delta * GameSettings.get_instance(get_tree()).touch_sensitivity * friction)


func _apply_touch_assist(enabled: bool) -> void:
	for operative: PlayerCharacter in [_operative_one, _operative_two]:
		if operative != null and operative.get_combat() != null:
			operative.get_combat().set_touch_assist(enabled)


func _on_touch_hud_toggled(enabled: bool) -> void:
	_apply_touch_assist(enabled)
	if not enabled and _switcher.get_active_character() != null:
		_switcher.get_active_character().set_lean_direction(0)
	if _is_headless:
		return
	if enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_switch_started(from_char: PlayerCharacter, to_char: PlayerCharacter, mode: CharacterSwitcher.TransitionMode) -> void:
	_hud.set_controls_locked(true)
	if from_char != null and from_char.is_downed():
		return
	var label: String = "Быстрый переход" if mode == CharacterSwitcher.TransitionMode.DIRECT_SHORT else "Обзорный перелёт"
	var target_name: String = to_char.profile.display_name if to_char != null and to_char.profile != null else "…"
	_hud.show_feedback("%s -> %s" % [label, target_name], 0.8)


func _on_switch_completed(active_char: PlayerCharacter, _active_index: int) -> void:
	if not _mission_ended:
		_hud.set_controls_locked(false)
	if active_char != null:
		_hud.bind_character(active_char.profile, active_char.get_ability())


func _on_interaction_denied(_character: PlayerCharacter, reason: String) -> void:
	_hud.show_feedback(reason, 2.0)


func _on_jammed_door_opened(character: PlayerCharacter) -> void:
	_hud.show_feedback("Дверь открыта — проход в хранилище свободен", 2.0)
	if character != null:
		character.apply_screen_shake(0.85, 0.28)
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_DOOR_BREACH, -5.0)
	_nav_bake_generation += 1
	_navigation_ready = false
	_setup_navigation.call_deferred()


func _on_objective_secured(character: PlayerCharacter) -> void:
	_primary_secured = true
	var op_name: String = character.profile.display_name if character != null and character.profile != null else "Оперативник"
	if _extraction_zone != null:
		_extraction_zone.unlock()
	_hud.set_objective_text("Цель: Выход открыт! Доберитесь до зоны эвакуации")
	_hud.show_feedback("Целевой кейс забран (%s)! Выход открыт!" % op_name, 3.0)


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	_bonus_secured = true
	_bonus_value = amount
	if was_loud:
		_went_loud = true
		if character != null:
			character.apply_screen_shake(0.75, 0.24)
		_hud.show_feedback("Сейф выломан шумно! +$%d (ОХРАНА СЛЫШИТ!)" % amount, 3.0)
	else:
		_hud.show_feedback("Сейф вскрыт тихо! +$%d" % amount, 2.5)


func _on_bonus_safe_cancelled() -> void:
	_hud.show_feedback("Взлом сейфа прерван", 1.8)


func _on_extraction_triggered(_character: PlayerCharacter) -> void:
	if _mission_ended or not _primary_secured:
		return
	_mission_ended = true
	if _radio_manager != null:
		_radio_manager.clear()
	_finished_silently = not _went_loud
	_record_campaign_result()
	_present_mission_complete()


## Saved before any finale is shown, so quitting during it does not lose the chapter.
func _record_campaign_result() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	if get_chapter_number() <= 0 or story == null:
		return
	var cash: int = get_primary_loot_value() + (_bonus_value if _bonus_secured else 0)
	story.record_chapter_result(get_chapter_number(), _finished_silently, _bonus_secured, _lethal_takedowns, cash)


## Chapters override this to play a finale before the summary.
func _present_mission_complete() -> void:
	_show_mission_summary()


func _show_mission_summary() -> void:
	if get_tree() != null:
		get_tree().paused = true
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var is_silent: bool = _finished_silently
	if _hud != null:
		var campaign_cash: int = -1
		var story: StoryState = StoryState.get_instance(get_tree())
		if get_chapter_number() > 0 and story != null:
			campaign_cash = story.total_cash
			var next_chapter: int = get_chapter_number() + 1
			if ChapterCatalog.is_playable(next_chapter) and story.is_chapter_unlocked(next_chapter):
				_hud.set_next_chapter_title(ChapterCatalog.get_title(next_chapter))
		_hud.show_mission_complete(
			is_silent, get_primary_loot_value(), _bonus_secured, _bonus_value, campaign_cash, _get_mission_complete_title()
		)
	mission_completed.emit(is_silent, get_primary_loot_value(), _bonus_secured, _bonus_value)


func _on_next_chapter_requested() -> void:
	var scene_path: String = ChapterCatalog.get_scene_path(get_chapter_number() + 1)
	if scene_path.is_empty():
		return
	next_chapter_requested.emit(scene_path)
	if auto_change_scene and get_tree() != null:
		LoadingScreen.change_scene(get_tree(), scene_path, ChapterCatalog.get_title(get_chapter_number() + 1))


func _on_guard_neutralized(_guard: GuardAI, silent: bool) -> void:
	if not silent:
		_lethal_takedowns += 1


## One alarm can alert several guards in the same frame; the sting must not stack.
func _play_alert_sting() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_alert_sting_ms < ALERT_STING_COOLDOWN_MS:
		return
	_last_alert_sting_ms = now_ms
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_ALERT_STING, -6.0)


func _on_guard_alert_triggered(_target: Node3D) -> void:
	_went_loud = true
	_play_alert_sting()
	_hud.show_feedback("ТРЕВОГА: охранник заметил оперативника!", 2.5)


func _on_camera_alerted(_target: Node3D) -> void:
	if _mission_ended:
		return
	_went_loud = true
	_play_alert_sting()
	_hud.show_feedback("КАМЕРА ЗАСЕКЛА ОПЕРАТИВНИКА: охрана поднята!", 2.5)


func _on_operative_weapon_fired(hit_target: Node, _hit_position: Vector3, _spread_deg: float) -> void:
	_went_loud = true
	if _hud != null:
		_hud.flash_crosshair(hit_target is GuardAI)


func _on_operative_dry_fire() -> void:
	if _hud != null:
		# One thumb less to move: on a phone an empty magazine is replaced at once.
		var active_char: PlayerCharacter = _switcher.get_active_character()
		if _hud.is_touch_hud_enabled() and active_char != null and active_char.try_reload_weapon():
			return
		var msg: String = "Магазин пуст! Нажмите Перезарядка" if _hud.are_pc_hotkeys_hidden() else "Магазин пуст! Нажмите [R] для перезарядки"
		_hud.show_feedback(msg, 1.5)


func _on_operative_footstep(character: PlayerCharacter, _noise_level: float) -> void:
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio == null:
		return
	var is_dan: bool = character != null and character.get_character_id() == &"dan"
	var sfx_id: StringName = AudioManager.SFX_FOOTSTEP_DAN if is_dan else AudioManager.SFX_FOOTSTEP_VICTOR
	var vol_db: float = -7.0 if is_dan else -14.0
	if character != null and character.is_crouching():
		vol_db -= 8.0
	audio.play_sfx(sfx_id, vol_db, randf_range(0.94, 1.06))


func _on_operative_landed(character: PlayerCharacter, impact_speed: float) -> void:
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_LAND, -9.0)
	if character != null and impact_speed > 4.5:
		NoiseSystem.emit_noise(get_tree(), character.global_position, 5.5, character)


func _on_operative_damage_taken(character: PlayerCharacter, _amount: float, _current_hp: float, _max_hp: float) -> void:
	if _hud != null and _switcher != null and character == _switcher.get_active_character():
		_hud.trigger_damage_vignette(0.85)


func _refresh_active_hud_stats(active_char: PlayerCharacter) -> void:
	var hc: HealthComponent = active_char.get_health()
	if hc != null:
		var ally_text: String = ""
		for op: PlayerCharacter in [_operative_one, _operative_two]:
			if op != null and op != active_char and op.is_downed():
				var ally_name: String = op.profile.display_name if op.profile != null else "Напарник"
				ally_text = "%s РАНЕН (%d с)" % [ally_name, ceili(maxf(op.get_bleedout_remaining(), 0.0))]
		_hud.set_health_status(hc.get_current_health(), hc.get_max_health(), ally_text)
		_hud.set_low_health_state(hc.get_current_health() / maxf(hc.get_max_health(), 1.0), active_char.is_downed())

	var cc: CombatController = active_char.get_combat()
	if cc != null:
		_hud.set_ammo_status(cc.get_mag_ammo(), cc.mag_capacity, cc.get_reserve_ammo(), cc.is_reloading())
		_hud.set_melee_highlighted(cc.find_melee_target() != null)
	_hud.set_crouch_active(active_char.is_crouching())
	_hud.set_lean_active(active_char.get_lean_direction())
	_refresh_partner_hud_status()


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
	if _radio_manager != null:
		_radio_manager.clear()
	if get_tree() != null:
		get_tree().paused = true
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _hud != null:
		_hud.show_mission_failed(reason)
	mission_failed.emit(reason)
