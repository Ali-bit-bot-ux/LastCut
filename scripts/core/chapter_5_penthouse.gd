class_name Chapter5Penthouse
extends StoryChapter
## The last job: up through an unfinished tower into the Broker's penthouse. Take the evidence and leave,
## or touch the main vault and race his reinforcements. Decides which of the three finales is played.

const TITLE_CARD: String = "ГЛАВА 5 — ПОСЛЕДНЯЯ ДОЛЯ"
const ENDING_SCREEN_SCENE_PATH: String = "res://scenes/ending_screen.tscn"
const OBJECTIVE_CLIMB: String = "Цель: Подняться в пентхаус — по лесам или через лестничную шахту"
const OBJECTIVE_OFFICE: String = "Цель: Взломать кабинет Брокера"
const OBJECTIVE_FOLDER: String = "Цель: Забрать компромат со стола"
const OBJECTIVE_LEAVE: String = "Цель: Уйти чисто на вертолётную площадку — или рискнуть и вскрыть главный сейф"
const OBJECTIVE_RACE: String = "Цель: На площадку, пока не пришла подмога!"
const OBJECTIVE_LATE: String = "Цель: Прорваться к вертолёту"
const REASON_PARTNER_DOWN: String = "Сначала поднимите напарника"
const NOTE_BLUEPRINT: StringName = &"note_blueprint"
const NOTE_LEDGER: StringName = &"note_ledger"
const FLOOR_2: float = 4.2
const ELITE_HEALTH: float = 130.0
const ELITE_DAMAGE: float = 20.0
## More living guards than this would hurt both fairness and phones.
const MAX_LIVING_GUARDS: int = 7

## Seconds from the first touch of the vault to the arrival of the reinforcements.
@export var alarm_duration: float = 75.0

@onready var _folder: EvidenceFolder = $Interactables/TargetCase as EvidenceFolder
@onready var _office_door: SecurityDoorInteractable = $Interactables/OfficeDoor as SecurityDoorInteractable
@onready var _vault: BrokerVault = $Interactables/BonusSafe as BrokerVault
@onready var _penthouse_panel: ElectricPanelInteractable = $Interactables/PenthousePanel as ElectricPanelInteractable

var _broker: CutsceneActor = null
var _reached_penthouse: bool = false
var _alarm_left: float = -1.0
var _first_squad_sent: bool = false
var _critical_risk: bool = false
var _ending: StringName = &""
var _ending_stage: EndingStage = null
var _ending_screen: EndingScreen = null


func _ready() -> void:
	super._ready()
	_tune_movement(self)
	_vault.lock_touched.connect(_on_vault_touched)
	# Behind armoured glass with his back to the room: a silhouette against the city.
	_broker = CutsceneActor.create(CutsceneActor.Kind.BROKER, Vector3(-13.2, FLOOR_2, -9.4), Vector3(-20.0, FLOOR_2, -10.4))
	_broker.name = "Broker"
	add_child(_broker)
	_set_objective(OBJECTIVE_CLIMB)


func _process(delta: float) -> void:
	super._process(delta)
	if _mission_ended or is_cutscene_playing() or _planning_active:
		return
	_folder.set_blocker(REASON_PARTNER_DOWN if _is_partner_down() else "")
	var active: PlayerCharacter = _switcher.get_active_character()
	if not _reached_penthouse and active != null and active.global_position.y > global_position.y + FLOOR_2 - 0.4:
		_on_penthouse_reached()
	if _alarm_left >= 0.0:
		_update_alarm(delta)


func get_chapter_number() -> int:
	return 5


func _leaves_together() -> bool:
	return true


func get_primary_loot_value() -> int:
	return 0


func get_vault() -> BrokerVault:
	return _vault


func get_office_door() -> SecurityDoorInteractable:
	return _office_door


func get_penthouse_panel() -> ElectricPanelInteractable:
	return _penthouse_panel


func get_broker() -> CutsceneActor:
	return _broker


func is_risk_critical() -> bool:
	return _critical_risk


func get_ending() -> StringName:
	return _ending


func get_ending_stage() -> EndingStage:
	return _ending_stage


