extends SceneTree
## Dev tool: screenshot THE RIVERBANK's living-by-the-river pieces (docs/worlds/riverbank.md) at chosen moments of the
## shared clock. Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_riverbank.gd -- <out_dir> [current] [ducks] [wash] [sticks] [sun] [windfall] [bridge] [turned] [elder] [<x>,<y>]
## Each writes <out_dir>/riverbank_<name>.png. The HUD is hidden.

const SETTLE := 70

var _world: Node
var _frames := 0
var _out := "user://"
var _names: Array = []
var _at := -1
var _phase_start := 0
var _net: Node


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_names.append(String(args[i]))
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(router.RIVERBANK_ID, WorldData.load_json("res://tests/world_fixtures/riverbank.json"))
		router.current_world = router.RIVERBANK_ID
		router.arrival_portal_id = "riverbank_entry"
		router.pending_transition = true
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", router.RIVERBANK_ID)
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
		_next()
		return false
	var t := _frames - _phase_start
	var nm := String(_names[_at])
	if nm == "sun" and t >= SETTLE - 12:
		_rb()._since = 40.0
		_rb()._last_pos.clear()
	if nm == "sticks" and t == SETTLE - 20:
		var now: int = _rb().now_ms()
		_net._dispatch("w:stick", { "by": "me", "name": "Me", "at": now - 2600, "seed": 101 })
		_net._dispatch("w:stick", { "by": "friend", "name": "Pale Heron", "at": now - 1900, "seed": 202 })
	if nm == "sun" and t == SETTLE - 2 and not _world._player._avatar_layers[0]["cfg"]["has"].has("sit"):
		_phase_start += 1                       # (their sheet hasn't got to sitting yet)
		return false
	if t == SETTLE:
		_shot(String(_names[_at]))
	if t == SETTLE + 4:
		if _at + 1 >= _names.size():
			quit(0)
			return true
		_next()
	return false


func _rb():
	for d in _world._kit_dirs:
		if d.has_method("catch_slot"):
			return d
	return null


func _spec() -> Dictionary:
	return WorldData.load_json("res://tests/world_fixtures/riverbank.json")["riverbank"]


## Move the director's clock so that a floater of `key` (catchable or not) is at world-x `x` right now.
func _bring(key: String, x: float) -> Dictionary:
	var rb = _rb()
	var cur: Dictionary = _spec()["current"]
	var real: int = rb.now_ms() - rb.time_offset_ms
	var s := floori(float(real) / float(RbRiver.period_ms(cur)))
	for k in 400:
		var f := RbRiver.floater(s - k, cur)
		if String(f["key"]) == key:
			var t := int(f["t0"]) + int((float(cur["from_x"]) - x) / float(f["speed"]) * 1000.0)
			rb.time_offset_ms = t - real
			return f
	return {}


func _next() -> void:
	_at += 1
	_phase_start = _frames
	var rb = _rb()
	rb.time_offset_ms = 0
	var name := String(_names[_at])
	var p := Vector2(700, -40)
	var c := p + Vector2(-26, 14)
	match name:
		"current":
			var f := _bring("float", 1120.0)
			p = Vector2(1100, -14)
			c = Vector2(1060, 14)
		"turned", "elder":                     # every rock over, as it is when the hunt is done; the elder who comes then
			for rock in _world._hunt_dir._rocks:
				if int(rock["hunt_index"]) % 5 != 0:
					_world._hunt_dir._world_art.reveal_rock(int(rock["render_index"]), _world._hunt_dir._hunt.content_kind(int(rock["hunt_index"])), false, _world._hunt_dir._hunt.decoy_label(int(rock["hunt_index"])))
			p = WorldData.to_vec2(WorldData.load_json("res://tests/world_fixtures/riverbank.json")["rocks"][7]) + Vector2(-60, -24)
			if name == "elder":
				_world._secret_dir.on_hunt_won(9)
				p = Vector2(1294, -4)
			c = p + Vector2(-30, 8)
		"ducks":
			var _f2 := _bring("ducks", 1500.0)
			p = Vector2(1440, -30)
			c = Vector2(1470, 6)
		"wash":
			var cur: Dictionary = _spec()["current"]
			# a moment when several things lie on the gravel
			var real: int = rb.now_ms()
			var best := 0
			var best_off := 0
			for k in 60:
				var at := real - k * 37000
				var n := RbRiver.washed_slots(at, cur).size()
				if n > best:
					best = n
					best_off = at - real
			rb.time_offset_ms = best_off
			p = Vector2(-10, -24)
			c = Vector2(30, -8)
		"sticks", "bridge":
			var brook: Dictionary = _spec()["brook"]
			p = WorldData.to_vec2(brook["bridge"]) + Vector2(-4, 0)
			c = WorldData.to_vec2(brook["watch"])
		"sun":
			var sun: Dictionary = _spec()["sun"]
			var step := int(sun["stone_s"]) * 1000
			var real2: int = rb.now_ms()
			var w := RbRiver.warm_stone(real2, sun)
			var stone: Vector2 = WorldData.to_vec2(sun["stones"][w])
			var seat: int = PlayerView.seats.index_of("rb_sun_seat_%d" % w)
			_world._seat_dir.sit_on(seat)
			p = _world._player.position
			c = stone + Vector2(-34, 12)
			var _unused := step
		"windfall":
			# the moment that day with the most apples in a screen's width of river
			var cur3: Dictionary = _spec()["current"]
			var real3: int = rb.now_ms()
			var best_t := 20362 * 86400000 + 43200000
			var best_x := 1300.0
			var best_n := 0
			for k in 120:
				var at := best_t + k * 9000
				var xs: Array = []
				for sl in RbRiver.live_slots(at, cur3):
					var fl := RbRiver.floater(sl, cur3)
					if String(fl["key"]) == "apple":
						xs.append(RbRiver.floater_pos(fl, at, cur3).x)
				for x0 in xs:
					var n := 0
					for x1 in xs:
						n += 1 if absf(float(x1) - float(x0) + 400.0) < 400.0 else 0
					if n > best_n and float(x0) > 300.0:
						best_n = n
						best_x = float(x0) - 400.0
						rb.time_offset_ms = at - real3
			p = Vector2(best_x, -20)
			c = p + Vector2(-30, 20)
	if name.contains(","):
		p = Vector2(name.get_slice(",", 0).to_float(), name.get_slice(",", 1).to_float())
		c = p + Vector2(-30, 8)
	if name != "sun":
		_world._player.position = p
	_world._companion.position = c


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/riverbank_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
