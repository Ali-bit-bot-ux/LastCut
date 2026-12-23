class_name MainMenu
extends Control

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const CHAPTER_1_SCENE_PATH: String = "res://scenes/chapter_1_pier4.tscn"
const CHAPTER_2_SCENE_PATH: String = "res://scenes/chapter_2_motel_north.tscn"
const TEST_ARENA_SCENE_PATH: String = "res://scenes/test_arena.tscn"
const CHAPTER_BUTTON_HEIGHT: float = 52.0
const CHAPTER_FONT_SIZE: int = 18

signal chapter_selected(chapter: int)
signal chapter_1_selected()
signal chapter_2_selected()
signal test_arena_selected()
signal quit_selected()

@export var auto_change_scene: bool = true
## Opens every chapter for this menu session. Never written to the save.
@export var debug_unlock_chapters: bool = false

@onready var _title_label: Label = $CenterBox/VBox/TitleLabel as Label
@onready var _cash_label: Label = $CenterBox/VBox/CashLabel as Label
@onready var _chapter_list: VBoxContainer = $CenterBox/VBox/ChapterList as VBoxContainer
@onready var _debug_unlock_button: Button = $CenterBox/VBox/DebugUnlockButton as Button
@onready var _equipment_button: Button = $CenterBox/VBox/BottomRow/EquipmentButton as Button
@onready var _settings_button: Button = $CenterBox/VBox/BottomRow/SettingsButton as Button
@onready var _equipment_panel: EquipmentPanel = $EquipmentPanel as EquipmentPanel
@onready var _settings_panel: SettingsPanel = $SettingsPanel as SettingsPanel
@onready var _test_arena_button: Button = $CenterBox/VBox/BottomRow/TestArenaButton as Button
@onready var _quit_button: Button = $CenterBox/VBox/BottomRow/QuitButton as Button

var _chapter_buttons: Dictionary = {}


func _ready() -> void:
	InputActions.ensure_registered()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if get_tree() != null:
		get_tree().paused = false

	_build_chapter_buttons()
	_debug_unlock_button.pressed.connect(_on_debug_unlock_pressed)
	_debug_unlock_button.visible = OS.is_debug_build()
	_equipment_button.pressed.connect(_equipment_panel.open)
	_equipment_panel.purchased.connect(func(_id: StringName) -> void: _refresh_campaign())
	_settings_button.pressed.connect(_settings_panel.open)
	# A developer tool, not a part of the released game.
	_test_arena_button.visible = OS.is_debug_build()
	_test_arena_button.pressed.connect(_on_test_arena_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_refresh_campaign()


## Open panels take Back for themselves; without one it leaves the game, as on every Android screen.
func _unhandled_input(event: InputEvent) -> void:
	if OS.has_feature("mobile") and event.is_action_pressed(InputActions.RELEASE_MOUSE):
		_on_quit_pressed()


func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""


## Null for a chapter that has no scene.
func get_chapter_button(chapter: int) -> Button:
	return _chapter_buttons.get(chapter) as Button


func get_chapter_1_button() -> Button:
	return get_chapter_button(1)


func get_chapter_2_button() -> Button:
	return get_chapter_button(2)


func get_debug_unlock_button() -> Button:
	return _debug_unlock_button


func get_cash_text() -> String:
	return _cash_label.text


func get_equipment_button() -> Button:
	return _equipment_button


func get_equipment_panel() -> EquipmentPanel:
	return _equipment_panel


func get_settings_button() -> Button:
	return _settings_button


func get_settings_panel() -> SettingsPanel:
	return _settings_panel


func get_test_arena_button() -> Button:
	return _test_arena_button


func get_quit_button() -> Button:
	return _quit_button


func _build_chapter_buttons() -> void:
	for chapter: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		if not ChapterCatalog.is_playable(chapter):
			continue
		var button: Button = Button.new()
		button.name = "Chapter%dButton" % chapter
		button.custom_minimum_size = Vector2(0.0, CHAPTER_BUTTON_HEIGHT)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", CHAPTER_FONT_SIZE)
		button.pressed.connect(_on_chapter_pressed.bind(chapter))
		_chapter_list.add_child(button)
		_chapter_buttons[chapter] = button


func _on_chapter_pressed(chapter: int) -> void:
	if not _is_chapter_available(chapter):
		return
	chapter_selected.emit(chapter)
	if chapter == 1:
		chapter_1_selected.emit()
	elif chapter == 2:
		chapter_2_selected.emit()
	_change_scene(ChapterCatalog.get_scene_path(chapter), ChapterCatalog.get_title(chapter))


func _on_debug_unlock_pressed() -> void:
	debug_unlock_chapters = true
	_refresh_campaign()


func _is_chapter_available(chapter: int) -> bool:
	var story: StoryState = StoryState.get_instance(get_tree())
	return debug_unlock_chapters or (story != null and story.is_chapter_unlocked(chapter))


func _refresh_campaign() -> void:
	var story: StoryState = StoryState.get_instance(get_tree())
	_cash_label.text = "Собрано: $%d   •   На руках: $%d" % ([story.get_earned_cash(), story.get_balance()] if story != null else [0, 0])
	for chapter: int in _chapter_buttons:
		var button: Button = _chapter_buttons[chapter] as Button
		var is_available: bool = _is_chapter_available(chapter)
		var title: String = "Глава %d: %s" % [chapter, ChapterCatalog.get_title(chapter)]
		button.disabled = not is_available
		button.text = title if is_available else "%s (пройдите Главу %d)" % [title, chapter - 1]


func _on_test_arena_pressed() -> void:
	test_arena_selected.emit()
	_change_scene(TEST_ARENA_SCENE_PATH, "Тестовая арена")


func _change_scene(scene_path: String, title: String) -> void:
	if auto_change_scene and get_tree() != null:
		LoadingScreen.change_scene(get_tree(), scene_path, title)


func _on_quit_pressed() -> void:
	quit_selected.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().quit()
