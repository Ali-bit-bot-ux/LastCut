class_name Chapter3Auction
extends StoryChapter
## Duo heist in a mansion: Dan talks downstairs, Victor blinds the cameras and hacks the server room.
## The black falcon in the main hall is the greedy detour.

const TITLE_CARD: String = "ГЛАВА 3 — ЗАКРЫТЫЙ ЛОТ"
const OBJECTIVE_KEY: String = "Цель: Добыть ключ-дешифратор в серверной на техэтаже"
const OBJECTIVE_ESCAPE: String = "Цель: Вернуться к машине у западной ограды"
## Dan has a real invitation, so the staff listens to him longer than usual.
const INVITATION_BLUFF_SEC: float = 22.0
const GATE_LOCK_REASON: String = "Откроется вместе со служебной дверью внизу"
const DOOR_KICK_NOISE_RADIUS: float = 9.0
const DOOR_KICK_SUSPICION: float = 0.45
const NOTE_GUEST_LIST: StringName = &"note_guest_list"
const NOTE_CATALOGUE: StringName = &"note_catalogue"

@onready var _key: DecoderKey = $Interactables/TargetCase as DecoderKey
@onready var _server_door: SecurityDoorInteractable = $Interactables/ServerDoor as SecurityDoorInteractable
@onready var _service_gate: SecurityDoorInteractable = $Interactables/ServiceGate as SecurityDoorInteractable
@onready var _hall_panel: ElectricPanelInteractable = $Interactables/HallPanel as ElectricPanelInteractable


func _ready() -> void:
	super._ready()
	_tune_movement(self)
	var bluff: BluffAbility = _operative_two.get_ability() as BluffAbility
	if bluff != null:
		bluff.bluff_duration = INVITATION_BLUFF_SEC
	_service_gate.close_and_lock(GATE_LOCK_REASON)
	_set_objective(OBJECTIVE_KEY)


func get_chapter_number() -> int:
	return 3


func _leaves_together() -> bool:
	return true


## The key opens the flash drive; nobody pays for it.
func get_primary_loot_value() -> int:
	return 0


func get_server_door() -> SecurityDoorInteractable:
	return _server_door


func get_service_gate() -> SecurityDoorInteractable:
	return _service_gate


func get_hall_panel() -> ElectricPanelInteractable:
	return _hall_panel


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-24.0, -22.0), Vector2(24.0, 26.0)]


func get_tactical_points() -> Array[Dictionary]:
	return [
		{
			"id": &"porch_bluff",
			"label": "Крыльцо: занять охрану",
			"position": Vector3(0.6, 0.0, 10.9),
			"bluff_recommended": true,
		},
		{
			"id": &"fire_escape",
			"label": "Пожарная лестница",
			"position": Vector3(-18.4, 0.0, 13.4),
			"bluff_recommended": false,
		},
		{
			"id": &"cloakroom",
			"label": "Гардероб у зала",
			"position": Vector3(-12.0, 0.0, 0.6),
			"bluff_recommended": false,
		},
		{
			"id": &"service_door",
			"label": "Служебная дверь",
			"position": Vector3(8.5, 0.0, -5.0),
			"bluff_recommended": false,
		},
	]


static func get_intro_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Закрытые торги начнутся в полночь. Гости ещё за ужином, в зале одна охрана.", 4.0),
		_line(RadioDialogueManager.SPEAKER_DAN, "Дресс-код я не потянул, зато приглашение в кармане. Час я здесь почти свой человек.", 4.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Говори с ними, сколько сможешь. Камеры и серверная — на мне. Захожу по пожарной лестнице.", 4.6),
	]


static func get_key_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Дешифратор у нас. Теперь узнаем, за что нас дважды пытались закопать.", 4.0),
		_line(RadioDialogueManager.SPEAKER_DAN, "Вик... а надо? Просто отдадим кому надо или продадим. Зачем нам знать, что там внутри?", 4.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Странный вопрос от человека, в которого стреляли.", 3.2),
		_line(RadioDialogueManager.SPEAKER_DAN, "Я просто хочу уйти живым. Оба чтобы ушли. Давай к машине, а?", 3.8),
	]


static func get_outro_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_DAN, "Есть ключ, есть флешка. Продаём комплектом — и нас здесь никогда не было.", 4.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "В банковском архиве стоит терминал, который её прочтёт. Едем туда.", 3.8),
		_line(RadioDialogueManager.SPEAKER_DAN, "Не открывай её, Вик. Прошу.", 2.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "За весь вечер ты ни разу не пошутил, Дэн. Что ты мне не договариваешь?", 4.2),
		_line(RadioDialogueManager.SPEAKER_DAN, "...Дождь усиливается. Поехали.", 2.8),
	]


