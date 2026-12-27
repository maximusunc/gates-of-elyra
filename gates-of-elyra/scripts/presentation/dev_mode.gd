extends Node
## Developer mode: one switch, kept on this device in user://settings.json (beside the volume), so it
## survives world changes and restarts. Registered as the "DevMode" autoload (an autoload is a node
## Godot creates once at startup and keeps alive across scene changes, which is why its state outlives
## the world scene being rebuilt on every portal). Deliberately no class_name, so it can't clash with
## the singleton's own name.
##
## What it changes (every effect is read by whoever owns that thing, through `on` or `changed`):
## - The bond grows at companion.json's bond.dev_time_scale instead of bond.time_scale (CompanionView).
## - The debug readout (F3) and the inside view (P) are remembered across worlds while it's on
##   (world_controller), instead of resetting every time the world scene is rebuilt.
## - Your companion can be put back on its sprite sheet, or drawn live again (CompanionView.set_live_body), remembered
##   the same way.
##
## WHO MAY USE IT is the server's to say (issue 205): `allowed` comes from its "account" word (granted per player from
## the console, Server.Admin.developer) and is never saved here, so the switch in settings.json does nothing by itself, and
## the menu shows nobody else the Developer row. Taken away mid-session, everything it had on is put away at once.
##
## Otherwise client-only on purpose: server-enforced timings (chopping, regrowth, the house build) are left alone.

signal changed(on: bool)

const SETTINGS_PATH := "user://settings.json"

## Whether the server lets this player use developer mode at all.
var allowed := false
## Developer mode is on: allowed, and switched on.
var on: bool:
	get:
		return allowed and _wanted
	set(value):
		_wanted = value
var _wanted := false
## Remembered only while dev mode is on: whether the debug readout and the inside view were left up, and how you chose to
## have your companion drawn ("live" from its 3D model, or from its "sheet"; "" is however the game does it).
var debug_readout := false
var inside_view := false
var companion_drawn := ""
## The Ruin in its older pixel art instead of painted by light (LitHalls): remembered only while dev mode is on.
var pixel_ruin := false


func _ready() -> void:
	var s := SaveStore.load_json(SETTINGS_PATH)
	_wanted = bool(s.get("dev_mode", false))
	debug_readout = bool(s.get("dev_debug_readout", false))
	inside_view = bool(s.get("dev_inside_view", false))
	companion_drawn = str(s.get("dev_companion_drawn", ""))
	pixel_ruin = bool(s.get("dev_pixel_ruin", false))
	Net.account_received.connect(func(developer: bool, _words_made_ms: int) -> void: allow(developer))
	Net.identity_changed.connect(func() -> void: allow(false))   # somebody else now: the server will say


## The server's word on whether this player may use it.
func allow(value: bool) -> void:
	var was := on
	allowed = value
	if on != was:
		changed.emit(on)


func set_on(value: bool) -> void:
	if value == on or not allowed:
		return
	_wanted = value
	_save()
	changed.emit(on)


func toggle() -> void:
	set_on(not on)


## The debug readout was shown or hidden; remember it for the next world (only while dev mode is on).
func remember_debug_readout(visible: bool) -> void:
	if not on or visible == debug_readout:
		return
	debug_readout = visible
	_save()


## The inside view was turned on or off by hand; remember it for the next world (only while dev mode is on).
func remember_inside_view(value: bool) -> void:
	if not on or value == inside_view:
		return
	inside_view = value
	_save()


## Your companion was switched to its sheet ("sheet") or to being drawn live ("live") by hand; remember it for the next
## world (only while dev mode is on).
func remember_companion_drawn(how: String) -> void:
	if not on or how == companion_drawn:
		return
	companion_drawn = how
	_save()


## The Ruin was put back in pixel art, or in its new light, by hand; remember it (only while dev mode is on).
func remember_pixel_ruin(value: bool) -> void:
	if not on or value == pixel_ruin:
		return
	pixel_ruin = value
	_save()


## Load-modify-save, so the other keys kept in settings.json (volume, Ohmstead bests) are untouched.
func _save() -> void:
	var s := SaveStore.load_json(SETTINGS_PATH)
	s["dev_mode"] = _wanted
	s["dev_debug_readout"] = debug_readout
	s["dev_inside_view"] = inside_view
	s["dev_companion_drawn"] = companion_drawn
	s["dev_pixel_ruin"] = pixel_ruin
	SaveStore.save_json(SETTINGS_PATH, s)
