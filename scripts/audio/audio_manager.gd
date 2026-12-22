class_name AudioManager
extends Node

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 8

const SFX_RAIN_LOOP: StringName = &"rain_loop"
const SFX_FOOTSTEP_VICTOR: StringName = &"footstep_victor"
const SFX_FOOTSTEP_DAN: StringName = &"footstep_dan"
const SFX_RADIO_CLICK: StringName = &"radio_click"
const SFX_GUNSHOT: StringName = &"gunshot"
const SFX_GUNSHOT_SILENCED: StringName = &"gunshot_silenced"

const AUDIO_DIR: String = "res://assets/audio/"
const FILE_SLOTS: Dictionary = {
	&"rain_loop": "rain_loop.mp3",
	&"gunshot_silenced": "shot_silenced.mp3",
	&"gunshot": "shot_loud.mp3",
	&"reload": "reload.mp3",
	&"melee_hit": "melee_hit.mp3",
	&"radio_click": "radio_click.mp3",
}
const SFX_RELOAD: StringName = &"reload"
const SFX_MELEE_HIT: StringName = &"melee_hit"
const SFX_CAMERA_SWITCH: StringName = &"camera_switch"
const SFX_ALERT_STING: StringName = &"alert_sting"
const SFX_DOOR_BREACH: StringName = &"door_breach"
const SFX_LAND: StringName = &"land_thud"

signal sfx_played(sound_id: StringName, volume_db: float)

## Assign custom .ogg / .wav AudioStream resources here to override procedural sounds.
@export var custom_streams: Dictionary = {}

var _procedural_streams: Dictionary = {}
var _file_streams: Dictionary = {}
var _player_tokens: Array[int] = []
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _rain_player: AudioStreamPlayer = null
var _rain_volume_db: float = -16.0
var _muted: bool = false
var _last_played_sfx: StringName = &""
var _last_played_volume_db: float = 0.0
var _initialized: bool = false


static func get_existing(tree: SceneTree) -> AudioManager:
	if tree == null or tree.root == null:
		return null
	var existing: AudioManager = tree.root.get_node_or_null("AudioService") as AudioManager
	if existing != null:
		return existing
	return tree.root.get_node_or_null("AudioManager") as AudioManager


static func get_instance(tree: SceneTree) -> AudioManager:
	if tree == null or tree.root == null:
		return null
	var existing: AudioManager = get_existing(tree)
	if existing != null:
		return existing
	# Fallback for headless SceneTree test runners that do not auto-instantiate project autoloads.
	var fallback: AudioManager = AudioManager.new()
	fallback.name = "AudioService"
	tree.root.add_child(fallback)
	return fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_initialized()


func _exit_tree() -> void:
	stop_rain_ambience()
	if _rain_player != null:
		_rain_player.stream = null
	for p: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_procedural_streams.clear()
	_file_streams.clear()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	GameSettings.ensure_buses()
	_generate_all_procedural_streams()
	_load_file_streams()

	for i: int in range(SFX_POOL_SIZE):
		_player_tokens.append(0)
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.bus = GameSettings.BUS_SFX
		add_child(player)
		_sfx_players.append(player)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainAmbiencePlayer"
	_rain_player.bus = GameSettings.BUS_AMBIENT
	add_child(_rain_player)


func get_sfx_bus() -> StringName:
	return _sfx_players[0].bus if not _sfx_players.is_empty() else &""


func get_ambient_bus() -> StringName:
	return _rain_player.bus if _rain_player != null else &""


func set_custom_stream(sound_id: StringName, stream: AudioStream) -> void:
	if stream == null:
		custom_streams.erase(sound_id)
	else:
		custom_streams[sound_id] = stream


func get_stream(sound_id: StringName) -> AudioStream:
	_ensure_initialized()
	if custom_streams.has(sound_id):
		var custom_var: Variant = custom_streams.get(sound_id)
		if custom_var is AudioStream:
			return custom_var as AudioStream
	var file_var: Variant = _file_streams.get(sound_id)
	if file_var is AudioStream:
		return file_var as AudioStream
	return get_procedural_stream(sound_id)


func get_procedural_stream(sound_id: StringName) -> AudioStream:
	_ensure_initialized()
	var proc_var: Variant = _procedural_streams.get(sound_id)
	return proc_var as AudioStream if proc_var is AudioStream else null


func has_file_stream(sound_id: StringName) -> bool:
	_ensure_initialized()
	return _file_streams.has(sound_id)


