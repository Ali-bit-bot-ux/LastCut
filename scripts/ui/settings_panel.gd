class_name SettingsPanel
extends Control
## Volumes, controls and graphics. Changes work at once and are saved on closing.

signal closed()

const KEY_MOUSE: StringName = &"mouse"
const KEY_TOUCH: StringName = &"touch"
const KEY_BUTTON_SCALE: StringName = &"button_scale"
const KEY_OPACITY: StringName = &"opacity"
const KEY_HAND: StringName = &"hand"
const KEY_FPS: StringName = &"fps"
const SELECTED: Color = Color(1.0, 0.84, 0.42)
const ROW_HEIGHT: float = 50.0
const CAPTION_WIDTH: float = 226.0
## Two columns, left to right.
const CAPTIONS: Dictionary = {
	GameSettings.BUS_MASTER: "Общая громкость",
	KEY_TOUCH: "Чувствительность касаний",
	GameSettings.BUS_SFX: "Эффекты",
	KEY_BUTTON_SCALE: "Размер кнопок",
	GameSettings.BUS_AMBIENT: "Дождь и фон",
	KEY_OPACITY: "Яркость кнопок",
	KEY_MOUSE: "Чувствительность мыши",
}
const RANGES: Dictionary = {
	KEY_MOUSE: Vector2(GameSettings.MIN_SENSITIVITY, GameSettings.MAX_SENSITIVITY),
	KEY_TOUCH: Vector2(GameSettings.MIN_SENSITIVITY, GameSettings.MAX_SENSITIVITY),
	KEY_BUTTON_SCALE: Vector2(GameSettings.MIN_BUTTON_SCALE, GameSettings.MAX_BUTTON_SCALE),
	KEY_OPACITY: Vector2(GameSettings.MIN_OPACITY, 1.0),
}

@onready var _rows: GridContainer = $Center/Panel/Margin/VBox/Rows as GridContainer
@onready var _graphics_row: HBoxContainer = $Center/Panel/Margin/VBox/GraphicsRow as HBoxContainer
@onready var _high_button: Button = $Center/Panel/Margin/VBox/GraphicsRow/HighButton as Button
@onready var _balanced_button: Button = $Center/Panel/Margin/VBox/GraphicsRow/BalancedButton as Button
@onready var _hint_label: Label = $Center/Panel/Margin/VBox/HintLabel as Label
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton as Button

var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
## Key -> { value: Button }.
var _choices: Dictionary = {}
var _is_refreshing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for key: StringName in CAPTIONS:
		_rows.add_child(_create_row(key))
	_rows.add_child(_create_choice_row(KEY_HAND, "Кнопки действий", {0: "Справа", 1: "Слева"}))
	_graphics_row.add_sibling(_create_choice_row(KEY_FPS, "Кадров в секунду", {30: "30 (экономно)", 60: "60", 0: "Без ограничения"}))
	_high_button.pressed.connect(_on_graphics_pressed.bind(GameSettings.Graphics.HIGH))
	_balanced_button.pressed.connect(_on_graphics_pressed.bind(GameSettings.Graphics.BALANCED))
	_close_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(InputActions.RELEASE_MOUSE):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	_refresh()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	_settings().save()
	closed.emit()


func get_slider(key: StringName) -> HSlider:
	return _sliders.get(key) as HSlider


func get_graphics_button(preset: GameSettings.Graphics) -> Button:
	return _high_button if preset == GameSettings.Graphics.HIGH else _balanced_button


func get_choice_button(key: StringName, value: int) -> Button:
	return (_choices[key] as Dictionary)[value] as Button


func get_close_button() -> Button:
	return _close_button


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _create_row(key: StringName) -> Control:
	var row: HBoxContainer = _create_captioned_row(str(CAPTIONS[key]))
	var limits: Vector2 = RANGES.get(key, Vector2(0.0, 1.0)) as Vector2
	var slider: HSlider = HSlider.new()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = 0.05
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	slider.value_changed.connect(_on_value_changed.bind(key))
	row.add_child(slider)
	var value_label: Label = Label.new()
	value_label.custom_minimum_size = Vector2(64.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_label)
	_sliders[key] = slider
	_value_labels[key] = value_label
	return row


func _create_captioned_row(text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	var caption: Label = Label.new()
	caption.text = text
	caption.custom_minimum_size = Vector2(CAPTION_WIDTH, 0.0)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	return row


func _create_choice_row(key: StringName, text: String, options: Dictionary) -> Control:
	var row: HBoxContainer = _create_captioned_row(text)
	var buttons: Dictionary = {}
	for value: int in options:
		var button: Button = Button.new()
		button.text = str(options[value])
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_choice_pressed.bind(key, value))
		row.add_child(button)
		buttons[value] = button
	_choices[key] = buttons
	return row


func _refresh() -> void:
	var settings: GameSettings = _settings()
	_is_refreshing = true
	for bus: StringName in GameSettings.BUSES:
		get_slider(bus).value = settings.get_volume(bus)
	get_slider(KEY_MOUSE).value = settings.mouse_sensitivity
	get_slider(KEY_TOUCH).value = settings.touch_sensitivity
	get_slider(KEY_BUTTON_SCALE).value = settings.touch_button_scale
	get_slider(KEY_OPACITY).value = settings.touch_opacity
	_is_refreshing = false
	for key: StringName in _sliders:
		_show_value(key)
	_show_graphics()
	_show_choices()


func _on_value_changed(value: float, key: StringName) -> void:
	if _is_refreshing:
		return
	var settings: GameSettings = _settings()
	match key:
		KEY_MOUSE:
			settings.mouse_sensitivity = value
		KEY_TOUCH:
			settings.touch_sensitivity = value
		KEY_BUTTON_SCALE:
			settings.touch_button_scale = value
			settings.notify_controls_changed()
		KEY_OPACITY:
			settings.touch_opacity = value
			settings.notify_controls_changed()
		_:
			settings.set_volume(key, value)
	_show_value(key)


func _show_value(key: StringName) -> void:
	var value: float = get_slider(key).value
	var is_factor: bool = key == KEY_MOUSE or key == KEY_TOUCH
	(_value_labels[key] as Label).text = "×%.2f" % value if is_factor else "%d%%" % roundi(value * 100.0)


func _on_choice_pressed(key: StringName, value: int) -> void:
	var settings: GameSettings = _settings()
	if key == KEY_HAND:
		settings.left_handed = value == 1
		settings.notify_controls_changed()
	else:
		settings.fps_limit = value
	_show_choices()


func _show_choices() -> void:
	var settings: GameSettings = _settings()
	var current: Dictionary = {KEY_HAND: 1 if settings.left_handed else 0, KEY_FPS: settings.fps_limit}
	for key: StringName in _choices:
		for value: int in _choices[key] as Dictionary:
			get_choice_button(key, value).modulate = SELECTED if value == (current[key] as int) else Color.WHITE


func _on_graphics_pressed(preset: GameSettings.Graphics) -> void:
	_settings().set_graphics(preset)
	_show_graphics()


func _show_graphics() -> void:
	var is_high: bool = _settings().graphics == GameSettings.Graphics.HIGH
	_high_button.modulate = SELECTED if is_high else Color.WHITE
	_balanced_button.modulate = Color.WHITE if is_high else SELECTED
	_hint_label.text = "Все тени, отражения на мокром асфальте и густой дождь" if is_high else "Для телефонов: меньше теней и дождя, разрешение 3D подстраивается само"
