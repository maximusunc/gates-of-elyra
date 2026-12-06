extends SceneTree
## Dev tool: screenshots of Ohmstead's "living in the machine" (docs/worlds/ohmstead.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_ohmstead_living.gd -- <out_dir> [stage ...]
## Stages: "current" (you, your companion and a friend's pair on the bright lines, in circuit, a loop closed),
## "lines" (the Lines Out, with people in some worlds and sparks in two lines, one just sent), "draft" (the Draft half
## drawn by you and a friend, today's picture on the terminal's screen), "kept" (a picture lifting off the floor),
## "breath" (the clock's ring running out over the grid), "ui" (the Draft with the HUD: Use says Draw).

const OHMSTEAD_ID := "16161616-1616-1616-1616-161616161616"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
]
const WORLDS := [
	{ "slug": "the-ruin", "name": "The Ruin", "accent": [0.55, 0.7, 0.55], "players": 1 },
	{ "slug": "nocthollow", "name": "Nocthollow", "accent": [0.45, 0.85, 1.0], "players": 4 },
	{ "slug": "bobbledown", "name": "Bobbledown", "accent": [1.0, 0.72, 0.88], "players": 0 },
	{ "slug": "clickton", "name": "Clickton", "accent": [0.96, 0.78, 0.18], "players": 2 },
	{ "slug": "drifthallow", "name": "Drifthallow", "accent": [0.66, 0.78, 1.0], "players": 0 },
	{ "slug": "dozewood", "name": "Dozewood", "accent": [0.78, 0.74, 1.0], "players": 6 },
	{ "slug": "steamhollow", "name": "Steamhollow", "accent": [1.0, 0.80, 0.52], "players": 1 },
	{ "slug": "hollowsong", "name": "Hollowsong", "accent": [1.0, 0.70, 0.44], "players": 0 },
	{ "slug": "underroot", "name": "Underroot", "accent": [0.50, 0.95, 0.72], "players": 0 },
	{ "slug": "lanternfold", "name": "Lanternfold", "accent": [1.0, 0.76, 0.34], "players": 3 },
	{ "slug": "stillglass", "name": "Stillglass", "accent": [0.78, 0.88, 0.96], "players": 0 },
	{ "slug": "ebbmere", "name": "Ebbmere", "accent": [0.86, 0.90, 0.88], "players": 2 },
	{ "slug": "loftreach", "name": "Loftreach", "accent": [0.62, 0.84, 1.0], "players": 0 },
	{ "slug": "thimblewick", "name": "Thimblewick", "accent": [0.92, 0.84, 0.46], "players": 1 },
	{ "slug": "farmeadow", "name": "Farmeadow", "accent": [0.74, 0.86, 0.52], "players": 0 },
	{ "slug": "glintwold", "name": "Glintwold", "accent": [0.84, 0.86, 0.46], "players": 0 },
	{ "slug": "lingerlong", "name": "Lingerlong", "accent": [0.97, 0.72, 0.82], "players": 5 },
	{ "slug": "glyphfall", "name": "Glyphfall", "accent": [0.9, 0.9, 0.8], "players": 0 },
	{ "slug": "the-maze", "name": "The Maze", "accent": [0.6, 0.8, 0.5], "players": 0 },
	{ "slug": "riverbank", "name": "The Riverbank", "accent": [0.6, 0.85, 0.95], "players": 1 },
	{ "slug": "bazaar", "name": "The Bazaar", "accent": [1.0, 0.6, 0.4], "players": 2 },
]

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _ui := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["current", "lines", "draft", "kept", "breath"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(OHMSTEAD_ID, WorldData.load_json("res://tests/world_fixtures/ohmstead.json"))
		router.current_world = OHMSTEAD_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", OHMSTEAD_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_net._my_id = "me"
		var oh = _oh()
		oh.send_world = func(_e: String, _p: Dictionary) -> void: pass
		oh.ask_worlds = func(_n: int) -> void: pass
		oh.set_slots(WORLDS)
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage == "kept" and t == 150:
		var cells: Array = []
		for c in OhMachine.picture_cells(_oh().picture()["rows"]):
			cells.append([(c as Vector2i).x + 4, (c as Vector2i).y + 2])
		_net._dispatch("w:kept", { "pic": "x", "name": String(_oh().picture()["name"]), "at": [4, 2], "cells": cells, "by": ["me"], "names": ["Me"] })
	if stage == "breath" and t == 156:
		# the clock's time keeps running: set it just before the shot so the ring is round you
		var period := 150000
		var now: int = _net.server_unix_ms()
		_oh().debug_set_time_ms(now - posmod(now, period) + period + 2150)
	if stage == "lines" and t == 120:
		_oh().lines_view().fly(5)
	if t == (166 if stage == "kept" else 160):
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = _ui and n == "UI"
		_shot(stage)
	if t == 172:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _oh():
	for d in _world._kit_dirs:
		if d.has_method("lit") and d.has_method("slots"):
			return d
	return null


func _place(p: Vector2) -> void:
	_world._player.position = p
	_world._player.velocity = Vector2.ZERO


func _next() -> void:
	_at += 1
	_start = _frames
	var oh = _oh()
	match String(_stages[_at]):
		"current":
			# you and your companion on the line y = 640; a friend's pair on the next corners: a loop
			_place(Vector2(-1024, 640 - 6))
			_world._companion.position = Vector2(-960, 640 - 6)
			_peer(Vector2(-1024, 896 - 6), Vector2(-768, 896 - 6), 0)
			_peer(Vector2(-768, 640 - 6), Vector2(-768, 760), 1)
		"lines":
			var lv = oh.lines_view()
			_place(lv.plug(6) + Vector2(110, -6))
			_world._companion.position = lv.plug(6) + Vector2(150, 10)
			_net._dispatch("w:machine", { "lines": [
				{ "slug": "dozewood", "sparks": 3, "names": ["Me"], "left_ms": 1200000 },
				{ "slug": "lanternfold", "sparks": 1, "names": ["Mossy Wren"], "left_ms": 900000 }], "draft": [], "claim": false })
		"draft", "ui":
			_ui = String(_stages[_at]) == "ui"
			var cells: Array = []
			var rows: Array = oh.picture()["rows"]
			var pc := OhMachine.picture_cells(rows)
			for k in pc.size() - 2:
				var c: Vector2i = pc[k]
				cells.append({ "c": c.x + 4, "r": c.y + 2, "left_ms": 1100000 - k * 60000 })
			cells.append({ "c": 0, "r": 7, "left_ms": 300000 })
			cells.append({ "c": 1, "r": 7, "left_ms": 400000 })
			_net._dispatch("w:machine", { "lines": [], "draft": cells, "claim": false })
			var o := Vector2(-576, 832)
			_place(o + Vector2(32 * 3.5, 32 * 6.5 - 6))
			_world._companion.position = o + Vector2(-40, 120)
			_peer(o + Vector2(32 * 8.5, 32 * 5.5 - 6), o + Vector2(32 * 10.5, 32 * 7.2), 0)
		"kept":
			_place(Vector2(-576 + 32 * 6, 832 + 32 * 6.5))
			_world._companion.position = Vector2(-576 + 32 * 8, 832 + 32 * 7)
		"breath":
			var b := Vector2(0, -96)
			_place(b + Vector2(40, 140))
			_world._companion.position = b + Vector2(90, 150)
			var period := 150000
			var now: int = _net.server_unix_ms()
			var start := now - posmod(now, period) + period
			oh.debug_set_time_ms(start + 2200)


func _peer(at: Vector2, co: Vector2, look: int) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": co, "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	var rp = pair["player"]
	rp.position = at
	rp.set_remote_state(at, Vector2.DOWN)
	var rc = pair.get("companion")
	if rc != null:
		rc.position = co
		rc.set_remote_state(co, Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ohmstead_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
