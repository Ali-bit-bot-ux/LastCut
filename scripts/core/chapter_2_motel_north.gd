class_name Chapter2MotelNorth
extends StoryChapter
## Reversed heist: break out of an ambush. Commander -> phone -> car; the trunk cash is optional.

const TITLE_CARD: String = "ГЛАВА 2 — МОТЕЛЬ \"СЕВЕР\""
const PHONE_DROP_OFFSET: float = 0.9
const NAV_HEIGHT_OFFSET: float = 0.5
const NAV_WAYPOINT_TOLERANCE: float = 0.3
const OBJECTIVE_COMMANDER: String = "Цель: Вырубить Командира (красный берет и метка)"
const OBJECTIVE_PHONE: String = "Цель: Забрать телефон Командира"
const OBJECTIVE_ESCAPE: String = "Цель: Прорваться к машине в углу двора"

@onready var _commander: CommanderGuard = $Guards/Commander as CommanderGuard
@onready var _phone: CommanderPhone = $Interactables/CommanderPhone as CommanderPhone

var _objective_text: String = ""


func _ready() -> void:
	# The base class wires the objective and the bonus loot through these two.
	_target_case = _phone
	_bonus_safe = $Interactables/TrunkCash as BonusSafeInteractable
	_commander.neutralized.connect(_on_commander_neutralized)
	super._ready()
	_tune_movement(self)
	_set_objective(OBJECTIVE_COMMANDER)


## The stair feet are narrow. With the default 0.9 m tolerance agents turn too early and push into the
## corner forever; it is that large only because navmesh points float 0.5 m above the floor.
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


func get_chapter_number() -> int:
	return 2


## The phone is evidence, not loot.
func get_primary_loot_value() -> int:
	return 0


func get_commander() -> CommanderGuard:
	return _commander


func get_commander_phone() -> CommanderPhone:
	return _phone


func get_objective_text() -> String:
	return _objective_text


func get_tactical_map_bounds() -> Array[Vector2]:
	return [Vector2(-19.0, -18.0), Vector2(21.0, 22.0)]


func get_tactical_points() -> Array[Dictionary]:
	return [
		{
			"id": &"hold_balcony",
			"label": "Держать балкон",
			"position": Vector3(-4.5, 3.6, -8.9),
			"bluff_recommended": false,
		},
		{
			"id": &"right_stairs",
			"label": "Спуск по правой лестнице",
			"position": Vector3(10.4, 0.0, 0.4),
			"bluff_recommended": false,
		},
		{
			"id": &"distract_patrol",
			"label": "Отвлечь патруль во дворе",
			"position": Vector3(-2.0, 0.0, -5.6),
			"bluff_recommended": true,
		},
	]


static func get_intro_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_COMMANDER, "Второй этаж, двадцать первый номер. Инженер и вышибала. Карпову нужны оба — и флешка.", 4.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Они знают даже номер комнаты. Это за нами, Дэн.", 3.0),
		_line(RadioDialogueManager.SPEAKER_COMMANDER, "Дэн! Я читал твою папку. Старый долг так просто не списывают. Выходи, поговорим.", 4.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Какой ещё долг? Откуда он тебя знает?", 2.6),
		_line(RadioDialogueManager.SPEAKER_DAN, "На понт берёт. Потом, Вик. Сначала выберемся отсюда.", 3.2),
	]


static func get_phone_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Переписка. Наш адрес им скинул человек Брокера.", 3.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "И ещё: закрытый аукцион, «Закрытый лот». Там ключ, которым открывается флешка.", 4.4),
		_line(RadioDialogueManager.SPEAKER_DAN, "Аукцион, ключ... Вик, давай в машине. Ты дождь этот видел? У меня ботинки насквозь.", 4.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Ты даже не спросил, кто нас сдал.", 2.8),
	]


static func get_outro_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Без ключа флешка — просто кусок пластика. Едем на аукцион.", 3.6),
		_line(RadioDialogueManager.SPEAKER_DAN, "Или продаём её как есть и исчезаем. Тоже план.", 3.2),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "По дороге расскажешь про свой долг.", 2.8),
	]


func _get_mission_complete_title() -> String:
	return "ВЫРВАЛИСЬ ИЗ ЗАСАДЫ"


func _get_objective_position() -> Vector3:
	return _phone.global_position if _phone.is_dropped() else _commander.global_position


func _get_map_style() -> Dictionary:
	return {
		"safe_label": "КАССА",
		MapSchematic.KEY: [
			MapSchematic.item(MapSchematic.BUILDING, -18.0, -16.0, 12.0, -10.0),
			MapSchematic.item(MapSchematic.BUILDING, -18.0, -10.0, -12.0, 8.0),
			MapSchematic.item(MapSchematic.BALCONY, -12.0, -10.0, 12.0, -7.6),
			MapSchematic.item(MapSchematic.BALCONY, -12.0, -7.6, -9.6, 8.0),
			MapSchematic.item(MapSchematic.STAIRS, 9.2, -7.6, 11.6, -1.0),
			MapSchematic.item(MapSchematic.STAIRS, -12.0, 8.0, -9.6, 14.6),
			MapSchematic.item(MapSchematic.CAR, 0.0, 0.7, 2.0, 5.3),
			MapSchematic.item(MapSchematic.CAR, 5.4, 9.8, 7.6, 14.2),
			MapSchematic.item(MapSchematic.CAR, 16.6, 14.1, 18.4, 18.9),
		],
	}


