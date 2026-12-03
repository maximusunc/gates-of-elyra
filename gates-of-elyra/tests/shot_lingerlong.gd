extends SceneTree
## Dev tool: screenshots of LINGERLONG's "living there" pieces (docs/worlds/lingerlong.md), to LOOK at them. Needs a
## real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_lingerlong.gd -- <out_dir> [stage ...]
## Stages: "fountain" (you and three friends on the fountain benches, the glow come up and the jets standing tall, a
## friend waving), "prisms" (the court's north edge, two prisms turned), "vases" (the Gallery of Nobodies with vases at
## every stage, you holding two blossoms), "vases_open" (every vase in flower), "saved" (you and your companion by
## today's saved seat), "birthday" (a birthday: the cake, the balloons and the bunting), "pickups" (a jasmine sprig by
## a planter and a frangipani blossom), "sunset" (sat at the pool's edge, the evening come and the view drifted out).
## Put "sunset" last: its evening lingers.

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_short" }, "colors": { "top_color": "violet", "hair_color": "slate", "skin_tone": "rose" } },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["fountain", "prisms", "vases", "saved", "birthday", "pickups", "sunset"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(LINGERLONG_ID, WorldData.load_json(FIXTURE))
		router.current_world = LINGERLONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LINGERLONG_ID)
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
	if stage == "fountain":
		hd.fire()._cfg["rise_seconds"] = 0.3
		if t == 30:
			# (friends join a moment after we arrive: the crowd budget hasn't placed us yet on the very first frame)
			var seats: SeatLogic = PlayerView.seats
			_peer_on(seats, "fountain_bench_3_b", 0)
			_peer_on(seats, "fountain_bench_1_a", 1)
			_peer_on(seats, "fountain_bench_7_b", 2)
		if t == 150:
			GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
	var wait := 230 if stage == "sunset" else 170
	if t == wait:
		_shot(stage)
	if t == wait + 4:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _ll() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("at_pool_edge"):
			return d
	return null


func _stand(at: Vector2, comp: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = at
	_world._companion.position = comp


func _next() -> void:
	_at += 1
	_start = _frames
	var seats: SeatLogic = PlayerView.seats
	var spec: Dictionary = WorldData.load_json(FIXTURE)
	var net := root.get_node("/root/Net")
	var ll = _ll()
	if ll != null and String(_stages[_at]) != "birthday":
		ll.set_birthday(false)
	match String(_stages[_at]):
		"fountain":
			_sit_me("fountain_bench_2_a")
		"prisms":
			for pid in _world._presence_dir._remote_pairs.keys():
				_world._presence_dir._on_peer_left(pid)
			_stand(Vector2(-300, -236), Vector2(-334, -226))
			net._dispatch("lamp_lit", { "id": "ll_prism_1", "left_ms": 300000, "by": "x" })
			net._dispatch("lamp_lit", { "id": "ll_prism_3", "left_ms": 300000, "by": "x" })
		"vases", "vases_open":
			net._my_id = "me"
			var now: int = net.server_unix_ms()
			var h := 3600000
			var plots: Array = []
			var kinds := ["peony", "sweet_pea", "ranunculus", "hydrangea", "freesia"]
			if String(_stages[_at]) == "vases":
				var ages := [2, 25, 45, 90, 600, 21 * 60 + 20, -1, 75]
				for i in ages.size():
					if int(ages[i]) >= 0:
						plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Rose Lantern" })
				net._dispatch("inventory", { "items": [
					{ "item_def_id": 1200, "name": "Frangipani Blossom", "category": "material", "key": "ll_frangipani", "quantity": 1 },
					{ "item_def_id": 1201, "name": "Jasmine Sprig", "category": "material", "key": "ll_jasmine", "quantity": 1 }] })
			else:
				for i in 8:
					plots.append({ "spot": i, "kind": kinds[i % 5], "at": now - (2 + i) * h, "by": "x%d" % i, "name": "Rose Lantern" })
			net._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })
			var spots: Array = spec["hangout"]["garden"]["spots"]
			var s6 := WorldData.to_vec2(spots[6])
			_stand(s6 + Vector2(0, 26), s6 + Vector2(-34, 30))
			_world._player.look_toward(Vector2.UP)
		"saved":
			for d in _world._kit_dirs:
				if d.has_method("live"):
					for l in d.live():
						if String(l["key"]) == "ll_saved_seat":
							var p: Vector2 = l["pos"]
							_stand(p + Vector2(-34, 30), p + Vector2(-14, 18))
		"birthday":
			ll.set_birthday(true)
			_stand(Vector2(10, 470), Vector2(-24, 476))
		"pickups":
			_stand(Vector2(-640, 880), Vector2(-610, 890))
		"sunset":
			ll._night.lie_for = 0.3
			ll._night.fade_in = 1.2
			net._dispatch("lamp_lit", { "id": "ll_prism_8", "left_ms": 300000, "by": "x" })
			_sit_me("pool_edge_3")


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
	var path := "%s/lingerlong_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
