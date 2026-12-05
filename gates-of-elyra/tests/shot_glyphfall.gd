extends SceneTree
## Dev tool: screenshots of GLYPHFALL's "living in the page" pieces (docs/worlds/glyphfall.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_glyphfall.gd -- <out_dir> [stage ...]
## Stages: "caret" (the writer's cursor on its way across the page), "struck" (a thing crossed out, the query in the
## margin; the HUD kept, so Use says Stet), "stet" (a friend said stet: the line turned to dots), "revised" (nobody
## did: the second thought stands in its place), "linger" (you and a friend standing still, written in together),
## "past" (you walked on: the sentence in the past tense, fading), "words" (a loose word by the path), "write" (out in
## the Unwritten: a word just written, and others already become what they name).

const GF_ID := "19191919-1919-1919-1919-191919191919"
const LOOK := { "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "moss", "hair_color": "wheat", "skin_tone": "umber" } }
const CYCLE := 4909000

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _shot_taken := false
var _spec: Dictionary
var _now := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["caret", "struck", "stet", "revised", "linger", "past", "words", "write"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/glyphfall.json")
		net.prime_world_spec(GF_ID, _spec)
		router.current_world = GF_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", GF_ID)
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
		_world._companion._brain.get_self().bond = 0.7
		var net := root.get_node("/root/Net")
		net._my_id = "me"
		net._my_name = "Mossy Wren"
		var gf = _gf()
		gf.clock_ms = func() -> int: return _now
		_next()
		return false
	var t := _frames - _start
	if t == 90 and not _shot_taken:
		_shot(String(_stages[_at]))
	if t > 100:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _gf():
	for d in _world._kit_dirs:
		if d.has_method("on_written"):
			return d
	return null


func _ui(on: bool) -> void:
	for n in ["DebugOverlay", "UI"]:
		var layer := _world.get_node_or_null(n) as CanvasLayer
		if layer != null:
			layer.visible = on and n == "UI"


func _stand(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = c



func _next() -> void:
	_at += 1
	_start = _frames
	_shot_taken = false
	_ui(false)
	var gf = _gf()
	var rev: Dictionary = _spec["glyphfall"]["revise"]
	var p := int(rev["period_s"]) * 1000
	var th: Dictionary = gf._thing_of(CYCLE)
	match String(_stages[_at]):
		"caret":
			_now = (CYCLE + 1) * p + 30000
			var a: Dictionary = gf._thing_of(CYCLE)
			var b: Dictionary = gf._thing_of(CYCLE + 1)
			var c := GfWriter.caret_at(_now, rev, a["pos"], b["pos"], Vector2(28, -30))
			_stand(c + Vector2(-50, 50), c + Vector2(-70, 60))
		"struck":
			_ui(true)
			_now = CYCLE * p + 80000
			_stand(th["pos"] + Vector2(-24, 26), th["pos"] + Vector2(-50, 34))
		"stet":
			_now = CYCLE * p + 200000
			gf.on_stetted(CYCLE, "peer-x", "Quiet Heron")
			_stand(th["pos"] + Vector2(-30, 34), th["pos"] + Vector2(-56, 40))
		"revised":
			gf._stets.erase(CYCLE)
			gf._rev_keys.erase(CYCLE)
			_now = CYCLE * p + 2 * p + 30000
			_stand(th["pos"] + Vector2(-30, 34), th["pos"] + Vector2(-56, 40))
		"linger":
			_now = CYCLE * p + 2 * p + 30000
			gf._linger["still_s"] = 0.3
			gf._linger["type_rate"] = 400.0
			var at := Vector2(-160, 780)
			_peer_at(at + Vector2(40, 0))
			_stand(at, at + Vector2(-22, 14))
		"past":
			# both walk on (the friend leaves): the sentence turns to the past tense and starts to fade
			gf._linger["still_s"] = 60.0
			_drop_peer()
			_world._player.position += Vector2(120, 90)
		"words":
			_drop_peer()
			for q in _spec["pickups"]:
				var w := WorldData.to_vec2(q["position"])
				if w.y > 300.0 and w.x > -400.0:
					_stand(w + Vector2(-30, 26), w + Vector2(-56, 34))
					break
		"write":
			var wcfg: Dictionary = _spec["glyphfall"]["write"]
			var life := int(wcfg["life_s"]) * 1000
			var base := Vector2(1240, -760)
			var cell := Vector2i(floori(base.x / 8.0), floori(base.y / 12.0))
			gf.on_written(cell.x, cell.y, "gf_word_blossom", "me", "Mossy Wren", life - 900, life)
			gf.on_written(cell.x - 9, cell.y - 4, "gf_word_tree", "peer-x", "Quiet Heron", life - 60000, life)
			gf.on_written(cell.x + 8, cell.y - 6, "gf_word_pine", "peer-x", "Quiet Heron", life - 90000, life)
			gf.on_written(cell.x - 6, cell.y + 4, "gf_word_bench", "peer-y", "Tall Fern", life - 30000, life)
			gf.on_written(cell.x + 7, cell.y + 3, "gf_word_lamp", "peer-y", "Tall Fern", life - 40000, life)
			gf.on_written(cell.x + 2, cell.y + 7, "gf_word_flowers", "peer-y", "Tall Fern", life - 20000, life)
			_stand(base + Vector2(-10, 30), base + Vector2(-36, 38))


func _peer_at(at: Vector2) -> void:
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": LOOK.duplicate(true) })
	pd._peer_names[pid] = "Quiet Heron"
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	if pair.get("companion") != null:
		pair["companion"].position = at + Vector2(26, 12)
		pair["companion"].set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _drop_peer() -> void:
	var pd = _world._presence_dir
	for pid in pd._remote_pairs.keys():
		pd._on_peer_left(pid)


func _shot(tag: String) -> void:
	_shot_taken = true
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/glyphfall_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
