class_name TestLookEditor
extends RefCounted
## LookEditor and the creator screen's layout (data/rig/creator.json): every section edits a real field of the
## look, its words name real choices, its swatches are colours, and setting a field keeps the look clean.


static func run_all() -> int:
	var fails := 0
	fails += _test_layout_matches_the_rules()
	fails += _test_every_field_is_reachable()
	fails += _test_setting_fields()
	fails += _test_only_what_is_owned()
	print("TestLookEditor: %s" % ("ok" if fails == 0 else "%d failure(s)" % fails))
	return fails


static func _ok(cond: bool, what: String) -> int:
	if not cond:
		push_error("TestLookEditor: " + what)
		return 1
	return 0


static func _test_layout_matches_the_rules() -> int:
	var f := 0
	var rules := PlayerLook.rules()
	var colours: Array = rules.colours + rules.optional_colours
	f += _ok(LookEditor.tabs().size() >= 5, "the layout has its tabs")
	for tab in LookEditor.tabs():
		f += _ok(String(tab.get("label", "")) != "", "tab %s has a label" % tab.get("id"))
		for sec in tab.get("sections", []):
			match String(sec.get("type", "")):
				"tiles":
					var field := String(sec.field)
					f += _ok(rules.choices.has(field), "%s is a field with choices" % field)
					for v in (sec.get("names", {}) as Dictionary):
						f += _ok(String(v) in LookEditor.choices(field), "%s names a real choice (%s)" % [field, v])
					f += _ok(String(sec.get("crop", "full")) in ["full", "head", "lower"], "%s crops sensibly" % field)
				"colour":
					f += _ok(String(sec.field) in colours, "%s is a colour" % sec.field)
					for sw in sec.get("swatches", []):
						f += _ok(PlayerLook.is_colour(sw), "%s's swatch %s is a colour" % [sec.field, sw])
				"slider":
					f += _ok(rules.sliders.has(String(sec.field)), "%s is a slider" % sec.field)
					f += _ok((sec.get("ends", []) as Array).size() == 2, "%s names both ends" % sec.field)
				"toggles":
					for fl in sec.get("fields", []):
						f += _ok(String(fl) in rules.flags, "%s is a flag" % fl)
				_:
					f += _ok(false, "unknown section type %s" % sec.get("type"))
	return f


## Everything a look holds can be changed from somewhere on the screen.
static func _test_every_field_is_reachable() -> int:
	var f := 0
	var seen := {}
	for tab in LookEditor.tabs():
		for sec in tab.get("sections", []):
			if sec.has("field"):
				seen[String(sec.field)] = true
			for fl in sec.get("fields", []):
				seen[String(fl)] = true
	for field in PlayerLook.defaults():
		f += _ok(seen.has(field), "the screen offers %s" % field)
	return f


static func _test_setting_fields() -> int:
	var f := 0
	var ed := LookEditor.new()
	f += _ok(ed.look == PlayerLook.clean(PlayerLook.starter()), "a new editor starts from the starter look")
	f += _ok(not ed.changed(), "and nothing has changed")
	f += _ok(ed.set_value("hair", "curly") and ed.look.hair == "curly", "hair set")
	f += _ok(not ed.set_value("hair", "curly"), "setting it again changes nothing")
	f += _ok(ed.changed(), "the look has changed")
	ed.set_value("hair", "a hat")
	f += _ok(ed.look.hair == PlayerLook.defaults().hair, "an unknown choice falls back to the default, as the server's would")
	ed.set_value("height", 9.0)
	f += _ok(is_equal_approx(float(ed.look.height), float(LookEditor.slider_range("height")[1])), "a slider is clamped")
	f += _ok(ed.set_value("glasses", "#112233") and ed.look.glasses == "#112233", "glasses on")
	f += _ok(ed.set_value("glasses", "") and ed.look.glasses == "", "and off again")
	f += _ok(LookEditor.colour_optional("glasses") and not LookEditor.colour_optional("skin"), "which colours may be none")
	var tile := ed.with_value("kind", "robot")
	f += _ok(tile.kind == "robot" and ed.look.kind == "person", "a tile's look leaves the working look alone")
	f += _ok(LookEditor.hex(Color("#A1B2C3")) == "#a1b2c3", "colours are kept as #rrggbb")
	f += _ok(LookEditor.choice_name({ "names": {} }, "") == "None", "an unnamed empty choice reads None")
	var from := LookEditor.new({ "hair": "bun", "style": "pixel" })
	f += _ok(from.look.hair == "bun" and from.look.style == "pixel" and not from.changed(), "an editor starts from a given look")
	return f


## What the Bazaar sells is offered, and kept, only once it's owned.
static func _test_only_what_is_owned() -> int:
	var f := 0
	var none := LookEditor.new()
	f += _ok(none.offered("hat") == [""], "with nothing bought, no hat is offered")
	f += _ok(none.offered("top") == ["sweater", "tee", "coat", "dress", "overalls"], "every top there was stays free")
	f += _ok(none.offered("bottom") == ["trousers", "shorts", "none"], "and every bottom")
	f += _ok(none.has_locked("hat") and none.has_locked("top") and not none.has_locked("hair"), "which fields have more to be had")
	none.set_value("hat", "straw")
	f += _ok(none.look.hat == "", "a hat not owned isn't put on")
	var some := LookEditor.new({ "hat": "cap", "top": "robe" }, ["hat:cap", "top:robe"])
	f += _ok(some.look.hat == "cap" and some.look.top == "robe" and not some.changed(), "what's owned is kept")
	f += _ok(some.offered("hat") == ["", "cap"] and "robe" in some.offered("top") and not "cape" in some.offered("top"), "and offered beside the free ones")
	f += _ok(some.with_value("hat", "witch").hat == "", "a tile of something else falls back")
	var look := PlayerLook.drawable({ "hat": "witch", "top": "cape" })
	f += _ok(look.hat == "witch" and look.top == "cape", "a picture of anyone's look keeps what they wear (the server has judged it)")
	return f
