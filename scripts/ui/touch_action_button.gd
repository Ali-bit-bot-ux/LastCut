class_name TouchActionButton
extends Button
## Button that reacts to any finger. Godot buttons live on the emulated mouse, which only follows the first
## touch, so with a thumb on the stick nothing else could be pressed.
## With set_touch_mode(false) it is a plain Button for the mouse.

## Every frame while a finger stays on it (only with `repeats`).
signal held()
## Movement of the finger that holds the button (only with `drags_look`).
signal look_dragged(relative: Vector2)

const NO_TOUCH: int = -1
## Fingers are not precise: the active area is a little larger than the picture.
const HIT_MARGIN: float = 8.0
const FILL: Color = Color(0.05, 0.06, 0.08)
const DISABLED_ALPHA: float = 0.35

## Name of the drawing, see TouchIcons. Empty = an ordinary text button.
@export var icon_kind: StringName = &""
@export var caption: String = "":
	set(value):
		if caption != value:
			caption = value
			queue_redraw()
@export var accent: Color = Color(0.82, 0.86, 0.92):
	set(value):
		if accent != value:
			accent = value
			queue_redraw()
@export var repeats: bool = false
## A quick tap must stay a single press.
@export var repeat_delay: float = 0.35
@export var drags_look: bool = false

var _touch_mode: bool = false
var _touch_index: int = NO_TOUCH
var _held_sec: float = 0.0
## A finger that only turns the view because the button has nothing to do.
var _look_index: int = NO_TOUCH
## A panel that hides the button while it is open.
var _cover: Control = null
var _is_active: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	set_process(false)
	if icon_kind.is_empty():
		return
	clip_text = true
	# The text stays for accessibility and the PC hints; the picture replaces it on the screen.
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_hover_pressed_color"]:
		add_theme_color_override(color_name, Color.TRANSPARENT)
	for style_name: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style_name, StyleBoxEmpty.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_touch()


func _process(delta: float) -> void:
	if _touch_index == NO_TOUCH:
		return
	if disabled:
		release_touch()
	elif repeats:
		_held_sec += delta
		if _held_sec >= repeat_delay:
			held.emit()


func _input(event: InputEvent) -> void:
	if not _touch_mode or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag and drags_look:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _touch_index or (drag.index == _look_index and _look_index != NO_TOUCH):
			look_dragged.emit(drag.relative)


func set_touch_mode(enabled: bool) -> void:
	_touch_mode = enabled
	# The first finger also arrives as a mouse click; it must not press twice.
	mouse_filter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
	if not enabled:
		release_touch()


func is_held() -> bool:
	return _touch_index != NO_TOUCH


func set_cover(panel: Control) -> void:
	_cover = panel


func release_touch() -> void:
	_look_index = NO_TOUCH
	if _touch_index == NO_TOUCH:
		return
	_touch_index = NO_TOUCH
	set_process(false)
	button_up.emit()
	queue_redraw()


func set_icon(kind: StringName) -> void:
	if icon_kind != kind:
		icon_kind = kind
		queue_redraw()


## Highlights a mode that stays on (crouching, leaning, a waiting partner).
func set_active_look(active: bool) -> void:
	if _is_active != active:
		_is_active = active
		queue_redraw()


func has_touch_point(point: Vector2) -> bool:
	var rect: Rect2 = get_global_rect()
	if icon_kind.is_empty():
		return rect.has_point(point)
	return rect.get_center().distance_to(point) <= rect.size.x * 0.5 + HIT_MARGIN


func _on_touch(touch: InputEventScreenTouch) -> void:
	if not touch.pressed:
		if touch.index == _touch_index:
			release_touch()
		elif touch.index == _look_index:
			_look_index = NO_TOUCH
		return
	if _touch_index != NO_TOUCH or not has_touch_point(touch.position) or _is_covered(touch.position):
		return
	# One touch is one control, even where two circles meet.
	get_viewport().set_input_as_handled()
	if disabled:
		_look_index = touch.index if drags_look else NO_TOUCH
		return
	_touch_index = touch.index
	_held_sec = 0.0
	set_process(true)
	button_down.emit()
	pressed.emit()
	queue_redraw()


func _is_covered(point: Vector2) -> bool:
	return _cover != null and _cover.is_visible_in_tree() and _cover.get_global_rect().has_point(point)


func _draw() -> void:
	if icon_kind.is_empty():
		return
	var radius: float = size.x * 0.5
	var center: Vector2 = size * 0.5
	var is_down: bool = is_held()
	var alpha: float = DISABLED_ALPHA if disabled else 1.0
	var tint: Color = accent
	draw_circle(center, radius, Color(tint if is_down or _is_active else FILL, (0.42 if is_down or _is_active else 0.62) * alpha))
	draw_arc(center, radius - 1.5, 0.0, TAU, 40, Color(tint, 0.85 * alpha), 2.5 if is_down else 1.6, true)
	var has_caption: bool = not caption.is_empty()
	var icon_center: Vector2 = center - Vector2(0.0, radius * 0.16 if has_caption else 0.0)
	TouchIcons.draw(self, icon_kind, icon_center, radius * 0.42, Color(tint.lightened(0.35), alpha))
	if has_caption:
		var font: Font = get_theme_default_font()
		var font_size: int = clampi(int(radius * 0.27), 10, 16)
		var width: float = size.x * 0.86
		draw_string_outline(font, Vector2(center.x - width * 0.5, center.y + radius * 0.66), caption, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 4, Color(0.0, 0.0, 0.0, 0.8 * alpha))
		draw_string(font, Vector2(center.x - width * 0.5, center.y + radius * 0.66), caption, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color(1.0, 1.0, 1.0, 0.92 * alpha))
