class_name EndingPriceOfGreed
extends EndingStage
## Helipad in the rain: one gets into the helicopter, the other buys him twenty seconds.

const LIFT_HEIGHT: float = 16.0
const LIFT_SEC: float = 9.0
const VOLLEY: Array[float] = [0.3, 0.8, 1.15, 1.9, 2.3, 3.0, 3.35, 4.1]

@onready var _helicopter: Helicopter = $Helicopter as Helicopter
@onready var _muzzle: OmniLight3D = $Muzzle as OmniLight3D

var _volley: Tween = null


func finish() -> void:
	if _volley != null and _volley.is_valid():
		_volley.kill()
	_volley = null


func get_stayer() -> CutsceneActor.Kind:
	return CutsceneActor.Kind.DAN if _survivor == CutsceneActor.Kind.VICTOR else CutsceneActor.Kind.VICTOR


func get_lines() -> Array[Dictionary]:
	if _survivor == CutsceneActor.Kind.VICTOR:
		return [
			_line(RadioDialogueManager.SPEAKER_VICTOR, "Они на лестнице! Дэн, в вертолёт!", 2.8),
			_line(RadioDialogueManager.SPEAKER_DAN, "Не взлетим вдвоём, Вик. Кто-то должен держать дверь.", 3.6),
			_line(RadioDialogueManager.SPEAKER_VICTOR, "Не смей решать за меня!", 2.4),
			_line(RadioDialogueManager.SPEAKER_DAN, "Один раз уже решил. Дай исправить. Лети!", 3.6),
			_line(RadioDialogueManager.SPEAKER_VICTOR, "Дэн!..", 2.6),
		]
	return [
		_line(RadioDialogueManager.SPEAKER_DAN, "Вик, бегом! Они уже на площадке!", 2.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Их шестеро. У тебя двадцать секунд, у меня восемь патронов. Считай сам.", 4.2),
		_line(RadioDialogueManager.SPEAKER_DAN, "Да плевать мне на твой счёт! Садись!", 2.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Три года назад ты меня вытащил. Теперь мы квиты. Взлетай.", 4.0),
		_line(RadioDialogueManager.SPEAKER_DAN, "Вик!..", 2.6),
	]


func build_shots(start_lines: Callable) -> Array[CutsceneShot]:
	var door: Vector3 = Vector3(0.0, 0.0, 9.0)
	var stayer_at: Vector3 = Vector3(0.6, 0.0, 1.6)
	var leaver_at: Vector3 = Vector3(-1.9, 0.0, -1.6)
	var stayer: CutsceneActor = add_actor(get_stayer(), stayer_at, leaver_at)
	var leaver: CutsceneActor = add_actor(_survivor, leaver_at, stayer_at, CharacterAnimator.ANIM_TALK)
	var squad: Array[CutsceneActor] = []
	for i: int in range(3):
		squad.append(add_actor(CutsceneActor.Kind.GUARD, door + Vector3(-1.8 + 1.8 * float(i), 0.0, 3.2 + 0.7 * float(i % 2)), stayer_at, CharacterAnimator.ANIM_PISTOL, true))
	var lines: Array[Dictionary] = get_lines()
	var stayer_face: Vector3 = stayer_at + Vector3(0.0, 1.55, 0.0)
	var leaver_face: Vector3 = leaver_at + Vector3(0.0, 1.55, 0.0)
	var hold_the_door: Callable = func() -> void:
		leaver.visible = false
		stayer.face(door)
		stayer.set_armed(true)
		stayer.set_pose(CharacterAnimator.ANIM_PISTOL)
		_helicopter.set_spinning(true)
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(_helicopter, "position:y", LIFT_HEIGHT, LIFT_SEC)
		_fire_volley()
	var fall: Callable = func() -> void:
		stayer.set_armed(false)
		stayer.set_pose(CharacterAnimator.ANIM_DIE)
	return [
		shot(Vector3(4.6, 1.4, 4.4), Vector3(-0.6, 1.3, 0.0), Vector3(3.6, 1.5, 3.4), Vector3(-0.6, 1.3, 0.0), _sum(lines, 0, 1), EndingCatalog.get_title(EndingCatalog.PRICE_OF_GREED), start_lines),
		shot(leaver_face + Vector3(-0.5, 0.1, -0.7), stayer_face, leaver_face + Vector3(-0.2, 0.05, -0.3), stayer_face, _sum(lines, 1, 2)),
		shot(stayer_face + Vector3(0.5, 0.1, 0.7), leaver_face, stayer_face + Vector3(0.2, 0.05, 0.4), leaver_face, _sum(lines, 2, 3)),
		shot(Vector3(-0.6, 1.5, 0.2), stayer_face, Vector3(-0.3, 1.5, 0.5), stayer_face, _sum(lines, 3, 4)),
		shot(Vector3(2.6, 1.0, -1.4), Vector3(0.0, 1.3, 8.0), Vector3(3.4, 1.3, -2.4), Vector3(0.0, 1.3, 8.0), 4.6, "", hold_the_door),
		shot(Vector3(-2.6, 7.0, -4.0), stayer_at, Vector3(-4.0, 15.0, -7.0), stayer_at, 6.4, "", fall),
	]


func _fire_volley() -> void:
	finish()
	_volley = create_tween()
	var last: float = 0.0
	for moment: float in VOLLEY:
		_volley.tween_interval(moment - last)
		_volley.tween_callback(_flash)
		last = moment


func _flash() -> void:
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_GUNSHOT, -9.0, randf_range(0.92, 1.06))
	_muzzle.light_energy = 6.0
	create_tween().tween_property(_muzzle, "light_energy", 0.0, 0.12)
