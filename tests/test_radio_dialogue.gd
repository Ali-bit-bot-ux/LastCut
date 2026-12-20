extends TestCase

const HUD_SCENE_PATH: String = "res://scenes/hud.tscn"

var _fixture_root: Node3D


func before_each() -> void:
	_fixture_root = Node3D.new()
	add_child(_fixture_root)


func after_each() -> void:
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func test_radio_queue_plays_sequentially_with_speaker_colors_and_once_guard() -> void:
	var radio: RadioDialogueManager = RadioDialogueManager.new()
	_fixture_root.add_child(radio)

	var started_log: Array[Dictionary] = []
	var completed_count: Array[int] = []
	radio.line_started.connect(func(speaker_id: StringName, speaker_name: String, text: String, color: Color) -> void:
		started_log.append({
			"id": speaker_id,
			"name": speaker_name,
			"text": text,
			"color": color,
		})
	)
	radio.queue_completed.connect(func() -> void: completed_count.append(1))

	var exchange: Array[Dictionary] = [
		{"speaker": RadioDialogueManager.SPEAKER_DAN, "text": "Нуарная проверка один.", "duration": 0.14},
		{"speaker": RadioDialogueManager.SPEAKER_VICTOR, "text": "Тише, работаем по плану.", "duration": 0.14},
	]
	assert_true(radio.trigger_once(&"intro", exchange), "First trigger_once must enqueue exchange.")
	assert_false(radio.trigger_once(&"intro", exchange), "Duplicate trigger_once must be ignored.")
	assert_true(radio.has_triggered(&"intro"))
	assert_true(radio.is_playing())
	assert_eq(started_log.size(), 1, "First line must start immediately.")

	var c_dan: Color = started_log[0].get("color", Color.BLACK) as Color
	assert_gt(c_dan.r, c_dan.b, "Dan accent color must be warm amber (R > B).")
	assert_eq(started_log[0].get("name", "") as String, "ДЭН")

	await wait_seconds(0.2)
	assert_eq(started_log.size(), 2, "Second line must start after first duration.")
	var c_vic: Color = started_log[1].get("color", Color.BLACK) as Color
	assert_gt(c_vic.b, c_vic.r, "Victor accent color must be cold cyan (B > R).")
	assert_eq(started_log[1].get("name", "") as String, "ВИКТОР")

	await wait_seconds(0.2)
	assert_false(radio.is_playing(), "Queue must finish cleanly.")
	assert_eq(completed_count.size(), 1, "queue_completed must emit once.")


func test_hud_displays_and_hides_radio_subtitles() -> void:
	var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
	var hud: GameHUD = hud_scene.instantiate() as GameHUD
	_fixture_root.add_child(hud)

	var radio: RadioDialogueManager = RadioDialogueManager.new()
	_fixture_root.add_child(radio)
	hud.bind_radio_manager(radio)
	assert_false(hud.is_radio_visible(), "Radio panel must start hidden.")

	radio.enqueue_line(RadioDialogueManager.SPEAKER_VICTOR, "Нас подставили, Дэн.", 0.16)
	assert_true(hud.is_radio_visible(), "Radio panel must become visible on line_started.")
	assert_true(hud.get_radio_speaker_text().contains("ВИКТОР"), "Speaker label must show ВИКТОР.")
	assert_true(hud.get_radio_body_text().contains("подставили"), "Body label must show line text.")

	await wait_seconds(0.24)
	assert_false(hud.is_radio_visible(), "Radio panel must hide on queue_completed.")

	# Rebind/null disconnects cleanly
	hud.bind_radio_manager(null)
	assert_eq(radio.line_started.get_connections().size(), 0, "HUD must disconnect radio signals cleanly.")

