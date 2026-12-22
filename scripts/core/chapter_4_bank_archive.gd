class_name Chapter4BankArchive
extends StoryChapter
## A trap in a bank archive: start the decryption, hold out, learn the truth about Dan, break out.
## The choice before the exit decides StoryState.trust_dan.

enum Phase {
	APPROACH = 0,
	DECRYPTING = 1,
	READ_FILES = 2,
	ESCAPE = 3,
	DECIDED = 4,
}

const TITLE_CARD: String = "ГЛАВА 4 — ЧЕРНАЯ СМЕНА"
const CHOICE_OVERLAY_SCENE_PATH: String = "res://scenes/choice_overlay.tscn"
const OBJECTIVE_START: String = "Цель: Запустить дешифровку на терминале в центре архива"
const OBJECTIVE_HOLD: String = "Цель: Продержаться, пока идёт дешифровка"
const OBJECTIVE_READ: String = "Цель: Прочитать файлы на терминале"
const OBJECTIVE_AIRLOCK: String = "Цель: Подняться на галерею и взломать грузовой шлюз"
const OBJECTIVE_BREACH: String = "Цель: Дэн, выбей аварийную дверь шлюза"
const OBJECTIVE_DOCK: String = "Цель: К погрузочной площадке"
const OBJECTIVE_CAR: String = "Цель: К машине!"
const REASON_VAULT: String = "Мастер-коды ещё зашифрованы"
const REASON_AIRLOCK: String = "Шлюз обесточен. Нужны коды из файлов"
const REASON_SECURITY: String = "Открывается только изнутри"
const REASON_LOCKDOWN: String = "Заблокировано Брокером"
const REASON_PARTNER_DOWN: String = "Сначала поднимите напарника"
const NOTE_DEBT: StringName = &"note_debt"
const NOTE_KARPOV: StringName = &"note_karpov"
const FLOOR_2: float = 3.6
const LOBBY_Z: float = 11.0

## How long the master codes open the secret cells.
@export var cells_window: float = 75.0
@export var first_wave_delay: float = 6.0
@export var second_wave_delay: float = 7.0

@onready var _terminal: DecryptTerminal = $Interactables/TargetCase as DecryptTerminal
@onready var _cells: DepositCells = $Interactables/BonusSafe as DepositCells
@onready var _entry_airlock: SecurityDoorInteractable = $Interactables/EntryAirlock as SecurityDoorInteractable
@onready var _assault_gate: SecurityDoorInteractable = $Interactables/AssaultGate as SecurityDoorInteractable
@onready var _vault_gate: SecurityDoorInteractable = $Interactables/VaultGate as SecurityDoorInteractable
@onready var _exit_airlock: SecurityDoorInteractable = $Interactables/ExitAirlock as SecurityDoorInteractable
@onready var _choice_zone: Area3D = $ChoiceZone as Area3D

var _phase: Phase = Phase.APPROACH
var _wave_timer: float = -1.0
var _cells_left: float = -1.0
var _choice_overlay: ChoiceOverlay = null
var _dan_was_saved: bool = false


func _ready() -> void:
	super._ready()
	_tune_movement(self)
	_vault_gate.close_and_lock(REASON_VAULT)
	_exit_airlock.close_and_lock(REASON_AIRLOCK)
	_assault_gate.close_and_lock(REASON_SECURITY)
	_terminal.decryption_started.connect(_on_decryption_started)
	_terminal.decryption_finished.connect(_on_decryption_finished)
	_choice_zone.body_entered.connect(_on_choice_zone_entered)
	_operative_two.revived_completed.connect(func(_dan: PlayerCharacter) -> void: _dan_was_saved = true)
	_set_objective(OBJECTIVE_START)