func get_note_lines(note_id: StringName) -> Array[Dictionary]:
	match note_id:
		NOTE_GUEST_LIST:
			return [
				_line(RadioDialogueManager.SPEAKER_VICTOR, "Список гостей. Твоё имя вписано чернилами, Дэн. Месяц назад.", 3.8),
				_line(RadioDialogueManager.SPEAKER_DAN, "Значит, хорошо подделали. Не стой там, а?", 3.0),
			]
		NOTE_CATALOGUE:
			return [
				_line(RadioDialogueManager.SPEAKER_VICTOR, "Каталог. Половину лотов выставил некий Марк, посредник. Знакомый почерк.", 4.0),
				_line(RadioDialogueManager.SPEAKER_DAN, "Мало ли Марков в городе.", 2.4),
			]
	return []


func _get_mission_complete_title() -> String:
	return "ДЕШИФРАТОР У НАС"


func _get_map_style() -> Dictionary:
	return {
		"safe_label": "ЛОТ №13",
		MapSchematic.KEY: [
			MapSchematic.item(MapSchematic.BUILDING, -16.0, -16.0, 16.0, 6.0),
			MapSchematic.item(MapSchematic.BALCONY, -10.0, -12.0, 10.0, 6.0),
			MapSchematic.item(MapSchematic.BALCONY, -6.5, -8.5, 6.5, 3.5),
			MapSchematic.item(MapSchematic.BALCONY, 0.0, -16.0, 10.0, -10.5),
			MapSchematic.item(MapSchematic.BALCONY, -16.0, -16.0, -10.0, -5.0),
			MapSchematic.item(MapSchematic.STAIRS, -19.6, 4.4, -17.2, 12.0),
			MapSchematic.item(MapSchematic.STAIRS, 13.4, -13.0, 15.8, -5.4),
			MapSchematic.item(MapSchematic.CAR, -21.6, 16.8, -19.6, 21.6),
			MapSchematic.item(MapSchematic.CAR, 5.2, 15.4, 10.0, 17.4),
			MapSchematic.item(MapSchematic.CAR, 16.6, 13.8, 18.6, 18.6),
		],
	}


func _begin_mission() -> void:
	if not are_cutscenes_enabled():
		_say_once(&"auction_intro", get_intro_lines())
		return
	_play_cutscene(_build_intro_shots(), _set_gameplay_suspended.bind(false))


## Lit facade in the rain -> Dan warming up by the drive -> Victor leaving for the dark side.
func _build_intro_shots() -> Array[CutsceneShot]:
	var facade: Vector3 = Vector3(0.0, 4.2, 6.0)
	var dan_at: Vector3 = to_local(_operative_two.global_position)
	var victor_at: Vector3 = to_local(_operative_one.global_position)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, dan_at + Vector3(1.4, 0.0, -3.0), CharacterAnimator.ANIM_TALK)
	var victor: CutsceneActor = _stage_actor(
		CutsceneActor.Kind.VICTOR, Vector3(-14.8, 0.0, 19.4), victor_at, CharacterAnimator.ANIM_IDLE, true
	)
	var lines: Array[Dictionary] = get_intro_lines()
	var dan_face: Vector3 = dan_at + Vector3(0.0, 1.5, 0.0)
	var dark_side: Transform3D = CutsceneShot.look(Vector3(-13.0, 2.0, 21.6), Vector3(-19.4, 2.6, 11.0))
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(13.0, 1.5, 22.4), facade),
			CutsceneShot.look(Vector3(5.6, 2.6, 20.2), facade + Vector3(-1.5, 0.4, 0.0)), 4.6, TITLE_CARD,
			_say_once.bind(&"auction_intro", lines)
		),
		CutsceneShot.create(
			CutsceneShot.look(dan_face + Vector3(1.9, 0.0, -2.2), dan_face),
			CutsceneShot.look(dan_face + Vector3(0.9, 0.08, -1.7), dan_face), 4.2
		),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(-11.6, 1.8, 22.2), Vector3(-17.0, 1.6, 16.0)), dark_side, 5.0, "",
			func() -> void: victor.walk_to(victor_at, 4.6)
		),
		CutsceneShot.create(dark_side, _get_hero_view(), 2.2),
	]


func _on_objective_secured(character: PlayerCharacter) -> void:
	super._on_objective_secured(character)
	_set_objective(OBJECTIVE_ESCAPE)
	_hud.show_feedback("Дешифратор у нас! Уходим к машине", 3.0)
	if not are_cutscenes_enabled():
		_say_once(&"decoder_key", get_key_lines())
		return
	_play_cutscene(_build_key_shots(), _on_key_scene_finished)


func _on_key_scene_finished() -> void:
	_key.set_key_shown(false)
	_set_gameplay_suspended(false)


