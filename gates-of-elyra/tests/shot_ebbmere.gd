extends SceneTree
## Dev tool: screenshots of EBBMERE's "living on the flats" pieces (docs/worlds/ebbmere.md), to LOOK at them. Needs a
## real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_ebbmere.gd -- <out_dir> [stage ...]
## Stages: "fire" (you and two friends round the driftwood fire, burning high, a friend waving, the shell chime ringing),
## "embers" (nobody there), "garden" (the dune bed with plantings at every stage, standing by a free spot with two
## things from the flats), "garden_open" (every spot in flower), "waymarks" (out on the Lamplighters' Way at half tide,
## two lanterns lit), "waymarks_high" (the same at high water), "bench" (sat on the lamplighters' bench, the evening
## come down and the view drifted out, lanterns lit on the flats), "sparkle" (a sea-sparkle day: walking over the wet
## sand at low tide, your prints and your companion's glowing), "bottle" (by today's strand bottle), "glass" (you and
## your companion by today's sea-glass), "pickups" (cockles and samphire out on the flats).

const EBBMERE_ID := "14141414-1414-1414-1414-141414141414"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _walk := Vector2.ZERO


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["fire", "garden", "waymarks", "bench", "sparkle", "bottle"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(EBBMERE_ID, WorldData.load_json("res://tests/world_fixtures/ebbmere.json"))
		router.current_world = EBBMERE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", EBBMERE_ID)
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
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	var hd = _world._hangout_dir
	var eb = _ebb()
	if stage == "fire":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 145:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-2"), "hum")
			if hd.chimes_view() != null:
				hd.chimes_view().ring(1)
				hd.chimes_view().ring(3)
	if stage == "embers":
		hd.fire()._cfg["fall_seconds"] = 0.3
	if stage == "sparkle" and t < 150:
		_world._player.position += _walk
		_world._companion.position += _walk
	if t == 162:
		_shot(stage)
	if t == 166:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _ebb() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("on_bench"):
			return d
	return null


func _tide_at(secs: float) -> void:
	# phase 0 is high water, half a period the lowest (TideClock); pick a moment in this very cycle
	var td = _world._secret_dir.tide_director()
	var now: int = root.get_node("/root/Net").server_unix_ms()
	var period := 360000
	td.debug_set_time_ms(now - (now % period) + int(secs * 1000.0))


func _stand(at: Vector2, comp: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = at
	_world._companion.position = comp


func _next() -> void:
	_at += 1
	_start = _frames
	_walk = Vector2.ZERO
	var seats: SeatLogic = PlayerView.seats
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/ebbmere.json")
	var net := root.get_node("/root/Net")
	match String(_stages[_at]):
		"fire":
			_tide_at(0.0)
			_sit_me("eb_fire_log_se_a")
			_peer_on(seats, "eb_fire_log_n_a", 0)
			_peer_on(seats, "eb_fire_log_sw_b", 1)
		"embers":
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			_stand(Vector2(-1060, 1000), Vector2(-1090, 1010))
		"garden", "garden_open":
			net._my_id = "me"
			var now: int = net.server_unix_ms()
			var h := 3600000
			var plots: Array = []
			var kinds := ["thrift", "sea_holly", "horned_poppy", "sea_kale", "bindweed"]
			if String(_stages[_at]) == "garden":
				var ages := [2, 25, 45, 90, 600, 21 * 60 + 20, -1, 75, 5]
				for i in ages.size():
					if int(ages[i]) >= 0:
						plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Salt Wren" })
				net._dispatch("inventory", { "items": [
					{ "item_def_id": 1081, "name": "Sea Pinks", "category": "material", "key": "eb_sea_pink", "quantity": 1 },
					{ "item_def_id": 1080, "name": "Cockle Shell", "category": "material", "key": "eb_cockle", "quantity": 1 }] })
			else:
				for i in 9:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - (2 + i) * h, "by": "x%d" % i, "name": "Salt Wren" })
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			var g: Array = spec["hangout"]["garden"]["center"]
			_stand(Vector2(float(g[0]) - 8, float(g[1]) + 28), Vector2(float(g[0]) - 50, float(g[1]) + 30))
			_world._player.look_toward(Vector2.UP)
		"waymarks", "waymarks_high":
			_tide_at(0.0 if String(_stages[_at]) == "waymarks_high" else 110.0)
			var marks := _marks(spec)
			var a: Vector2 = marks[3]
			_stand(a + Vector2(-30, 30), a + Vector2(-60, 40))
			net._dispatch("lamp_lit", { "id": "eb_waymark_03", "left_ms": 300000, "by": "x" })
			net._dispatch("lamp_lit", { "id": "eb_waymark_04", "left_ms": 300000, "by": "x" })
		"bench":
			_tide_at(140.0)
			for id in ["eb_waymark_10", "eb_waymark_11", "eb_waymark_12", "eb_waymark_09"]:
				net._dispatch("lamp_lit", { "id": id, "left_ms": 300000, "by": "x" })
			var eb = _ebb()
			eb._night.lie_for = 0.2
			eb._night.fade_in = 0.8
			_sit_me("eb_watch_a")
		"sparkle":
			_tide_at(100.0)
			var eb = _ebb()
			eb.set_sparkle(true)
			# walk along the water's edge at half tide: up the flats from x = -420 until the sand is just under it
			var td = _world._secret_dir.tide_director()
			td.update(0.016)
			var y := 600.0
			while y > -600.0 and td.field().elev_at(Vector2(-420, y)) > td.level() - 0.015:
				y -= 4.0
			_stand(Vector2(-480, y), Vector2(-510, y + 14))
			_walk = Vector2(1.0, 0.0)
		"bottle", "glass":
			var key := "eb_bottle" if String(_stages[_at]) == "bottle" else "eb_glass"
			for d in _world._kit_dirs:
				if d.has_method("live"):
					for l in d.live():
						if String(l["key"]) == key:
							var p: Vector2 = l["pos"]
							_stand(p + Vector2(-26, 14), p + Vector2(-46, 26) if key == "eb_bottle" else p + Vector2(22, 8))
		"pickups":
			_tide_at(150.0)
			var pk: Array = spec["pickups"]
			for q in pk:
				if String(q["kind"]) == "eb_cockle":
					var p := WorldData.to_vec2(q["position"])
					_stand(p + Vector2(-30, 20), p + Vector2(-60, 30))
					break


func _marks(spec: Dictionary) -> Array:
	var out: Array = []
	for p in spec["props"]:
		if String(p["type"]) == "eb_waymark":
			out.append(WorldData.to_vec2(p["position"]))
	return out


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	push_error("no seat " + id)
	return 0


func _sit_me(id: String) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	var i := _index(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_on(seats: SeatLogic, id: String, look: int) -> void:
	var at: Vector2 = seats.seat(_index(id))["at"]
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(26, 12)
	pair["companion"].set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ebbmere_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