func _process(delta: float) -> void:
	super._process(delta)
	if _mission_ended or is_cutscene_playing() or is_choice_open():
		return
	_terminal.set_blocker(REASON_PARTNER_DOWN if _is_partner_down() else "")
	_update_waves(delta)
	# The zone signal is not enough: the partner may be revived while the hero already stands inside.
	var active: PlayerCharacter = _switcher.get_active_character()
	if _phase == Phase.ESCAPE and not _switcher.is_transitioning() and not _is_partner_down() and _choice_zone.overlaps_body(active):
		_on_choice_zone_entered(active)
	if _phase == Phase.DECRYPTING:
		_hud.set_countdown("ДЕШИФРОВКА", _terminal.get_seconds_left(), DecryptTerminal.RUNNING_COLOR)
	elif _cells_left >= 0.0:
		_update_cells(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not is_choice_open():
		super._unhandled_input(event)


func get_chapter_number() -> int:
	return 4


func _leaves_together() -> bool:
	return true


func get_primary_loot_value() -> int:
	return 0


func get_phase() -> Phase:
	return _phase


func get_terminal() -> DecryptTerminal:
	return _terminal


func get_cells() -> DepositCells:
	return _cells


func get_exit_airlock() -> SecurityDoorInteractable:
	return _exit_airlock


func get_vault_gate() -> SecurityDoorInteractable:
	return _vault_gate


func get_choice_overlay() -> ChoiceOverlay:
	return _choice_overlay


func is_choice_open() -> bool:
	return _choice_overlay != null and _choice_overlay.is_open()


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-26.0, -32.0), Vector2(26.0, 20.0)]


func get_tactical_points() -> Array[Dictionary]:
	return [
		{
			"id": &"stacks_west",
			"label": "Западные стеллажи",
			"position": Vector3(-8.2, 0.0, 4.0),
			"bluff_recommended": false,
		},
		{
			"id": &"watch_bluff",
			"label": "Ночной сторож (Блеф)",
			"position": Vector3(8.2, 0.0, 4.0),
			"bluff_recommended": true,
		},
		{
			"id": &"panel_room",
			"label": "Щитовая видеонаблюдения",
			"position": Vector3(-14.0, 0.0, -13.6),
			"bluff_recommended": false,
		},
		{
			"id": &"cage",
			"label": "У клетки терминала",
			"position": Vector3(0.0, 0.0, 1.6),
			"bluff_recommended": false,
		},
	]


static func get_intro_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Ночная смена — три сторожа. В центре клетка с терминалом: он читает всё, что спрятано.", 4.4),
		_line(RadioDialogueManager.SPEAKER_DAN, "Последний раз прошу, Вик. Сожжём флешку и уедем.", 3.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Ты просишь слишком часто. Заходим.", 2.8),
	]


static func get_broker_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_BROKER, "Добрый вечер, Виктор. Вы всё-таки донесли мою флешку до терминала. Ценю упорство.", 4.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Марк. Значит, это вы нас сдали.", 2.8),
		_line(RadioDialogueManager.SPEAKER_BROKER, "Списал. Это бухгалтерия, а не предательство. Входы закрыты, господа. Смена у вас сегодня чёрная.", 5.0),
		_line(RadioDialogueManager.SPEAKER_DAN, "Вик, глуши эту шарманку! Уходим!", 2.6),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Нет. Минута — и мы узнаем всё.", 2.8),
	]


