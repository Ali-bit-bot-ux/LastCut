class_name EquipmentPanel
extends Control
## Compact shop between chapters. Works over the menu and over the paused summary of a chapter.

signal purchased(id: StringName)
signal closed()

const ROW_HEIGHT: float = 72.0
const ACCENT: Color = Color(0.96, 0.78, 0.46)
const DIM: Color = Color(0.68, 0.7, 0.76)

@onready var _balance_label: Label = $Center/Panel/Margin/VBox/BalanceLabel as Label
@onready var _rows: VBoxContainer = $Center/Panel/Margin/VBox/Rows as VBoxContainer
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton as Button

var _buy_buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_close_button.pressed.connect(close)
	for id: StringName in UpgradeCatalog.ALL:
		_rows.add_child(_create_row(id))


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(InputActions.RELEASE_MOUSE):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	_refresh()
	visible = true


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func get_balance_text() -> String:
	return _balance_label.text


func get_buy_button(id: StringName) -> Button:
	return _buy_buttons.get(id) as Button


func get_close_button() -> Button:
	return _close_button


func _create_row(id: StringName) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.add_theme_constant_override("separation", 18)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	texts.add_child(_create_label(UpgradeCatalog.get_title(id), 19, ACCENT))
	texts.add_child(_create_label(UpgradeCatalog.get_text(id), 15, DIM))
	row.add_child(texts)
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(190.0, 56.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_buy_pressed.bind(id))
	row.add_child(button)
	_buy_buttons[id] = button
	return row


static func _create_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _refresh() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	_balance_label.text = "На руках: $%d" % (story.get_balance() if story != null else 0)
	for id: StringName in _buy_buttons:
		var button: Button = _buy_buttons[id] as Button
		var is_owned: bool = story != null and story.has_upgrade(id)
		button.text = "Куплено" if is_owned else "$%d" % UpgradeCatalog.get_price(id)
		button.disabled = is_owned or story == null or not story.can_buy_upgrade(id)


func _on_buy_pressed(id: StringName) -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	if story == null or not story.buy_upgrade(id):
		return
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_RELOAD, -10.0)
	_refresh()
	purchased.emit(id)
