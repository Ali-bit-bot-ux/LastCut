extends TestCase

const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"

var _fixture_root: Node3D
var _events: Array[Dictionary] = []
var _audio: AudioManager = null


func before_each() -> void:
	_events.clear()
	_fixture_root = Node3D.new()
	add_child(_fixture_root)
	_audio = AudioManager.get_instance(get_tree())
	if _audio != null:
		_audio.set_muted(true)
		_audio.sfx_played.connect(_on_sfx_played)


func after_each() -> void:
	if _audio != null and is_instance_valid(_audio):
		if _audio.sfx_played.is_connected(_on_sfx_played):
			_audio.sfx_played.disconnect(_on_sfx_played)
		_audio.stop_rain_ambience()
		_audio.set_muted(false)
	if is_instance_valid(_fixture_root):
		_fixture_root.queue_free()
	_fixture_root = null


func _on_sfx_played(sound_id: StringName, volume_db: float) -> void:
	_events.append({"id": sound_id, "vol": volume_db})


func _find_volume(sound_id: StringName) -> float:
	for entry: Dictionary in _events:
		if entry.get("id") == sound_id:
			var v: Variant = entry.get("vol", -999.0)
			if v is float:
				return v as float
	return -999.0


func _has_sfx(sound_id: StringName) -> bool:
	for entry: Dictionary in _events:
		if entry.get("id") == sound_id:
			return true
	return false


func test_autoload_configured_and_all_procedural_wav_streams_valid() -> void:
	var autoload_path: String = str(ProjectSettings.get_setting("autoload/AudioService", ""))
	assert_true(autoload_path.contains("audio_manager.gd"), "project.godot must register AudioService autoload pointing to audio_manager.gd.")
	assert_not_null(_audio, "AudioManager.get_instance() must return singleton.")

	var ids: Array[StringName] = [
		AudioManager.SFX_RAIN_LOOP,
		AudioManager.SFX_FOOTSTEP_VICTOR,
		AudioManager.SFX_FOOTSTEP_DAN,
		AudioManager.SFX_RADIO_CLICK,
		AudioManager.SFX_GUNSHOT,
		AudioManager.SFX_RELOAD,
		AudioManager.SFX_MELEE_HIT,
		AudioManager.SFX_CAMERA_SWITCH,
		AudioManager.SFX_ALERT_STING,
		AudioManager.SFX_DOOR_BREACH,
	]
	for sid: StringName in ids:
		assert_not_null(_audio.get_stream(sid), "Stream '%s' (file or fallback) must exist." % str(sid))
		var stream: AudioStream = _audio.get_procedural_stream(sid)
		assert_not_null(stream, "Procedural stream '%s' must exist." % str(sid))
		assert_true(stream is AudioStreamWAV, "Procedural stream '%s' must be AudioStreamWAV." % str(sid))
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream as AudioStreamWAV
			assert_gt(float(wav.data.size()), 100.0, "Procedural WAV '%s' must contain PCM samples." % str(sid))
			if sid == AudioManager.SFX_RAIN_LOOP:
				assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "rain_loop must loop forward.")

	# Custom stream override slot works cleanly
	var custom_wav: AudioStreamWAV = AudioStreamWAV.new()
	_audio.set_custom_stream(AudioManager.SFX_RADIO_CLICK, custom_wav)
	assert_eq(_audio.get_stream(AudioManager.SFX_RADIO_CLICK), custom_wav, "Custom stream must override procedural slot.")
	_audio.set_custom_stream(AudioManager.SFX_RADIO_CLICK, null)
	assert_ne(_audio.get_stream(AudioManager.SFX_RADIO_CLICK), custom_wav, "Clearing override must restore default stream.")

	# Real audio files from res://assets/audio/ are wired in, with procedural fallback kept
	for fid: StringName in [AudioManager.SFX_RAIN_LOOP, AudioManager.SFX_GUNSHOT, AudioManager.SFX_GUNSHOT_SILENCED, AudioManager.SFX_RELOAD, AudioManager.SFX_MELEE_HIT, AudioManager.SFX_RADIO_CLICK]:
		assert_true(_audio.has_file_stream(fid), "Real audio file must be loaded for '%s'." % str(fid))
		assert_true(_audio.get_stream(fid) is AudioStreamMP3, "'%s' must use the MP3 file." % str(fid))
	assert_true((_audio.get_stream(AudioManager.SFX_RAIN_LOOP) as AudioStreamMP3).loop, "Rain MP3 must loop.")