static func get_twist_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Договор. Исполнитель — Дэн. «Привести инженера на Причал номер четыре».", 4.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Ты сам меня туда привёл.", 2.8),
		_line(RadioDialogueManager.SPEAKER_DAN, "Он держал меня за горло старым долгом, Вик. Сказал: приведёшь того, кто вскроет склад, — и вы оба свободны.", 5.6),
		_line(RadioDialogueManager.SPEAKER_DAN, "Я думал, зайдём тихо и выйдем. Что нас заказали — не знал. Клянусь.", 4.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Мотель. Аукцион. Ты каждый раз понимал, кто за нами идёт. И молчал.", 4.2),
		_line(RadioDialogueManager.SPEAKER_DAN, "Я вытащить нас хотел! Обоих!", 2.6),
		_line(RadioDialogueManager.SPEAKER_BROKER, "Трогательно. Заканчивайте, господа: провожатые уже в вестибюле.", 3.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Потом договорим. К грузовому шлюзу, живо.", 2.8),
	]


static func get_choice_lines(dan_was_saved: bool) -> Array[Dictionary]:
	var lines: Array[Dictionary] = [
		_line(RadioDialogueManager.SPEAKER_DAN, "Дальше только дождь и машина. Скажи что-нибудь. Хоть врежь мне.", 3.8),
	]
	if dan_was_saved:
		lines.append(_line(RadioDialogueManager.SPEAKER_DAN, "Там, внизу, ты меня поднял. Мог ведь и оставить.", 3.2))
	lines.append(_line(RadioDialogueManager.SPEAKER_VICTOR, "Марк сидит в пентхаусе на недостроенной высотке. Я еду закрыть счёт.", 4.0))
	lines.append(_line(RadioDialogueManager.SPEAKER_DAN, "Тогда решай сейчас. Мы едем — или ты едешь?", 3.2))
	return lines


static func get_answer_lines(is_trusted: bool) -> Array[Dictionary]:
	if is_trusted:
		return [
			_line(RadioDialogueManager.SPEAKER_VICTOR, "Три года назад ты вытащил меня со дна. Мы едем, Дэн. Вместе.", 4.2),
			_line(RadioDialogueManager.SPEAKER_DAN, "До конца, Вик. Больше никаких тайн.", 3.0),
		]
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "До Брокера нам по пути. Дальше каждый сам за себя.", 3.6),
		_line(RadioDialogueManager.SPEAKER_DAN, "...Справедливо. Спину я тебе всё равно прикрою.", 3.4),
	]


static func get_outro_lines(is_trusted: bool) -> Array[Dictionary]:
	if is_trusted:
		return [
			_line(RadioDialogueManager.SPEAKER_DAN, "Знаешь, что в договоре хуже всего? Он даже моё имя с ошибкой написал сначала.", 4.4),
			_line(RadioDialogueManager.SPEAKER_VICTOR, "Напомним ему, как оно пишется. Заводи.", 3.2),
		]
	return [
		_line(RadioDialogueManager.SPEAKER_DAN, "Можно я поведу?", 2.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Поведу я. И руки держи на виду.", 3.0),
	]


func get_note_lines(note_id: StringName) -> Array[Dictionary]:
	match note_id:
		NOTE_DEBT:
			return [
				_line(RadioDialogueManager.SPEAKER_VICTOR, "Долговая расписка. Шесть нулей, фамилия вырвана. Кредитор — «М».", 3.8),
				_line(RadioDialogueManager.SPEAKER_DAN, "Мало ли кто кому должен. Идём.", 2.6),
			]
		NOTE_KARPOV:
			return [
				_line(RadioDialogueManager.SPEAKER_VICTOR, "Дело Карпова. Две бригады исполнителей пропали без вести после его складов. Мы должны были стать третьей.", 5.0),
			]
	return []


func _get_mission_complete_title() -> String:
	return "ВЫБРАЛИСЬ ИЗ АРХИВА"


func _get_objective_position() -> Vector3:
	match _phase:
		Phase.ESCAPE:
			return _choice_zone.global_position if _jammed_door.is_open() else _exit_airlock.global_position
		Phase.DECIDED:
			return _extraction_zone.global_position
	return _terminal.global_position


func _get_map_style() -> Dictionary:
	return {
		"safe_label": "ЯЧЕЙКИ",
		MapSchematic.KEY: [
			MapSchematic.item(MapSchematic.BUILDING, -20.0, -18.0, 20.0, 12.0),
			MapSchematic.item(MapSchematic.BUILDING, -6.0, 12.0, 6.0, 18.0),
			MapSchematic.item(MapSchematic.BALCONY, -20.0, -12.0, 20.0, -9.0),
			MapSchematic.item(MapSchematic.BALCONY, -3.4, -5.0, 3.4, 0.2),
			MapSchematic.item(MapSchematic.BALCONY, 0.0, -32.0, 24.0, -18.0),
			MapSchematic.item(MapSchematic.STAIRS, -19.7, -9.0, -17.5, -1.8),
			MapSchematic.item(MapSchematic.STAIRS, 17.5, -9.0, 19.7, -1.8),
			MapSchematic.item(MapSchematic.CAR, 17.6, -27.8, 19.6, -23.0),
		],
	}


func _begin_mission() -> void:
	if not are_cutscenes_enabled():
		_say_once(&"archive_intro", get_intro_lines())
		return
	_play_cutscene(_build_intro_shots(), _set_gameplay_suspended.bind(false))


## Over the dark stacks towards the glowing cage, then back to the two men in the lobby.
func _build_intro_shots() -> Array[CutsceneShot]:
	var lines: Array[Dictionary] = get_intro_lines()
	var cage: Vector3 = Vector3(0.0, 1.4, -3.5)
	var victor_at: Vector3 = to_local(_operative_one.global_position)
	var dan_at: Vector3 = to_local(_operative_two.global_position)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor_at, victor_at + Vector3.FORWARD, CharacterAnimator.ANIM_IDLE, true)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, victor_at, CharacterAnimator.ANIM_TALK)
	var lobby: Transform3D = CutsceneShot.look(Vector3(0.2, 1.7, 13.0), Vector3(0.1, 1.45, 16.0))
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(-15.2, 5.6, 9.6), Vector3(-6.0, 1.6, -2.0)),
			CutsceneShot.look(Vector3(-5.0, 3.6, 7.4), cage), 4.6, TITLE_CARD, _say_once.bind(&"archive_intro", lines)
		),
		CutsceneShot.create(lobby, CutsceneShot.look(Vector3(0.6, 1.6, 13.9), Vector3(1.0, 1.5, 16.2)), 6.4),
		CutsceneShot.create(CutsceneShot.look(Vector3(-2.6, 1.8, 17.2), Vector3(0.0, 1.5, 12.0)), _get_hero_view(), 1.8),
	]


