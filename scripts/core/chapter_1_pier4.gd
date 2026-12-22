class_name Chapter1Pier4
extends StoryChapter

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


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-22.0, -22.0), Vector2(22.0, 22.0)]


func is_chapter_1_map() -> bool:
	return true


func get_chapter_number() -> int:
	return 1


func _begin_mission() -> void:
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
