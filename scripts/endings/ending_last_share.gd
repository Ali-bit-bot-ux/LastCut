class_name EndingLastShare
extends EndingStage
## Bridge at night: a trunk full of money and a city full of sirens.

const SIREN_SPEED: float = 9.0
const SIREN_ENERGY: float = 15.0
const POLICE_ADVANCE: float = 22.0
const POLICE_SEC: float = 18.0
const DRIVE_DISTANCE: float = 70.0
const DRIVE_SEC: float = 6.0

@onready var _red: OmniLight3D = $Sirens/Red as OmniLight3D
@onready var _blue: OmniLight3D = $Sirens/Blue as OmniLight3D
@onready var _car: Node3D = $HeroCar as Node3D

var _time: float = 0.0
var _police: Array[Node3D] = []


func _ready() -> void:
	for child: Node in $Sirens.get_children():
		if child is BlackSedan:
			_police.append(child as Node3D)


func _process(delta: float) -> void:
	_time += delta
	var wave: float = sin(_time * SIREN_SPEED)
	_red.light_energy = SIREN_ENERGY * maxf(wave, 0.0)
	_blue.light_energy = SIREN_ENERGY * maxf(-wave, 0.0)
	for i: int in range(_police.size()):
		var is_red: bool = sin(_time * SIREN_SPEED + float(i) * 1.7) > 0.0
		(_police[i].get_node("RedBar") as Node3D).visible = is_red
		(_police[i].get_node("BlueBar") as Node3D).visible = not is_red


func get_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_DAN, "Полмиллиона. Настоящих. Вик, мы богаты!", 3.4),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Слышишь? Это по нашу долю едут. Весь город.", 3.6),
		_line(RadioDialogueManager.SPEAKER_DAN, "Раньше за нами хоть бесплатно гонялись.", 3.0),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Закрывай багажник. Последнее дело закончилось.", 3.4),
		_line(RadioDialogueManager.SPEAKER_DAN, "А что началось?", 2.0),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Дорога.", 2.4),
	]


func build_shots(start_lines: Callable) -> Array[CutsceneShot]:
	var victor: Vector3 = Vector3(-1.5, 0.0, 3.6)
	var dan: Vector3 = Vector3(0.9, 0.0, 3.8)
	var victor_actor: CutsceneActor = add_actor(CutsceneActor.Kind.VICTOR, victor, victor + Vector3(1.2, 0.0, 6.0), CharacterAnimator.ANIM_IDLE, true)
	var dan_actor: CutsceneActor = add_actor(CutsceneActor.Kind.DAN, dan, Vector3(0.0, 0.0, 2.0), CharacterAnimator.ANIM_TALK)
	var lines: Array[Dictionary] = get_lines()
	var trunk: Vector3 = Vector3(0.0, 0.95, 2.0)
	var victor_face: Vector3 = victor + Vector3(0.0, 1.5, 0.0)
	for car: Node3D in _police:
		create_tween().tween_property(car, "position:z", car.position.z - POLICE_ADVANCE, POLICE_SEC)
	var leave: Callable = func() -> void:
		victor_actor.visible = false
		dan_actor.visible = false
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(
			_car, "position:z", _car.position.z - DRIVE_DISTANCE, DRIVE_SEC
		)
	return [
		shot(Vector3(1.2, 2.3, 4.6), trunk, Vector3(0.5, 1.9, 3.9), trunk, _sum(lines, 0, 1), EndingCatalog.get_title(EndingCatalog.LAST_SHARE), start_lines),
		# Back over his shoulder: the whole city is coming across the bridge.
		shot(Vector3(-0.7, 1.55, 1.9), victor_face + Vector3(0.6, 0.0, 1.2), Vector3(-0.9, 1.6, 2.2), victor_face + Vector3(0.6, 0.0, 1.2), _sum(lines, 1, 2)),
		shot(Vector3(3.6, 1.6, 6.6), Vector3(-0.3, 1.2, 3.4), Vector3(2.4, 1.5, 6.9), Vector3(-0.3, 1.2, 3.4), _sum(lines, 2, 6)),
		shot(Vector3(2.8, 1.0, 7.0), Vector3(0.0, 1.2, -8.0), Vector3(5.0, 9.0, 20.0), Vector3(0.0, 1.0, -40.0), DRIVE_SEC + 0.5, "", leave),
	]