func _on_decryption_started(_character: PlayerCharacter) -> void:
	_phase = Phase.DECRYPTING
	_entry_airlock.close_and_lock(REASON_LOCKDOWN)
	_set_beacons(true)
	_set_objective(OBJECTIVE_HOLD)
	_play_alert_sting()
	if not are_cutscenes_enabled():
		_say_once(&"broker_call", get_broker_lines())
		_wave_timer = first_wave_delay
		_fetch_partner_from_lobby()
		return
	# The minute starts when the player gets the controls back.
	_terminal.set_process(false)
	_play_cutscene(_build_broker_shots(), _on_broker_scene_finished)


func _on_broker_scene_finished() -> void:
	_terminal.set_process(true)
	_wave_timer = first_wave_delay
	_set_gameplay_suspended(false)
	_fetch_partner_from_lobby()


## The lobby is sealed until the second wave; a partner left there could never help or be helped.
func _fetch_partner_from_lobby() -> void:
	var partner: PlayerCharacter = _get_inactive_partner()
	if partner != null and to_local(partner.global_position).z > LOBBY_Z:
		_bring_partner_to(Vector3(0.7, 0.05, 1.1))


func _build_broker_shots() -> Array[CutsceneShot]:
	var lines: Array[Dictionary] = get_broker_lines()
	var victor: Vector3 = Vector3(0.0, 0.0, -2.3)
	var dan: Vector3 = Vector3(0.7, 0.0, 1.1)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor, victor + Vector3.FORWARD)
	_stage_actor(CutsceneActor.Kind.DAN, dan, Vector3(1.2, 0.0, 8.0), CharacterAnimator.ANIM_IDLE, true)
	var door: Vector3 = Vector3(0.0, 1.4, 12.0)
	var beacon: Vector3 = Vector3(0.0, 7.0, 4.5)
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(0.3, 4.4, 1.0), beacon), CutsceneShot.look(Vector3(0.3, 2.6, 4.4), door), 4.4, "",
			_say_once.bind(&"broker_call", lines)
		),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(0.9, 1.5, -3.25), victor + Vector3(0.0, 1.6, 0.0)),
			CutsceneShot.look(Vector3(0.7, 1.52, -3.1), victor + Vector3(0.0, 1.6, 0.0)), 2.8
		),
		CutsceneShot.create(CutsceneShot.look(Vector3(-5.4, 5.6, 5.0), Vector3(0.0, 1.0, -2.0)), CutsceneShot.look(Vector3(5.4, 5.6, 5.0), Vector3(0.0, 1.0, -2.0)), 5.0),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(2.2, 1.6, 3.4), dan + Vector3(0.0, 1.5, 0.0)),
			CutsceneShot.look(Vector3(1.8, 1.6, 2.9), dan + Vector3(0.0, 1.5, 0.0)), 4.2
		),
		CutsceneShot.create(CutsceneShot.look(Vector3(0.6, 1.9, 0.0), victor + Vector3(0.0, 1.5, -1.2)), _get_hero_view(), 1.4),
	]


