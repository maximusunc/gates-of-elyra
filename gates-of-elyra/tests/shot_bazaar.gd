extends SceneTree
## Dev tool: screenshots of the Bazaar's "living in the market" (docs/worlds/bazaar.md), to LOOK at them. Needs a real
## renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_bazaar.gd -- <out_dir> [stage ...]
## Stages: "arrive" (where you come in), "lane" (stalls and their goods), "square" (the square and the fountain),
## "fresh" (one of today's fresh-in stalls), "talk" (market talk over a stallholder and a walker), "cry" (you've called
## out at a stall and a crowd has gathered), "pitch" (your things set out on a traveller's pitch, with the HUD),
## "rim" (sat on the fountain's rim).

const BAZAAR_ID := "33333333-3333-3333-3333-333333333333"

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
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
			_stages = ["arrive", "lane", "square", "fresh", "talk", "cry", "pitch", "rim"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(BAZAAR_ID, WorldData.load_json("res://tests/world_fixtures/bazaar.json"))
		router.current_world = BAZAAR_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", BAZAAR_ID)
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
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		var bz := _bz()
		if bz != null:
			bz.send_world = func(_e: String, _p: Dictionary) -> void: pass
		_next()
		return false
	var t := _frames - _start
	if t == 160:
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = _ui and n == "UI"
		_shot(String(_stages[_at]))
	if t == 172:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _bz() -> Node:
	return _world.get_node_or_null("Kit_bazaar")


func _place(p: Vector2, c: Vector2) -> void:
	_world._player.position = p
	_world._companion.position = c


func _next() -> void:
	_at += 1
	_start = _frames
	_ui = false
	var stage := String(_stages[_at])
	var bz := _bz()
	match stage:
		"arrive":
			_place(Vector2(955, 385), Vector2(925, 405))
		"lane":
			_place(Vector2(700, 385), Vector2(680, 400))
		"square":
			_place(Vector2(190, 60), Vector2(170, 80))
		"fresh":
			if bz != null and bz.has_method("debug_fresh_stall"):
				var at: Vector2 = bz.debug_fresh_stall()
				_place(at + Vector2(30, 60), at + Vector2(0, 50))
		"talk":
			_place(Vector2(780, 385), Vector2(760, 400))
			if bz != null and bz.has_method("debug_talk"):
				bz.debug_talk()
		"cry":
			if bz != null and bz.has_method("debug_cry"):
				var at2: Vector2 = bz.debug_cry()
				_place(at2 + Vector2(20, 64), at2 + Vector2(-14, 60))
		"pitch":
			_ui = true
			if bz != null and bz.has_method("debug_pitch"):
				var at3: Vector2 = bz.debug_pitch()
				_place(at3 + Vector2(10, 40), at3 + Vector2(-20, 36))
		"rim":
			if bz != null and bz.has_method("debug_rim"):
				bz.debug_rim()


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/bazaar_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
