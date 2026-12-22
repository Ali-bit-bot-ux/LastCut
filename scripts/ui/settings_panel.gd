class_name SettingsPanel
extends Control
## Volumes, look sensitivity and the graphics preset. Changes work at once and are saved on closing.

signal closed()

const KEY_MOUSE: StringName = &"mouse"
const KEY_TOUCH: StringName = &"touch"
const SELECTED: Color = Color(1.0, 0.84, 0.42)
const ROW_HEIGHT: float = 48.0
const CAPTIONS: Dictionary = {
	GameSettings.BUS_MASTER: "Общая громкость",
	GameSettings.BUS_SFX: "Эффекты",
	GameSettings.BUS_AMBIENT: "Дождь и фон",
	KEY_MOUSE: "Чувствительность мыши",
	KEY_TOUCH: "Чувствительность касаний",
}

@onready var _rows: VBoxContainer = $Center/Panel/Margin/VBox/Rows as VBoxContainer
@onready var _high_button: Button = $Center/Panel/Margin/VBox/GraphicsRow/HighButton as Button
@onready var _balanced_button: Button = $Center/Panel/Margin/VBox/GraphicsRow/BalancedButton as Button
@onready var _hint_label: Label = $Center/Panel/Margin/VBox/HintLabel as Label
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton as Button

var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _is_refreshing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for key: StringName in CAPTIONS:
		_rows.add_child(_create_row(key))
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


func get_close_button() -> Button:
	return _close_button


func _settings() -> GameSettings:
	return GameSettings.get_instance(get_tree())


func _create_row(key: StringName) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.add_theme_constant_override("separation", 16)
	var caption: Label = Label.new()
	caption.text = str(CAPTIONS[key])
	caption.custom_minimum_size = Vector2(250.0, 0.0)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	var is_volume: bool = GameSettings.BUSES.has(key)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0 if is_volume else GameSettings.MIN_SENSITIVITY
	slider.max_value = 1.0 if is_volume else GameSettings.MAX_SENSITIVITY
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


func _refresh() -> void:
	var settings: GameSettings = _settings()
	_is_refreshing = true
	for bus: StringName in GameSettings.BUSES:
		get_slider(bus).value = settings.get_volume(bus)
	get_slider(KEY_MOUSE).value = settings.mouse_sensitivity
	get_slider(KEY_TOUCH).value = settings.touch_sensitivity
	_is_refreshing = false
	for key: StringName in _sliders:
		_show_value(key)
	_show_graphics()


func _on_value_changed(value: float, key: StringName) -> void:
	if _is_refreshing:
		return
	var settings: GameSettings = _settings()
	match key:
		KEY_MOUSE:
			settings.mouse_sensitivity = value
		KEY_TOUCH:
			settings.touch_sensitivity = value
		_:
			settings.set_volume(key, value)
	_show_value(key)


func _show_value(key: StringName) -> void:
	var value: float = get_slider(key).value
	(_value_labels[key] as Label).text = "%d%%" % roundi(value * 100.0) if GameSettings.BUSES.has(key) else "×%.2f" % value


func _on_graphics_pressed(preset: GameSettings.Graphics) -> void:
	_settings().set_graphics(preset)
	_show_graphics()


func _show_graphics() -> void:
	var is_high: bool = _settings().graphics == GameSettings.Graphics.HIGH
	_high_button.modulate = SELECTED if is_high else Color.WHITE
	_balanced_button.modulate = Color.WHITE if is_high else SELECTED
	_hint_label.text = "Все тени и густой дождь" if is_high else "Для телефонов: меньше теней и дождя, ниже разрешение 3D"
