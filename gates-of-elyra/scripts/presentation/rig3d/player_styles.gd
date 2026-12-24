class_name PlayerStyles
extends RefCounted
## The styles a player can be drawn in (data/rig/styles.json, read once): their colours' treatment, their lines, and the
## proportions each gives everyone (headk, hk). And how wide each shape of head is for its height.

const PATH := "res://data/rig/styles.json"

static var _all: Dictionary = {}


static func _data() -> Dictionary:
	if _all.is_empty():
		_all = WorldData.load_json(PATH)
	return _all


static func style(name: String) -> Dictionary:
	var s := _data()
	return s[name] if s.has(name) else s["soft"]


static func head_width(shape: String) -> float:
	return (_data()["head_widths"] as Dictionary).get(shape, 1.0)
