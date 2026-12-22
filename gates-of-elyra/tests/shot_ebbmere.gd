extends SceneTree
## Dev tool: screenshots of EBBMERE's "living on the flats" pieces (docs/worlds/ebbmere.md), to LOOK at them. Needs a
## real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_ebbmere.gd -- <out_dir> [stage ...]
## Stages: "castles" (low water on the Building Sands, castles standing, yours with a moat your companion dug, a friend
## beside it), "castles_tide" (the flood coming up the sands: the lowest castles slumping into mounds), "pools" (low water
## by a tide pool something rare was left in), "pools_high" (the same pool under the sea), "boats" (just after high water,
## little boats carried down the creek by the ebb, one still at the slipway), "slipway" (high water at the slipway: Use
## says Launch), "prints" (walking up the flats: your prints and your companion's), "sparkle" (a sea-sparkle day at the
## water's edge), "bench" (sat on the lamplighters' bench, the evening come down, the beam turning), "bottles" (the ebb
## has left bottles in the wrack along the strandline; your companion has spotted one), "bottle_note" (a message you
## found, open as paper), "bottle_write" (at the water's edge on the ebb, writing one from the lists), "bottle_afloat"
## (yours and a friend's bobbing away on the ebb), "point" (Lantern Point as the sea comes up round the lighthouse), "point_low" (and gone out),
## "landing" (where you arrive, by the tide pole), "rowboat", "dig" (low water: signs, holes and what came up of them).