func _begin_mission() -> void:
	if not are_cutscenes_enabled():
		_say_once(&"motel_intro", get_intro_lines())
		return
	_play_cutscene(_build_intro_shots(), _set_gameplay_suspended.bind(false))


## Sign -> headlights in the yard -> up to the window -> into the eyes of the chosen hero.
func _build_intro_shots() -> Array[CutsceneShot]:
	var sign_center: Vector3 = Vector3(16.3, 6.5, -12.5)
	var car: Vector3 = Vector3(1.0, 1.0, 2.0)
	var yard: Transform3D = CutsceneShot.look(Vector3(-5.5, 2.4, -3.4), car)
	var window: Transform3D = CutsceneShot.look(Vector3(-5.0, 5.15, -5.0), Vector3(-8.0, 5.1, -10.0))
	var hero: Transform3D = _switcher.get_active_character().get_camera_global_transform()
	var lines: Array[Dictionary] = get_intro_lines()
	return [
		CutsceneShot.create(
			CutsceneShot.look(Vector3(18.2, 5.6, -4.5), sign_center),
			CutsceneShot.look(Vector3(13.6, 4.6, -1.0), sign_center + Vector3(-0.8, -0.8, 0.0)), 4.0
		),
		CutsceneShot.create(CutsceneShot.look(Vector3(3.4, 0.9, -6.4), car), yard, 4.5, TITLE_CARD),
		CutsceneShot.create(yard, window, _lines_duration(lines) + 0.6, "", _say_once.bind(&"motel_intro", lines)),
		CutsceneShot.create(window, hero, 2.4),
	]


func _present_mission_complete() -> void:
	if not are_cutscenes_enabled():
		super._present_mission_complete()
		return
	_play_cutscene(_build_outro_shots(), _on_outro_finished, true)


func _build_outro_shots() -> Array[CutsceneShot]:
	var hero: Transform3D = _switcher.get_active_character().get_camera_global_transform()
	var above_yard: Transform3D = CutsceneShot.look(Vector3(15.5, 7.0, 20.0), Vector3(-1.0, 2.5, -3.0))
	var far_away: Transform3D = CutsceneShot.look(Vector3(13.0, 14.5, 24.0), Vector3(-2.0, 1.5, -3.0))
	var lines: Array[Dictionary] = get_outro_lines()
	return [
		CutsceneShot.create(hero, above_yard, 3.0),
		CutsceneShot.create(above_yard, far_away, _lines_duration(lines) + 1.0, "", _say_once.bind(&"motel_outro", lines)),
	]


func _on_outro_finished() -> void:
	_hud.visible = true
	_show_mission_summary()


func _set_objective(text: String) -> void:
	_objective_text = text
	_hud.set_objective_text(text)


func _on_commander_neutralized(_guard: GuardAI, _silent: bool) -> void:
	_phone.drop_at(find_phone_spot(_commander.global_position))
	_set_objective(OBJECTIVE_PHONE)
	_hud.show_feedback("Командир выронил телефон — заберите его", 3.0)


## Floor point beside the body that can be walked to. Solid building blocks contain sealed navmesh
## islands, so the spot is the end of a real path from the exit, not just the closest navmesh point.
func find_phone_spot(body_position: Vector3) -> Vector3:
	var spot: Vector3 = body_position + _commander.global_transform.basis.x * PHONE_DROP_OFFSET
	var chest: Vector3 = Vector3(0.0, 1.0, 0.0)
	if not _raycast_scenery(body_position + chest, spot + chest).is_empty():
		spot = body_position
	if _navigation_ready:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(
			_navigation_region.get_navigation_map(), _extraction_zone.global_position, spot, true
		)
		if not path.is_empty():
			spot = path[path.size() - 1]
	var hit: Dictionary = _raycast_scenery(spot + chest, spot - chest * 2.0)
	return hit["position"] as Vector3 if not hit.is_empty() else spot


func _raycast_scenery(from: Vector3, to: Vector3) -> Dictionary:
	var exclude: Array[RID] = []
	for guard: GuardAI in _guards:
		if is_instance_valid(guard):
			exclude.append(guard.get_rid())
	for op: PlayerCharacter in [_operative_one, _operative_two]:
		exclude.append(op.get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, exclude)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _on_objective_secured(character: PlayerCharacter) -> void:
	super._on_objective_secured(character)
	_set_objective(OBJECTIVE_ESCAPE)
	_hud.show_feedback("Телефон у нас! Машина в углу двора", 3.0)
	_say_once(&"commander_phone", get_phone_lines())


func _on_bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool) -> void:
	super._on_bonus_loot_secured(character, amount, was_loud)
	_hud.show_feedback("Черная касса: +$%d%s" % [amount, " (ЧИСТИЛЬЩИКИ СЛЫШАТ!)" if was_loud else ""], 3.0)
	var text: String = "Багажник нараспашку, все в курсе. Зато мы богаче." if was_loud else "Прямо под фарами, и ни одна голова не повернулась. Красиво."
	_say_once(&"trunk_cash", [_line(RadioDialogueManager.SPEAKER_DAN, text, 3.4)])


func _on_bonus_safe_cancelled() -> void:
	_hud.show_feedback("Вскрытие багажника прервано", 1.8)
