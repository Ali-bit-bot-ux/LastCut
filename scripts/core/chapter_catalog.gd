class_name ChapterCatalog
extends RefCounted
## The only list of campaign chapters. A chapter without a scene is not shown in the menu.

const CHAPTER_COUNT: int = 5
const TITLES: Dictionary = {
	1: "Причал №4",
	2: "Мотель \"Север\"",
	3: "Закрытый лот",
	4: "Черная смена",
	5: "Последняя доля",
}
const SCENES: Dictionary = {
	1: "res://scenes/chapter_1_pier4.tscn",
	2: "res://scenes/chapter_2_motel_north.tscn",
	3: "res://scenes/chapter_3_auction.tscn",
	4: "res://scenes/chapter_4_bank_archive.tscn",
	5: "res://scenes/chapter_5_penthouse.tscn",
}


static func get_title(chapter: int) -> String:
	return str(TITLES.get(chapter, ""))


static func get_scene_path(chapter: int) -> String:
	return str(SCENES.get(chapter, ""))


static func is_playable(chapter: int) -> bool:
	return SCENES.has(chapter)
