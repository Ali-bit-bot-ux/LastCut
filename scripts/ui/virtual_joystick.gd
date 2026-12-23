class_name TouchJoystick
extends Control
## Floating stick: the ring appears under the thumb anywhere in its zone and follows a thumb that slides
## too far, so the player never has to look for it. The tilt is analog.

signal joystick_updated(vector: Vector2)

const NO_TOUCH: int = -1
## Full speed is reached before the very edge of the ring.
const FULL_TILT: float = 0.85
const REST_ALPHA: float = 0.55
## How close to the screen edge the ring may appear, in radii: there must be room to tilt outwards.
const EDGE_ROOM: float = 0.8

@export var max_radius: float = 70.0
@export_range(0.0, 0.5, 0.05) var deadzone: float = 0.1
@export var base_color: Color = Color(0.05, 0.06, 0.08, 0.5)
@export var ring_color: Color = Color(0.82, 0.86, 0.92, 0.8)
@export var knob_color: Color = Color(0.9, 0.93, 0.97, 0.85)

var _is_locked: bool = false
var _touch_index: int = NO_TOUCH
## A finger that was on the stick when the controls got locked. It goes on walking after the lock.
var _parked_index: int = NO_TOUCH
var _parked_point: Vector2 = Vector2.ZERO
var _last_point: Vector2 = Vector2.ZERO
var _base_shift: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO
var _output_vector: Vector2 = Vector2.ZERO
var _zone: Rect2 = Rect2()
var _excluded_controls: Array[Control] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		process_touch_event(event)


func process_touch_event(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if not _is_locked and _touch_index == NO_TOUCH and _accepts(touch.position):
				_start(touch.index, touch.position)
		elif touch.index == _touch_index or touch.index == _parked_index:
			reset()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if _parked_index != NO_TOUCH and drag.index == _parked_index:
			_parked_point = drag.position
		elif _touch_index != NO_TOUCH and drag.index == _touch_index:
			_update_from_global_position(drag.position)


## Where a touch may start, in screen coordinates. An empty zone means the stick itself.
func set_zone(zone: Rect2) -> void:
	_zone = zone


func register_excluded_control(control: Control) -> void:
	if control != null and not _excluded_controls.has(control):
		_excluded_controls.append(control)


func get_output_vector() -> Vector2:
	return _output_vector


func get_base_center() -> Vector2:
	return get_global_rect().get_center() + _base_shift


func is_pressed() -> bool:
	return _touch_index != NO_TOUCH


func set_locked(locked: bool) -> void:
	_is_locked = locked
	if locked and _touch_index != NO_TOUCH:
		var held: int = _touch_index
		var shift: Vector2 = _base_shift
		reset()
		_parked_index = held
		_parked_point = _last_point
		_base_shift = shift
	elif not locked and _parked_index != NO_TOUCH:
		_touch_index = _parked_index
		_parked_index = NO_TOUCH
		_update_from_global_position(_parked_point)


func is_locked() -> bool:
	return _is_locked


func reset() -> void:
	var had_output: bool = _output_vector != Vector2.ZERO or _knob_offset != Vector2.ZERO
	_touch_index = NO_TOUCH
	_parked_index = NO_TOUCH
	_base_shift = Vector2.ZERO
	_knob_offset = Vector2.ZERO
	_output_vector = Vector2.ZERO
	if had_output:
		joystick_updated.emit(Vector2.ZERO)
	queue_redraw()


func _accepts(point: Vector2) -> bool:
	for control: Control in _excluded_controls:
		if not is_instance_valid(control) or not control.is_visible_in_tree():
			continue
		var button: TouchActionButton = control as TouchActionButton
		if button.has_touch_point(point) if button != null else control.get_global_rect().has_point(point):
			return false
	return get_global_rect().has_point(point) or _zone.has_point(point)


func _start(index: int, point: Vector2) -> void:
	_touch_index = index
	_parked_index = NO_TOUCH
	var room: Vector2 = Vector2.ONE * _get_effective_radius() * EDGE_ROOM
	var view: Vector2 = get_viewport_rect().size
	_base_shift = point.clamp(room, view - room) - get_global_rect().get_center()
	_update_from_global_position(point)


func _get_effective_radius() -> float:
	if size.x > 0.0 and size.y > 0.0:
		return maxf(minf(max_radius, minf(size.x, size.y) * 0.45), 1.0)
	return maxf(max_radius, 1.0)


func _update_from_global_position(point: Vector2) -> void:
	_last_point = point
	var radius: float = _get_effective_radius()
	var offset: Vector2 = point - get_base_center()
	if offset.length() > radius:
		_base_shift += offset - offset.limit_length(radius)
		offset = offset.limit_length(radius)
	_knob_offset = offset

	var strength: float = offset.length() / radius
	if strength < deadzone:
		_output_vector = Vector2.ZERO
	else:
		var tilt: float = (strength - deadzone) / maxf(FULL_TILT - deadzone, 0.001)
		_output_vector = offset.normalized() * clampf(tilt, 0.0, 1.0)

	joystick_updated.emit(_output_vector)
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5 + _base_shift
	var radius: float = _get_effective_radius()
	var alpha: float = 1.0 if is_pressed() else REST_ALPHA
	draw_circle(center, radius, Color(base_color, base_color.a * alpha))
	draw_arc(center, radius, 0.0, TAU, 48, Color(ring_color, ring_color.a * alpha), 2.0, true)
	draw_circle(center + _knob_offset, radius * 0.38, Color(knob_color, knob_color.a * alpha))
