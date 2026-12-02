extends SceneTree
## Dev tool: screenshots of LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_bobbledown.gd -- <out_dir> [stage ...]
## Stages: "lawn" (the Shore Lawn: you and two friends on the Warmbreath's cushions, a friend waving, the Breathing Bed
## growing, a bubble-lamp blown awake), "bed" (the Breathing Bed close, every kind popped and a few still bubbles),
## "lullaby" (the lullaby just played through: the Warmbreath's big bubble rising), "gaze" (lying on a dreaming pillow,
## the bubbles drifting over), "sugar" (a sugar-rain day in Gumdrop Hills, rock sugar lying about), "stray" (a stray
## breath your companion has just found), "lamps" (a path at the Green: one bubble-lamp warm, its neighbours dim).

const BOBBLEDOWN_ID := "77777777-7777-7777-7777-777777777777"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband", "accessory": "base:glasses" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
]
const WAIT := 150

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
			_stages = ["lawn", "bed", "lullaby", "gaze", "sugar", "stray", "lamps"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(BOBBLEDOWN_ID, WorldData.load_json("res://tests/world_fixtures/bobbledown.json"))
		router.current_world = BOBBLEDOWN_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", BOBBLEDOWN_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		var dbg := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if dbg != null:
			dbg.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		root.get_node("/root/Net")._my_id = "me"
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage == "lawn" and t == 110:
		GestureFx.show_on(_world._presence_dir.peer_avatar("peer-1"), "wave")
		_world._world_art.flare_interactable(_ri("bd_note_4"))
	if stage == "lullaby" and t == 20:
		_own()._sung()
	if stage == "gaze" and t > 2:
		_world._companion.position = Vector2(1404, 975)
	if t == WAIT:
		_shot(stage)
	if t == WAIT + 4:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _own():
	for d in _world._kit_dirs:
		if d.has_method("sugar_today"):
			return d
	return null


func _daily():
	for d in _world._kit_dirs:
		if d.has_method("live"):
			return d
	return null


func _ri(id: String) -> int:
	for e in _world._interactables:
		if String(e.get("id", "")) == id:
			return int(e.get("render_index", -1))
	return -1


func _next() -> void:
	_at += 1
	_start = _frames
	if _world._player.is_sitting():
		_world._player.stand_up()
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	var net := root.get_node("/root/Net")
	var now: int = net.server_unix_ms()
	var h := 3600000
	match String(_stages[_at]):
		"lawn":
			_sit_me("bd_warm_seat_s")
			_peer_on("bd_warm_seat_w", 0)
			_peer_on("bd_warm_seat_se", 1)
			_garden(now, h, [5, 40, 50, 120, 300, -1, 21 * 60 + 30], ["gumdrop", "puffling", "lollipop", "bubblebloom", "jellydome", "", "gumdrop"])
			net._dispatch("lamp_lit", { "id": "bd_lamp_1", "left_ms": 600000, "by": "x" })
		"bed":
			_garden(now, h, [130, 150, 200, 240, 300, 20, 45], ["gumdrop", "puffling", "lollipop", "bubblebloom", "jellydome", "puffling", "lollipop"])
			_world._player.position = Vector2(124, 372)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(96, 378)
		"lullaby":
			_world._player.position = Vector2(-60, 360)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(-90, 372)
		"gaze":
			var own = _own()
			own._gaze.after = 0.3
			own._gaze.fade_in = 0.5
			own._gaze.every = 0.6
			_sit_me("bd_pillow_1")
		"sugar":
			_world._player.position = Vector2(-1180, -1200)
			_world._companion.position = Vector2(-1210, -1185)
			_own().set_sugar(true)
			_force_find("rock_sugar")
		"stray":
			var dd = _daily()
			_force_find("stray_breath")
			var spot: Vector2 = dd.live().filter(func(l: Dictionary) -> bool: return l["key"] == "stray_breath")[0]["pos"]
			_world._player.position = spot + Vector2(30, 24)
			_world._companion.position = spot + Vector2(-22, 10)
			dd._asked_at = Vector2.INF
			dd._look_round(_world._player.position)
		"lamps":
			_own().set_sugar(false)
			_world._player.position = Vector2(-10, 850)
			_world._companion.position = Vector2(-40, 862)
			net._dispatch("lamp_lit", { "id": "bd_lamp_13", "left_ms": 600000, "by": "x" })


## Show every spot of a daily find today (a shot can't wait for its day to come round).
func _force_find(key: String) -> void:
	var dd = _daily()
	for f in dd._finds:
		if f["key"] == key:
			f["rule"] = { "mode": "every" }
			f["show"] = "always"
	dd._day = -2147483648
	dd._refresh_day()


func _garden(now: int, h: int, ages: Array, kinds: Array) -> void:
	var plots: Array = []
	for i in ages.size():
		if int(ages[i]) >= 0:
			plots.append({ "spot": i, "kind": kinds[i], "at": now - int(ages[i]) * 60000, "by": "x%d" % i, "name": "Mossy Wren" })
	root.get_node("/root/Net")._dispatch("garden", { "full": true, "plots": plots, "grow_ms": h, "open_ms": 20 * h, "wilt_ms": h })


func _index(id: String) -> int:
	var seats: SeatLogic = PlayerView.seats
	for i in seats.size():
		if String(seats.seat(i)["id"]) == id:
			return i
	push_error("no seat " + id)
	return 0


func _sit_me(id: String) -> void:
	var i := _index(id)
	_world._companion.position = PlayerView.seats.stand_point(i) + Vector2(-20, 6)
	_world._seat_dir.sit_on(i)


func _peer_on(id: String, look: int) -> void:
	var seat: Dictionary = PlayerView.seats.seat(_index(id))
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var at: Vector2 = seat["at"]
	root.get_node("/root/Net").emit_signal("state_received", pid, { "p": at, "pf": seat["face"], "c": at + Vector2(22, 14), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, seat["face"])
	pair["companion"].position = at + Vector2(22, 14)
	pair["companion"].set_remote_state(at + Vector2(22, 14), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/bobbledown_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
