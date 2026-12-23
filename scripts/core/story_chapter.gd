class_name StoryChapter
extends TestArena
## What every campaign chapter shares: planning phase, cutscenes, rain, common radio reactions.

const PLANNING_OVERLAY_SCENE_PATH: String = "res://scenes/heist_planning_overlay.tscn"
const NAV_HEIGHT_OFFSET: float = 0.5
const NAV_WAYPOINT_TOLERANCE: float = 0.3
## A cutscene close-up keeps this distance from a wall.
const CLOSE_UP_WALL_MARGIN: float = 0.35
const GUARD_SCENE_PATH: String = "res://scenes/guard.tscn"
const PARTNER_DOWN_AT_EXIT: String = "Напарник ранен — без него не уйти"
## Radius of steps in meters for a noise level of 1: Dan is heard at 4.5 m walking and at 1.6 m crouching.
const STEP_NOISE_RADIUS: float = 6.0
const STEP_SUSPICION: float = 0.35
const EXIT_HINT_PERIOD_MS: int = 3000
## Meters below the origin of the location where nothing is left to stand on.
const FALL_DEPTH: float = 4.0

@export var skip_planning_in_headless: bool = true
@export var skip_cutscenes_in_headless: bool = true

var _bluff_connected: bool = false
var _planning_overlay: HeistPlanningOverlay = null
var _planning_active: bool = false
var _cutscenes: CutsceneManager = null
var _objective_text: String = ""
var _stage: Array[CutsceneActor] = []
var _last_floor: Dictionary = {}
var _next_exit_hint_ms: int = 0


func _ready() -> void:
	super._ready()
	_wire_location(self)
	_apply_upgrades()
	_hud.set_map_title(ChapterCatalog.get_title(get_chapter_number()))
	_cutscenes = CutsceneManager.new()
	_cutscenes.name = "CutsceneManager"
	add_child(_cutscenes)
	if _radio_manager != null:
		_cutscenes.bind_radio(_radio_manager)
	_connect_bluff_dialogue_trigger()
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.start_rain_ambience(-14.0)
	if _is_headless and skip_planning_in_headless:
		_begin_mission()
	else:
		open_planning_phase()


## Whoever the player controls ends the mission. A partner parked at the exit does not.
func _process(delta: float) -> void:
	super._process(delta)
	_catch_falling()
	if _mission_ended or is_cutscene_playing() or _switcher.is_transitioning() or _extraction_zone == null:
		return
	var active: PlayerCharacter = _switcher.get_active_character()
	if _extraction_zone.is_unlocked() and active != null and active.is_active() and _extraction_zone.overlaps_body(active):
		_on_extraction_triggered(active)


func _on_extraction_triggered(character: PlayerCharacter) -> void:
	if character != _switcher.get_active_character() or not character.is_active() or is_cutscene_playing():
		return
	if _leaves_together() and _is_partner_down():
		# Asked every frame while the hero stands in the zone.
		if Time.get_ticks_msec() >= _next_exit_hint_ms:
			_next_exit_hint_ms = Time.get_ticks_msec() + EXIT_HINT_PERIOD_MS
			_hud.show_feedback(PARTNER_DOWN_AT_EXIT, 2.6)
		return
	super._on_extraction_triggered(character)


## A hero who jumped off the edge of the location comes back to the last floor he stood on.
func _catch_falling() -> void:
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op == null:
			continue
		if op.is_on_floor():
			_last_floor[op.get_character_id()] = op.global_position
		elif op.global_position.y < global_position.y - FALL_DEPTH and _last_floor.has(op.get_character_id()):
			op.velocity = Vector3.ZERO
			op.global_position = (_last_floor[op.get_character_id()] as Vector3) + Vector3(0.0, 0.1, 0.0)


## Chapters whose finale shows both heroes do not let one leave the other wounded.
func _leaves_together() -> bool:
	return false


