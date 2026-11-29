class_name NookPanel
extends CozySheet
## YOUR NOOK's sheet (Dozewood, issue #186), opened in your own nook (Use: "Arrange", or examine it). One row per fixed
## SLOT (a cushion, a lamp, somewhere to rest, a shelf, a pot), each a few authored choices as pills, the chosen one
## lit. Everything is free: a place to make yours, not a shop. A tap changes the nook at once on your screen's world
## behind the sheet once the server agrees (NookDirector sends it, a moment after your last tap, so a few quick taps
## go as one); everyone else sees it then too.

## The nook's rules (its slots), which nook, and how it's arranged now.
var rules: NookRules
var nook := -1
var arrangement: Dictionary = {}
## What stands on its shelf (the server's pick: { label, color }), or {}.
var shelf: Dictionary = {}
## Called with the whole arrangement when it changes (NookDirector.arrange).
var on_change: Callable

const SEND_AFTER := 0.35   # s after the last tap

var _list: VBoxContainer
var _pending := false
var _wait := 0.0


func _build() -> void:
	width = 320.0
	eyebrow("Your nook")
	heading("Make it yours")
	note("Choose what stands in it. Everything here is free, and anyone passing may sit a while.")
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	body.add_child(_list)
	var done := CozySheet.pill("Done", close, false, 10)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(done)
	closed.connect(_flush)
	_fill()


func _process(delta: float) -> void:
	if not _pending:
		return
	_wait -= delta
	if _wait <= 0.0:
		_flush()


## The server has a newer arrangement or shelf for this nook (an echo, or a change from another device).
func refresh(new_arrangement: Dictionary, new_shelf: Dictionary) -> void:
	if _pending:
		return
	arrangement = new_arrangement.duplicate()
	shelf = new_shelf
	_fill()


func _fill() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	for sl in rules.slots():
		var key := String(sl["key"])
		section(String(sl["name"]), _list)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		for ch in sl["choices"]:
			var choice := String(ch["key"])
			var on := String(arrangement.get(key, sl["default"])) == choice
			row.add_child(CozySheet.pill(String(ch["name"]), func() -> void: _choose(key, choice), on, 9))
		_list.add_child(row)
		if key == "shelf" and String(arrangement.get("shelf", "none")) != "none":
			var what := String(shelf.get("label", ""))
			note(("On it: %s." % what) if what != "" else "On it: your favourite keepsake, or the newest thing you've found. Nothing yet? A pale pebble, kept for later.", _list)


func _choose(slot: String, choice: String) -> void:
	if String(arrangement.get(slot, "")) == choice:
		return
	arrangement[slot] = choice
	_pending = true
	_wait = SEND_AFTER
	_fill()


func _flush() -> void:
	if not _pending:
		return
	_pending = false
	if on_change.is_valid():
		on_change.call(arrangement.duplicate())
