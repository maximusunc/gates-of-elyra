extends SceneTree
## Dev tool: screenshot KEEPING THE SANCTUARY in the Ruin (docs/worlds/the-ruin.md). Needs a real renderer (not
## --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_ruin_living.gd -- <out_dir> [scene ...]
## Scenes: lamps (the Threshold's sconces kept lit), cold (the same, cold), carry (your companion carrying a flame
## through the Gallery), rubbing (a rubbing at the Rockfall's carving, its sconce lit), procession (the flagstones
## glowing under a pair), cistern (one sconce lit in the Cistern's dark, before its brazier), grove (the light resting on the last Warden's carving, a lily open, your companion in the
## sun), lantern (lilies at the Warden's lantern, the door open), tally (the tally stone and its bench).
## Add "ui" to keep the HUD.

const ID := "5407e5ee-0000-4000-8000-000000000001"
const SETTLE := 150

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _scenes: Array = []
var _keep_ui := false
var _at := -1
var _start := 0
var _spec: Dictionary
var _etch := false
var _dark := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			if args[i] == "ui":
				_keep_ui = true
			elif args[i] == "etch":
				_etch = true
			elif args[i] == "dark":
				_dark = true
			else:
				_scenes.append(args[i])
		if _scenes.is_empty():
			_scenes = ["lamps", "carry", "rubbing", "procession", "cistern", "grove", "lantern", "tally"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/ruin.json")
		if _etch:
			_engrave(_spec)
		_net.prime_world_spec(ID, _spec)
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		_net._my_id = "me"
		return false
	paused = false
	if _frames < 120:
		return false
	if _frames == 120:
		if not _keep_ui:
			for n in ["UI", "DebugOverlay"]:
				var layer := _world.get_node_or_null(n) as CanvasLayer
				if layer != null:
					layer.visible = false
		_world._companion._brain.get_self().bond = 1.0
		_net.emit_signal("world_event", "ruin", { "sconces": [], "burn_ms": 10800000, "lilies": [], "tally": { "n": 0, "two": 0 }, "rubbed": [] })
		_next()
		return false
	var t := _frames - _start
	_hold(t)
	if t == SETTLE:
		_shot(_scenes[_at])
	if t == SETTLE + 4:
		if _at + 1 >= _scenes.size():
			quit(0)
			return true
		_next()
	return false


## The Ruin as an ENGRAVING, one view to be judged: not in the world's seed yet (docs/world-mediums-design.md). Look with
## `etch gallery` (add `dark` to see the same room nearly pitch black).
func _engrave(d: Dictionary) -> void:
	const E := "res://assets/sprites/etch/"
	var atmo: Dictionary = d["atmosphere"]
	atmo["day_tint"] = [1, 1, 1]
	atmo["vignette"] = { "strength": 0.16, "color": [0.16, 0.11, 0.08] }
	atmo["pollen"] = { "amount": 0 }
	atmo["fog"] = { "medium": "etch", "texel": 4, "gap": 1.6, "clear_radius": 26, "fade_radius": 150, "fade_in": 0.0,
		"ambient": [0.0, 0.0, 0.02], "you_color": [0.93, 0.92, 0.90], "pocket_color": [0.93, 0.92, 0.90], "warm": [1.0, 0.86, 0.62],
		"companion_radius": 90, "friend_radius": 90,
		"lit": { "prop_types": { "torch": { "radius": 150, "warm": 1.0, "x": 0, "y": -10, "color": [1.0, 0.90, 0.70] } } } }
	if _dark:   # every room as dark as the Cistern before its brazier
		for r in d["regions"]:
			r["gloom"] = 0.92
	var art: Dictionary = d["art"]
	art["actor_look"] = { "etch": {} }
	var ents: Dictionary = art["entities"]
	ents["ground"] = { "render": "stone", "medium": "etch", "atlas": E + "halls@3x.png", "tile": 128 }
	ents["ruin_art"] = { "pieces": E + "pieces@3x.png", "index": "res://data/ru_pieces_etch.json" }
	for kind in ["ru_heap", "ru_rubble", "ru_block"]:
		for v in ents[kind]["variants"]:
			v["sprite"] = E + String(v["sprite"]).get_file().replace(".png", "@3x.png")
	for kind in ["ru_pillar", "ru_pillar_broken"]:
		ents[kind]["sprite"] = E + kind + "@3x.png"
	for k in ["fern_a", "fern_b", "fern_c", "grass_a", "grass_b", "grass_c"]:
		ents["vale_" + k]["sprite"] = E + k + "@3x.png"


func _ru():
	for d in _world._kit_dirs:
		if d.has_method("errand") and d.has_method("lilies"):
			return d
	return null


func _life() -> Dictionary:
	return _spec["ru_life"]


func _light(ids: Array, left := 10800000) -> void:
	for id in ids:
		_net.emit_signal("world_event", "sconce", { "id": id, "left_ms": left, "by": "x" })


func _put(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = c


## Keep a scene's state up while it settles (the procession's glow, the carried flame).
func _hold(_t: int) -> void:
	var ru = _ru()
	match String(_scenes[_at]):
		"procession":
			var cfg: Dictionary = _life()["procession"]
			for i in range(3, 12):
				ru.stones().lit(i, 0, 1.0 if i >= 7 else 0.5)
				ru.stones().lit(i, 1, 1.0 if i >= 7 else 0.5)
			ru._light_columns(700.0, 1, 1.0)
			ru.stones().queue_redraw()
			_world._player.position = Vector2(704, float(cfg["lanes"][0]))
			_world._companion.position = Vector2(674, float(cfg["lanes"][0]) + 6)
		"carry":
			ru._show_mote(true)
			_world._player.position = Vector2(760, 330)
			_world._companion.position = Vector2(720, 300)
		"rubbing":
			ru._rub = { "id": "rf_carving", "t": 0.0, "pos": _world._player.position }


func _next() -> void:
	_at += 1
	_start = _frames
	var ru = _ru()
	ru._errand = {}
	ru._show_mote(false)
	ru._rub = {}
	match String(_scenes[_at]):
		"lamps":
			_light(["ru_sc_thr", "ru_sc_sp_thr"])
			_put(Vector2(-440, 330), Vector2(-410, 350))
		"cold":
			_light(["ru_sc_thr", "ru_sc_sp_thr"], 0)
			_put(Vector2(-440, 330), Vector2(-410, 350))
		"carry":
			_light(["ru_sc_gal_sw"], 0)
			ru._errand = { "sconce": ru._by_id["ru_sc_gal_sw"], "fire": { "id": "gal_torch_b", "pos": Vector2(1056, 204), "name": "the torch" },
				"phase": "carry", "t": 0.0, "visit": true }
		"gallery":
			_put(Vector2(742, 312), Vector2(778, 326))
			_world._companion.instruct_form("fox", 0)
		"rubbing":
			_light(["ru_sc_rock"])
			var at: Vector2 = ru._carvings["rf_carving"]["pos"]
			_put(at + Vector2(-34, 18), at + Vector2(-70, 34))
		"procession":
			_light(["ru_sc_gal_n", "ru_sc_gal_ne"])
		"cistern":
			_light(["ru_sc_cis_w"])
			_put(Vector2(-250, -990), Vector2(-280, -980))
		"grove":
			ru._rite_until = 0
			var g: Dictionary = _life()["grove"]
			ru.pin_clock(1796511750000 - 3 * 240000)   # the light rests at place 0, by the carving
			var place := WorldData.to_vec2(g["places"][0])
			_put(place + Vector2(-110, 70), place)
			_light(["ru_sc_grove"])
		"lantern":
			_net.emit_signal("ward_state_received", [{ "id": "paired_hall", "open": true, "plates": { "a": true, "b": true } }])
			_net.emit_signal("world_event", "lilies", { "lilies": [{ "name": "A" }, { "name": "B" }, { "name": "C" }, { "name": "D" }, { "name": "E" }] })
			_light(["ru_sc_hall", "ru_sc_hall_n"])
			var foot := WorldData.to_vec2(_life()["lantern"]["foot"])
			_put(foot + Vector2(60, 50), foot + Vector2(-26, 18))
		"tally":
			_light(["ru_sc_sanctum"])
			_net.emit_signal("world_event", "tally", { "n": 4, "two": 2, "by": ["me"] })
			var at := WorldData.to_vec2(_life()["tally"]["at"])
			_put(at + Vector2(50, 70), at + Vector2(-20, 64))


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ruin_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