func _apply_upgrades() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	LoadoutUpgrades.apply_hacking(story, self)
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		LoadoutUpgrades.apply_magazine(story, op)
		LoadoutUpgrades.apply_vest(story, op, 0.0)


## The plan resets the health of Dan, so the vest is put on again over it.
func apply_heist_plan(plan: HeistPlanData) -> void:
	super.apply_heist_plan(plan)
	if plan == null:
		return
	var story: StoryState = StoryState.get_instance(get_tree())
	LoadoutUpgrades.apply_vest(story, _operative_one, 0.0)
	LoadoutUpgrades.apply_vest(story, _operative_two, _operative_two.get_health().get_max_health() - _operative_two.profile.max_health)


func get_step_noise_radius(noise_level: float) -> float:
	return noise_level * STEP_NOISE_RADIUS * LoadoutUpgrades.get_step_noise_multiplier(StoryState.get_instance(get_tree()))


## Steps never raise the alarm, they only make a guard look back.
func _on_operative_footstep(character: PlayerCharacter, noise_level: float) -> void:
	super._on_operative_footstep(character, noise_level)
	if character != null and not _mission_ended:
		NoiseSystem.draw_attention(get_tree(), character.global_position, get_step_noise_radius(noise_level), STEP_SUSPICION)


func _exit_tree() -> void:
	var audio: AudioManager = AudioManager.get_existing(get_tree())
	if audio != null:
		audio.stop_rain_ambience()
	super._exit_tree()


func _unhandled_input(event: InputEvent) -> void:
	if _planning_active or is_cutscene_playing():
		return
	super._unhandled_input(event)


func get_tactical_points() -> Array[Dictionary]:
	return []


func get_objective_text() -> String:
	return _objective_text


func _set_objective(text: String) -> void:
	_objective_text = text
	_hud.set_objective_text(text)


## Stair feet and door jambs are narrow. With the default 0.9 m tolerance agents turn too early and push
## into the corner forever; it is that large only because navmesh points float 0.5 m above the floor.
## CharacterBody3D also has to slide along a corner it touches instead of stopping dead.
func _tune_movement(node: Node) -> void:
	if node is NavigationAgent3D:
		var agent: NavigationAgent3D = node as NavigationAgent3D
		agent.path_height_offset = NAV_HEIGHT_OFFSET
		agent.path_desired_distance = NAV_WAYPOINT_TOLERANCE
	elif node is CharacterBody3D:
		(node as CharacterBody3D).floor_block_on_wall = false
	for child: Node in node.get_children():
		_tune_movement(child)


## TestArena knows one panel and one door by name; chapters may have any number of them.
func _wire_location(node: Node) -> void:
	if node is Interactable:
		var item: Interactable = node as Interactable
		if not item.interaction_denied.is_connected(_on_interaction_denied):
			item.interaction_denied.connect(_on_interaction_denied)
	if node is StoryNote:
		(node as StoryNote).interacted.connect(_on_note_read.bind(node as StoryNote))
	if node is TimedInteractable:
		(node as TimedInteractable).hack_cancelled.connect(_on_hack_cancelled)
	if node is ElectricPanelInteractable:
		var panel: ElectricPanelInteractable = node as ElectricPanelInteractable
		panel.interacted.connect(_on_panel_cut.bind(panel))
	elif node is SecurityDoorInteractable:
		var door: SecurityDoorInteractable = node as SecurityDoorInteractable
		door.door_toggled.connect(_on_security_door_toggled.bind(door))
	elif node is JammedDoorInteractable:
		var jammed: JammedDoorInteractable = node as JammedDoorInteractable
		if not jammed.interacted.is_connected(_on_jammed_door_opened):
			jammed.interacted.connect(_on_jammed_door_opened)
	for child: Node in node.get_children():
		_wire_location(child)


