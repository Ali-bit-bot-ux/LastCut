class_name StoryState
extends Node
## Campaign progress and the choices that decide the finale (STORY.md, section 5).
## Autoloaded as "StoryStateService": an autoload may not share its name with a class_name.

const SERVICE_NAME: String = "StoryStateService"
const DEFAULT_SAVE_PATH: String = "user://savegame.json"
const SAVE_VERSION: int = 1
const KEY_SILENT: String = "silent"
const KEY_BONUS: String = "bonus"
const KEY_LETHAL: String = "lethal"
const KEY_CASH: String = "cash"
## Best haul of a chapter over all runs: a poorer replay must not take money back.
const KEY_BEST_CASH: String = "best_cash"

var unlocked_chapters: Array[int] = [1]
## Chapters finished without an alarm.
var stealth_rating: int = 0
## Greedy bonus loots taken.
var greed_score: int = 0
## Whether Victor forgave Dan; decided in chapter 4.
var trust_dan: bool = true
## Enemies killed, not knocked out.
var lethal_count: int = 0
var total_cash: int = 0
## Finales the player has reached, in the order of EndingCatalog.ALL.
var endings_seen: Array[StringName] = []
## Equipment bought between chapters, see UpgradeCatalog.
var owned_upgrades: Array[StringName] = []

var save_path: String = DEFAULT_SAVE_PATH
## Last result of every finished chapter, keyed by the chapter number as a string (JSON keys).
var _chapter_results: Dictionary = {}


static func get_instance(tree: SceneTree) -> StoryState:
	if tree == null or tree.root == null:
		return null
	var existing: StoryState = tree.root.get_node_or_null(SERVICE_NAME) as StoryState
	if existing != null:
		return existing
	var created: StoryState = StoryState.new()
	created.name = SERVICE_NAME
	tree.root.add_child(created)
	return created


func _ready() -> void:
	load_progress()


func use_save_path(path: String) -> void:
	save_path = path
	load_progress()


func is_chapter_unlocked(chapter: int) -> bool:
	return unlocked_chapters.has(chapter)


## Replaying a chapter replaces its previous contribution, so totals cannot be farmed.
func record_chapter_result(chapter: int, is_silent: bool, bonus_secured: bool, lethal: int, cash: int) -> void:
	if chapter < 1 or chapter > ChapterCatalog.CHAPTER_COUNT:
		push_warning("StoryState: unknown chapter %d." % chapter)
		return
	var previous: Dictionary = _chapter_results.get(str(chapter), {}) as Dictionary
	_chapter_results[str(chapter)] = {
		KEY_SILENT: int(is_silent),
		KEY_BONUS: int(bonus_secured),
		KEY_LETHAL: maxi(lethal, 0),
		KEY_CASH: maxi(cash, 0),
		KEY_BEST_CASH: maxi(cash, _to_count(previous.get(KEY_BEST_CASH))),
	}
	_recalculate_totals()
	_unlock_chapter(chapter + 1)
	save_progress()


## Chapter 4: whether Victor forgives Dan. The last answer counts.
func decide_trust(is_trusted: bool) -> void:
	trust_dan = is_trusted
	save_progress()


## Everything the campaign has ever paid: the best run of every chapter.
func get_earned_cash() -> int:
	return _sum_results(KEY_BEST_CASH)


## Money that is still there to spend. Replays can only add to it.
func get_balance() -> int:
	var spent: int = 0
	for id: StringName in owned_upgrades:
		spent += UpgradeCatalog.get_price(id)
	return maxi(get_earned_cash() - spent, 0)


func has_upgrade(id: StringName) -> bool:
	return owned_upgrades.has(id)


func can_buy_upgrade(id: StringName) -> bool:
	return UpgradeCatalog.is_known(id) and not has_upgrade(id) and get_balance() >= UpgradeCatalog.get_price(id)


func buy_upgrade(id: StringName) -> bool:
	if not can_buy_upgrade(id):
		return false
	owned_upgrades.append(id)
	save_progress()
	return true


func record_ending(ending: StringName) -> void:
	if not EndingCatalog.ALL.has(ending):
		push_warning("StoryState: unknown ending '%s'." % ending)
		return
	_add_ending(ending)
	save_progress()


