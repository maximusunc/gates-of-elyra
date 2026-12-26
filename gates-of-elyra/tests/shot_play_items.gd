extends SceneTree
## Dev tool: LOOK at the things to play with, in any world fixture, with a friend beside you.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://tests/shot_play_items.gd -- <out_dir> [fixture] [x,y] [shots...]
## Shots: play ball sparkler bubbles blanket lantern spyglass compass (all, if none named).

const ALL := ["play", "ball", "sparkler", "bubbles", "blanket", "lantern", "spyglass", "compass"]
const KEYS := { "play": "small_harp", "ball": "ball", "sparkler": "sparkler", "bubbles": "bubble_pipe",
	"blanket": "picnic_blanket", "lantern": "sky_lantern", "spyglass": "spyglass", "compass": "friend_compass" }

var _world: Node
var _net: Node
var _items
var _defs: Array = []
var _frames := 0
var _out := "user://"
var _fixture := "vale"
var _at := Vector2.INF
var _shots: Array = []
var _i := -1
var _t := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := Array(OS.get_cmdline_user_args())
		if args.size() > 0:
			_out = args.pop_front()
		if args.size() > 0:
			_fixture = args.pop_front()
		if args.size() > 0:
			var xy: PackedStringArray = String(args.pop_front()).split(",")
			if xy.size() == 2:
				_at = Vector2(float(xy[0]), float(xy[1]))
		_shots = args if not args.is_empty() else ALL.duplicate()
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		var id := "5407e5ee-0000-4000-8000-000000000002"
		_net.prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture))
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", id)
		paused = false
		return false
	paused = false
	if _frames < 90:
		return false
	var p = _world._player
	var c = _world._companion
	var lobby := _world.get_node_or_null("UI/Lobby") as Control
	if lobby != null:
		lobby.visible = false   # there's no server here: keep its gate out of the picture
	if _frames == 90:
		if not c.is_met():
			c.mark_met(0.0)
		c._brain.get_self().bond = 1.0
		_items = _world._fishing_dir.items
		var file := ProjectSettings.globalize_path("res://") + "../server/priv/items/play.json"
		_defs = JSON.parse_string(FileAccess.get_file_as_string(file))["items"]
		var bag: Array = []
		for d in _defs:
			bag.append({ "item_def_id": int(d["id"]), "key": d["key"], "name": d["name"], "category": d["category"], "quantity": 3,
				"use": d["use"], "attrs": d.get("attrs", {}), "color": d["color"] })
		_net._inventory = bag
		_net._has_inventory = true
		_net.inventory_received.emit(bag)
		if _at == Vector2.INF:
			_at = p.position
		var pd = _world._presence_dir
		pd._on_peer_joined("pal")
		_net._friends = { "friends": [{ "id": "pal", "name": "Fern Reed", "online": true, "home_now": false }] }
		p.position = _at
		c.position = _at + Vector2(-26, 14)
		_friend(_at + Vector2(66, 6))
		_next()
		return false
	_t += 1
	match String(_shots[_i]):
		"play":
			if _t == 30:
				_world._fishing_dir.use_item()
			if _t in [35, 45, 55, 65, 75]:
				_items.of("play").play_note(int(_t / 10) - 3)
			if _t == 70:
				_net.item_event.emit("play", "note", { "by": "pal", "key": "whistle", "n": 3, "voice": "whistle", "midi": 80, "t": _net.server_unix_ms() })
			if _t == 92:
				_save("play")
			if _t == 200:
				_save("play_listen")
			if _t == 203:
				_next()
		"ball":
			if _t == 30:
				p.look_toward(Vector2(-1, 0))
				_world._fishing_dir.use_item()
			if _t == 42:
				_save("ball_fly")
			if _t == 90:
				_save("ball_fetch")
			if _t == 93:
				_next()
		"sparkler":
			if _t == 20:
				_net.item_event.emit("sparkler", "lit", { "seconds": 8 })
			if _t > 25 and _t < 70:
				p.position += Vector2(1.6, sin(_t * 0.25) * 1.5)
			if _t == 50:
				_items.of("sparkler").flourish()
			if _t == 68:
				_save("sparkler")
			if _t == 71:
				_next()
		"bubbles":
			if _t == 20 or _t == 60:
				_world._fishing_dir.use_item()
			if _t == 90:
				_save("bubbles")
			if _t == 93:
				_next()
		"blanket":
			if _t == 20:
				_net.item_event.emit("blanket", "spread", { "by": _net.local_id(), "x": _at.x, "y": _at.y + 40, "left_ms": 1000 })
				_net.item_event.emit("blanket", "spread", { "by": "pal", "x": _at.x + 80, "y": _at.y + 40, "left_ms": 1000 })
			if _t == 30:
				var b = _items.of("blanket")._laid[_net.local_id()]
				_world._seat_dir.sit_on(b["seats"][0], true)
				var s: Dictionary = PlayerView.seats.seat(b["seats"][1])
				_friend(s["at"])
			if _t == 200:
				_save("blanket")
			if _t == 204:
				p.stand_up()
				_friend(_at + Vector2(66, 6))
				_next()
		"lantern":
			if _t == 10:
				_world._fishing_dir.use_item()
			if _t == 25:
				_save("lantern_held")
			if _t == 30:
				for k in 7:
					_net.item_event.emit("sky_lantern", "up", { "by": "pal", "x": _at.x + (k - 3) * 34, "y": _at.y + 20, "seed": k * 7717 + 3, "age_ms": k * 1700 })
			if _t == 90:
				_save("lanterns")
			if _t == 93:
				for l in _items.of("sky_lantern")._sky:
					l.queue_free()
				_next()
		"spyglass":
			if _t == 20:
				p.look_toward(Vector2(-1, 0))
				_items.of("spyglass").hold_override = true
				_world._fishing_dir.use_item()
			if _t == 110:
				_save("spyglass")
				_items.of("spyglass").hold_override = false
			if _t == 150:
				_next()
		"compass":
			if _t == 40:
				_world._fishing_dir.use_item()
			if _t == 60:
				_save("compass")
			if _t == 63:
				_next()
		_:
			_next()
	return false


func _friend(at: Vector2) -> void:
	var pd = _world._presence_dir
	_net.state_received.emit("pal", { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(22, 16), "cl": Vector2.DOWN })
	pd.flush_puppets()


func _next() -> void:
	_i += 1
	_t = 0
	if _i >= _shots.size():
		quit(0)
		return
	_world._player.position = _at
	_world._companion.position = _at + Vector2(-26, 14)
	var key: String = KEYS.get(String(_shots[_i]), "")
	for d in _defs:
		if d["key"] == key:
			_net.hotbar_received.emit([int(d["id"]), null, null, null, null])
			_world._fishing_dir.select_slot(1)
			_world._fishing_dir.select_slot(0)


func _save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s.png" % [_out, _fixture, tag]
	root.get_texture().get_image().save_png(path)
	print("SHOT saved ", path)