## The key in its cradle, then two faces that have stopped trusting each other.
func _build_key_shots() -> Array[CutsceneShot]:
	var lines: Array[Dictionary] = get_key_lines()
	var cradle: Vector3 = _key.global_position + Vector3(0.0, 1.05, 0.0)
	var victor: CutsceneActor = _stage_double(_operative_one, CharacterAnimator.ANIM_IDLE)
	var dan: CutsceneActor = _stage_double(_operative_two, CharacterAnimator.ANIM_TALK)
	var first: float = lines[0]["duration"] as float
	var second: float = lines[1]["duration"] as float
	var third: float = lines[2]["duration"] as float
	var last: Transform3D = _close_up(dan, 1.5, -0.3)
	_key.set_key_shown(true)
	return [
		CutsceneShot.create(
			CutsceneShot.look(cradle + Vector3(-1.1, 0.75, 1.5), cradle),
			CutsceneShot.look(cradle + Vector3(-0.35, 0.35, 0.9), cradle), first, "", _say_once.bind(&"decoder_key", lines)
		),
		CutsceneShot.create(_close_up(dan, 2.1, 0.45), _close_up(dan, 1.5, 0.35), second, "", _key.set_key_shown.bind(false)),
		CutsceneShot.create(_close_up(victor, 2.0, -0.4), _close_up(victor, 1.6, -0.3), third),
		CutsceneShot.create(_close_up(dan, 1.9, -0.45), last, lines[3]["duration"] as float),
		CutsceneShot.create(last, _get_hero_view(), 1.4),
	]


func _present_mission_complete() -> void:
	if not are_cutscenes_enabled():
		super._present_mission_complete()
		return
	_play_cutscene(_build_outro_shots(), _on_outro_finished, true)


func _build_outro_shots() -> Array[CutsceneShot]:
	var dan_at: Vector3 = Vector3(-18.9, 0.0, 18.4)
	var victor_at: Vector3 = Vector3(-17.4, 0.0, 19.8)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, victor_at, CharacterAnimator.ANIM_TALK)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor_at, dan_at, CharacterAnimator.ANIM_IDLE)
	var lines: Array[Dictionary] = get_outro_lines()
	var dan_face: Vector3 = dan_at + Vector3(0.0, 1.55, 0.0)
	var victor_face: Vector3 = victor_at + Vector3(0.0, 1.55, 0.0)
	var over_shoulder: Transform3D = CutsceneShot.look(Vector3(-16.7, 1.75, 20.9), dan_face)
	var rising: Transform3D = CutsceneShot.look(Vector3(-15.6, 3.2, 22.6), Vector3(-17.6, 1.4, 18.0))
	var half: float = _lines_duration(lines) * 0.5
	return [
		CutsceneShot.create(CutsceneShot.look(Vector3(-16.2, 1.7, 16.6), (dan_face + victor_face) * 0.5), over_shoulder, half, "", _say_once.bind(&"auction_outro", lines)),
		CutsceneShot.create(CutsceneShot.look(dan_face + Vector3(0.2, 0.05, -1.4), victor_face), CutsceneShot.look(dan_face + Vector3(0.5, 0.1, -0.9), victor_face), half),
		CutsceneShot.create(rising, CutsceneShot.look(Vector3(-13.0, 11.0, 27.0), Vector3(-3.0, 2.5, 3.0)), 4.0),
	]


## The breach trips the fire interlock, so the gate at the top of the stairs opens too.
func _on_jammed_door_opened(character: PlayerCharacter) -> void:
	super._on_jammed_door_opened(character)
	_service_gate.open()
	_hud.show_feedback("Служебная лестница и щиток зала открыты", 2.4)
	NoiseSystem.draw_attention(get_tree(), _jammed_door.global_position, DOOR_KICK_NOISE_RADIUS, DOOR_KICK_SUSPICION, true)
	_say_once(&"service_door", [
		_line(RadioDialogueManager.SPEAKER_DAN, "Дверь сама упала, честное слово. Тут лестница наверх и щиток зала — это по твоей части.", 4.4),
	])


func _on_panel_cut(_character: PlayerCharacter, panel: ElectricPanelInteractable) -> void:
	if panel == _hall_panel:
		_hud.show_feedback("Камера зала ослепла — витрина без присмотра", 2.6)
		_say_once(&"hall_panel", [
			_line(RadioDialogueManager.SPEAKER_DAN, "Чёрный сокол, лот тринадцать. Никто на него не смотрит, Вик. Совсем никто.", 4.0),
		])
		return
	_hud.show_feedback("Камеры техэтажа обесточены", 2.4)
	_say_once(&"tech_panel", [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Техэтаж ослеп. Иду к серверной, держи их внизу.", 3.2),
	])


func _on_security_door_toggled(opened: bool, door: SecurityDoorInteractable) -> void:
	super._on_security_door_toggled(opened, door)
	if opened:
		_hud.show_feedback("Серверная открыта", 2.0)


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	super._on_bonus_loot_secured(character, amount, was_loud)
	_hud.show_feedback("Чёрный сокол: +$%d%s" % [amount, " (ЗАЛ ПОДНЯТ ПО ТРЕВОГЕ!)" if was_loud else ""], 3.0)
	var text: String = "Стекло бьётся громче, чем я помню. Но птичка наша!" if was_loud else "Стекло на место, птичку под пиджак. Лучший аукцион в моей жизни."
	_say_once(&"rare_lot", [_line(RadioDialogueManager.SPEAKER_DAN, text, 3.6)])


func _on_bonus_safe_cancelled() -> void:
	_hud.show_feedback("Вскрытие витрины прервано", 1.8)