func _load_file_streams() -> void:
	_file_streams.clear()
	for key_var: Variant in FILE_SLOTS.keys():
		var sound_id: StringName = key_var as StringName
		var path: String = AUDIO_DIR + str(FILE_SLOTS[key_var])
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path) as AudioStream
		if stream == null:
			continue
		if sound_id == SFX_RAIN_LOOP and stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		_file_streams[sound_id] = stream


func _file_trim_db(sound_id: StringName) -> float:
	match sound_id:
		SFX_GUNSHOT_SILENCED:
			return -8.0
		SFX_GUNSHOT:
			return -3.0
		SFX_RELOAD:
			return -8.0
		SFX_MELEE_HIT:
			return -5.0
		SFX_RADIO_CLICK:
			return -6.0
	return 0.0


func _max_play_sec(sound_id: StringName) -> float:
	match sound_id:
		SFX_RADIO_CLICK:
			return 0.4
		SFX_GUNSHOT_SILENCED:
			return 0.6
		SFX_GUNSHOT:
			return 1.2
		SFX_MELEE_HIT:
			return 0.9
		SFX_RELOAD:
			return 1.1
	return 0.0


func has_sound(sound_id: StringName) -> bool:
	return get_stream(sound_id) != null


func set_muted(muted: bool) -> void:
	_muted = muted
	if _rain_player != null:
		_rain_player.volume_db = -80.0 if _muted else _rain_volume_db


func is_muted() -> bool:
	return _muted


func get_last_played_sfx() -> StringName:
	return _last_played_sfx


func get_last_played_volume_db() -> float:
	return _last_played_volume_db


