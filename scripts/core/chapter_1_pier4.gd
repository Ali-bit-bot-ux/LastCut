class_name Chapter1Pier4
extends TestArena

var _bluff_connected: bool = false


func _ready() -> void:
	super._ready()
	_connect_bluff_dialogue_trigger()
	_trigger_mission_start_dialogue()
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.start_rain_ambience(-16.0)


func _exit_tree() -> void:
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.stop_rain_ambience()
	super._exit_tree()


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-22.0, -22.0), Vector2(22.0, 22.0)]


func is_chapter_1_map() -> bool:
	return true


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

