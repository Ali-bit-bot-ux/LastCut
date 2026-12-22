class_name NavSteering
extends RefCounted
## Frees a body that follows a navigation path but does not get anywhere.
## CharacterBody3D can stop dead on the end of a railing, a door jamb or another character although the
## path leads past it. Progress is measured, not guessed from collisions: after a short time without any
## the body steps back and aside, first to one side, next time to the other.

const STUCK_SEC: float = 0.22
const SIDESTEP_SEC: float = 0.3
const MIN_PROGRESS: float = 0.25
const BACK_SHARE: float = 0.6
## A longer pause between two calls means the body was not walking in between.
const MAX_CALL_GAP_FRAMES: int = 3

var _last_position: Vector3 = Vector3.INF
var _last_frame: int = -MAX_CALL_GAP_FRAMES
var _stuck_time: float = 0.0
var _sidestep_left: float = 0.0
var _sidestep_direction: Vector3 = Vector3.ZERO
var _side: float = 1.0


## Call once per physics frame with the wanted flat unit direction; returns the direction to walk.
func steer(position: Vector3, direction: Vector3, speed: float, delta: float) -> Vector3:
	var frame: int = Engine.get_physics_frames()
	var is_continuous: bool = frame - _last_frame <= MAX_CALL_GAP_FRAMES
	var moved: float = Vector2(position.x - _last_position.x, position.z - _last_position.z).length() if is_continuous else INF
	_last_position = position
	_last_frame = frame
	if not is_continuous:
		_stuck_time = 0.0
		_sidestep_left = 0.0
		return direction
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		return _sidestep_direction
	_stuck_time = _stuck_time + delta if moved < speed * delta * MIN_PROGRESS else 0.0
	if _stuck_time < STUCK_SEC:
		return direction
	_stuck_time = 0.0
	_sidestep_left = SIDESTEP_SEC
	_sidestep_direction = (direction.cross(Vector3.UP) * _side - direction * BACK_SHARE).normalized()
	_side = -_side
	return _sidestep_direction


func is_sidestepping() -> bool:
	return _sidestep_left > 0.0
