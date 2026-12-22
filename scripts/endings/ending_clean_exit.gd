class_name EndingCleanExit
extends EndingStage
## Dawn by the sea: no money, no debt, two men and an old radio.

func get_lines() -> Array[Dictionary]:
	return [
		_line(RadioDialogueManager.SPEAKER_NEWS, "...архив передан прессе анонимно. Посредник по имени Марк задержан этой ночью в собственном пентхаусе.", 5.0),
		_line(RadioDialogueManager.SPEAKER_DAN, "Полмиллиона лежало в метре от меня, Вик. В одном метре.", 3.6),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "И лежит до сих пор. Жалеешь?", 2.8),
		_line(RadioDialogueManager.SPEAKER_DAN, "Спроси, когда бензин кончится.", 2.8),
		_line(RadioDialogueManager.SPEAKER_VICTOR, "Три года считал камеры и секунды. А сейчас просто светает.", 4.0),
	]


func build_shots(start_lines: Callable) -> Array[CutsceneShot]:
	var victor: Vector3 = Vector3(-0.9, 0.0, -1.1)
	var dan: Vector3 = Vector3(0.7, 0.0, -1.2)
	add_actor(CutsceneActor.Kind.VICTOR, victor, victor + Vector3(0.1, 0.0, -4.0))
	add_actor(CutsceneActor.Kind.DAN, dan, victor + Vector3(-0.4, 0.0, -2.4), CharacterAnimator.ANIM_TALK)
	var lines: Array[Dictionary] = get_lines()
	var faces: Vector3 = Vector3(-0.1, 1.5, -1.15)
	var sun: Vector3 = Vector3(4.0, 5.0, -80.0)
	return [
		shot(Vector3(-7.0, 1.1, 5.0), Vector3(0.0, 1.0, -8.0), Vector3(-3.6, 1.6, 3.6), faces, _sum(lines, 0, 1), EndingCatalog.get_title(EndingCatalog.CLEAN_EXIT), start_lines),
		shot(Vector3(2.6, 1.6, -3.4), faces, Vector3(1.9, 1.6, -3.7), faces, _sum(lines, 1, 4)),
		shot(Vector3(-0.1, 2.0, 3.0), sun, Vector3(-0.1, 2.3, 4.2), sun, _sum(lines, 4, 5)),
		shot(Vector3(-0.1, 2.3, 4.2), sun, Vector3(-9.0, 13.0, 18.0), Vector3(2.0, 0.0, -14.0), 6.0),
	]
