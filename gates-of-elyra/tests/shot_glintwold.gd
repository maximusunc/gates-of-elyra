extends SceneTree
## Dev tool: screenshots of GLINTWOLD's "living in the turning light" pieces (docs/worlds/glintwold.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_glintwold.gd -- <out_dir> [stage ...]
## Stages: "cutter" (the cutter's stone and its dial, rough shards about), "hold" (holding a shard up to the light),
## "rim" (three glints set on the rim, their rays to the stone), "rose" (every setting full), "marks" (a return visit:
## you and your companion on today's two places, the stone closing), "spires" (sitting on the bench among the spires,
## a face flashing), "bench" (sitting on the bench facing the stone, a friend beside you), "tint_<f>" / "lake_<f>"
## (the turning light's colour f of the way through a turn, by the stone with a friend / on Cutwater's shore).

const GW_ID := "17171717-1717-1717-1717-171717171717"
const LOOK := { "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "moss", "hair_color": "wheat", "skin_tone": "umber" } }

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _spec: Dictionary
var _hold_at := Vector2.INF
var pd_has_peer := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["cutter", "hold", "rim", "rose", "marks", "spires", "bench"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/glintwold.json")
		net.prime_world_spec(GW_ID, _spec)
		router.current_world = GW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", GW_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		for n in ["DebugOverlay", "UI"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		root.get_node("/root/Net")._my_id = "me"
		_gw().send_world = func(_e: String, _p: Dictionary) -> void: pass
		_gw().send_find = func(_k: String, _s: int) -> void: pass
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if _hold_at != Vector2.INF:
		_world._companion.position = _hold_at
		_world._companion.velocity = Vector2.ZERO
	if stage == "hold" and t == 20:
		_gw().start_hold()
	if stage == "hold" and t < 110:
		_gw()._hold_t = minf(_gw()._hold_t, 1.0)
	if stage == "spires" and t == 112:
		var gw = _gw()
		if not gw._near_spires.is_empty():
			var s: Dictionary = gw._near_spires[mini(3, gw._near_spires.size() - 1)]
			gw._since_ring = 99.0
			gw._ring(s, 0)
			var s2: Dictionary = gw._near_spires[mini(9, gw._near_spires.size() - 1)]
			gw._since_ring = 99.0
			gw._ring(s2, 1)
	if t == 120:
		_shot(stage)
	if t == 124:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _gw() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("light_quarter"):
			return d
	return null


func _entry(id: String) -> Dictionary:
	for e in _world._interactables:
		if String((e as Dictionary).get("id", "")) == id:
			return e
	return {}


func _stand(at: Vector2, comp: Vector2) -> void:
	_world._player.position = at
	_world._companion.position = comp
	_hold_at = comp


func _next() -> void:
	_at += 1
	_start = _frames
	var gw = _gw()
	var hs := WorldData.to_vec2(_spec["heartstone"]["position"])
	var net := root.get_node("/root/Net")
	match String(_stages[_at]):
		"cutter":
			var c: Vector2 = _entry("gw_cutter")["pos"]
			_stand(c + Vector2(-34, 30), c + Vector2(30, 34))
		"hold":
			var c: Vector2 = _entry("gw_cutter")["pos"]
			net._dispatch("inventory", { "items": [{ "key": "gw_rough", "quantity": 2, "item_def_id": 1120 }] })
			_stand(c + Vector2(0, 26), c + Vector2(34, 30))
		"rim":
			var sets: Array = []
			for i in [0, 1, 2, 7]:
				sets.append({ "setting": i, "color": ["gold", "teal", "rose", "violet"][i % 4], "by": "f", "name": "", "left_ms": 900000, "life_ms": 1200000 })
			net._dispatch("w:settings", { "set": sets })
			_stand(hs + Vector2(-60, 170), hs + Vector2(-30, 180))
		"rose":
			var sets: Array = []
			for i in 8:
				sets.append({ "setting": i, "color": ["gold", "teal", "rose", "violet"][i % 4], "by": "f", "name": "", "left_ms": 900000, "life_ms": 1200000 })
			net._dispatch("w:settings", { "set": sets })
			_stand(hs + Vector2(40, 175), hs + Vector2(70, 170))
		"marks":
			var fd: FacetsDirector = _world._secret_dir.get_node_or_null("FacetsDirector")
			if fd != null:
				fd.set_found()
			gw._update_marks()
			var m: Dictionary = gw.marks_today()
			if not m.is_empty():
				_stand(m["you"], m["companion"])
		"spires":
			var b: Vector2 = _entry("tines_bench")["pos"]
			_world._player.position = b + Vector2(0, 14)
			_hold_at = Vector2.INF
			var seats: SeatLogic = _world._seat_dir._seats
			_world._seat_dir.sit_on(seats.index_of("tines_bench_a"), true)
			gw._spire_at = Vector2.INF
		_ when String(_stages[_at]).begins_with("tint_") or String(_stages[_at]).begins_with("lake_"):
			# THE LIGHT'S COLOUR at a point of the turn: "tint_<f>" by the stone, "lake_<f>" on Cutwater's shore,
			# f = how far through the turn (0 gold .. 0.25 sea-green .. 0.5 rose .. 0.75 violet). The UI stays up.
			var parts := String(_stages[_at]).split("_")
			var f := float(parts[1])
			var target := 1_764_000_000_000 - (1_764_000_000_000 % 600_000) + int(f * 600_000.0)
			net._clock_offset_ms = float(target) - Time.get_unix_time_from_system() * 1000.0
			var ui := _world.get_node_or_null("UI") as CanvasLayer
			if ui != null:
				ui.visible = true
			if parts[0] == "tint":
				_stand(hs + Vector2(-150, 60), hs + Vector2(-115, 75))
				if not pd_has_peer:
					pd_has_peer = true
					_peer_at(hs + Vector2(-190, 50))
			else:
				_stand(Vector2(700, 480), Vector2(735, 492))
		"bench":
			var b: Vector2 = _entry("heart_bench")["pos"]
			_world._player.position = b + Vector2(0, 14)
			_hold_at = Vector2.INF
			var seats: SeatLogic = _world._seat_dir._seats
			_world._seat_dir.sit_on(seats.index_of("heart_bench_a"), true)
			_peer_at(b + Vector2(7, -2))


func _peer_at(at: Vector2) -> void:
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(40, 30), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": LOOK.duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(40, 30)
	pair["companion"].set_remote_state(at + Vector2(40, 30), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/glintwold_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
