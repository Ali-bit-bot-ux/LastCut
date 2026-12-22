class_name ChoiceOverlay
extends CanvasLayer
## Noir choice between two irreversible answers, shown over a frozen shot of the location.
## Works while the tree is paused; answers with a click, a tap or the keys 1 and 2.

signal choice_made(index: int)

const OVERLAY_LAYER: int = 40
const FADE_SEC: float = 0.45
## A tap meant to skip the previous line must not pick an answer.
const INPUT_GUARD_SEC: float = 0.6
const WARM: Color = Color(0.95, 0.7, 0.32)
const COLD: Color = Color(0.5, 0.7, 0.92)
const CARD_COLOR: Color = Color(0.035, 0.04, 0.055, 0.94)

@onready var _root: Control = $Root as Control
@onready var _question_label: Label = $Root/Center/VBox/QuestionLabel as Label
@onready var _hint_label: Label = $Root/Center/VBox/HintLabel as Label
@onready var _buttons: Array[Button] = [
	$Root/Center/VBox/Cards/FirstButton as Button,
	$Root/Center/VBox/Cards/SecondButton as Button,
]

var _is_open: bool = false
var _open_time: float = 0.0


func _ready() -> void:
	layer = OVERLAY_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i: int in range(_buttons.size()):
		_buttons[i].pressed.connect(_on_button_pressed.bind(i))
		_style_card(_buttons[i], WARM if i == 0 else COLD)


func _process(delta: float) -> void:
	if not _is_open:
		return
	_open_time += delta
	_root.modulate.a = clampf(_open_time / FADE_SEC, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if not _is_open or not event is InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_1 or key.keycode == KEY_KP_1:
		choose(0)
	elif key.keycode == KEY_2 or key.keycode == KEY_KP_2:
		choose(1)
	get_viewport().set_input_as_handled()


## Every option is {"title": String, "text": String}.
func open(question: String, options: Array[Dictionary]) -> void:
	assert(options.size() == _buttons.size(), "ChoiceOverlay shows exactly two options.")
	_question_label.text = question
	for i: int in range(_buttons.size()):
		(_buttons[i].get_node("Margin/VBox/TitleLabel") as Label).text = str(options[i]["title"])
		(_buttons[i].get_node("Margin/VBox/TextLabel") as Label).text = str(options[i]["text"])
	_hint_label.text = "Выбор изменит финал истории"
	_open_time = 0.0
	_root.modulate.a = 0.0
	_is_open = true
	visible = true


func is_open() -> bool:
	return _is_open


func get_question_text() -> String:
	return _question_label.text


func get_option_button(index: int) -> Button:
	return _buttons[index]


func choose(index: int) -> void:
	if not _is_open or _open_time < INPUT_GUARD_SEC:
		return
	_is_open = false
	visible = false
	choice_made.emit(index)


func _on_button_pressed(index: int) -> void:
	choose(index)


func _style_card(button: Button, accent: Color) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = CARD_COLOR if state == "normal" else CARD_COLOR.lerp(accent, 0.12 if state == "hover" else 0.22)
		style.border_color = Color(accent, 0.55 if state == "normal" else 1.0)
		style.set_border_width_all(1)
		style.border_width_top = 4
		style.set_corner_radius_all(3)
		button.add_theme_stylebox_override(state, style)
	(button.get_node("Margin/VBox/TitleLabel") as Label).add_theme_color_override("font_color", accent.lightened(0.25))