func get_ending_screen() -> EndingScreen:
	return _ending_screen


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-24.0, -32.0), Vector2(26.0, 18.0)]


func get_tactical_points() -> Array[Dictionary]:
	return [
		{
			"id": &"scaffold",
			"label": "Строительные леса",
			"position": Vector3(-16.6, 0.0, 13.0),
			"bluff_recommended": false,
		},
		{
			"id": &"shaft_door",
			"label": "Дверь лестничной шахты",
			"position": Vector3(13.0, 0.0, 7.2),
			"bluff_recommended": false,
		},
		{
			"id": &"site_patrol",
			"label": "Патруль стройки (Блеф)",
			"position": Vector3(-6.4, 0.0, 3.0),
			"bluff_recommended": true,
		},
		{
			"id": &"site_panel",
			"label": "Щиток стройплощадки",
			"position": Vector3(7.8, 0.0, -2.0),
			"bluff_recommended": false,
		},
	]


static func get_intro_lines(is_trusted: bool) -> Array[Dictionary]:
	var lines: Array[Dictionary] = [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Сорок второй этаж. Ниже — бетон и ветер, выше — его стекло и его люди.", 4.2),
	]
	if is_trusted:
		lines.append(_line(RadioDialogueManager.SPEAKER_DAN, "Всю жизнь бежал от этого человека. А теперь еду к нему на лифте.", 3.8))
		lines.append(_line(RadioDialogueManager.SPEAKER_VICTOR, "Вместе вошли — вместе вышли. Начали.", 3.0))
	else:
		lines.append(_line(RadioDialogueManager.SPEAKER_DAN, "Значит, до его двери вместе, а там каждый сам?", 3.4))
		lines.append(_line(RadioDialogueManager.SPEAKER_VICTOR, "Ты правильно запомнил. Начали.", 3.0))
	return lines


static func get_folder_lines(is_trusted: bool, alarm_seconds: int) -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Договоры, счета, фамилии. Карпов, порт, мы. Это конец, Марк.", 4.0),
		_line(RadioDialogueManager.SPEAKER_BROKER, "Конец — это когда нечего предложить. За вашей спиной сейф. Полмиллиона, господа.", 4.8),
		_line(RadioDialogueManager.SPEAKER_BROKER, "Но тронете замок — и через %d секунд здесь будет вся моя охрана. Вы ведь любите считать, Виктор." % alarm_seconds, 5.2),
		_line(RadioDialogueManager.SPEAKER_DAN, "Решай, Вик. Я с тобой в любом случае." if is_trusted else "Тебе решать. Я своё уже нарешал.", 3.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Папка у нас. Вертолёт на площадке. Остальное — наша жадность.", 3.8),
	]


func get_note_lines(note_id: StringName) -> Array[Dictionary]:
	match note_id:
		NOTE_BLUEPRINT:
			return [
				_line(RadioDialogueManager.SPEAKER_VICTOR, "План этажа. Кабинет за гостиной, сейф в восточной стене. Стекло у окна бронированное: он прячется за ним.", 4.8),
			]
		NOTE_LEDGER:
			return [
				_line(RadioDialogueManager.SPEAKER_DAN, "Счёт за бар. Одна бутылка стоит как мой старый долг.", 3.4),
				_line(RadioDialogueManager.SPEAKER_VICTOR, "Он и продал тебя по цене бутылки.", 2.8),
			]
	return []


func _is_dan_trusted() -> bool:
	var story: StoryState = StoryState.get_instance(get_tree())
	return story == null or story.trust_dan


func _get_objective_position() -> Vector3:
	return _extraction_zone.global_position if _primary_secured else super._get_objective_position()


func _get_map_style() -> Dictionary:
	return {
		"safe_label": "СЕЙФ",
		MapSchematic.KEY: [
			MapSchematic.item(MapSchematic.BALCONY, -18.0, -14.0, 18.0, 16.0),
			MapSchematic.item(MapSchematic.BUILDING, -15.0, -14.0, 18.0, 4.0),
			MapSchematic.item(MapSchematic.BALCONY, -15.0, -14.0, 2.0, -5.0),
			MapSchematic.item(MapSchematic.BALCONY, -7.0, -31.0, 15.0, -14.0),
			MapSchematic.item(MapSchematic.STAIRS, -17.8, 4.0, -15.4, 11.6),
			MapSchematic.item(MapSchematic.STAIRS, 12.4, -5.2, 14.8, 2.4),
			MapSchematic.item(MapSchematic.CAR, 2.2, -27.2, 5.8, -22.0),
		],
	}


