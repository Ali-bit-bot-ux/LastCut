class_name Chapter1Pier4
extends TestArena

const PLANNING_OVERLAY_SCENE_PATH: String = "res://scenes/heist_planning_overlay.tscn"

@export var skip_planning_in_headless: bool = true

var _bluff_connected: bool = false
var _planning_overlay: HeistPlanningOverlay = null
var _planning_active: bool = false


func _ready() -> void:
	super._ready()
	_connect_bluff_dialogue_trigger()
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.start_rain_ambience(-14.0)
	if _is_headless and skip_planning_in_headless:
		_trigger_mission_start_dialogue()
	else:
		open_planning_phase()


func _unhandled_input(event: InputEvent) -> void:
	if _planning_active:
		return
	super._unhandled_input(event)


func get_tactical_points() -> Array[Dictionary]:
	return [
		{
			"id": &"hangar_entrance",
			"label": "Вход в ангар",
			"position": Vector3(3.5, 0.0, 6.8),
			"bluff_recommended": false,
		},
		{
			"id": &"vault_door",
			"label": "Дверь хранилища",
			"position": Vector3(11.65, 0.0, -7.8),
			"bluff_recommended": false,
		},
		{
			"id": &"stairs_2f",
			"label": "Лестница на 2-й этаж",
			"position": Vector3(-14.5, 0.0, 2.2),
			"bluff_recommended": false,
		},
		{
			"id": &"patrol_bluff",
			"label": "Патруль (Блеф)",
			"position": Vector3(5.8, 0.0, 1.8),
			"bluff_recommended": true,
		},
	]


func is_planning_active() -> bool:
	return _planning_active


func get_planning_overlay() -> HeistPlanningOverlay:
	return _planning_overlay


func open_planning_phase() -> void:
	if _planning_overlay == null or not is_instance_valid(_planning_overlay):
		var scene: PackedScene = load(PLANNING_OVERLAY_SCENE_PATH) as PackedScene
		if scene == null:
			_trigger_mission_start_dialogue()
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
		"is_chapter_1": true,
		"victor_pos": _operative_one.global_position if _operative_one != null else Vector3.ZERO,
		"dan_pos": _operative_two.global_position if _operative_two != null else Vector3.ZERO,
		"target_pos": _target_case.global_position if _target_case != null else Vector3.ZERO,
		"safe_pos": _bonus_safe.global_position if _bonus_safe != null else Vector3.ZERO,
		"extraction_pos": _extraction_zone.global_position if _extraction_zone != null else Vector3.ZERO,
	}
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
	_trigger_mission_start_dialogue()


func _exit_tree() -> void:
	var audio: AudioManager = AudioManager.get_existing(get_tree())
	if audio != null:
		audio.stop_rain_ambience()
	super._exit_tree()


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-22.0, -22.0), Vector2(22.0, 22.0)]


func is_chapter_1_map() -> bool:
	return true


func get_chapter_number() -> int:
	return 1


func _connect_bluff_dialogue_trigger() -> void:
	if _bluff_connected or _operative_two == null:
		return
	var ability: CharacterAbility = _operative_two.get_ability()
	if ability is BluffAbility:
		ability.state_changed.connect(_on_dan_bluff_state_changed)
		_bluff_connected = true


func _trigger_mission_start_dialogue() -> void:
	if _radio_manager == null:
		return
	var lines: Array[Dictionary] = [
		{
			"speaker": RadioDialogueManager.SPEAKER_DAN,
			"text": "Красивый дождик. Прямо как в день, когда мы обещали завязать.",
			"duration": 3.5,
		},
		{
			"speaker": RadioDialogueManager.SPEAKER_VICTOR,
			"text": "Меньше лирики. Я захожу сбоку и гашу свет на втором этаже. Работаем тихо.",
			"duration": 4.0,
		},
	]
	_radio_manager.trigger_once(&"mission_start", lines)


func _on_dan_bluff_state_changed(is_active: bool, _status_text: String) -> void:
	if not is_active or _mission_ended or _radio_manager == null:
		return
	var dan_ai: PartnerAI = _operative_two.get_partner_ai() if _operative_two != null else null
	if dan_ai != null and not _operative_two.is_active() and dan_ai.get_order() == PartnerAI.Order.AUTO_BLUFF:
		_radio_manager.trigger_once(&"first_bluff", [])
		return
	var lines: Array[Dictionary] = [
		{
			"speaker": RadioDialogueManager.SPEAKER_DAN,
			"text": "Заговорил охранника. Спина чистая — проходи, пока не опомнился.",
			"duration": 3.4,
		},
	]
	_radio_manager.trigger_once(&"first_bluff", lines)


func _on_objective_secured(character: PlayerCharacter) -> void:
	super._on_objective_secured(character)
	if _mission_ended or _radio_manager == null:
		return
	var lines: Array[Dictionary] = [
		{
			"speaker": RadioDialogueManager.SPEAKER_VICTOR,
			"text": "Здесь не деньги... внутри флешка с компроматом, а охрана уже на взводе.",
			"duration": 4.0,
		},
		{
			"speaker": RadioDialogueManager.SPEAKER_VICTOR,
			"text": "Нас подставили, Дэн. Уходим к машине — или рискнём забрать сейф внизу.",
			"duration": 4.2,
		},
	]
	_radio_manager.trigger_once(&"target_case_twist", lines)


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	super._on_bonus_loot_secured(character, amount, was_loud)
	if _mission_ended or _radio_manager == null:
		return
	var line_text: String
	if was_loud:
		line_text = "Сейф вскрыт! +$%d. Сваливаем, пока здесь не стало жарко!" % amount
	else:
		line_text = "Чистая работа, +$%d сверху. Не зря сюда лезли." % amount
	var lines: Array[Dictionary] = [
		{
			"speaker": RadioDialogueManager.SPEAKER_DAN,
			"text": line_text,
			"duration": 3.4,
		},
	]
	_radio_manager.trigger_once(&"bonus_safe", lines)


func _on_operative_downed(character: PlayerCharacter) -> void:
	super._on_operative_downed(character)
	if _mission_ended or _radio_manager == null or _are_all_operatives_downed():
		return
	var is_victor_down: bool = (character != null and character.get_character_id() == &"victor")
	var speaker: StringName = RadioDialogueManager.SPEAKER_DAN if is_victor_down else RadioDialogueManager.SPEAKER_VICTOR
	var line_text: String = "Виктор, держись! Сейчас вытащу тебя!" if is_victor_down else "Дэн упал! Перехватываю — надо поднять его!"
	var lines: Array[Dictionary] = [
		{
			"speaker": speaker,
			"text": line_text,
			"duration": 3.2,
		},
	]
	_radio_manager.trigger_once(&"ally_downed", lines)