## Reinforcement that joins the mission: counted, wired and tuned like the guards placed in the scene.
func _spawn_guard(guard_name: String, at: Vector3, patrol: Array[Vector3], variant: int = 0) -> GuardAI:
	var guard: GuardAI = (load(GUARD_SCENE_PATH) as PackedScene).instantiate() as GuardAI
	guard.name = guard_name
	guard.outfit_variant = variant
	guard.position = at
	$Guards.add_child(guard)
	guard.set_patrol_points(patrol)
	guard.perception_enabled = not is_cutscene_playing()
	_guards.append(guard)
	_connect_guard(guard)
	_tune_movement(guard)
	GraphicsPreset.apply_to_node(guard, GameSettings.get_instance(get_tree()).graphics == GameSettings.Graphics.HIGH)
	return guard


## Two patrols meeting head-on in a corridor would push against each other forever.
func _connect_guard(guard: GuardAI) -> void:
	super._connect_guard(guard)
	for other: GuardAI in _guards:
		if other != guard and is_instance_valid(other):
			guard.add_collision_exception_with(other)
			other.add_collision_exception_with(guard)


## Off-screen cut: the partner catches up with the active hero.
func _bring_partner_to(at: Vector3) -> void:
	var partner: PlayerCharacter = _get_inactive_partner()
	if partner != null and not partner.is_downed():
		partner.global_position = to_global(at)
		partner.velocity = Vector3.ZERO


func _is_partner_down() -> bool:
	var partner: PlayerCharacter = _get_inactive_partner()
	return partner != null and (partner.is_downed() or partner.is_dead())


## What the heroes say about an optional document (see StoryNote).
func get_note_lines(_note_id: StringName) -> Array[Dictionary]:
	return []


func _on_note_read(_character: PlayerCharacter, note: StoryNote) -> void:
	_hud.show_feedback("Прочитано: %s" % note.title, 2.0)
	_say_once(note.note_id, get_note_lines(note.note_id))


func _on_hack_cancelled() -> void:
	_hud.show_feedback("Взлом прерван", 1.8)


func _on_panel_cut(_character: PlayerCharacter, _panel: ElectricPanelInteractable) -> void:
	pass


## Doors change the walkable area, so the navmesh is baked again.
func _on_security_door_toggled(_is_open: bool, _door: SecurityDoorInteractable) -> void:
	_nav_bake_generation += 1
	_navigation_ready = false
	_setup_navigation.call_deferred()


## Called once the plan is confirmed (or skipped).
func _begin_mission() -> void:
	pass


func is_planning_active() -> bool:
	return _planning_active


func get_planning_overlay() -> HeistPlanningOverlay:
	return _planning_overlay


func get_cutscene_manager() -> CutsceneManager:
	return _cutscenes


func is_cutscene_playing() -> bool:
	return _cutscenes != null and _cutscenes.is_playing()


func are_cutscenes_enabled() -> bool:
	return not (_is_headless and skip_cutscenes_in_headless)


