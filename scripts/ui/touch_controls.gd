class_name TouchControls
extends Node
## Keeps the touch buttons, the stick and the look area where the player's settings want them.

const STICK_RADIUS: float = 70.0
const LOOK_SHARE: float = 0.55
const STICK_ZONE_WIDTH: float = 0.42
const STICK_ZONE_TOP: float = 0.34
const CAPTION_GAP: float = 12.0

var _root: Control = null
var _stick: TouchJoystick = null
var _look_area: TouchLookArea = null
var _buttons: Dictionary = {}
## Ordinary looking buttons that also have to work while other fingers are busy.
var _text_buttons: Array[TouchActionButton] = []
var _groups: Array[Control] = []
## Panels pinned to the left or right edge, with their authored position from that edge.
var _pinned: Dictionary = {}
## Captions at the bottom of the screen, between the two hands.
var _captions: Array[Control] = []
var _caption_widths: Dictionary = {}
var _insets: Vector2 = Vector2.ZERO


func setup(root: Control, stick: TouchJoystick, look_area: TouchLookArea, buttons: Dictionary) -> void:
	_root = root
	_stick = stick
	_look_area = look_area
	_buttons = buttons
	_groups = [stick]
	for button: TouchActionButton in get_buttons():
		_look_area.register_excluded_control(button)
		_stick.register_excluded_control(button)
		var group: Control = button.get_parent() as Control
		if not _groups.has(group):
			_groups.append(group)
	_root.resized.connect(_on_resized)
	var settings: GameSettings = GameSettings.get_instance(get_tree())
	if settings != null:
		settings.controls_changed.connect(relayout)
	_insets = _read_safe_insets()
	relayout()


func pin(panels: Array[Control]) -> void:
	for panel: Control in panels:
		if panel != null:
			_pinned[panel] = Vector2(panel.offset_left, panel.offset_right)
	relayout()


func center_captions(captions: Array[Control]) -> void:
	for caption: Control in captions:
		if caption != null:
			_captions.append(caption)
			_caption_widths[caption] = caption.offset_right - caption.offset_left
	relayout()


func get_buttons() -> Array[TouchActionButton]:
	var list: Array[TouchActionButton] = []
	for button: Variant in _buttons.values():
		list.append(button as TouchActionButton)
	return list


func add_text_buttons(buttons: Array[TouchActionButton]) -> void:
	for button: TouchActionButton in buttons:
		if button != null:
			_text_buttons.append(button)


## Touches on an open panel belong to the panel, not to the controls around it.
func cover_with(panel: Control) -> void:
	_stick.register_excluded_control(panel)
	_look_area.register_excluded_control(panel)
	for button: TouchActionButton in get_buttons():
		button.set_cover(panel)


func set_touch_mode(enabled: bool) -> void:
	for button: TouchActionButton in get_buttons() + _text_buttons:
		button.set_touch_mode(enabled)


func release_all() -> void:
	for button: TouchActionButton in get_buttons():
		button.release_touch()


## A call or the notification shade may swallow the moment when a finger is lifted.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _stick != null:
		release_all()
		_stick.reset()
		_look_area.reset()


## Margins hidden by a notch or rounded corners, in pixels of the interface.
func set_safe_insets(left: float, right: float) -> void:
	_insets = Vector2(maxf(left, 0.0), maxf(right, 0.0))
	relayout()


func relayout() -> void:
	if _root == null or _root.size.x <= 0.0:
		return
	var settings: GameSettings = GameSettings.get_instance(get_tree())
	var button_scale: float = settings.touch_button_scale if settings != null else 1.0
	var is_left_handed: bool = settings != null and settings.left_handed
	var rects: Dictionary = TouchLayout.compute(_root.size, button_scale, is_left_handed, _insets)
	for key: StringName in _buttons:
		_place(_buttons[key] as Control, rects[key] as Rect2)
	_place(_stick, rects[TouchLayout.JOYSTICK] as Rect2)
	_stick.max_radius = STICK_RADIUS * button_scale
	_place_zones(is_left_handed)
	for panel: Control in _pinned:
		var shift: float = _insets.x if is_zero_approx(panel.anchor_left) else -_insets.y
		var offsets: Vector2 = _pinned[panel] as Vector2
		panel.offset_left = offsets.x + shift
		panel.offset_right = offsets.y + shift
	for caption: Control in _captions:
		_place_caption(caption, rects)
	for group: Control in _groups:
		group.modulate.a = settings.touch_opacity if settings != null else 1.0


func _place(control: Control, rect: Rect2) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size


func _place_zones(is_left_handed: bool) -> void:
	var view: Vector2 = _root.size
	_look_area.anchor_left = 0.0 if is_left_handed else 1.0 - LOOK_SHARE
	_look_area.anchor_right = LOOK_SHARE if is_left_handed else 1.0
	_look_area.offset_left = 0.0
	_look_area.offset_right = 0.0
	var left: float = view.x * (1.0 - STICK_ZONE_WIDTH) if is_left_handed else 0.0
	_stick.set_zone(Rect2(left, view.y * STICK_ZONE_TOP, view.x * STICK_ZONE_WIDTH, view.y * (1.0 - STICK_ZONE_TOP)))


## The middle of the screen, unless a large button is in the way.
func _place_caption(caption: Control, rects: Dictionary) -> void:
	var view: Vector2 = _root.size
	var top: float = view.y + caption.offset_top
	var bottom: float = view.y + caption.offset_bottom
	var from: float = CAPTION_GAP
	var to: float = view.x - CAPTION_GAP
	for rect: Rect2 in rects.values():
		if rect.end.y <= top or rect.position.y >= bottom:
			continue
		if rect.get_center().x < view.x * 0.5:
			from = maxf(from, rect.end.x + CAPTION_GAP)
		else:
			to = minf(to, rect.position.x - CAPTION_GAP)
	var width: float = minf(_caption_widths[caption] as float, to - from)
	var center: float = clampf(view.x * 0.5, from + width * 0.5, to - width * 0.5)
	caption.offset_left = center - width * 0.5 - view.x * caption.anchor_left
	caption.offset_right = center + width * 0.5 - view.x * caption.anchor_right


func _on_resized() -> void:
	if OS.has_feature("mobile"):
		_insets = _read_safe_insets()
	relayout()


func _read_safe_insets() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen: Vector2 = Vector2(DisplayServer.screen_get_size())
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.x <= 0.0 or safe.size.x <= 0:
		return Vector2.ZERO
	var to_view: float = _root.size.x / screen.x
	return Vector2(float(safe.position.x), maxf(screen.x - float(safe.end.x), 0.0)) * to_view