func _update_waves(delta: float) -> void:
	if _wave_timer < 0.0:
		return
	_wave_timer -= delta
	if _wave_timer >= 0.0:
		return
	if _phase == Phase.DECRYPTING:
		_send_first_wave()
	elif _phase == Phase.ESCAPE:
		_send_second_wave()


## The security service comes down from the gallery.
func _send_first_wave() -> void:
	_assault_gate.open()
	var route: Array[Vector3] = [_mark("AssaultGate"), Vector3(-18.6, 0.0, -0.6), _mark("HallCenter"), _mark("CageFront"), _mark("WestC")]
	_spawn_guard("AssaultOne", _mark("AssaultSpawnA"), route, 0)
	_spawn_guard("AssaultTwo", _mark("AssaultSpawnB"), [route[0], Vector3(18.6, 0.0, -0.6), _mark("EastD"), _mark("CageFront"), _mark("EastC")], 0)
	_hud.show_feedback("Служба безопасности входит с галереи!", 3.0)
	_say_once(&"first_wave", [_line(RadioDialogueManager.SPEAKER_DAN, "Двое сверху, с галереи! За стеллажи, Вик!", 2.8)])


func _send_second_wave() -> void:
	_entry_airlock.open()
	_spawn_guard("EscortOne", _mark("LobbySpawn") + Vector3(-1.0, 0.0, 0.0), [_mark("HallCenter"), _mark("CageFront"), _mark("WestD")], 0)
	_spawn_guard("EscortTwo", _mark("LobbySpawn") + Vector3(1.0, 0.0, 0.6), [_mark("LobbyDoor"), _mark("EastD"), _mark("EastB")], 0)
	_hud.show_feedback("Штурмовая группа в вестибюле!", 3.0)


func _mark(marker_name: String) -> Vector3:
	return ($PatrolWaypoints.get_node(marker_name) as Marker3D).position


func _on_decryption_finished() -> void:
	_phase = Phase.READ_FILES
	_hud.hide_countdown()
	_set_objective(OBJECTIVE_READ)
	_hud.show_feedback("Дешифровка завершена", 2.6)
	_say_once(&"decryption_done", [_line(RadioDialogueManager.SPEAKER_VICTOR, "Готово. Один файл. Дэн, к терминалу.", 3.0)])


## Reading the files is the objective, but the way out opens only after the talk at the dock.
func _on_objective_secured(_character: PlayerCharacter) -> void:
	_primary_secured = true
	if not are_cutscenes_enabled():
		_say_once(&"contract_twist", get_twist_lines())
		_begin_escape()
		return
	_play_cutscene(_build_twist_shots(), _on_twist_finished)


func _on_twist_finished() -> void:
	_set_gameplay_suspended(false)
	_bring_partner_to(Vector3(-1.4, 0.05, -1.0) if _switcher.get_active_character().position.x > -0.4 else Vector3(1.4, 0.05, -1.0))
	_begin_escape()


