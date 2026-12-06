extends SceneTree
## Dev tool: screenshots of LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_bobbledown.gd -- <out_dir> [stage ...]
## Stages: "together" (you, two friends and your companions on the Green, bubbles joined into a little foam),
## "rise" (the Fizzwell letting out a breath, from the south shore), "drift" (a breath drifting over, your companion
## looking up), "settled" (the newest breath come down, your companion showing you), "popped" (just popped: what it
## became, and the trail of earlier ones), "lullaby" (the lullaby just played through at the stand: the Burbler's
## sigh), "gaze" (lying on a dreaming pillow, the bubbles drifting over), "bench" (sitting on a candy bench by the
## Fizzwell), "sugar" (a sugar-rain day in Gumdrop Hills, rock sugar lying about).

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
var _hold := Vector2.INF


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["together", "rise", "drift", "settled", "popped", "lullaby", "gaze", "bench", "sugar"]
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
		_own().send_flare = func(_id: String) -> void: pass
		_own().send_pop = func() -> void: pass
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if _hold != Vector2.INF:
		_world._companion.position = _hold
	if stage == "lullaby" and t == 110:
		_own()._sung()
	if stage == "popped" and t == 100:
		var e := _newest_entry()
		_own().on_entry(e)
	if stage == "gaze" and t > 2:
		_world._companion.position = Vector2(1404, 990)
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


func _newest_entry() -> Dictionary:
	for e in _world._interactables:
		if e.has("bd_spot") and bool(e.get("bd_newest", false)) and not bool(e.get("_taken", true)):
			return e
	return {}


## Shift the game's clock so it's `s` seconds into a breath (the next one to start, so it's always ahead of now).
func _breath_time(s: float) -> int:
	var net := root.get_node("/root/Net")
	var b: BurblerBreath = _own().breath()
	var real := int(Time.get_unix_time_from_system() * 1000.0)
	var k := b.index_at(real) + 1
	var want := k * b.period_ms() + int(s * 1000.0)
	net._clock_offset_ms = float(want - real)
	return k


func _next() -> void:
	_at += 1
	_start = _frames
	_hold = Vector2.INF
	if _world._player.is_sitting():
		_world._player.stand_up()
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	var own = _own()
	var b: BurblerBreath = own.breath()
	match String(_stages[_at]):
		"together":
			_breath_time(200.0)
			_world._player.position = Vector2(180, 760)
			_world._player.look_toward(Vector2.DOWN)
			_world._companion.position = Vector2(150, 772)
			_peer_at(Vector2(214, 752), Vector2(-1, 0.3), 0, Vector2(244, 770))
			_peer_at(Vector2(196, 728), Vector2(0, 1), 1, Vector2(420, 640))
			_hold = Vector2(150, 772)
		"rise":
			_breath_time(19.0)
			_world._player.position = Vector2(40, -96)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(8, -90)
		"drift":
			var k := _breath_time(96.0)
			var a := b.aloft(k * b.period_ms() + 96000)
			_world._player.position = (a["ground"] as Vector2) + Vector2(-30, -10)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = (a["ground"] as Vector2) + Vector2(-64, 2)
			own._breath_look = 0.0
		"settled":
			var k := _breath_time(170.0)
			var at := b.spot_pos(k)
			_world._player.position = at + Vector2(70, 50)
			_world._player.look_toward(Vector2(-1, -0.6))
			_world._companion.position = at + Vector2(40, 46)
			own._shown_k = -1
		"popped":
			var k := _breath_time(200.0)
			var at := b.spot_pos(k)
			_world._player.position = at + Vector2(26, 18)
			_world._player.look_toward(Vector2(-1, -0.4))
			_world._companion.position = at + Vector2(-34, 20)
		"lullaby":
			_breath_time(200.0)
			_world._player.position = own._stand_at + Vector2(60, -60)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = own._stand_at + Vector2(30, -50)
		"gaze":
			var own2 = _own()
			own2._gaze.after = 0.3
			own2._gaze.fade_in = 0.5
			own2._gaze.every = 0.6
			_sit_me("bd_pillow_1")
		"bench":
			_breath_time(60.0)
			_sit_me("fizz_bench_a")
			_hold = Vector2(352, -48)
		"sugar":
			_world._player.position = Vector2(-1180, -1200)
			_world._companion.position = Vector2(-1210, -1185)
			own.set_sugar(true)
			_force_find("rock_sugar")


## Show every spot of a daily find today (a shot can't wait for its day to come round).
func _force_find(key: String) -> void:
	var dd = _daily()
	for f in dd._finds:
		if f["key"] == key:
			f["rule"] = { "mode": "every" }
			f["show"] = "always"
	dd._day = -2147483648
	dd._refresh_day()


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


func _peer_at(at: Vector2, face: Vector2, look: int, comp: Vector2) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	root.get_node("/root/Net").emit_signal("state_received", pid, { "p": at, "pf": face, "c": comp, "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, face)
	pair["companion"].position = comp
	pair["companion"].set_remote_state(comp, Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/bobbledown_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