func _begin_mission() -> void:
	var lines: Array[Dictionary] = get_intro_lines(_is_dan_trusted())
	if not are_cutscenes_enabled():
		_say_once(&"penthouse_intro", lines)
		return
	_play_cutscene(_build_intro_shots(lines), _set_gameplay_suspended.bind(false))


## Along the glass front in the rain, down to the freight lift, into the eyes of the hero.
func _build_intro_shots(lines: Array[Dictionary]) -> Array[CutsceneShot]:
	var victor_at: Vector3 = to_local(_operative_one.global_position)
	var dan_at: Vector3 = to_local(_operative_two.global_position)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor_at, victor_at + Vector3.FORWARD, CharacterAnimator.ANIM_IDLE, true)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, dan_at + Vector3(-0.8, 0.0, -1.0), CharacterAnimator.ANIM_IDLE, true)
	var lift: Transform3D = CutsceneShot.look(Vector3(0.6, 1.7, 9.8), Vector3(0.0, 1.45, 14.8))
	var total: float = _lines_duration(lines)
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(34.0, 14.0, 25.0), Vector3(4.0, 5.0, 0.0)),
			CutsceneShot.look(Vector3(-9.0, 8.4, 22.0), Vector3(-3.0, 5.4, 0.0)), maxf(total * 0.55, 5.0), TITLE_CARD,
			_say_once.bind(&"penthouse_intro", lines)
		),
		CutsceneShot.create(lift, CutsceneShot.look(Vector3(0.2, 1.65, 11.6), Vector3(0.0, 1.5, 14.8)), total * 0.45),
		CutsceneShot.create(CutsceneShot.look(Vector3(-1.4, 2.2, 15.2), Vector3(0.0, 1.2, 6.0)), _get_hero_view(), 1.8),
	]


