extends SceneTree
## Dev tool: pictures of the Bazaar (docs/bazaar-revamp-design.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_bazaar.gd -- <out_dir> [x,y,hour[,ui][,shop:doing:along] ...]
## `hour` is how far toward evening it is (0 to 1). At each place you walk a few steps east with your companion first, unless a
## keeper is named: then you stand still and the clock is set to when they're at that (KeeperRounds.scene), as `tea:sign:0.5`, or
## `tea:film:0:9000:100` for a picture every 100 ms from when they set off. `market` makes it a day Nim is here, with a crowd at the
## carpenter's and two pitches set out.

var _world: Node
var _frames := 0
var _out := "user://"
var _places: Array = []
var _at := -1
var _since := 0
var _busy := false
var _hold_ms := 0
var _film := PackedInt64Array()      # the moments still to take, for `tea:film:<from ms>:<to ms>:<step>`


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_places.append(String(args[i]).split(","))
		if _places.is_empty():
			_places = [["210", "43", "0"], ["150", "43", "0.5"], ["-150", "30", "1"]]
		var id := WorldRouter.BAZAAR_ID
		root.get_node("/root/Net").prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/bazaar.json"))
		root.get_node("/root/WorldRouter").current_world = id
		root.get_node("/root/WorldRouter").arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		root.get_node("/root/Net").emit_signal("world_spec_unchanged", id)
		return false
	paused = false
	_hold_clock()
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null:
		gate.visible = false
	if _frames == 90:
		_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_world._companion.instruct_form("fox")
		_next()
	if _frames <= 90 or _busy:
		return false
	var t := _frames - _since
	var still := _moment(_places[_at]) != ""
	if t == 2 and not still:
		Input.action_press("ui_right")
	if t == 30 and not still:
		_shot("%d_walk" % _at)
		Input.action_release("ui_right")
	if t >= 30 and not _film.is_empty():
		if (t - 30) % 2 == 0:
			_shot("film_%03d" % _film.size())
		else:
			_hold_ms = _film[0]
			_film.remove_at(0)
			if _film.is_empty():
				_since = _frames - 29
		return false
	if t == (30 if still else 75):
		_shot(str(_at))
	if t == (34 if still else 80):
		if _at + 1 >= _places.size():
			quit(0)
			return true
		_next()
	return false


func _next() -> void:
	_at += 1
	_since = _frames
	_hold_ms = 0
	var p: Array = _places[_at]
	(_world.get_node("UI") as CanvasLayer).visible = p.has("ui")
	(_world.get_node("DebugOverlay") as CanvasLayer).visible = false
	_world._player.position = Vector2(float(p[0]), float(p[1]))
	_world._companion.position = _world._player.position + Vector2(-34, 12)
	_world._camera.snap_to(_world._player.position)
	for d in _world._kit_dirs:
		if d.has_method("evening"):
			d._held = float(p[2])
			if p.has("market"):
				_market(d.market)
			if _moment(p) != "":
				_set_clock(d._rounds, _moment(p).split(":"))


func _market(m: Node) -> void:
	m._new_day(20794)
	m._day = DayClock.day_of(m.now_ms())
	m._pitches["lane_pitch_1"].merge({ "by": "a", "name": "Juniper Comet", "until": m.now_ms() + 900000, "items": [
		{ "key": "dh_owl_feather", "cat": "trinket", "color": [0.9, 0.9, 0.95] }, { "key": "sea_glass", "cat": "material", "color": [0.5, 0.8, 0.75] },
		{ "key": "bz_brass_compass", "cat": "trinket", "color": [0.86, 0.66, 0.3] }, { "key": "golden_carp", "cat": "rare_fish", "color": [0.95, 0.7, 0.3] }] }, true)
	m._show_pitches()
	m._on_world_event("cried", { "stall": "carpenter", "by": "a", "name": "Juniper Comet", "criers": 2, "left_ms": 900000 })
	m._on_world_event("cried", { "stall": "rods", "by": "a", "name": "Juniper Comet", "criers": 1, "left_ms": 900000 })
	m._talk_wait = 0.0


func _moment(p: Array) -> String:
	for q: String in p:
		if ":" in q:
			return q
	return ""


## Hold the clock where it was set: a busy machine takes its time over a picture, and the keeper wouldn't wait.
func _hold_clock() -> void:
	var net := root.get_node("/root/Net")
	if _hold_ms > 0:
		net._clock_offset_ms += float(_hold_ms - net.server_unix_ms())


func _set_clock(rounds: Dictionary, q: PackedStringArray) -> void:
	var net := root.get_node("/root/Net")
	var ms: int = net.server_unix_ms()
	while KeeperRounds.trip(rounds, q[0], ms).is_empty():
		ms += 20000
	ms -= int(KeeperRounds.trip(rounds, q[0], ms)["elapsed_ms"])
	if q[1] == "film":
		_hold_ms = ms
		_film = PackedInt64Array(range(ms + int(q[2]), ms + int(q[3]), int(q[4])))
		return
	for i in 100000:
		var s := KeeperRounds.scene(rounds, q[0], ms + i * 20)
		if String(s["doing"]) == q[1] and float(s["along"]) >= float(q[2]):
			_hold_ms = ms + i * 20
			return


func _shot(tag: String) -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/lane_%s.png" % [_out, tag])
	print("SHOT ", tag, " evening ", _places[_at][2], " player ", _world._player.position)
	_busy = false
