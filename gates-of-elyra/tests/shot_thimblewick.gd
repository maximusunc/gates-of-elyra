extends SceneTree
## Dev tool: screenshot THIMBLEWICK's "living in the garden" pieces (docs/worlds/thimblewick.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_thimblewick.gd -- <out_dir> [scene ...]
## Scenes: leaves (settled into today's picture, someone sat on the saucer), spin (just stirred), shadow, rain, shelter,
## drip (the watering), lost (today's thing set down at your feet), carry (the companion bringing it), wish (seeds sailing),
## clocks (dandelion clocks lying under the dandelions), picnic_empty (the handkerchief, nobody there), picnic (sat there
## alone: a cup in your hands, the ants), picnic_pair (a friend sat across from you, both cups lifted). Default: all of them.

const ID := "13131313-1313-1313-1313-131313131313"
const DAY := 20425
const SETTLE := 50

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _scenes: Array = []
var _at := -1
var _start := 0
var _spec: Dictionary
var _cycle_base := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_scenes.append(String(args[i]))
		if _scenes.is_empty():
			_scenes = ["leaves", "spin", "shadow", "rain", "shelter", "drip", "lost", "carry", "wish", "clocks",
				"picnic_empty", "picnic", "picnic_pair"]
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/thimblewick.json")
		_net.prime_world_spec(ID, _spec)
		var router := root.get_node("/root/WorldRouter")
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		paused = false
		return false
	paused = false
	if _frames < 100:
		return false
	if _frames == 100:
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		_tw().set_day(DAY)
		_tw().send_world = func(_e: String, _p: Dictionary) -> void: pass
		var period := int(_spec["thimblewick"]["shower"]["period_s"]) * 1000
		_cycle_base = 2941583 * period
		_next()
		return false
	var t := _frames - _start
	if t == SETTLE - 12 and String(_scenes[_at]) == "picnic_pair":
		for cup in _tw().picnic_cups().values():
			cup.raise(4.0)
	if t == SETTLE:
		_shot(String(_scenes[_at]))
	if t == SETTLE + 4:
		if _at + 1 >= _scenes.size():
			quit(0)
			return true
		_next()
	return false


func _tw():
	for d in _world._kit_dirs:
		if d.has_method("lost_armed"):
			return d
	return null


func _place(p: Vector2, c: Vector2) -> void:
	if _world._player.is_sitting():
		_world._player.stand_up()
	_world._player.position = p
	_world._companion.position = c
	_world._camera.position = p
	if _world._camera.has_method("reset_smoothing"):
		_world._camera.reset_smoothing()


func _next() -> void:
	_at += 1
	_start = _frames
	var tw = _tw()
	var tea_c := WorldData.to_vec2(_spec["thimblewick"]["tea"]["center"])
	tw.now_override = _cycle_base + 20000
	match String(_scenes[_at]):
		"leaves":
			_place(tea_c + Vector2(0, 140), tea_c + Vector2(40, 170))
			_world._seat_dir.sit_on(PlayerView.seats.index_of("tw_saucer_2"), true)
			tw.stirred(70.0)
		"spin":
			_place(_spoon() + Vector2(-18, 8), _spoon() + Vector2(30, 20))
			tw.stirred(3.0)
		"shadow", "rain", "shelter", "drip":
			var cfg: Dictionary = _spec["thimblewick"]["shower"]
			var bed := int(TwGarden.shower_at(_cycle_base + 160000, cfg)["bed"])
			var r: Array = cfg["beds"][bed]["rect"]
			var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			var clover: Vector2 = tw._clovers.filter(func(v: Vector2) -> bool: return rect.grow(-120).has_point(v))[0]
			var ms := { "shadow": 147000, "rain": 165000, "shelter": 175000, "drip": 196000 }
			tw.now_override = _cycle_base + int(ms[_scenes[_at]])
			if String(_scenes[_at]) == "shelter":
				_place(clover + Vector2(3, 5), clover + Vector2(-10, 9))
			else:
				_place(clover + Vector2(70, 30), clover + Vector2(50, 40))
		"lost", "carry":
			var gap: Dictionary = (_spec["secret"]["reveal"]["gaps"] as Array).filter(func(g: Dictionary) -> bool: return g["id"] == "gap_hollow")[0]
			var m := WorldData.to_vec2(gap["mouth"])
			_place(m + Vector2(34, 30), m + Vector2(-18, 34))
			if String(_scenes[_at]) == "lost":
				tw.lay_lost(m + Vector2(58, 40))
			else:
				var carry = _world.find_child("FetchCarry", true, false)
				if carry != null:
					carry.item = "tw_brass_key"
				_world._companion.position = m + Vector2(4, 18)
		"wish":
			_place(Vector2(-640, 640), Vector2(-610, 660))
			tw.start_puff("me", Vector2(-640, 636))
		"picnic_empty", "picnic", "picnic_pair":
			var pc := WorldData.to_vec2(_spec["thimblewick"]["picnic"]["center"])
			var seats: Array = _spec["thimblewick"]["picnic"]["seats"]
			if String(_scenes[_at]) == "picnic_empty":
				_place(pc + Vector2(-110, 70), pc + Vector2(-130, 80))
			else:
				_place(pc + Vector2(-76, 4), pc + Vector2(-90, 30))
				_world._seat_dir.sit_on(PlayerView.seats.index_of(String(seats[0])))
				_world._camera.position = pc
			if String(_scenes[_at]) == "picnic_pair":
				var pd = _world._presence_dir
				var at: Vector2 = PlayerView.seats.seat(PlayerView.seats.index_of(String(seats[1])))["at"]
				pd._on_peer_joined("friend_a")
				_net.emit_signal("state_received", "friend_a", { "p": at, "pf": Vector2.LEFT, "c": at + Vector2(22, 26), "cl": Vector2.LEFT })
				pd.flush_puppets()
				var peer = pd.peer_avatar("friend_a")
				if peer != null:
					peer.refresh_seat()
					peer._settle_remote()
		"clocks":
			var pk: Dictionary = _spec["pickups"][3]
			var p := WorldData.to_vec2(pk["position"])
			_place(p + Vector2(-50, 30), p + Vector2(-70, 40))


func _spoon() -> Vector2:
	for p in _spec["props"]:
		if String(p["type"]) == "tw_teaspoon":
			return WorldData.to_vec2(p["position"])
	return Vector2.ZERO


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/thimblewick_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