func _on_penthouse_reached() -> void:
	_reached_penthouse = true
	if not _primary_secured:
		_set_objective(OBJECTIVE_OFFICE)
	_say_once(&"penthouse_reached", [
		_line(RadioDialogueManager.SPEAKER_BROKER, "Вы поднялись выше, чем я рассчитывал. Проходите, дверь кабинета вас займёт.", 4.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Он нас видит. Элита внутри: бронежилеты, руки на оружии. Аккуратно.", 3.8),
	])


func _on_security_door_toggled(opened: bool, door: SecurityDoorInteractable) -> void:
	super._on_security_door_toggled(opened, door)
	if door == _office_door and opened and not _primary_secured:
		_set_objective(OBJECTIVE_FOLDER)
		_hud.show_feedback("Кабинет Брокера открыт", 2.2)


func _on_jammed_door_opened(character: PlayerCharacter) -> void:
	super._on_jammed_door_opened(character)
	_hud.show_feedback("Лестничная шахта открыта — прямо в гостиную", 2.4)


func _on_panel_cut(_character: PlayerCharacter, panel: ElectricPanelInteractable) -> void:
	_hud.show_feedback("Камеры пентхауса отключены" if panel == _penthouse_panel else "Камеры и прожектор стройки отключены", 2.4)


func _on_objective_secured(character: PlayerCharacter) -> void:
	super._on_objective_secured(character)
	_vault.arm()
	_set_objective(OBJECTIVE_LEAVE)
	_hud.show_feedback("Компромат у нас. Площадка на севере", 3.0)
	var lines: Array[Dictionary] = get_folder_lines(_is_dan_trusted(), int(alarm_duration))
	if not are_cutscenes_enabled():
		_say_once(&"broker_offer", lines)
		return
	_play_cutscene(_build_folder_shots(lines), _on_folder_scene_finished)


func _on_folder_scene_finished() -> void:
	_set_gameplay_suspended(false)
	if not _is_partner_down():
		_bring_partner_to(Vector3(-5.4, FLOOR_2 + 0.05, -6.8))


## The folder, the silhouette against the city, the vault behind their backs.
func _build_folder_shots(lines: Array[Dictionary]) -> Array[CutsceneShot]:
	var victor_at: Vector3 = Vector3(-5.6, FLOOR_2, -9.1)
	var dan_at: Vector3 = Vector3(-4.4, FLOOR_2, -7.2)
	var broker_face: Vector3 = _broker.position + Vector3(0.0, 1.6, 0.0)
	var victor: CutsceneActor = _stage_actor(CutsceneActor.Kind.VICTOR, victor_at, victor_at + Vector3.FORWARD)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, _broker.position, CharacterAnimator.ANIM_IDLE, true)
	var victor_face: Vector3 = victor_at + Vector3(0.0, 1.55, 0.0)
	var dan_face: Vector3 = dan_at + Vector3(0.0, 1.55, 0.0)
	var vault: Vector3 = _vault.position + Vector3(0.0, BrokerVault.CENTER_Y, 0.0)
	var bay_near: Transform3D = CutsceneShot.look(Vector3(-9.6, FLOOR_2 + 1.6, -8.9), broker_face)
	var turn_to_broker: Callable = func() -> void:
		victor.face(_broker.position)
		_broker.face(victor_at)
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(-4.0, FLOOR_2 + 2.0, -11.6), victor_face - Vector3(0.0, 0.4, 0.0)),
			CutsceneShot.look(Vector3(-4.6, FLOOR_2 + 1.75, -11.0), victor_face - Vector3(0.0, 0.15, 0.0)), lines[0]["duration"] as float, "",
			_say_once.bind(&"broker_offer", lines)
		),
		CutsceneShot.create(CutsceneShot.look(Vector3(-7.0, FLOOR_2 + 1.7, -8.2), broker_face), bay_near, lines[1]["duration"] as float),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(-3.6, FLOOR_2 + 1.6, -9.4), vault), CutsceneShot.look(Vector3(-1.4, FLOOR_2 + 1.5, -10.0), vault), lines[2]["duration"] as float, "", turn_to_broker
		),
		CutsceneShot.create(
			CutsceneShot.look(dan_face + Vector3(-1.5, 0.05, -1.4), dan_face), CutsceneShot.look(dan_face + Vector3(-1.1, 0.05, -1.1), dan_face), lines[3]["duration"] as float
		),
		CutsceneShot.create(
			CutsceneShot.look(victor_face + Vector3(-1.7, 0.1, 0.5), victor_face), _get_hero_view(), lines[4]["duration"] as float
		),
	]


func _on_vault_touched(_character: PlayerCharacter) -> void:
	_alarm_left = alarm_duration
	# The siren is on, whatever the guards have or have not seen.
	_went_loud = true
	_play_alert_sting()
	for node: Node in $Beacons.get_children():
		if node is AlarmBeacon:
			(node as AlarmBeacon).set_active(true)
	_set_objective(OBJECTIVE_RACE)
	_hud.show_feedback("Замок под сигнализацией: подмога через %d с" % int(alarm_duration), 3.4)
	_say_once(&"vault_touched", [_line(RadioDialogueManager.SPEAKER_BROKER, "Предсказуемо. Время пошло, господа.", 2.8)])


func _update_alarm(delta: float) -> void:
	_alarm_left -= delta
	if not _first_squad_sent and _alarm_left < alarm_duration * 0.5:
		_first_squad_sent = true
		_send_squad("Squad", ["CoreTop", "LiftSpawn"], ["HallA", "HallC", "LoungeB"])
		_hud.show_feedback("Первые поднялись по шахте!", 2.6)
	if _alarm_left >= 0.0:
		_hud.set_countdown("ПОДМОГА", _alarm_left)
		return
	_alarm_left = -1.0
	_critical_risk = true
	_hud.hide_countdown()
	_send_squad("PadSquad", ["PadSpawn", "PadA"], ["PadB", "PadA", "PadC"])
	_set_objective(OBJECTIVE_LATE)
	_hud.show_feedback("ПОДМОГА НА ПЛОЩАДКЕ!", 3.4)
	_say_once(&"too_late", [
		_line(RadioDialogueManager.SPEAKER_DAN, "Всё, они на площадке. Чисто уже не выйдем, Вик.", 3.4),
	])


