class_name RigParts
extends RefCounted
## The character rig's data, loaded once: head-space shapes (data/rig/parts.json, parsed
## into RigPaths on first use) and the drawing styles (data/rig/styles.json).

const PARTS_PATH := "res://data/rig/parts.json"
const STYLES_PATH := "res://data/rig/styles.json"

static var _parts: Dictionary = {}
static var _styles: Dictionary = {}


static func parts() -> Dictionary:
	if _parts.is_empty():
		_parts = JSON.parse_string(FileAccess.get_file_as_string(PARTS_PATH))
	return _parts


static func styles() -> Dictionary:
	if _styles.is_empty():
		_styles = JSON.parse_string(FileAccess.get_file_as_string(STYLES_PATH))
	return _styles


static func style(name: String) -> Dictionary:
	var s := styles()
	return s[name] if s.has(name) else s["soft"]


## A shape from parts.json by view and key path, e.g. path("front", "hair_front", "bob").
## Null when there is no such shape.
static func path(view: String, group: String, key: String = "") -> RigPath:
	var v: Dictionary = parts()[view]
	if not v.has(group):
		return null
	var g = v[group]
	if key != "":
		if not (g is Dictionary) or not g.has(key):
			return null
		g = g[key]
	return RigPath.parse(g)


static func has(view: String, group: String, key: String) -> bool:
	var v: Dictionary = parts()[view]
	return v.has(group) and v[group] is Dictionary and v[group].has(key)


static func head_width(shape: String) -> float:
	var hw: Dictionary = parts()["head_widths"]
	return hw.get(shape, 1.0)


## Sitting lowers everything but the legs by this much of the leg's length.
static func sit_drop() -> float:
	return float(parts().get("sit_drop", 0.4))
