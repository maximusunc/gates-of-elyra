class_name PlayerLook
extends RefCounted
## A player's look for the rig (docs/player-appearance-design.md, "Player revamp", step 3): kind, style, the
## five sliders, features, clothes and colours, as one flat Dictionary that PlayerStudio draws.
##
## Pure logic, no nodes. The rules are data (`data/rig/options.json`); the server cleans every look by the
## same rules (`Server.Look`, an identical copy of the file) and is the one that decides. This side cleans a
## look before it is sent or drawn, so a look the creator makes is already what the server will keep.
##
## clean(): every field ends up valid. A field that's missing, of the wrong type or not one of its choices
## takes its default; sliders are clamped; a colour must be "#rrggbb" (any colour), an optional colour may
## also be "" (none); a locked choice the player hasn't unlocked takes the default. Unknown fields are
## dropped, so a look never grows past what the rules describe.

const PATH := "res://data/rig/options.json"

static var _rules: Dictionary = {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_rules = parsed
	return _rules


static func defaults() -> Dictionary:
	return (rules().get("defaults", {}) as Dictionary).duplicate()


## True for "#rrggbb" (case-insensitive hex).
static func is_colour(v: Variant) -> bool:
	if not (v is String):
		return false
	var s: String = v
	if s.length() != 7 or s[0] != "#":
		return false
	return s.substr(1).is_valid_hex_number(false)


## Is this choice locked, needing an unlock (a hat, say)?
## `locked` stands in for the rules' own lock list when given (tests).
static func is_locked(field: String, value: String, locked: Variant = null) -> bool:
	var l: Dictionary = locked if locked is Dictionary else rules().get("locked", {})
	return value in (l.get(field, []) as Array)


## `unlocks` holds "kind:dino" / "hat:straw" strings the player owns.
static func clean(look: Variant, unlocks: Array = [], locked: Variant = null) -> Dictionary:
	var r := rules()
	var d := defaults()
	var src: Dictionary = look if look is Dictionary else {}
	var out := {}
	var choices: Dictionary = r.get("choices", {})
	for field in choices:
		var v: Variant = src.get(field)
		var ok: bool = v is String and v in (choices[field] as Array)
		if ok and is_locked(field, v, locked) and not ("%s:%s" % [field, v]) in unlocks:
			ok = false
		out[field] = v if ok else d[field]
	var sliders: Dictionary = r.get("sliders", {})
	for field in sliders:
		var v: Variant = src.get(field)
		var range_: Array = sliders[field]
		if (v is float or v is int) and is_finite(float(v)):
			out[field] = clampf(float(v), float(range_[0]), float(range_[1]))
		else:
			out[field] = float(d[field])
	for field in r.get("colours", []):
		var v: Variant = src.get(field)
		out[field] = (v as String).to_lower() if is_colour(v) else d[field]
	for field in r.get("optional_colours", []):
		var v: Variant = src.get(field)
		out[field] = (v as String).to_lower() if is_colour(v) else ("" if v is String and v == "" else d[field])
	for field in r.get("flags", []):
		var v: Variant = src.get(field)
		out[field] = v if v is bool else d[field]
	return out


## A look made valid for DRAWING, whoever's it is: everything but the locks. Who may wear what is the server's to say (it
## cleans every look with its owner's unlocks before anybody sees it), and this screen doesn't know what a friend has bought.
static func drawable(look: Variant) -> Dictionary:
	return clean(look, [], {})


## The default look, cleaned (what a brand-new player starts as).
static func starter() -> Dictionary:
	return clean({})