func open_planning_phase() -> void:
	if _planning_overlay == null or not is_instance_valid(_planning_overlay):
		var scene: PackedScene = load(PLANNING_OVERLAY_SCENE_PATH) as PackedScene
		if scene == null:
			_begin_mission()
			return
		_planning_overlay = scene.instantiate() as HeistPlanningOverlay
		add_child(_planning_overlay)
		_planning_overlay.plan_confirmed.connect(_on_heist_plan_confirmed)

	_planning_active = true
	if _hud != null:
		if _hud.is_tactical_map_visible():
			_hud.set_tactical_map_visible(false)
		if _hud.is_pause_menu_visible():
			_hud.set_pause_menu_visible(false, true)
	_is_paused = false
	var bounds: Array[Vector2] = get_tactical_map_bounds()
	var map_data: Dictionary = {
		"bounds_min": bounds[0],
		"bounds_max": bounds[1],
		"is_chapter_1": is_chapter_1_map(),
		"victor_pos": _operative_one.global_position if _operative_one != null else Vector3.ZERO,
		"dan_pos": _operative_two.global_position if _operative_two != null else Vector3.ZERO,
		"target_pos": _get_objective_position(),
		"safe_pos": _bonus_safe.global_position if _bonus_safe != null else Vector3.ZERO,
		"extraction_pos": _extraction_zone.global_position if _extraction_zone != null else Vector3.ZERO,
	}
	map_data.merge(_get_map_style())
	_planning_overlay.set_location_title(ChapterCatalog.get_title(get_chapter_number()))
	_planning_overlay.configure_points(get_tactical_points(), map_data)
	_planning_overlay.open()
	if _hud != null:
		_hud.set_controls_locked(true)
	if get_tree() != null:
		get_tree().paused = true
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_heist_plan_confirmed(plan: HeistPlanData) -> void:
	if not _planning_active:
		return
	_planning_active = false
	_is_paused = false
	if _planning_overlay != null and is_instance_valid(_planning_overlay):
		_planning_overlay.close()
	if get_tree() != null:
		get_tree().paused = false
	if _hud != null:
		_hud.set_controls_locked(false)
	apply_heist_plan(plan)
	if not _is_headless and (_hud == null or not _hud.is_touch_hud_enabled()):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_navigation_ready = false
	_setup_navigation.call_deferred()
	_begin_mission()


## Hides the HUD, freezes both operatives and blinds the guards until the cutscene ends.
func _play_cutscene(shots: Array[CutsceneShot], on_finished: Callable, keep_view: bool = false) -> void:
	for guard: GuardAI in _guards:
		guard.perception_enabled = false
	# A camera flight between the heroes would steal the view back.
	if _switcher.is_transitioning():
		await _switcher.switch_completed
	if _cutscenes.is_playing():
		push_warning("StoryChapter: a cutscene is already playing.")
		return
	_set_gameplay_suspended(true)
	# A line still on the air would push the scene's own subtitles out of sync.
	if _radio_manager != null:
		_radio_manager.clear()
	_cutscenes.cutscene_finished.connect(
		func(_was_skipped: bool) -> void:
			if _radio_manager != null:
				_radio_manager.clear()
			if not keep_view:
				_clear_stage()
			on_finished.call(),
		CONNECT_ONE_SHOT
	)
	_cutscenes.play(shots, keep_view)


func _set_gameplay_suspended(suspended: bool) -> void:
	if _hud != null:
		_hud.visible = not suspended
	if _extraction_zone != null:
		_extraction_zone.visible = not suspended
	for guard: GuardAI in _guards:
		if is_instance_valid(guard):
			guard.perception_enabled = not suspended
			# Patrols go on, but Dan's bluff must not run out while the player only watches.
			guard.set_physics_process(not suspended or guard.get_state() != GuardAI.State.DISTRACTED)
	for camera: SecurityCamera in _security_cameras:
		camera.set_physics_process(not suspended)
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			if suspended:
				op.deactivate_ability(true)
			op.set_active(not suspended and op == _switcher.get_active_character())
			# A wounded partner must not bleed out while the player watches a cutscene.
			op.get_health().set_process(not suspended)


## Puts a puppet on the stage. A puppet of a hero replaces the hero until the cutscene ends.
func _stage_actor(
	kind: CutsceneActor.Kind, at: Vector3, look_at_point: Vector3,
	pose: StringName = CharacterAnimator.ANIM_IDLE, armed: bool = false
) -> CutsceneActor:
	var actor: CutsceneActor = CutsceneActor.create(kind, at, look_at_point, pose, armed)
	add_child(actor)
	_stage.append(actor)
	if kind == CutsceneActor.Kind.VICTOR:
		_operative_one.visible = false
	elif kind == CutsceneActor.Kind.DAN:
		_operative_two.visible = false
	return actor