func _send_squad(squad_name: String, spawns: Array[String], route: Array[String]) -> void:
	var living: int = 0
	for guard: GuardAI in _guards:
		if is_instance_valid(guard) and not guard.is_neutralized():
			living += 1
	var points: Array[Vector3] = []
	for marker_name: String in route:
		points.append(_mark(marker_name))
	# At least one man always comes, however many are still on their feet.
	for i: int in range(clampi(MAX_LIVING_GUARDS - living, 1, spawns.size())):
		var guard: GuardAI = _spawn_guard("%s%d" % [squad_name, i + 1], _mark(spawns[i]), points, 1)
		guard.shot_damage = ELITE_DAMAGE
		guard.get_health().configure(ELITE_HEALTH, false, 0.1)


func _mark(marker_name: String) -> Vector3:
	return ($PatrolWaypoints.get_node(marker_name) as Marker3D).position


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	super._on_bonus_loot_secured(character, amount, was_loud)
	_hud.show_feedback("Главный сейф: +$%d. На площадку!" % amount, 3.0)
	_say_once(&"vault_open", [_line(RadioDialogueManager.SPEAKER_DAN, "Полмиллиона, Вик! Хватай и бегом!", 2.8)])


func _on_bonus_safe_cancelled() -> void:
	_hud.show_feedback("Вскрытие сейфа прервано, а таймер идёт", 2.2)


## No summary panel after the last chapter: a finale, then the epilogue.
func _present_mission_complete() -> void:
	_hud.hide_countdown()
	_ending = EndingCatalog.resolve(_is_dan_trusted(), _bonus_secured, _critical_risk)
	var story: StoryState = StoryState.get_instance(get_tree())
	if story != null:
		story.record_ending(_ending)
	if not are_cutscenes_enabled():
		_set_gameplay_suspended(true)
		_show_ending_screen()
		return
	_play_ending()


func _play_ending() -> void:
	_clear_stage()
	_ending_stage = (load(EndingCatalog.get_stage_path(_ending)) as PackedScene).instantiate() as EndingStage
	_ending_stage.position = EndingStage.STAGE_OFFSET
	add_child(_ending_stage)
	# Whoever the player led to the helicopter gets away.
	var is_victor: bool = _switcher.get_active_character() == _operative_one
	_ending_stage.setup(CutsceneActor.Kind.VICTOR if is_victor else CutsceneActor.Kind.DAN)
	_hide_location()
	_cutscenes.set_environment(_get_ending_environment())
	if _ending == EndingCatalog.CLEAN_EXIT:
		# The only finale without rain.
		var audio: AudioManager = AudioManager.get_instance(get_tree())
		if audio != null:
			audio.stop_rain_ambience()
	var shots: Array[CutsceneShot] = _ending_stage.build_shots(_say_once.bind(&"finale", _ending_stage.get_lines()))
	# The actors exist only now.
	_apply_graphics()
	_play_cutscene(shots, _show_ending_screen, true)


func _get_ending_environment() -> Environment:
	if GameSettings.get_instance(get_tree()).graphics == GameSettings.Graphics.HIGH:
		return _ending_stage.environment
	var simple: Environment = _ending_stage.environment.duplicate() as Environment
	GraphicsPreset.simplify_environment(simple)
	return simple


## The tower is far out of sight; hiding it also switches off its lights and rain.
func _hide_location() -> void:
	for child: Node in get_children():
		if child is Node3D and child != _ending_stage:
			(child as Node3D).visible = false
	$Guards.process_mode = Node.PROCESS_MODE_DISABLED


func _show_ending_screen() -> void:
	if _ending_stage != null:
		_ending_stage.finish()
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_ending_screen = (load(ENDING_SCREEN_SCENE_PATH) as PackedScene).instantiate() as EndingScreen
	add_child(_ending_screen)
	_ending_screen.main_menu_requested.connect(_on_main_menu_requested)
	_ending_screen.open(_ending, StoryState.get_instance(get_tree()))
	mission_completed.emit(_finished_silently, get_primary_loot_value(), _bonus_secured, _bonus_value)
