class_name AdaptiveResolution
extends Node
## Keeps the frame rate on phones by changing the resolution of the 3D view in small steps.
## The interface always stays sharp. Works only with the balanced preset.

const MIN_SCALE: float = 0.5
const MAX_SCALE: float = 0.9
const STEP: float = 0.05
const WINDOW_SEC: float = 1.0
## Slower than the target by this share: the picture has to get cheaper.
const SLOW_SHARE: float = 1.15
const FAST_SHARE: float = 1.04
const CALM_WINDOWS: int = 5
## A scale that turned out to be too expensive is not tried again for this many calm windows.
const CEILING_WINDOWS: int = 30
## Pause after finding out that the resolution is not to blame.
const REST_WINDOWS: int = 12
## After this many smaller steps the frame must be faster by USEFUL_SHARE, or the processor is the one that is slow.
const PROBE_STEPS: int = 3
const USEFUL_SHARE: float = 0.93

var _scale: float = GraphicsPreset.RENDER_SCALE
var _ceiling: float = MAX_SCALE
var _ceiling_age: int = 0
var _calm: int = 0
## Frame time and number of steps since the resolution started to go down.
var _probe_ms: float = 0.0
var _probe_steps: int = 0
var _rest: int = 0
var _elapsed: float = 0.0
var _frames: int = 0


func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")


func _process(delta: float) -> void:
	if get_tree().paused:
		_elapsed = 0.0
		_frames = 0
		return
	# Game time may be scaled; the player sees real time.
	_elapsed += delta / maxf(Engine.time_scale, 0.01)
	_frames += 1
	if _elapsed < WINDOW_SEC:
		return
	var frame_ms: float = _elapsed * 1000.0 / float(_frames)
	_elapsed = 0.0
	_frames = 0
	if GameSettings.get_instance(get_tree()).graphics == GameSettings.Graphics.BALANCED:
		get_viewport().scaling_3d_scale = feed(frame_ms, get_target_ms())


## The slowest frame that still feels right: the chosen limit, or 60 frames per second.
func get_target_ms() -> float:
	return 1000.0 / float(Engine.max_fps if Engine.max_fps > 0 else 60)


func get_scale() -> float:
	return _scale


func reset() -> void:
	_scale = GraphicsPreset.RENDER_SCALE
	_ceiling = MAX_SCALE
	_ceiling_age = 0
	_calm = 0
	_probe_steps = 0
	_rest = 0
	_elapsed = 0.0
	_frames = 0


## One measurement window; returns the scale for the next one.
func feed(frame_ms: float, target_ms: float) -> float:
	if _rest > 0:
		_rest -= 1
		return _scale
	_ceiling_age += 1
	if _ceiling_age > CEILING_WINDOWS:
		_ceiling = MAX_SCALE
	if frame_ms > target_ms * SLOW_SHARE:
		_calm = 0
		_lower(frame_ms, target_ms)
		return _scale
	_probe_steps = 0
	if frame_ms <= target_ms * FAST_SHARE:
		_calm += 1
		if _calm >= CALM_WINDOWS and _scale + STEP <= _ceiling + 0.001:
			_calm = 0
			_scale = minf(_scale + STEP, MAX_SCALE)
	return _scale


func _lower(frame_ms: float, target_ms: float) -> void:
	if _probe_steps == 0:
		_probe_ms = frame_ms
	elif _probe_steps >= PROBE_STEPS and frame_ms > _probe_ms * USEFUL_SHARE:
		# Fewer pixels changed nothing: give the sharpness back and stop trying for a while.
		reset()
		_rest = REST_WINDOWS
		return
	if _scale <= MIN_SCALE:
		return
	_probe_steps += 1
	_ceiling = _scale - STEP
	_ceiling_age = 0
	_scale = maxf(_scale - STEP * (2.0 if frame_ms > target_ms * 1.6 else 1.0), MIN_SCALE)
