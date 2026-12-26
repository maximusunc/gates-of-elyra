class_name RodStyle
extends RefCounted
## WHICH ITEMS ARE RODS, and how each one looks in a hand (yours or a friend's, who only sends its key). What a rod
## DOES is in its item's `attrs`; this is only the picture. Pure.

const STARTER := "rod"
const LOOKS := {
	"rod": { "cane": Color(0.46, 0.32, 0.18), "grip": Color(0.30, 0.20, 0.12), "length": 1.0, "width": 1.4, "bend": 0.0, "float": Color(0.86, 0.26, 0.22) },
	"rod_willow": { "cane": Color(0.62, 0.72, 0.36), "grip": Color(0.42, 0.34, 0.18), "length": 0.95, "width": 1.4, "bend": 5.0, "float": Color(0.94, 0.76, 0.24) },
	"rod_long": { "cane": Color(0.66, 0.46, 0.24), "grip": Color(0.34, 0.14, 0.12), "length": 1.4, "width": 1.5, "bend": 1.5, "float": Color(0.24, 0.58, 0.72) },
	"rod_night": { "cane": Color(0.36, 0.38, 0.68), "grip": Color(0.18, 0.16, 0.32), "length": 1.05, "width": 1.5, "bend": 1.0, "float": Color(0.46, 0.42, 0.66), "firefly": true },
}


static func is_rod(key: String) -> bool:
	return LOOKS.has(key)


## An item (the bar's dictionary) that fishes.
static func is_rod_item(item: Dictionary) -> bool:
	return is_rod(String(item.get("key", ""))) or String(item.get("use", "")) == "fish"


static func look(key: String) -> Dictionary:
	return LOOKS.get(key, LOOKS[STARTER])
