class_name UpgradeCatalog
extends RefCounted
## Equipment sold between chapters for the money of the campaign. Effects live in LoadoutUpgrades.

const EXTENDED_MAGS: StringName = &"extended_mags"
const QUIET_SHOES: StringName = &"quiet_shoes"
const HEAVY_VEST: StringName = &"heavy_vest"
const FAST_HACK: StringName = &"fast_hack"
const ALL: Array[StringName] = [EXTENDED_MAGS, QUIET_SHOES, HEAVY_VEST, FAST_HACK]

const KEY_TITLE: String = "title"
const KEY_TEXT: String = "text"
const KEY_PRICE: String = "price"
const ITEMS: Dictionary = {
	EXTENDED_MAGS: {KEY_TITLE: "Расширенные магазины", KEY_TEXT: "+4 патрона в магазине у обоих", KEY_PRICE: 40000},
	QUIET_SHOES: {KEY_TITLE: "Тихая обувь", KEY_TEXT: "Радиус шума шагов меньше на 25%", KEY_PRICE: 35000},
	HEAVY_VEST: {KEY_TITLE: "Усиленный бронежилет", KEY_TEXT: "+25 HP Виктору и Дэну", KEY_PRICE: 60000},
	FAST_HACK: {KEY_TITLE: "Ускоренный взлом", KEY_TEXT: "Щитки, двери и сейфы на 35% быстрее", KEY_PRICE: 50000},
}


static func is_known(id: StringName) -> bool:
	return ITEMS.has(id)


static func get_title(id: StringName) -> String:
	return str(_get_item(id).get(KEY_TITLE, ""))


static func get_text(id: StringName) -> String:
	return str(_get_item(id).get(KEY_TEXT, ""))


static func get_price(id: StringName) -> int:
	return _get_item(id).get(KEY_PRICE, 0) as int


static func _get_item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {}) as Dictionary
