extends SceneTree
## Headless smoke test for the newcomer's one-time words:
##   * the companion column names the portrait ("Tap its picture to ask for a shape.") and each icon, once,
##     only while tips are allowed, and never again (kept in user://settings.json);
##   * a Howl that turns up later is named the first time;
##   * the welcome card says a private window will forget you, only for a newcomer in a browser that won't keep
##     storage.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_hud_tips.gd

const SETTINGS := "user://settings.json"
const TIPS_KEY := "hud_tips_seen"
const PORTRAIT_TIP := "Tap its picture to ask for a shape."

var _fails := 0
var _frames := 0
var _radial: Node
var _saved: Variant = null


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		var s: Dictionary = _store().load_json(SETTINGS)
		_saved = s.get(TIPS_KEY)
		s.erase(TIPS_KEY)
		_store().save_json(SETTINGS, s)
		_radial = _new_radial()
		return false
	if _frames == 3:
		_check_column()
		_check_welcome()
		var s: Dictionary = _store().load_json(SETTINGS)
		if _saved == null:
			s.erase(TIPS_KEY)
		else:
			s[TIPS_KEY] = _saved
		_store().save_json(SETTINGS, s)
		print("ALL HUD TIPS CHECKS PASSED" if _fails == 0 else "HUD TIPS FAILED: %d" % _fails)
		quit(_fails)
		return true
	return false


func _check(cond: bool, label: String) -> void:
	print(("  PASS  " if cond else "  FAIL  ") + label)
	if not cond:
		_fails += 1


func _actions(howl := false) -> Array:
	return [
		{ "id": "pet", "label": "Pet", "enabled": true },
		{ "id": "call", "label": "Call", "enabled": true },
		{ "id": "seek", "label": "Go look", "enabled": false },
		{ "id": "howl", "label": "Howl", "enabled": howl },
		{ "id": "form:fox", "label": "Fox", "enabled": true },
	]


func _new_radial() -> Node:
	var r: Control = load("res://scripts/presentation/companion_radial.gd").new()
	r.size = Vector2(640, 360)
	root.add_child(r)
	r._layout()
	r.set_actions(_actions())
	return r


func _check_column() -> void:
	if _radial == null:
		_check(false, "the column could be made")
		return
	_check(_radial.tips_showing().is_empty(), "nothing is named while tips aren't allowed (a card is up)")
	_radial.tips_allowed = true
	var shown: Array = _radial.tips_showing()
	_check(shown.has(PORTRAIT_TIP), "the portrait gets its line: %s" % [shown])
	_check(shown.has("Call") and shown.has("Pet") and not shown.has("Go look"), "…and each icon on screen its name")
	for c in _radial.get_children():
		if c is Label:
			_check(c.position.x + c.size.x <= _radial.chip_rect().position.x, "'%s' sits left of the column" % c.text)
	_radial._toggle()
	_check(not _radial.tips_showing().has(PORTRAIT_TIP), "tapping the portrait puts its line away")
	_radial._close()

	var again: Node = _new_radial()
	again.tips_allowed = true
	_check(again.tips_showing().is_empty(), "never again, even on another visit")
	again.set_actions(_actions(true))
	_check(again.tips_showing() == ["Howl"], "a Howl that turns up later is named the first time")


func _check_welcome() -> void:
	for case in [[true, true, true], [true, false, false], [false, true, false]]:
		var p: Node = load("res://scripts/presentation/welcome_panel.gd").new()
		p.card_ids = ["welcome"]
		p.modal = case[0]
		p.storage_forgets = case[1]
		root.add_child(p)
		var found := false
		for l in p.find_children("*", "Label", true, false):
			if String((l as Label).text).begins_with("You're in a private window"):
				found = true
		_check(found == case[2], "private-window note %s (newcomer %s, browser forgets %s)" % ["shown" if case[2] else "not shown", case[0], case[1]])
		p.queue_free()


func _store() -> Node:
	return root.get_node("/root/SaveStore")
