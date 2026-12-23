class_name LoadingScreen
extends CanvasLayer
## Loads a chapter in the background and shows progress, so a phone never looks frozen (and Android never
## offers to close the game). Characters and animations are loaded here too: otherwise the first frame
## of the chapter would read them from the disk.

signal finished()

const SCREEN_NAME: String = "LoadingScreen"
const SCREEN_LAYER: int = 60
const FADE_SEC: float = 0.35
## Frames shown behind the screen while the renderer prepares its shaders.
const WARMUP_FRAMES: int = 6
const CHARACTERS: Array[String] = [
	CharacterModelSetup.VICTOR_MODEL_PATH,
	CharacterModelSetup.DAN_MODEL_PATH,
	CharacterModelSetup.GUARD_MODEL_PATH,
]
const PRELOADED: Array[String] = CHARACTERS + ["res://scenes/heist_planning_overlay.tscn"]
const TIPS: Array[String] = [
	"Присевшего Дэна охрана слышит втрое хуже.",
	"«Холодный расчёт» показывает кабели от камер к щиткам.",
	"Охранник, занятый Блефом, не видит того, кто заходит со спины.",
	"Напарник за спиной не выдаёт вас, пока идёт следом.",
	"Удар со спины по спокойному охраннику бесшумен.",
	"Жадный куш всегда можно оставить. Почти всегда.",
]

var _paths: Array[String] = []
## Keeps everything in memory until the chapter has taken it over.
var _loaded: Array[Resource] = []
var _bar: ProgressBar = null
var _root: Control = null


## Replaces the current scene. Without a screen (tests, servers) it is the plain switch.
static func change_scene(tree: SceneTree, scene_path: String, title: String) -> void:
	if tree == null or tree.root.has_node(SCREEN_NAME):
		return
	if DisplayServer.get_name() == "headless":
		tree.paused = false
		tree.change_scene_to_file(scene_path)
		return
	var screen: LoadingScreen = LoadingScreen.new()
	screen.name = SCREEN_NAME
	tree.root.add_child(screen)
	screen.run(scene_path, title)


func _ready() -> void:
	layer = SCREEN_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


## Nothing behind the screen may react: a touch could resume the location that is being left.
func _input(_event: InputEvent) -> void:
	if _root != null:
		get_viewport().set_input_as_handled()


func get_progress() -> float:
	return _bar.value if _bar != null else 0.0


func get_scene() -> PackedScene:
	return _loaded[0] as PackedScene if not _loaded.is_empty() else null


func run(scene_path: String, title: String) -> void:
	var tree: SceneTree = get_tree()
	# The location that is being left stands still, so nobody gets shot behind the loading screen.
	tree.paused = true
	build(title)
	# The screen has to be drawn before the disk gets busy.
	await tree.process_frame
	await tree.process_frame
	var is_loaded: bool = await load_all(scene_path)
	if is_loaded:
		await warm_up_characters()
	tree.paused = false
	if not is_loaded:
		push_error("LoadingScreen: cannot load '%s' in the background." % scene_path)
		tree.change_scene_to_file(scene_path)
		queue_free()
		return
	tree.change_scene_to_packed(get_scene())
	for _i: int in range(WARMUP_FRAMES):
		await tree.process_frame
	var tween: Tween = create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, FADE_SEC)
	await tween.finished
	finished.emit()
	queue_free()


## The scene comes first in `_loaded`. Returns false when it cannot be loaded.
func load_all(scene_path: String) -> bool:
	_paths = [scene_path]
	_paths.append_array(PRELOADED)
	for animation_path: Variant in CharacterAnimator.ANIMATION_PATHS.values():
		_paths.append(str(animation_path))
	if not ResourceLoader.exists(scene_path):
		return false
	for path: String in _paths:
		if ResourceLoader.load_threaded_request(path) != OK:
			return false
	while true:
		var total: float = 0.0
		var is_busy: bool = false
		for path: String in _paths:
			var progress: Array = []
			match ResourceLoader.load_threaded_get_status(path, progress):
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					is_busy = true
					total += progress[0] as float
				ResourceLoader.THREAD_LOAD_LOADED:
					total += 1.0
				_:
					return false
		if _bar != null:
			_bar.value = maxf(_bar.value, total / float(_paths.size()))
		if not is_busy:
			break
		await get_tree().process_frame
	_loaded.clear()
	for path: String in _paths:
		_loaded.append(ResourceLoader.load_threaded_get(path))
	return _loaded[0] is PackedScene


## One character per frame: the bar keeps moving and the chapter opens sooner.
func warm_up_characters() -> void:
	for path: String in CHARACTERS:
		CharacterAnimator.warm_up(load(path) as PackedScene)
		await get_tree().process_frame


func build(title: String) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.012, 0.015, 0.024)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_add_label(title.to_upper(), 0.4, 34, Color(0.96, 0.78, 0.46))
	_add_label(TIPS[randi() % TIPS.size()], 0.62, 18, Color(0.7, 0.73, 0.8))
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.anchor_left = 0.32
	_bar.anchor_right = 0.68
	_bar.anchor_top = 0.54
	_bar.anchor_bottom = 0.54
	_bar.offset_bottom = 6.0
	for part: String in ["background", "fill"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.11, 0.14) if part == "background" else Color(0.88, 0.62, 0.22)
		_bar.add_theme_stylebox_override(part, style)
	_root.add_child(_bar)


func _add_label(text: String, anchor: float, font_size: int, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.anchor_left = 0.1
	label.anchor_right = 0.9
	label.anchor_top = anchor
	label.anchor_bottom = anchor
	label.offset_bottom = 60.0
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_root.add_child(label)