## The name on the screen, the man behind his back, the quarrel, the voice from the ceiling.
func _build_twist_shots() -> Array[CutsceneShot]:
	var lines: Array[Dictionary] = get_twist_lines()
	var victor_at: Vector3 = Vector3(0.45, 0.0, -2.35)
	var dan_at: Vector3 = Vector3(-1.0, 0.0, -0.9)
	var victor: CutsceneActor = _stage_actor(CutsceneActor.Kind.VICTOR, victor_at, Vector3(0.1, 0.0, -3.5))
	var dan: CutsceneActor = _stage_actor(CutsceneActor.Kind.DAN, dan_at, victor_at)
	var screen: Vector3 = Vector3(0.0, 1.43, -3.62)
	var victor_face: Vector3 = victor_at + Vector3(0.0, 1.6, 0.0)
	var dan_face: Vector3 = dan_at + Vector3(0.0, 1.6, 0.0)
	var seconds: Array[float] = []
	for line: Dictionary in lines:
		seconds.append(line["duration"] as float)
	var wide: Transform3D = CutsceneShot.look(Vector3(2.7, 1.75, -0.5), (victor_face + dan_face) * 0.5)
	var confront: Callable = func() -> void:
		victor.face(dan_at)
		dan.set_pose(CharacterAnimator.ANIM_TALK)
	return [
		CutsceneShot.create(
			# Aimed below the monitor, so the subtitles do not cover the contract.
			CutsceneShot.look(Vector3(-0.35, 1.62, -1.9), screen - Vector3(0.0, 0.16, 0.0)),
			CutsceneShot.look(Vector3(-0.1, 1.5, -2.3), screen - Vector3(0.0, 0.16, 0.0)), seconds[0], "",
			_say_once.bind(&"contract_twist", lines)
		),
		# Dan stands out of focus behind Victor's shoulder.
		CutsceneShot.create(
			CutsceneShot.look(Vector3(1.15, 1.5, -3.2), victor_face + Vector3(-0.2, 0.0, 0.2)),
			CutsceneShot.look(Vector3(1.05, 1.52, -3.05), victor_face + Vector3(-0.2, 0.0, 0.2)), seconds[1]
		),
		CutsceneShot.create(
			CutsceneShot.look(victor_face + Vector3(0.55, 0.08, -0.35), dan_face), CutsceneShot.look(victor_face + Vector3(0.2, 0.05, 0.05), dan_face),
			seconds[2] + seconds[3], "", confront
		),
		CutsceneShot.create(
			CutsceneShot.look(dan_face + Vector3(-0.5, 0.06, 0.3), victor_face), CutsceneShot.look(dan_face + Vector3(-0.2, 0.05, -0.1), victor_face), seconds[4], "",
			func() -> void: dan.set_pose(CharacterAnimator.ANIM_IDLE)
		),
		CutsceneShot.create(wide, CutsceneShot.look(Vector3(2.4, 1.7, -0.8), (victor_face + dan_face) * 0.5), seconds[5], "", dan.set_pose.bind(CharacterAnimator.ANIM_TALK)),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(-0.4, 1.7, 2.6), Vector3(0.0, 7.0, 4.5)), CutsceneShot.look(Vector3(0.2, 1.9, 4.0), Vector3(0.0, 1.4, 12.0)), seconds[6], "",
			dan.set_pose.bind(CharacterAnimator.ANIM_IDLE)
		),
		CutsceneShot.create(wide, _get_hero_view(), seconds[7]),
	]


func _begin_escape() -> void:
	_phase = Phase.ESCAPE
	_wave_timer = second_wave_delay
	_exit_airlock.release_lock()
	_vault_gate.open()
	_cells.activate_codes()
	_cells_left = cells_window
	_set_objective(OBJECTIVE_AIRLOCK)
	_hud.show_feedback("Мастер-коды действуют %d с: ячейки в восточном хранилище открыты" % int(cells_window), 4.0)


func _update_cells(delta: float) -> void:
	_cells_left -= delta
	if _cells_left < 0.0 or _cells.is_completed():
		_cells_left = -1.0
		_hud.hide_countdown()
		if not _cells.is_completed():
			_cells.expire()
			_hud.show_feedback("Мастер-коды отозваны: ячейки закрыты", 3.0)
		return
	_hud.set_countdown("КОДЫ ЯЧЕЕК", _cells_left)


