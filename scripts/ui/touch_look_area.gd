class_name TouchLookArea
extends Control

signal look_dragged(relative: Vector2)

const NO_TOUCH: int = -1

var _is_locked: bool = false
var _touch_index: int = NO_TOUCH
var _excluded_controls: Array[Control] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		process_touch_event(event)


func register_excluded_control(ctrl: Control) -> void:
	if ctrl != null and not _excluded_controls.has(ctrl):
		_excluded_controls.append(ctrl)


func process_touch_event(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if not _is_locked and _touch_index == NO_TOUCH and get_global_rect().has_point(touch.position) and not _is_point_excluded(touch.position):
				_touch_index = touch.index
		elif touch.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag and not _is_locked:
		# A finger that stays on the screen while the controls are locked goes on looking afterwards.
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _touch_index:
			look_dragged.emit(drag.relative)


func reset() -> void:
	_touch_index = NO_TOUCH


func set_locked(locked: bool) -> void:
	_is_locked = locked


func is_locked() -> bool:
	return _is_locked


func _is_point_excluded(global_pos: Vector2) -> bool:
	for ctrl: Control in _excluded_controls:
		if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
			continue
		var button: TouchActionButton = ctrl as TouchActionButton
		if button.has_touch_point(global_pos) if button != null else ctrl.get_global_rect().has_point(global_pos):
			return true
	return false

