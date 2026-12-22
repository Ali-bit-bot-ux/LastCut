class_name EndingCatalog
extends RefCounted
## The three finales of STORY.md, section 5: which one the player gets and what it says.

const CLEAN_EXIT: StringName = &"clean_exit"
const LAST_SHARE: StringName = &"last_share"
const PRICE_OF_GREED: StringName = &"price_of_greed"
const ALL: Array[StringName] = [CLEAN_EXIT, LAST_SHARE, PRICE_OF_GREED]

const TITLES: Dictionary = {
	CLEAN_EXIT: "ЧИСТЫЙ УХОД",
	LAST_SHARE: "ПОСЛЕДНЯЯ ДОЛЯ",
	PRICE_OF_GREED: "ЦЕНА ЖАДНОСТИ",
}
const STAGES: Dictionary = {
	CLEAN_EXIT: "res://scenes/endings/ending_clean_exit.tscn",
	LAST_SHARE: "res://scenes/endings/ending_last_share.tscn",
	PRICE_OF_GREED: "res://scenes/endings/ending_price_of_greed.tscn",
}
const EPILOGUES: Dictionary = {
	CLEAN_EXIT: "Папка ушла в три редакции за одну ночь. К полудню Марка вывели из пентхауса в наручниках, к вечеру о нём забыли даже те, кто ему звонил.\n\nВиктор и Дэн не взяли ни доллара. Долг списан, договор сожжён. Они уехали к морю — без миллионов, зато вдвоём и без тени за спиной.",
	LAST_SHARE: "Сейф опустел, а город проснулся. Их лица показали раньше прогноза погоды, и каждый, кто умел стрелять, захотел свою долю.\n\nВиктор и Дэн богаты. Они спят по очереди, платят наличными и никогда не садятся спиной к двери. Последнее дело закончилось. Побег — нет.",
	PRICE_OF_GREED: "Из пентхауса ушёл один. Второй остался на площадке, чтобы у первого было двадцать секунд.\n\nДоля поделена без спора: одному — ночь и дорога, другому — дождь и чужие фонари. Имя на договоре так никто и не вычеркнул.",
}


static func resolve(trust_dan: bool, vault_taken: bool, critical_risk: bool) -> StringName:
	if not trust_dan or critical_risk:
		return PRICE_OF_GREED
	return LAST_SHARE if vault_taken else CLEAN_EXIT


static func get_title(ending: StringName) -> String:
	return str(TITLES.get(ending, ""))


static func get_epilogue(ending: StringName) -> String:
	return str(EPILOGUES.get(ending, ""))


static func get_stage_path(ending: StringName) -> String:
	return str(STAGES.get(ending, ""))