func test_gameplay_hooks_and_chapter1_rain_ambience() -> void:
	var ch_scene: PackedScene = load(CHAPTER_1_SCENE_PATH) as PackedScene
	var chapter: Chapter1Pier4 = ch_scene.instantiate() as Chapter1Pier4
	_fixture_root.add_child(chapter)
	await wait_physics_frames(2)

	# Rain starts automatically in Chapter 1 and mission_start triggers radio click
	assert_true(_audio.is_rain_playing(), "Chapter 1 must start rain ambience on _ready().")
	assert_true(_has_sfx(AudioManager.SFX_RADIO_CLICK), "Radio dialogue line must trigger radio_click SFX.")

	# Disable guard combat during audio hook test
	for g: GuardAI in chapter.get_guards():
		g.combat_enabled = false

	var switcher: CharacterSwitcher = chapter.get_switcher()
	var victor: PlayerCharacter = switcher.get_active_character()
	_events.clear()

	# Footstep loudness contrast: Victor quieter than Dan
	victor.footstep_triggered.emit(victor, victor.profile.noise_level)
	switcher.switch_to_next()
	assert_true(_has_sfx(AudioManager.SFX_CAMERA_SWITCH), "Character switch must play camera_switch SFX.")
	var start_ms: int = Time.get_ticks_msec()
	while switcher.is_transitioning() and (Time.get_ticks_msec() - start_ms) < 2500:
		await wait_process_frames(1)
	var dan: PlayerCharacter = switcher.get_active_character()
	dan.footstep_triggered.emit(dan, dan.profile.noise_level)
	assert_true(_has_sfx(AudioManager.SFX_FOOTSTEP_VICTOR))
	assert_true(_has_sfx(AudioManager.SFX_FOOTSTEP_DAN))
	assert_lt(
		_find_volume(AudioManager.SFX_FOOTSTEP_VICTOR),
		_find_volume(AudioManager.SFX_FOOTSTEP_DAN),
		"Victor footsteps must be quieter than Dan's."
	)

	# Firearm shot + reload
	dan.get_combat().fire_cooldown = 0.01
	dan.get_combat().reload_duration = 0.1
	assert_true(dan.try_fire_weapon())
	assert_true(_has_sfx(AudioManager.SFX_GUNSHOT), "Firing must play gunshot SFX.")
	assert_true(dan.try_reload_weapon())
	assert_true(_has_sfx(AudioManager.SFX_RELOAD), "Reloading must play reload SFX.")

	# Melee hit
	var guard: GuardAI = chapter.get_guards()[0]
	dan.global_position = guard.global_position + Vector3(0.0, 0.0, 1.4)
	dan.rotation.y = 0.0
	await wait_physics_frames(2)
	dan.get_combat().melee_cooldown = 0.01
	assert_true(dan.try_melee_attack())
	assert_true(_has_sfx(AudioManager.SFX_MELEE_HIT), "Melee hit must play melee_hit SFX.")

	# Guard alert sting
	var guard2: GuardAI = chapter.get_guards()[1]
	guard2.hear_noise(dan.global_position, dan)
	assert_true(_has_sfx(AudioManager.SFX_ALERT_STING), "Guard alert must play alert_sting SFX.")

	# JammedDoor breach
	var door: JammedDoorInteractable = chapter.get_jammed_door()
	assert_true(door.try_interact(dan))
	assert_true(_has_sfx(AudioManager.SFX_DOOR_BREACH), "Breaching JammedDoor must play door_breach SFX.")

	# Rain stops cleanly when Chapter 1 exits tree
	chapter.queue_free()
	await wait_process_frames(2)
	assert_false(_audio.is_rain_playing(), "Chapter 1 must stop rain ambience on _exit_tree().")
