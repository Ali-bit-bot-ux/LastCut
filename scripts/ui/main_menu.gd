class_name MainMenu
extends Control

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const CHAPTER_2_SCENE_PATH: String = "res://scenes/chapter_2_motel_north.tscn"
const TEST_ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"

signal chapter_1_selected()
signal chapter_2_selected()
signal test_arena_selected()
signal quit_selected()

@export var auto_change_scene: bool = true
## Opens every chapter for this menu session. Never written to the save.
@export var debug_unlock_chapters: bool = false

@onready var _title_label: Label = $CenterBox/VBox/TitleLabel as Label
@onready var _chapter_1_button: Button = $CenterBox/VBox/Chapter1Button as Button
@onready var _chapter_2_button: Button = $CenterBox/VBox/Chapter2Button as Button
@onready var _cash_label: Label = $CenterBox/VBox/CashLabel as Label
@onready var _debug_unlock_button: Button = $CenterBox/VBox/DebugUnlockButton as Button
@onready var _test_arena_button: Button = $CenterBox/VBox/TestArenaButton as Button
@onready var _quit_button: Button = $CenterBox/VBox/QuitButton as Button


func _ready() -> void:
	InputActions.ensure_registered()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if get_tree() != null:
		get_tree().paused = false

	_chapter_1_button.pressed.connect(_on_chapter_1_pressed)
	_chapter_2_button.pressed.connect(_on_chapter_2_pressed)
	_debug_unlock_button.pressed.connect(_on_debug_unlock_pressed)
	_debug_unlock_button.visible = OS.is_debug_build()
	_test_arena_button.pressed.connect(_on_test_arena_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_refresh_campaign()


func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""


func get_chapter_1_button() -> Button:
	return _chapter_1_button


func get_chapter_2_button() -> Button:
	return _chapter_2_button


func get_debug_unlock_button() -> Button:
	return _debug_unlock_button


func get_cash_text() -> String:
	return _cash_label.text


func get_test_arena_button() -> Button:
	return _test_arena_button


func get_quit_button() -> Button:
	return _quit_button


func _on_chapter_1_pressed() -> void:
	chapter_1_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(CHAPTER_1_SCENE_PATH)


func _on_chapter_2_pressed() -> void:
	if not _is_chapter_available(2):
		return
	chapter_2_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(CHAPTER_2_SCENE_PATH)


func _on_debug_unlock_pressed() -> void:
	debug_unlock_chapters = true
	_refresh_campaign()


func _is_chapter_available(chapter: int) -> bool:
	var story: StoryState = StoryState.get_instance(get_tree())
	return debug_unlock_chapters or (story != null and story.is_chapter_unlocked(chapter))


func _refresh_campaign() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	_cash_label.text = "Собрано: $%d" % (story.total_cash if story != null else 0)
	var is_available: bool = _is_chapter_available(2)
	_chapter_2_button.disabled = not is_available
	var title: String = "Глава 2: %s" % ChapterCatalog.get_title(2)
	_chapter_2_button.text = title if is_available else "%s (пройдите Главу 1)" % title


func _on_test_arena_pressed() -> void:
	test_arena_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(TEST_ARENA_SCENE_PATH)


func _on_quit_pressed() -> void:
	quit_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().quit()

