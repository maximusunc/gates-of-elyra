extends SceneTree
## Dev tool: screenshots of LOFTREACH's "living up there" pieces (docs/worlds/loftreach.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_loftreach.gd -- <out_dir> [stage ...]
## Stages: "green" (Kite Green, four kites let out and two folded by their stakes), "turned" (the wind has turned: the
## kites stream away west, toward a lost kite on another island), "lost_kite" (another day: the lost kite come down at
## Kite Green's own edge, the kites streaming to it), "vanes" (Vane Hill on a turned day, every arrow toward it),
## "picture" (up with the bird over today's cloud picture), "tuft" (landed: the tuft of cloudwool in the grass),
## "drop" (lying in the hammock: the cloud parted on the world far below), "bridge" (you and your companion on a rope
## bridge, giving under you), "own_kite" (your own kite and a friend's flying from your hands on Kite Green, your
## companion after the tail), "kite_bird" (your companion as a bird, up beside your kite), "kite_sheet" (the kite-maker's
## table's sheet), "paper_bird" (paper birds let go on the wind), "way_home" (where you arrive), "trees", "hammock", and "at:<x>,<y>" for anywhere else.
## Only the frames that matter are drawn, or a software renderer would take all day over it.

const LR_ID := "12121212-1212-1212-1212-121212121212"

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _spec: Dictionary
var _later := Callable()


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["green", "turned", "lost_kite", "vanes", "picture", "tuft", "bridge", "drop"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/loftreach.json")
		net.prime_world_spec(LR_ID, _spec)
		router.current_world = LR_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LR_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		RenderingServer.render_loop_enabled = _frames % 5 == 0
		return false
	if _frames == 100:
		for n in ["DebugOverlay", "UI"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		root.get_node("/root/Net")._my_id = "me"
		_next()
		return false
	root.get_node("/root/Net")._my_id = "me"       # (giving up on a server that isn't there clears it)
	var t := _frames - _start
	RenderingServer.render_loop_enabled = t % 12 == 0 or t > 112
	if t == 108 and _later.is_valid():
		_later.call()
	if t == 120:
		_shot(String(_stages[_at]))
	if t == 124:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _lr() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("picture_center"):
			return d
	return null


func _sky():
	return _world._secret_dir.get_node_or_null("SkyDirector")


func _stand(at: Vector2, comp: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = at
	_world._companion.position = comp
	_world._camera.snap_to(at)


func _next() -> void:
	_at += 1
	_start = _frames
	var lr = _lr()
	var ui := _world.get_node_or_null("UI") as CanvasLayer
	if ui != null:
		ui.visible = String(_stages[_at]) == "kite_sheet"
	match String(_stages[_at]):
		"own_kite":
			lr.set_turned(-1)
			var k = lr.kites()
			_stand(k.table_pos() + Vector2(70, 40), k.table_pos() + Vector2(40, 54))
			_hold_kite()
			_net().call("_dispatch", "w:kites_up", { "kites": [], "mine": "1.2.3" })
			k.fly()
			_net().call("_dispatch", "w:kite_flying", { "by": "me", "look": "1.2.3" })
			_peer_at("pal", k.table_pos() + Vector2(-40, 100))
			_net().call("_dispatch", "w:kite_flying", { "by": "pal", "look": "3.0.2" })
			for id in k.fliers():
				k.fliers()[id]["up"] = 1.0
			_world._companion.instruct_form("fox")
		"kite_bird":
			var k = lr.kites()
			_world._companion.instruct_form("bird")
			k._stay = 60.0
			k._start_aloft(func() -> Dictionary: return k.kite_of("me"))
		"kite_sheet":
			var k = lr.kites()
			k.land_companion()
			_world._companion.position = _world._player.position + Vector2(-30, 12)
			k.open_table()
		"paper_bird":
			var k = lr.kites()
			k._close_sheet()
			_net().call("_dispatch", "w:kite_landed", { "by": "pal" })
			_net().call("_dispatch", "w:kite_landed", { "by": "me" })
			var at: Vector2 = _world._player.position
			var seeds := [11, 4242, 977]
			var ages := [0.0, 0.7, 1.4]
			for i in 3:
				_net().call("_dispatch", "w:bird_flown", { "by": "pal" if i > 0 else "me", "name": "Moss Wren", "at": [at.x - 30.0 * i, at.y + 20.0 * i], "seed": seeds[i], "paper": i * 2, "t": 0 })
				k.birds()[k.birds().size() - 1]["t0"] -= ages[i]
		var there when there.begins_with("at:"):
			var p := there.substr(3).split_floats(",")
			_stand(Vector2(p[0], p[1]), Vector2(p[0] - 26, p[1] + 8))
		"trees":                  # one tree felled, one going over, one with you behind it
			_stand(Vector2(425, 890), Vector2(390, 900))
			var by: Array = _world._scenery.get_children().filter(func(n: Node) -> bool: return n is TreeView and n.position.distance_to(Vector2(425, 926)) > 5.0)
			by.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.distance_to(Vector2(425, 926)) < b.position.distance_to(Vector2(425, 926)))
			by[0].set_felled_now()
			_later = func() -> void: by[1].fell(1.0)
		"hammock":
			lr._night.lie_for = 99.0
			_world._seat_dir.sit_on(PlayerView.seats.index_of("lr_kite_hammock"))
		"way_home":
			_stand(Vector2(-1400, 800), Vector2(-1370, 812))
		"green":
			lr.set_turned(-1)
			_let_out(4)
			_stand(Vector2(250, 820), Vector2(220, 830))
		"turned":
			lr.set_turned(1)
			_let_out(6)
			_stand(Vector2(330, 800), Vector2(300, 812))
		"lost_kite":
			lr.set_turned(0)
			_let_out(6)
			var spot: Vector2 = lr.turned_at()
			var v: Node2D = lr._tuft_view.get_script().new()   # (no class names at compile time: they need the autoloads)
			v.position = spot
			v.setup((_spec["hangout"]["daily_finds"][0] as Dictionary)["look"], "lr_lost_kite")
			_world._scenery.add_child(v)
			_stand(spot + Vector2(-60, -10), spot + Vector2(-90, 2))
		"vanes":
			lr.set_turned(4)
			_stand(Vector2(-250, -210), Vector2(-280, -200))
		"picture":
			lr.set_turned(-1)
			var sd = _sky()
			sd.set_found()
			lr.update(0.05)   # on the ground with the bridge down: the bird's next flight is to today's picture
			_world._on_radial_action("form:bird")
			_stand(lr.picture_center() + Vector2(260, 160), lr.picture_center() + Vector2(230, 170))
			_world._on_radial_action("up")
			var n := 0
			while n < 600 and not (sd.view().alt > 0.99 and sd.view().pos.distance_to(sd.view().vantage()) < 2.0):
				sd.update(0.05)
				lr.update(0.05)
				n += 1
			for _k in 30:
				sd.update(0.05)
				lr.update(0.05)
		"tuft":
			var sd = _sky()
			sd.finish()
			lr.read_picture()
			var p: Vector2 = lr.tuft_pos()
			_stand(p + Vector2(40, 12), p + Vector2(18, 22))
		"drop":
			lr._night.lie_for = 0.2
			lr._night.fade_in = 0.6
			var i: int = PlayerView.seats.index_of("lr_kite_hammock")
			_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
			_world._seat_dir.sit_on(i)
		"bridge":
			if _world._player.is_sitting():
				_world._player.stand_up()
			var b: Dictionary = _spec["sky"]["bridges"][0]
			var a := WorldData.to_vec2(b["a"])
			var e := WorldData.to_vec2(b["b"])
			_stand(a.lerp(e, 0.45), a.lerp(e, 0.62))


func _net() -> Node:
	return root.get_node("/root/Net")


## Your kite on the item bar and in hand.
func _hold_kite() -> void:
	_net().call("_dispatch", "inventory", { "items": [{ "item_def_id": 1222, "name": "Your Kite", "category": "trinket", "key": "lr_kite", "quantity": 1 }] })
	_net().call("_dispatch", "hotbar", { "slots": [1222, null, null, null, null] })
	_world._fishing_dir.select_slot(0)


## A friend standing at `at` (drawn by the real presence code).
func _peer_at(pid: String, at: Vector2) -> void:
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net().emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(20, 10), "cl": Vector2.DOWN })
	pd.flush_puppets()
	var pair: Dictionary = pd._remote_pairs[pid]
	pd._apply_remote_identity(pid, { "companion_form": { "species": "fox", "variant": 0 } })
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(20, 10)


## Let out the first `n` kites (as if someone had, for everyone).
func _let_out(n: int) -> void:
	var lr = _lr()
	var i := 0
	for id in lr._stakes:
		if i < n:
			_world._world_art.set_prop_warm(int(lr._stakes[id]), 1.0)
		i += 1


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/loftreach_%s.png" % [_out, tag.replace(":", "_").replace(",", "_")]
	img.save_png(path)
	print("SHOT saved ", path)