func has_seen_ending(ending: StringName) -> bool:
	return endings_seen.has(ending)


func save_progress() -> bool:
	return SaveSystem.write(save_path, {
		"version": SAVE_VERSION,
		"unlocked_chapters": unlocked_chapters,
		"stealth_rating": stealth_rating,
		"greed_score": greed_score,
		"trust_dan": trust_dan,
		"lethal_count": lethal_count,
		"total_cash": total_cash,
		"endings_seen": endings_seen,
		"owned_upgrades": owned_upgrades,
		"chapter_results": _chapter_results,
	})


func load_progress() -> void:
	_set_defaults()
	var data: Dictionary = SaveSystem.read(save_path)
	var chapters: Variant = data.get("unlocked_chapters")
	if chapters is Array:
		for chapter: Variant in chapters as Array:
			_unlock_chapter(_to_count(chapter))
	var trust: Variant = data.get("trust_dan")
	trust_dan = trust as bool if trust is bool else true
	var endings: Variant = data.get("endings_seen")
	if endings is Array:
		for ending: Variant in endings as Array:
			_add_ending(StringName(str(ending)))
	var upgrades: Variant = data.get("owned_upgrades")
	if upgrades is Array:
		for upgrade: Variant in upgrades as Array:
			var id: StringName = StringName(str(upgrade))
			if UpgradeCatalog.is_known(id) and not has_upgrade(id):
				owned_upgrades.append(id)
	_load_results(data.get("chapter_results"))
	_recalculate_totals()


func reset_campaign() -> void:
	_set_defaults()
	SaveSystem.remove(save_path)


func _set_defaults() -> void:
	unlocked_chapters = [1]
	stealth_rating = 0
	greed_score = 0
	trust_dan = true
	lethal_count = 0
	total_cash = 0
	endings_seen = []
	owned_upgrades = []
	_chapter_results = {}


func _unlock_chapter(chapter: int) -> void:
	if chapter < 1 or chapter > ChapterCatalog.CHAPTER_COUNT or unlocked_chapters.has(chapter):
		return
	unlocked_chapters.append(chapter)
	unlocked_chapters.sort()


func _add_ending(ending: StringName) -> void:
	if not EndingCatalog.ALL.has(ending) or endings_seen.has(ending):
		return
	endings_seen.append(ending)
	endings_seen.sort_custom(func(a: StringName, b: StringName) -> bool: return EndingCatalog.ALL.find(a) < EndingCatalog.ALL.find(b))


func _load_results(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	for chapter: int in range(1, ChapterCatalog.CHAPTER_COUNT + 1):
		var entry: Variant = (raw as Dictionary).get(str(chapter))
		if entry is Dictionary:
			var result: Dictionary = entry as Dictionary
			_chapter_results[str(chapter)] = {
				KEY_SILENT: mini(_to_count(result.get(KEY_SILENT)), 1),
				KEY_BONUS: mini(_to_count(result.get(KEY_BONUS)), 1),
				KEY_LETHAL: _to_count(result.get(KEY_LETHAL)),
				KEY_CASH: _to_count(result.get(KEY_CASH)),
				# Saves made before the shop existed know only the last run.
				KEY_BEST_CASH: maxi(_to_count(result.get(KEY_BEST_CASH)), _to_count(result.get(KEY_CASH))),
			}


## The per-chapter results are the only source; the saved totals are there for people reading the file.
func _recalculate_totals() -> void:
	stealth_rating = _sum_results(KEY_SILENT)
	greed_score = _sum_results(KEY_BONUS)
	lethal_count = _sum_results(KEY_LETHAL)
	total_cash = _sum_results(KEY_CASH)


func _sum_results(key: String) -> int:
	var total: int = 0
	for result: Dictionary in _chapter_results.values():
		total += _to_count(result.get(key))
	return total


## JSON numbers are floats; anything that is not a non-negative number counts as zero.
static func _to_count(value: Variant) -> int:
	if value is float:
		return maxi(int(value as float), 0)
	if value is int:
		return maxi(value as int, 0)
	return 0