func play_sfx(sound_id: StringName, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	_ensure_initialized()
	var stream: AudioStream = get_stream(sound_id)
	if stream == null:
		return false

	_last_played_sfx = sound_id
	_last_played_volume_db = volume_db
	sfx_played.emit(sound_id, volume_db)

	if _muted or _sfx_players.is_empty():
		return true

	var idx: int = _next_player_idx % _sfx_players.size()
	var player: AudioStreamPlayer = _sfx_players[idx]
	_next_player_idx = (_next_player_idx + 1) % _sfx_players.size()
	var is_file: bool = _file_streams.has(sound_id) and not custom_streams.has(sound_id)
	player.stream = stream
	player.volume_db = volume_db + (_file_trim_db(sound_id) if is_file else 0.0)
	player.pitch_scale = maxf(pitch_scale, 0.25)
	player.play()
	_player_tokens[idx] += 1
	var max_sec: float = _max_play_sec(sound_id) if is_file else 0.0
	if max_sec > 0.0 and is_inside_tree():
		var token: int = _player_tokens[idx]
		get_tree().create_timer(max_sec).timeout.connect(func() -> void:
			if is_instance_valid(player) and _player_tokens[idx] == token:
				player.stop()
		)
	return true


func start_rain_ambience(volume_db: float = -16.0) -> void:
	_ensure_initialized()
	if _rain_player == null:
		return
	_rain_volume_db = volume_db
	var rain_stream: AudioStream = get_stream(SFX_RAIN_LOOP)
	if rain_stream == null:
		return
	if _rain_player.stream != rain_stream:
		_rain_player.stream = rain_stream
	_rain_player.volume_db = -80.0 if _muted else _rain_volume_db
	if not _rain_player.playing:
		_rain_player.play()


func stop_rain_ambience() -> void:
	if _rain_player != null and _rain_player.playing:
		_rain_player.stop()


func stop_all() -> void:
	stop_rain_ambience()
	for p: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(p):
			p.stop()


func is_rain_playing() -> bool:
	return _rain_player != null and _rain_player.playing


func _generate_all_procedural_streams() -> void:
	_procedural_streams[SFX_RAIN_LOOP] = _gen_rain_loop(1.2)
	_procedural_streams[SFX_FOOTSTEP_VICTOR] = _gen_footstep(0.09, 130.0, 0.28, 17)
	_procedural_streams[SFX_FOOTSTEP_DAN] = _gen_footstep(0.13, 86.0, 0.62, 31)
	_procedural_streams[SFX_RADIO_CLICK] = _gen_radio_click(0.06)
	_procedural_streams[SFX_GUNSHOT] = _gen_gunshot(0.18)
	_procedural_streams[SFX_GUNSHOT_SILENCED] = _gen_gunshot(0.12)
	_procedural_streams[SFX_RELOAD] = _gen_reload(0.26)
	_procedural_streams[SFX_MELEE_HIT] = _gen_melee_hit(0.15)
	_procedural_streams[SFX_CAMERA_SWITCH] = _gen_camera_switch(0.18)
	_procedural_streams[SFX_ALERT_STING] = _gen_alert_sting(0.32)
	_procedural_streams[SFX_DOOR_BREACH] = _gen_door_breach(0.28)
	_procedural_streams[SFX_LAND] = _gen_land_thud(0.14)


func _make_wav(samples: PackedByteArray, looping: bool = false) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = samples
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size() / 2
	return wav


func _encode_sample(buf: PackedByteArray, index: int, value: float) -> void:
	var clamped: float = clampf(value, -1.0, 1.0)
	buf.encode_s16(index * 2, int(roundf(clamped * 32767.0)))


func _gen_rain_loop(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4041
	var lp: float = 0.0
	var hp: float = 0.0
	for i: int in range(count):
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.22)
		hp = lerpf(hp, lp, 0.05)
		var rain_band: float = (lp - hp) * 0.52
		# Gentle seamless crossfade near boundaries
		var edge: float = 1.0
		var fade_len: int = 1024
		if i < fade_len:
			edge = float(i) / float(fade_len)
		elif i >= count - fade_len:
			edge = float(count - i) / float(fade_len)
		_encode_sample(buf, i, rain_band * (0.65 + 0.35 * edge))
	return _make_wav(buf, true)


func _gen_footstep(duration: float, thud_hz: float, amp: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 36.0)
		var thud: float = sin(TAU * thud_hz * t) * env
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		var grit: float = lp * exp(-t * 50.0) * 0.55
		_encode_sample(buf, i, (thud * 0.7 + grit) * amp)
	return _make_wav(buf, false)


func _gen_radio_click(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 909
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 65.0)
		var beep: float = sin(TAU * 1850.0 * t) * 0.38
		var burst: float = rng.randf_range(-1.0, 1.0) * 0.25
		_encode_sample(buf, i, (beep + burst) * env)
	return _make_wav(buf, false)


func _gen_gunshot(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crack_env: float = exp(-t * 28.0)
		var boom_env: float = exp(-t * 16.0)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.32)
		var freq: float = lerpf(210.0, 52.0, minf(t / 0.12, 1.0))
		var punch: float = sin(TAU * freq * t) * boom_env * 0.55
		var crack: float = (white * 0.55 + lp * 0.45) * crack_env * 0.72
		_encode_sample(buf, i, punch + crack)
	return _make_wav(buf, false)


func _gen_reload(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1234
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click1: float = 0.0
		if t < 0.07:
			click1 = (sin(TAU * 920.0 * t) * 0.4 + rng.randf_range(-1.0, 1.0) * 0.35) * exp(-t * 58.0)
		var click2: float = 0.0
		if t >= 0.14:
			var dt: float = t - 0.14
			click2 = (sin(TAU * 1240.0 * dt) * 0.48 + rng.randf_range(-1.0, 1.0) * 0.3) * exp(-dt * 48.0)
		_encode_sample(buf, i, click1 + click2)
	return _make_wav(buf, false)


func _gen_melee_hit(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 555
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 24.0)
		var body: float = sin(TAU * lerpf(160.0, 58.0, minf(t / 0.12, 1.0)) * t) * env * 0.85
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var slap: float = lp * exp(-t * 42.0) * 0.4
		_encode_sample(buf, i, body + slap)
	return _make_wav(buf, false)


func _gen_camera_switch(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 808
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm: float = t / maxf(duration, 0.01)
		var env: float = sin(PI * clampf(norm, 0.0, 1.0))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		var sweep: float = sin(TAU * lerpf(240.0, 520.0, norm) * t) * 0.22
		_encode_sample(buf, i, (lp * 0.32 + sweep) * env * 0.7)
	return _make_wav(buf, false)


func _gen_alert_sting(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(t / 0.015, 1.0) * exp(-t * 7.5)
		var tone_a: float = sin(TAU * 466.16 * t)
		var tone_b: float = sin(TAU * 698.46 * t) * 0.55
		_encode_sample(buf, i, (tone_a * 0.48 + tone_b * 0.32) * env)
	return _make_wav(buf, false)


func _gen_door_breach(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 11.0)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.2)
		var metal_bang: float = sin(TAU * lerpf(185.0, 48.0, minf(t / 0.22, 1.0)) * t) * env * 0.75
		var rattle: float = (white * 0.35 + lp * 0.65) * exp(-t * 18.0) * 0.55
		_encode_sample(buf, i, metal_bang + rattle)
	return _make_wav(buf, false)


func _gen_land_thud(duration: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3141
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 28.0)
		var low: float = sin(TAU * lerpf(115.0, 42.0, minf(t / 0.11, 1.0)) * t) * env * 0.8
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		var dust: float = lp * exp(-t * 42.0) * 0.35
		_encode_sample(buf, i, low + dust)
	return _make_wav(buf, false)
