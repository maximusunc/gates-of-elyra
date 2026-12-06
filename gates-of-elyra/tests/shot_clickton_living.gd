extends SceneTree
## Dev tool: screenshots of Clickton's "living in the city of bricks" (docs/worlds/clickton.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_clickton_living.gd -- <out_dir> [stage ...]
## Stages: "lot" (a windmill half built on the Lot, you and a friend's pair at it), "finished" (a model finished),
## "wall" (the Harbour Wall with bricks in it, you carrying one), "counter" (the Pick-a-Brick counter, with the HUD:
## Use says Set brick), "burst" (your companion rebuilding itself), "street" (a lane on a day some buildings were
## rebuilt in other colours).

const CLICKTON_ID := "88888888-8888-8888-8888-888888888888"
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
	{ "equipped": { "hair": "base:hair_spiky", "headwear": "base:headband" }, "colors": { "top_color": "moss", "hair_color": "ember", "skin_tone": "fair" } },
]

var _world: Node
var _net: Node
var _spec: Dictionary
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _peers := 0
var _ui := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["lot", "finished", "wall", "counter", "burst", "street"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/clickton.json")
		_net.prime_world_spec(CLICKTON_ID, _spec)
		router.current_world = CLICKTON_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", CLICKTON_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_net._my_id = "me"
		_ck().send_world = func(_e: String, _p: Dictionary) -> void: pass
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage == "burst" and t == 155:
		_ck()._on_form_changed()
	if t == 160:
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = _ui and n == "UI"
		_shot(stage)
	if t == 172:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _ck():
	for d in _world._kit_dirs:
		if d.has_method("steps_on"):
			return d
	return null


func _place(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._player.velocity = Vector2.ZERO
	_world._companion.position = c


func _lefts(n: int) -> Array:
	var out: Array = []
	for j in n:
		out.append(600000 - j * 12000)
	return out


func _next() -> void:
	_at += 1
	_start = _frames
	_ui = false
	var ck = _ck()
	ck._holding = -1
	if ck._carried != null:
		ck._carried.visible = false
	var y: Dictionary = _spec["clickton"]["yard"]
	var at := WorldData.to_vec2(y["at"])
	var h: Dictionary = _spec["clickton"]["harbour"]
	match String(_stages[_at]):
		"lot":
			ck.apply_yard({ "kind": "state", "model": 0, "lefts": _lefts(6), "finished": false, "fresh_ms": 0, "builders": ["Me"] })
			_place(at + Vector2(-34, 30), at + Vector2(58, 18))
			_peer(at + Vector2(30, 40), at + Vector2(70, 50), 0)
		"finished":
			var m: Dictionary = y["models"][2]
			ck.apply_yard({ "kind": "state", "model": 2, "lefts": _lefts(int(m["steps"])), "finished": true, "fresh_ms": 20000,
				"builders": ["Me", "Pebble Kettle"] })
			_place(at + Vector2(-40, 34), at + Vector2(46, 30))
		"wall", "counter":
			var bricks: Array = []
			var n := int(h["cols"]) * int(h["rows"])
			for i in 34:
				var s := (i * 37 + 11) % n
				bricks.append({ "slot": s, "color": i % (h["colors"] as Array).size(), "by": "p%d" % i, "name": "Someone",
					"age_ms": i * 3600000 })
			ck.apply_wall(bricks)
			if String(_stages[_at]) == "wall":
				_place(Vector2(float(h["x0"]) + 230, float(h["foot"]) - 14), Vector2(float(h["x0"]) + 270, float(h["foot"]) - 8))
				ck.pick(0)
			else:
				_ui = true
				var c := WorldData.to_vec2(h["counter"]["at"])
				_place(c + Vector2(-60, -10), c + Vector2(-100, -4))
				ck.pick(6)
				ck._tick_wall()
				ck._refresh_action()
		"burst":
			_place(Vector2(40, 590), Vector2(70, 596))
		"street":
			_place(Vector2(500, 470), Vector2(530, 480))


func _peer(at: Vector2, co: Vector2, look: int) -> void:
	_peers += 1
	var pid := "peer-%d" % _peers
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	_net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": co, "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[look] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	var rp = pair["player"]
	rp.position = at
	rp.set_remote_state(at, Vector2.DOWN)
	var rc = pair.get("companion")
	if rc != null:
		rc.position = co
		rc.set_remote_state(co, Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/ck_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
