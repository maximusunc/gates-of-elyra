class_name LookEditor
extends RefCounted
## The creator screen's WORKING LOOK and what may be done to it (docs/player-appearance-design.md, "Player revamp",
## step 5). Pure logic: the screen (CreatorScreen) asks it what each tab holds (data/rig/creator.json), what a
## field may be (data/rig/options.json, through PlayerLook), and sets fields; every look it hands out is clean, so
## what you see while choosing is exactly what the server will keep.

const LAYOUT_PATH := "res://data/rig/creator.json"

static var _layout: Dictionary = {}

## The look being made, always clean (PlayerLook.clean).
var look: Dictionary = {}
## The look it started from (so the screen can tell whether anything changed).
var start: Dictionary = {}


func _init(from: Dictionary = {}) -> void:
	look = PlayerLook.clean(from if not from.is_empty() else PlayerLook.starter())
	start = look.duplicate()


## The screen's tabs and their sections (creator.json), read once.
static func layout() -> Dictionary:
	if _layout.is_empty():
		var d: Variant = WorldData.load_json(LAYOUT_PATH)
		_layout = d if d is Dictionary else {}
	return _layout


static func tabs() -> Array:
	return layout().get("tabs", [])


## The words for a choice: the section's own name for it, or the id capitalised ("" is "None").
static func choice_name(section: Dictionary, value: String) -> String:
	var names: Dictionary = section.get("names", {})
	if names.has(value):
		return String(names[value])
	return "None" if value == "" else value.capitalize()


## What a field may be, in order (options.json "choices").
static func choices(field: String) -> Array:
	return (PlayerLook.rules().get("choices", {}) as Dictionary).get(field, [])


## A slider's [low, high] (options.json "sliders").
static func slider_range(field: String) -> Array:
	return (PlayerLook.rules().get("sliders", {}) as Dictionary).get(field, [0.0, 1.0])


## Whether a colour field may be "" (none): beard, glasses, horns and the like.
static func colour_optional(field: String) -> bool:
	return field in (PlayerLook.rules().get("optional_colours", []) as Array)


## A colour as the look keeps it: "#rrggbb", lower case.
static func hex(c: Color) -> String:
	return "#" + c.to_html(false).to_lower()


## Set one field. The look is cleaned after, so a value it may not hold falls back as the server would.
## Returns whether the look changed.
func set_value(field: String, value: Variant) -> bool:
	var before := look
	var next := look.duplicate()
	next[field] = value
	look = PlayerLook.clean(next)
	return look != before


## The look with one field set otherwise (each tile's picture), cleaned.
func with_value(field: String, value: Variant) -> Dictionary:
	var next := look.duplicate()
	next[field] = value
	return PlayerLook.clean(next)


## Whether the look differs from where it started.
func changed() -> bool:
	return look != start