## Puppet exactly where the character stands, for a pose the gameplay animation cannot hold.
func _stage_double(op: PlayerCharacter, pose: StringName) -> CutsceneActor:
	var kind: CutsceneActor.Kind = CutsceneActor.Kind.VICTOR if op == _operative_one else CutsceneActor.Kind.DAN
	var at: Vector3 = to_local(op.global_position)
	var actor_pose: StringName = CharacterAnimator.ANIM_DIE if op.is_downed() else pose
	return _stage_actor(kind, at, at - op.global_basis.z, actor_pose)


func _clear_stage() -> void:
	for actor: CutsceneActor in _stage:
		if is_instance_valid(actor):
			actor.queue_free()
	_stage.clear()
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			op.visible = true


func get_stage_actors() -> Array[CutsceneActor]:
	return _stage


## Camera in front of a character's face at eye level, pulled closer when a wall is in the way.
func _close_up(character: Node3D, distance: float, side: float, height: float = 1.55) -> Transform3D:
	var face_point: Vector3 = character.global_position + Vector3(0.0, height, 0.0)
	var forward: Vector3 = -character.global_basis.z
	var direction: Vector3 = (forward + character.global_basis.x * side).normalized()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		face_point, face_point + direction * (distance + CLOSE_UP_WALL_MARGIN), 0xFFFFFFFF, _get_character_rids()
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var reach: float = distance
	if not hit.is_empty():
		reach = maxf(face_point.distance_to(hit["position"] as Vector3) - CLOSE_UP_WALL_MARGIN, 0.5)
	return CutsceneShot.look(face_point + direction * reach, face_point)


func _get_character_rids() -> Array[RID]:
	var rids: Array[RID] = []
	for guard: GuardAI in _guards:
		if is_instance_valid(guard):
			rids.append(guard.get_rid())
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			rids.append(op.get_rid())
	return rids


func _get_hero_view() -> Transform3D:
	return _switcher.get_active_character().get_camera_global_transform()


func _on_outro_finished() -> void:
	_hud.visible = true
	_show_mission_summary()


func _say_once(event_id: StringName, lines: Array[Dictionary]) -> void:
	if _radio_manager != null:
		_radio_manager.trigger_once(event_id, lines)


static func _line(speaker: StringName, text: String, duration: float) -> Dictionary:
	return {"speaker": speaker, "text": text, "duration": duration}


static func _lines_duration(lines: Array[Dictionary]) -> float:
	var total: float = 0.0
	for line: Dictionary in lines:
		total += line["duration"] as float
	return total


func _connect_bluff_dialogue_trigger() -> void:
	if _bluff_connected or _operative_two == null:
		return
	var ability: CharacterAbility = _operative_two.get_ability()
	if ability is BluffAbility:
		ability.state_changed.connect(_on_dan_bluff_state_changed)
		_bluff_connected = true


func _on_dan_bluff_state_changed(is_active: bool, _status_text: String) -> void:
	if not is_active or _mission_ended or _radio_manager == null:
		return
	var dan_ai: PartnerAI = _operative_two.get_partner_ai() if _operative_two != null else null
	if dan_ai != null and not _operative_two.is_active() and dan_ai.get_order() == PartnerAI.Order.AUTO_BLUFF:
		_radio_manager.trigger_once(&"first_bluff", [])
		return
	_say_once(&"first_bluff", [
		_line(RadioDialogueManager.SPEAKER_DAN, "Заговорил охранника. Спина чистая — проходи, пока не опомнился.", 3.4),
	])


func _on_operative_downed(character: PlayerCharacter) -> void:
	super._on_operative_downed(character)
	if _mission_ended or _radio_manager == null or _are_all_operatives_downed():
		return
	var is_victor_down: bool = (character != null and character.get_character_id() == &"victor")
	var speaker: StringName = RadioDialogueManager.SPEAKER_DAN if is_victor_down else RadioDialogueManager.SPEAKER_VICTOR
	var line_text: String = "Виктор, держись! Сейчас вытащу тебя!" if is_victor_down else "Дэн упал! Перехватываю — надо поднять его!"
	_say_once(&"ally_downed", [_line(speaker, line_text, 3.2)])
