class_name TouchJoystick
extends Control

signal joystick_updated(vector: Vector2)

@export var max_radius: float = 70.0
@export_range(0.0, 0.5, 0.05) var deadzone: float = 0.1
@export var base_color: Color = Color(0.08, 0.12, 0.16, 0.48)
@export var ring_color: Color = Color(0.22, 0.85, 0.96, 0.72)
@export var knob_color: Color = Color(0.85, 0.96, 1.0, 0.85)

var _is_locked: bool = false
var _touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _output_vector: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


func _input(event: InputEvent) -> void:
	if _is_locked or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		process_touch_event(event)


func process_touch_event(event: InputEvent) -> void:
	if _is_locked or not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index == -1 and get_global_rect().has_point(touch.position):
				_touch_index = touch.index
				_update_from_global_position(touch.position)
		elif touch.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_from_global_position(drag.position)


func get_output_vector() -> Vector2:
	return _output_vector


func is_pressed() -> bool:
	return _touch_index != -1


func set_locked(locked: bool) -> void:
	_is_locked = locked
	if locked:
		reset()


func is_locked() -> bool:
	return _is_locked


func reset() -> void:
	var had_output: bool = _output_vector != Vector2.ZERO or _knob_offset != Vector2.ZERO
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	_output_vector = Vector2.ZERO
	if had_output:
		joystick_updated.emit(Vector2.ZERO)
	queue_redraw()


func _get_effective_radius() -> float:
	if size.x > 0.0 and size.y > 0.0:
		return maxf(minf(max_radius, minf(size.x, size.y) * 0.45), 1.0)
	return maxf(max_radius, 1.0)


func _update_from_global_position(global_pos: Vector2) -> void:
	var center: Vector2 = get_global_rect().get_center()
	var delta: Vector2 = global_pos - center
	var radius: float = _get_effective_radius()
	_knob_offset = delta.limit_length(radius)

	var normalized: Vector2 = _knob_offset / radius
	var strength: float = normalized.length()
	if strength < deadzone:
		_output_vector = Vector2.ZERO
	else:
		var rescaled: float = (strength - deadzone) / maxf(1.0 - deadzone, 0.001)
		_output_vector = normalized.normalized() * clampf(rescaled, 0.0, 1.0)

	joystick_updated.emit(_output_vector)
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = _get_effective_radius()
	draw_circle(center, radius, base_color)
	draw_arc(center, radius, 0.0, TAU, 48, ring_color, 3.0, true)
	draw_circle(center + _knob_offset, radius * 0.36, knob_color)

