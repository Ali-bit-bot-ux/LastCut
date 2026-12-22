class_name EndingScreen
extends CanvasLayer
## Epilogue, campaign results and rolling credits after the last cutscene.

signal main_menu_requested()

const SCREEN_LAYER: int = 45
const FADE_SEC: float = 1.6
const CREDITS_SPEED: float = 26.0
## Share of the column height where the first line appears.
const CREDITS_START: float = 0.55
const CREDITS: String = "LASTCUT\n\nИстория, код и сборка уровней\nкоманда LastCut\n\nДвижок\nGodot Engine\n© Juan Linietsky, Ariel Manzur и участники проекта\n\nПерсонажи и анимации\nAdobe Mixamo\n\nТекстуры\nambientCG (CC0)\n\nВ ролях\nВиктор «Холодный»\nДэн «Шумный»\nМарк «Брокер»\nи люди Карпова\n\n\nСпасибо, что дошли до конца."

@onready var _root: Control = $Root as Control
@onready var _title_label: Label = $Root/Columns/Story/TitleLabel as Label
@onready var _epilogue_label: Label = $Root/Columns/Story/EpilogueLabel as Label
@onready var _stats_label: Label = $Root/Columns/Story/StatsLabel as Label
@onready var _menu_button: Button = $Root/Columns/Story/MenuButton as Button
@onready var _credits_clip: Control = $Root/Columns/CreditsClip as Control
@onready var _credits_label: Label = $Root/Columns/CreditsClip/CreditsLabel as Label

var _elapsed: float = 0.0


func _ready() -> void:
	layer = SCREEN_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_credits_label.text = CREDITS
	_menu_button.pressed.connect(func() -> void: main_menu_requested.emit())


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	_root.modulate.a = clampf(_elapsed / FADE_SEC, 0.0, 1.0)
	# Derived from the current sizes every frame: containers settle only after the screen is shown.
	var start: float = _credits_clip.size.y * CREDITS_START
	var scrolled: float = _elapsed * CREDITS_SPEED
	if scrolled > start + _credits_label.size.y:
		var loop_length: float = _credits_clip.size.y + _credits_label.size.y
		_credits_label.position.y = _credits_clip.size.y - fmod(scrolled - start - _credits_label.size.y, loop_length)
	else:
		_credits_label.position.y = start - scrolled


func open(ending: StringName, story: StoryState) -> void:
	_title_label.text = EndingCatalog.get_title(ending)
	_epilogue_label.text = EndingCatalog.get_epilogue(ending)
	if story != null:
		_stats_label.text = "Глав без тревоги: %d из %d   •   Жадных кушей: %d   •   Убито: %d\nЗаработано: $%d   •   Открыто финалов: %d из %d" % [
			story.stealth_rating, ChapterCatalog.CHAPTER_COUNT, story.greed_score, story.lethal_count,
			story.total_cash, story.endings_seen.size(), EndingCatalog.ALL.size(),
		]
	_elapsed = 0.0
	_root.modulate.a = 0.0
	visible = true


func get_title_text() -> String:
	return _title_label.text


func get_epilogue_text() -> String:
	return _epilogue_label.text


func get_stats_text() -> String:
	return _stats_label.text


func get_menu_button() -> Button:
	return _menu_button


func is_credits_visible() -> bool:
	return visible and _credits_clip.get_global_rect().intersects(_credits_label.get_global_rect())