func _on_security_door_toggled(opened: bool, door: SecurityDoorInteractable) -> void:
	super._on_security_door_toggled(opened, door)
	if door == _exit_airlock and opened:
		_set_objective(OBJECTIVE_BREACH)
		_hud.show_feedback("Шлюз открыт. Вторую дверь заклинило", 2.6)
		_say_once(&"airlock_open", [_line(RadioDialogueManager.SPEAKER_VICTOR, "Первая дверь есть. Вторую заклинило. Дэн... твоя работа.", 3.6)])


func _on_jammed_door_opened(character: PlayerCharacter) -> void:
	super._on_jammed_door_opened(character)
	_set_objective(OBJECTIVE_DOCK)
	_hud.show_feedback("Погрузочная площадка открыта", 2.2)


func _on_panel_cut(_character: PlayerCharacter, _panel: ElectricPanelInteractable) -> void:
	_hud.show_feedback("Видеонаблюдение архива отключено", 2.4)


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	super._on_bonus_loot_secured(character, amount, was_loud)
	_hud.show_feedback("Секретные ячейки: +$%d%s" % [amount, " (ОХРАНА СЛЫШИТ!)" if was_loud else ""], 3.0)
	_say_once(&"cells", [_line(RadioDialogueManager.SPEAKER_DAN, "Чужие тайны, мелкими купюрами. Хоть что-то за эту ночь.", 3.4)])


func _on_bonus_safe_cancelled() -> void:
	_hud.show_feedback("Вскрытие ячеек прервано", 1.8)


func _on_choice_zone_entered(body: Node3D) -> void:
	if _phase != Phase.ESCAPE or _mission_ended or is_choice_open() or is_cutscene_playing():
		return
	if body != _switcher.get_active_character():
		return
	if _is_partner_down():
		_hud.show_feedback("Дэн ранен — без него не уйти" if (body as PlayerCharacter) == _operative_one else "Виктор ранен — без него не уйти", 2.6)
		return
	# Never decided twice, even if the zone fires again before the scene starts.
	_phase = Phase.DECIDED
	_start_choice.call_deferred()


func _start_choice() -> void:
	_wave_timer = -1.0
	_cells_left = -1.0
	_cells.expire()
	_hud.hide_countdown()
	_set_beacons(false)
	if not are_cutscenes_enabled():
		_set_gameplay_suspended(true)
		_open_choice()
		return
	_play_cutscene(_build_choice_shots(), _open_choice, true)


func _build_choice_shots() -> Array[CutsceneShot]:
	var lines: Array[Dictionary] = get_choice_lines(_dan_was_saved)
	var victor_at: Vector3 = Vector3(13.2, FLOOR_2, -16.4)
	var dan_at: Vector3 = Vector3(14.9, FLOOR_2, -15.5)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor_at, dan_at)
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, victor_at, CharacterAnimator.ANIM_TALK)
	var middle: Vector3 = (victor_at + dan_at) * 0.5 + Vector3(0.0, 1.45, 0.0)
	var total: float = _lines_duration(lines)
	return [
		CutsceneShot.create(
			CutsceneShot.look(dan_at + Vector3(-0.2, 1.65, 1.3), victor_at + Vector3(0.0, 1.55, 0.0)),
			CutsceneShot.look(dan_at + Vector3(-0.8, 1.62, 0.9), victor_at + Vector3(0.0, 1.55, 0.0)), total * 0.45, "",
			_say_once.bind(&"choice_talk", lines)
		),
		CutsceneShot.create(
			CutsceneShot.look(Vector3(13.4, FLOOR_2 + 1.7, -12.7), middle), CutsceneShot.look(Vector3(13.6, FLOOR_2 + 1.6, -13.3), middle), total * 0.55
		),
	]


