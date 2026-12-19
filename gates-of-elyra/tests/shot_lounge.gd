extends SceneTree
## Dev tool: LOOK at Lingerlong's bar and tables (docs/worlds/lingerlong.md, "Drinks", "Sitting at a table"). Needs a
## real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_lounge.gd -- <out_dir> [case ...]
## Cases: bar (at the counter), menu (the drinks sheet), pour (a glass sliding along the counter), sip (sat with a
## drink), cat, bird, rabbit, wolf, fox (sat at a table, the companion in that shape where TablePerch puts it).
## With no cases: all of them.

const ID := "5407e5ee-0000-4000-8000-000000000011"
const ALL := ["bar", "staff", "menu", "pour", "sip", "cat", "bird", "rabbit", "wolf", "fox", "friend"]
const SEAT := "west_table_2_s"

var _world: Node
var _net: Node
var _out := "/tmp"
var _cases: Array = []
var _frames := 0
var _at := -1
var _t := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_cases.append(args[i])
		if _cases.is_empty():
			_cases = ALL.duplicate()
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/lingerlong.json"))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		paused = false
		return false
	paused = false
	if _frames < 120:
		return false
	if _frames == 120:
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		_next()
		return false
	_t += 1
	var case := String(_cases[_at])
	if _t == 100:
		_shot(case)
	if _t == 106:
		if _at + 1 >= _cases.size():
			quit(0)
			return true
		_next()
	return false


func _ll():
	for d in _world._kit_dirs:
		if d.has_method("at_pool_edge"):
			return d
	return null


func _next() -> void:
	_at += 1
	_t = 0
	var case := String(_cases[_at])
	var p = _world._player
	var c = _world._companion
	var bar = _ll().bar
	var ui := _world.get_node_or_null("UI") as CanvasLayer
	if ui != null:
		ui.visible = case in ["menu", "sip"]
	if p.is_sitting():
		p.stand_up()
	c.set_resting(false)
	match case:
		"bar", "menu", "pour":
			p.position = Vector2(-560, -10)
			c.position = p.position + Vector2(-26, 14)
			if case == "menu":
				bar.send_world = func(_e: String, _p: Dictionary) -> void: pass
				bar.open_menu()
			if case == "pour":
				bar._pour("ll_moonfruit_spritz", p.position)
		"staff":
			p.position = Vector2(-560, -10)
			c.position = p.position + Vector2(-26, 14)
			_world._camera.hold_view(Vector2(-550, -50), 1.15)
			return
		"friend":
			# a friend at the next table, their cat up on the table: drawn from their identity alone
			var seats = p.seats
			var fi: int = seats.index_of("west_table_2_n")
			var fat: Vector2 = seats.seat(fi)["at"]
			var perch: Dictionary = TablePerch.choose("cat", fi, seats, [])
			var pd = _world._presence_dir
			pd._on_peer_joined("peer-1")
			var spot: Vector2 = perch.get("spot", fat)
			_net.emit_signal("state_received", "peer-1", { "p": fat, "pf": Vector2.DOWN, "c": spot, "cl": Vector2.DOWN })
			pd.flush_puppets()
			pd._apply_remote_identity("peer-1", { "look": { "hair": "curly", "top_color": "#6f8a4a", "hair_color": "#b5442e" },
				"companion_form": { "species": "cat", "variant": 1 }, "perch": roundi(float(perch.get("lift", 0.0))) })
			var pair: Dictionary = pd._remote_pairs["peer-1"]
			pair["player"].position = fat
			pair["player"].set_remote_state(fat, Vector2.DOWN)
			pair["companion"].position = spot
			pair["companion"].set_remote_state(spot, Vector2.DOWN)
			p.position = fat + Vector2(60, 40)
			c.position = p.position + Vector2(-20, 10)
			_world._camera.hold_view(fat + Vector2(0, -10), 1.8)
			return
		"sip":
			_net._dispatch("inventory", { "items": [{ "item_def_id": 1206, "key": "ll_velvet_cocoa", "name": "Velvet Cocoa",
				"category": "drink", "color": [0.52, 0.32, 0.24], "quantity": 1 }] })
			_sit()
			_world._tea_dir.send_sip = func(_i: String) -> void: pass
			_world._tea_dir.use_cup("ll_velvet_cocoa")
			_net._dispatch("tea_sipped", { "left": 0, "item": "ll_velvet_cocoa" })
		_:
			_sit()
			c._set_form(case, 0)
			c.position = p.position + Vector2(-24, 10)
			var seats = p.seats
			var perch: Dictionary = TablePerch.choose(case, seats.index_of(SEAT), seats, [])
			_world._seat_dir._rested = true
			if not perch.is_empty():
				c.perch(perch["spot"], float(perch["lift"]))
			else:
				c.set_resting(true)
	_world._camera.hold_view(p.position + Vector2(0, -20), 1.8)


func _sit() -> void:
	var seats = _world._player.seats
	_world._seat_dir.sit_on(seats.index_of(SEAT), true)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/lounge_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
