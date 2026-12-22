class_name StoryChapter
extends TestArena
## What every campaign chapter shares: planning phase, cutscenes, rain, common radio reactions.

const PLANNING_OVERLAY_SCENE_PATH: String = "res://scenes/heist_planning_overlay.tscn"

@export var skip_planning_in_headless: bool = true
@export var skip_cutscenes_in_headless: bool = true

var _bluff_connected: bool = false
var _planning_overlay: HeistPlanningOverlay = null
var _planning_active: bool = false
var _cutscenes: CutsceneManager = null


func _ready() -> void:
	super._ready()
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
	_set_gameplay_suspended(true)
	_cutscenes.cutscene_finished.connect(
		func(_was_skipped: bool) -> void:
			if _radio_manager != null:
				_radio_manager.clear()
			on_finished.call(),
		CONNECT_ONE_SHOT
	)
	_cutscenes.play(shots, keep_view)


func _set_gameplay_suspended(suspended: bool) -> void:
	if _hud != null:
		_hud.visible = not suspended
	for guard: GuardAI in _guards:
		if is_instance_valid(guard):
			guard.perception_enabled = not suspended
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		if op != null:
			if suspended:
				op.deactivate_ability(true)
			op.set_active(not suspended and op == _switcher.get_active_character())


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