const EBBMERE_ID := "14141414-1414-1414-1414-141414141414"
const P := 360000
const POINT_LEVEL := 0.60
const LOOKS := [
	{ "hair": "long", "top": "tee", "top_color": "#c9603d", "hair_color": "#e3cf9a", "skin": "#8a5a3c" },
	{ "hair": "mohawk", "top_color": "#6f8a4a", "hair_color": "#b5442e", "skin": "#f6d8bf", "scarf": "#d0a33a" },
]

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _walk := Vector2.ZERO
var _spec: Dictionary
var _base := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["castles", "castles_tide", "pools", "boats", "slipway", "prints", "sparkle", "bench"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/ebbmere.json")
		_net.prime_world_spec(EBBMERE_ID, _spec)
		router.current_world = EBBMERE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", EBBMERE_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		var layer := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if layer != null:
			layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		_base = int(_net.server_unix_ms() / P) + 2
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage in ["prints", "sparkle"] and t < 150:
		_world._player.position += _walk
		_world._companion.position += _walk
	if stage.begins_with("point"):
		_world._hint.visible = false
		if t == 3:
			_world._companion._set_form("fox", 0)
	if t == 162:
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _ebb():
	for d in _world._kit_dirs:
		if d.has_method("castle_spots"):
			return d
	return null


## Both the tide's director and ours read `phase` of the way through tide `cycle`.
func _tide(cycle: int, phase: float) -> void:
	var ms := cycle * P + int(phase * P)
	_world._secret_dir.tide_director().debug_set_time_ms(ms)
	_world._secret_dir.tide_director().update(0.016)
	_ebb().debug_set_time_ms(ms)


func _stand(at: Vector2, comp: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = at
	_world._companion.position = comp


func _next() -> void:
	_at += 1
	_start = _frames
	_walk = Vector2.ZERO
	var eb = _ebb()
	var ebc: Dictionary = _spec["ebbmere"]
	for sh in [eb.bottles().sheet(), eb.bottles().note_sheet()]:
		if sh != null and is_instance_valid(sh):
			sh.queue_free()
	_world._camera.end_hold()
	match String(_stages[_at]):
		"point", "point_low":
			var ph := 0.0
			while ph < 0.5:
				_tide(_base, ph)
				if _world._secret_dir.tide_director().level() < (POINT_LEVEL if String(_stages[_at]) == "point" else 0.42):
					break
				ph += 0.002
			_stand(Vector2(1240, -168), Vector2(1212, -154))
			_world._companion.instruct_form("fox")
			_world._companion.postpone_form_drift(30.0)
			_world._camera.hold_view(Vector2(1330, -196), 1.0)
		"landing":
			_tide(_base, 0.02)
			var at := WorldData.to_vec2(_spec["tide"]["gauge"])
			_stand(at + Vector2(-46, 24), at + Vector2(-20, 34))
		"rowboat":
			_tide(_base, 0.30)
			_stand(Vector2(-1140, 150), Vector2(-1112, 160))
		"dig":
			_tide(_base, 0.5)
			var td = _world._secret_dir.tide_director()
			var kinds := ["shell", "crab", "glass", "dollar"]
			var here := Vector2(-430, -760)
			_stand(here, here + Vector2(30, 10))
			_world._companion.instruct_form("fox")
			var near: Array = td.spots().duplicate()
			near.sort_custom(func(a, b): return (a["pos"] as Vector2).distance_to(here) < (b["pos"] as Vector2).distance_to(here))
			for i in 5:   # (moved in close, to be looked at)
				near[i]["pos"] = here + Vector2(-120 + i * 62, -46 - 26 * (i % 2))
				td._noticed[String(near[i]["id"])] = true
				if i < 4:
					td._dug[String(near[i]["id"])] = { "kind": kinds[i], "name": "cockle" }
			td._sites.add_crab(here + Vector2(60, 30), Vector2(0.02, -0.01))
		"castles", "castles_tide":
			var spots: Array = eb.castle_spots()
			var tide_stage := String(_stages[_at]) == "castles_tide"
			_tide(_base, 0.5)
			for i in [0, 1, 2, 3, 4, 6, 7, 8, 9, 10]:
				var left := int(EbbAlmanac.wash_in_s(_spec["tide"], float(spots[i]["elev"]), eb.now_ms()) * 1000.0)
				eb.add_castle(i, left, i in [2, 7, 9], "me" if i == 2 else "x%d" % i, "", false)
			if tide_stage:
				# the flood just over spot 9's sand
				var e9 := float(spots[9]["elev"])
				var secs := EbbAlmanac.wash_in_s(_spec["tide"], e9, eb.now_ms()) + 1.5
				_tide(_base, 0.5 + secs * 1000.0 / P)
				var p: Vector2 = spots[8]["pos"]
				_stand(p + Vector2(60, 10), p + Vector2(84, 22))
			else:
				var p: Vector2 = spots[2]["pos"]
				_stand(p + Vector2(-34, 22), p + Vector2(22, 26))
				_peer_at(spots[3]["pos"] + Vector2(30, 18), 0)
			_world._companion.instruct_form("fox")
		"pools", "pools_high":
			var cfg: Dictionary = ebc["pools"]
			var c := _base
			var ri := -1
			while ri < 0:
				for i in eb.pools().size():
					var r := EbbAlmanac.pool_rare(c, i, float(cfg["rare_chance"]), (cfg["rare"] as Array).size())
					if r >= 0 and (EbbAlmanac.pool_commons(c, i, (cfg["common"] as Array).size()) as Array).size() >= 2:
						ri = i
						break
				if ri < 0:
					c += 1
			_tide(c, 0.5 if String(_stages[_at]) == "pools" else 1.0)
			var p: Dictionary = eb.pools()[ri]
			_stand(p["pos"] + Vector2(-float(p["r"]) - 18, 20), p["pos"] + Vector2(-float(p["r"]) - 10, -12))
		"boats":
			var c := _base + 2
			var t0 := c * P + int(0.97 * P)
			for k in 5:
				eb.add_boat("x%d" % k, t0, "x%d" % k, "", false)
			_tide(c + 1, 0.16)
			eb.add_boat("me", eb.now_ms() - 2000, "me", "", false)
			eb.update(0.05)
			var path: Array = ebc["boats"]["path"]
			var mid := WorldData.to_vec2(path[2]).lerp(WorldData.to_vec2(path[3]), 0.55)
			_stand(mid + Vector2(70, 40), mid + Vector2(96, 50))
		"slipway":
			_tide(_base + 4, 0.0)
			var s := WorldData.to_vec2(ebc["boats"]["slip"]["at"])
			_stand(s + Vector2(10, 22), s + Vector2(40, 30))
		"prints", "sparkle":
			var sp := String(_stages[_at]) == "sparkle"
			_tide(_base + 6, 0.5 if not sp else 0.3)
			eb.set_sparkle(sp)
			var td = _world._secret_dir.tide_director()
			var y := 700.0
			var x := -300.0
			var want: float = td.level() + (0.01 if sp else 0.12)
			while y > -700.0 and td.field().elev_at(Vector2(x, y)) > want:
				y -= 4.0
			_stand(Vector2(x - 60, y), Vector2(x - 90, y + 16))
			_walk = Vector2(1.0, 0.0)
		"bottles", "bottle_note":
			var bt = eb.bottles()
			var c := _base
			while EbbAlmanac.bottle_spots(c, 10, 3).size() < 3 or absi(int(EbbAlmanac.bottle_spots(c, 10, 3)[1]) - int(EbbAlmanac.bottle_spots(c, 10, 3)[0])) != 1:
				c += 1
			var live := EbbAlmanac.bottle_spots(c, 10, 3)
			_tide(c, 0.22)
			var a: Vector2 = bt.spots()[live[0]]["pos"]
			var b: Vector2 = bt.spots()[live[1]]["pos"]
			var mid := a.lerp(b, 0.5)
			_stand(mid + Vector2(-30, 40), mid + Vector2(-6, 30))
			_world._companion.instruct_form("fox")
			eb.update(0.3)
			if String(_stages[_at]) == "bottle_note":
				_stand(a + Vector2(-10, 12), a + Vector2(16, 18))
				_net._dispatch("w:bottle_found", { "spot": live[0], "kept": true, "coins": 3, "balance": 24,
					"message": { "parts": [0, 0, 3], "doodle": 3, "name": "Quiet Heron" } })
		"bottle_write", "bottle_afloat":
			var td = _world._secret_dir.tide_director()
			_tide(_base + 3, 0.25)
			var x := 260.0
			var y := 700.0
			while y > -700.0 and td.field().elev_at(Vector2(x, y)) > td.level() + 0.012:
				y -= 4.0
			_stand(Vector2(x, y), Vector2(x - 26, y + 10))
			_world._companion.instruct_form("rabbit")
			_net._dispatch("inventory", { "items": [{ "key": "eb_bottle", "quantity": 2, "name": "Bottle", "category": "trinket", "item_def_id": 1080 }] })
			eb.update(0.3)
			if String(_stages[_at]) == "bottle_write":
				eb.place_use()
				var sh = eb.bottles().sheet()
				if sh != null:
					sh.parts = [1, 0, 1]
					sh.pick_doodle(1)
			else:
				_net._dispatch("w:bottle_sent", { "by": "me", "name": "Me", "at": [x, y] })
				_net._dispatch("w:bottle_sent", { "by": "x1", "name": "", "at": [x + 90, y + 6] })
				var bv = _world._world_art.get_node("EbbBottles")
				bv.afloat[1]["t"] = 3.0
		"bench":
			eb.set_sparkle(false)
			_tide(_base + 8, 0.35)
			eb._night.lie_for = 0.2
			eb._night.fade_in = 0.8
			eb._beam_t = 2.0
			_sit_me("eb_watch_a")


func _sit_me(id: String) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	var i: int = PlayerView.seats.index_of(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_at(at: Vector2, look: int) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "look": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.LEFT)
	pair["companion"].position = at + Vector2(26, 12)
	pair["companion"].set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ebbmere_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)