func _open_choice() -> void:
	if _choice_overlay == null:
		_choice_overlay = (load(CHOICE_OVERLAY_SCENE_PATH) as PackedScene).instantiate() as ChoiceOverlay
		add_child(_choice_overlay)
		_choice_overlay.choice_made.connect(_on_choice_made)
	if not _is_headless:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_choice_overlay.open("Дэн привёл тебя на Причал №4. Что дальше?", [
		{"title": "Простить Дэна и идти вместе", "text": "Он солгал, но под пулями не бросил ни разу. К Брокеру поднимаются двое — и двое спускаются."},
		{"title": "Каждый сам за себя", "text": "До Брокера по пути, дальше порознь. Кто предал однажды, предаст и дважды."},
	])


func _on_choice_made(index: int) -> void:
	var is_trusted: bool = index == 0
	var story: StoryState = StoryState.get_instance(get_tree())
	if story != null:
		story.decide_trust(is_trusted)
	if not _is_headless and not _hud.is_touch_hud_enabled():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var lines: Array[Dictionary] = get_answer_lines(is_trusted)
	if not are_cutscenes_enabled():
		_say_once(&"choice_answer", lines)
		_finish_choice()
		return
	# The previous scene kept the view; the next one has to return it to the hero.
	_switcher.get_camera().make_current()
	var victor: CutsceneActor = _stage[0]
	var dan: CutsceneActor = _stage[1]
	if not is_trusted:
		dan.set_pose(CharacterAnimator.ANIM_IDLE)
	_play_cutscene([
		CutsceneShot.create(_close_up(victor, 1.7, 0.4), _close_up(victor, 1.4, 0.3), lines[0]["duration"] as float, "", _say_once.bind(&"choice_answer", lines)),
		CutsceneShot.create(_close_up(dan, 1.8, -0.4), _close_up(dan, 1.5, -0.3), lines[1]["duration"] as float),
	], _finish_choice)


func _finish_choice() -> void:
	_set_gameplay_suspended(false)
	_bring_partner_to(to_local(_switcher.get_active_character().global_position) + Vector3(-1.6, 0.05, 0.4))
	_extraction_zone.unlock()
	_set_objective(OBJECTIVE_CAR)


func _present_mission_complete() -> void:
	if not are_cutscenes_enabled():
		super._present_mission_complete()
		return
	_clear_stage()
	_play_cutscene(_build_outro_shots(), _on_outro_finished, true)


func _build_outro_shots() -> Array[CutsceneShot]:
	var story: StoryState = StoryState.get_instance(get_tree())
	var is_trusted: bool = story == null or story.trust_dan
	var lines: Array[Dictionary] = get_outro_lines(is_trusted)
	var victor_at: Vector3 = Vector3(16.6, FLOOR_2, -26.6)
	var dan_at: Vector3 = Vector3(16.9, FLOOR_2, -24.6) if is_trusted else Vector3(14.0, FLOOR_2, -22.6)
	_stage_actor(CutsceneActor.Kind.VICTOR, victor_at, dan_at if is_trusted else victor_at + Vector3(1.0, 0.0, 0.3))
	_stage_actor(CutsceneActor.Kind.DAN, dan_at, victor_at, CharacterAnimator.ANIM_TALK if is_trusted else CharacterAnimator.ANIM_IDLE)
	var middle: Vector3 = (victor_at + dan_at) * 0.5 + Vector3(0.0, 1.4, 0.0)
	var near: Transform3D = CutsceneShot.look(middle + Vector3(-3.6, 0.5, -1.4), middle)
	return [
		CutsceneShot.create(CutsceneShot.look(middle + Vector3(-2.6, 0.2, 1.4), middle), near, _lines_duration(lines) + 0.4, "", _say_once.bind(&"archive_outro", lines)),
		CutsceneShot.create(near, CutsceneShot.look(Vector3(5.0, 13.0, -30.6), Vector3(15.0, 4.0, -21.0)), 4.6),
	]


func _set_beacons(active: bool) -> void:
	for node: Node in $Lamps.get_children():
		if node is AlarmBeacon:
			(node as AlarmBeacon).set_active(active)
