class_name MainMenu
extends Control

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const TEST_ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"

signal chapter_1_selected()
signal test_arena_selected()
signal quit_selected()

@export var auto_change_scene: bool = true

@onready var _title_label: Label = $CenterBox/VBox/TitleLabel as Label
@onready var _chapter_1_button: Button = $CenterBox/VBox/Chapter1Button as Button
@onready var _test_arena_button: Button = $CenterBox/VBox/TestArenaButton as Button
@onready var _quit_button: Button = $CenterBox/VBox/QuitButton as Button


func _ready() -> void:
	InputActions.ensure_registered()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if get_tree() != null:
		get_tree().paused = false

	_chapter_1_button.pressed.connect(_on_chapter_1_pressed)
	_test_arena_button.pressed.connect(_on_test_arena_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)


func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""


func get_chapter_1_button() -> Button:
	return _chapter_1_button


func get_test_arena_button() -> Button:
	return _test_arena_button


func get_quit_button() -> Button:
	return _quit_button


func _on_chapter_1_pressed() -> void:
	chapter_1_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(CHAPTER_1_SCENE_PATH)


func _on_test_arena_pressed() -> void:
	test_arena_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(TEST_ARENA_SCENE_PATH)


func _on_quit_pressed() -> void:
	quit_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().quit()

