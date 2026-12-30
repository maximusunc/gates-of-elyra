class_name NookPanel
extends CozySheet
## YOUR NOOK's sheet (Dozewood, issue #186), opened from the little plan on your own cottage's back wall (its bubble, or
## Use: "Arrange").
## One row per fixed SLOT (a seat, a light, a hammock outside, a shelf, a plant), each a few authored choices as pills, the chosen one
## lit. Everything is free: a place to make yours, not a shop. A tap changes the nook at once on your screen's world
## behind the sheet once the server agrees (NookDirector sends it, a moment after your last tap, so a few quick taps
## go as one); everyone else sees it then too.
##
## A nook is held lightly: it's yours while you're in the wood, plus a little while after you leave. "Let it go" frees it
## now, for someone else to curl up in (one tap, no question: how you arranged it is remembered for the next nook you
## make yours). Opened from the door (examining your cottage from outside), it offers only that.

## The nook's rules (its slots), which nook, and how it's arranged now.
var rules: NookRules
var nook := -1
var arrangement: Dictionary = {}
## What stands on its shelf (the server's pick: { label, color }), or {}.
var shelf: Dictionary = {}
## Called with the whole arrangement when it changes (NookDirector.arrange).
var on_change: Callable
## Called when "Let it go" is tapped (NookDirector.release).
var on_release: Callable
## What the sheet says when it can't arrange (the spec's `lines.far`).
var far_note := ""
## Whether the slots can be changed here (from the plan, inside); from the door only "Let it go" is offered.
var can_arrange := true
## ON SHOW (Nook activities): what can be made (labels; null: nothing to show), what we've made (key -> how many),
## what's on show now, and who to tell when it changes (NookDirector: `nook_show`).
var acts: NookActivities = null
var made: Dictionary = {}
var show: Array = []
var on_show: Callable

const SEND_AFTER := 0.35   # s after the last tap

var _list: VBoxContainer
var _pending := false
var _scroll: ScrollContainer
var _show_pending := false
var _wait := 0.0


func _build() -> void:
	width = 320.0
	eyebrow("Your nook")
	heading("Make it home" if can_arrange else "Your nook, for now")
	# (one short note: the sheet is tall on a phone already)
	if can_arrange:
		note("Everything here is free. It's yours while you're in the wood, and a little after; let it go when you're done.")
	else:
		note(far_note if far_note != "" else "It's yours while you're in the wood, and a little after. The plan pinned up inside changes what's in it; or let it go, so someone else can make it home.")
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	# (the slots and what's on show can run taller than a phone's screen: the list scrolls, the footer stays put)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	body.add_child(_scroll)
	_list.minimum_size_changed.connect(_fit)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(CozySheet.pill("Let it go", _release, false, 9))
	foot.add_child(CozySheet.pill("Done", close, false, 10))
	body.add_child(foot)
	closed.connect(_flush)
	_fill()


func _process(delta: float) -> void:
	if not _pending and not _show_pending:
		return
	_wait -= delta
	if _wait <= 0.0:
		_flush()


## The server has a newer arrangement or shelf for this nook (an echo, or a change from another device).
func refresh(new_arrangement: Dictionary, new_shelf: Dictionary, new_show: Variant = null) -> void:
	if _pending or _show_pending:
		return
	arrangement = new_arrangement.duplicate()
	shelf = new_shelf
	if new_show is Array:
		show = (new_show as Array).duplicate()
	_fill()


func _fill() -> void:
	if _list == null or not can_arrange:
		return
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_fit.call_deferred()
	# (what you've made comes first once there is any: the sheet scrolls, and nobody should have to look for it)
	var any := made.values().any(func(n: Variant) -> bool: return int(n) > 0)
	if any:
		_fill_show()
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
	if not any:
		_fill_show()


## The list as tall as it wants to be, up to what the screen has room for (then it scrolls).
func _fit() -> void:
	if _scroll == null or not is_instance_valid(_list):
		return
	var room := get_viewport_rect().size.y - 150.0
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, maxf(120.0, room))


## ON SHOW: a pill for each thing we've made here, lit when it's out (as many as the nook has spots for).
func _fill_show() -> void:
	if acts == null or acts.spots() == 0:
		return
	section("%s (up to %d)" % [acts.line("on_show") if acts.line("on_show") != "" else "On show", acts.spots()], _list)
	var keys: Array = made.keys().filter(func(k: Variant) -> bool: return int(made[k]) > 0 and acts.short_label(String(k)) != "")
	keys.sort()
	if keys.is_empty():
		note(acts.line("on_show_none"), _list)
		return
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	for k in keys:
		var key := String(k)
		var n := int(made[key])
		var text := acts.short_label(key) + ((" ×%d" % n) if n > 1 else "")
		row.add_child(CozySheet.pill(text, func() -> void: _toggle_show(key), key in show, 9))
	_list.add_child(row)


func _toggle_show(key: String) -> void:
	var next := acts.toggle_show(show, key)
	if next == show:
		return
	show = next
	_show_pending = true
	_wait = SEND_AFTER
	_fill()


func _choose(slot: String, choice: String) -> void:
	if String(arrangement.get(slot, "")) == choice:
		return
	arrangement[slot] = choice
	_pending = true
	_wait = SEND_AFTER
	_fill()


## Closing sends whatever is still waiting at once (not when the sheet has faded).
func close() -> void:
	_flush()
	super()


func _release() -> void:
	_flush()   # (a last change still waiting goes first, so it's remembered for next time)
	if on_release.is_valid():
		on_release.call()
	close()


func _flush() -> void:
	if _show_pending:
		_show_pending = false
		if on_show.is_valid():
			on_show.call(show.duplicate())
	if not _pending:
		return
	_pending = false
	if on_change.is_valid():
		on_change.call(arrangement.duplicate())
