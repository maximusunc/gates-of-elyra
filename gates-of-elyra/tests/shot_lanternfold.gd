extends SceneTree
## Dev tool: screenshots of LANTERNFOLD's "living by the lantern" pieces (docs/worlds/lanternfold.md), to LOOK at them.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_lanternfold.gd -- <out_dir> [stage ...]
## Stages: "bill" (tonight's part, a pale gap on the cliff, your companion in the right shape nearly on it), "played"
## (the part played: inked in, confetti falling), "kept" (shadows kept on the cliff: yours and your companion's, a friend's,
## one sinking back), "slide" (a paper whale's giant shadow sailing across), "meet" (you by the cliff, a friend by the
## lantern, your shadows touching and a paper heart), "cart" (the puppeteer's cart with offcuts lying about),
## "bird" (the paper bird waiting on the door's threshold), "stump" (two trees felled by the landing, one still falling to scraps).

const LF_ID := "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee"
const LOOK := { "hair": "long", "top": "tee", "top_color": "#6f8a4a", "hair_color": "#e3cf9a", "skin": "#8a5a3c" }

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _spec: Dictionary
var _fall: Node2D           # the tree that comes down in "stump"


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["bill", "played", "kept", "slide", "meet", "cart"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		_spec = WorldData.load_json("res://tests/world_fixtures/lanternfold.json")
		net.prime_world_spec(LF_ID, _spec)
		router.current_world = LF_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LF_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		for n in ["DebugOverlay", "UI"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		root.get_node("/root/Net")._my_id = "me"
		_world._secret_dir.get_node("ShadowDirector").set_found()
		_lf().send_world = func(_e: String, _p: Dictionary) -> void: pass
		_lf().send_find = func(_k: String, _s: int) -> void: pass
		_next()
		return false
	var t := _frames - _start
	var stage := String(_stages[_at])
	if stage in ["bill", "played"]:
		_hold_companion()
	if stage == "meet" and t == 108:
		var lf = _lf()
		var cs: Array = lf._casters()
		var done := false
		for i in cs.size():
			for j in range(i + 1, cs.size()):
				if not done and LfStage.meeting(cs[i], cs[j]):
					lf._on_meet(cs[i], cs[j])
					done = true
		print("meet: casters %d, met %s" % [cs.size(), done])
	if stage == "stump" and t == 70:
		_fall.fell()
	if t == 120:
		_shot(stage)
	if t == 124:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _lf() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("bill_info"):
			return d
	return null


var _hold_at := Vector2.ZERO


func _hold_companion() -> void:
	var c: CompanionView = _world._companion
	c.position = _hold_at
	c.velocity = Vector2.ZERO


func _stand(at: Vector2, comp: Vector2) -> void:
	_world._player.position = at
	_world._companion.position = comp
	_hold_at = comp


func _next() -> void:
	_at += 1
	_start = _frames
	var lf = _lf()
	lf._look_round()
	var info: Dictionary = lf.bill_info()
	var spot: Vector2 = info.get("spot", Vector2.ZERO)
	var plays: Array = _spec["lanternfold"]["bill"]["plays"]
	var species := String(plays[maxi(0, int(info["play"]))]["species"])
	match String(_stages[_at]):
		"bill":
			_world._companion._set_form(species, 0)
			_stand(Vector2(spot.x - 50, spot.y + 40), spot + Vector2(22, 10))
		"played":
			_world._companion._set_form(species, 0)
			_stand(Vector2(spot.x + 40, spot.y + 50), spot)
			lf._fill(true)
		"kept":
			_world._companion._set_form("cat", 0)
			_stand(Vector2(60, -860), Vector2(80, -850))
			var now := 900000
			lf.add_kept({ "id": "me:1", "by": "me", "x": -40.0, "s": 2.0, "f": 1, "sp": "fox", "cx": -6.0, "cs": 2.2, "cf": -1, "left_ms": now, "life_ms": now })
			lf.add_kept({ "id": "gone:1", "by": "gone", "x": 120.0, "s": 1.4, "f": -1, "sp": "rabbit", "cx": 150.0, "cs": 1.5, "cf": -1, "left_ms": now, "life_ms": now })
			lf.add_kept({ "id": "gone:2", "by": "gone2", "x": -150.0, "s": 1.6, "f": 1, "sp": "", "cx": 0.0, "cs": 1.0, "cf": 1, "left_ms": 150000, "life_ms": now })
		"slide":
			_stand(Vector2(-40, -860), Vector2(-60, -850))
			lf.start_slide("lf_cut_whale", 1, 26000, 45000)
		"meet":
			_world._companion._set_form("wolf", 0)
			_stand(Vector2(-30, -940), Vector2(-150, -930))
			_peer_at(Vector2(-2.9, -860))
		"cart":
			var cart: Vector2 = WorldData.to_vec2(_spec["props"].filter(func(p): return p["id"] == "puppeteer_cart")[0]["position"])
			_stand(cart + Vector2(30, 34), cart + Vector2(56, 40))


		"bird":
			_stand(Vector2(150, -905), Vector2(100, -900))
			_world._secret_dir._reveal("")
		"stump":
			_stand(Vector2(-900, 700), Vector2(-920, 710))
			var near := []
			for i in (_spec["trees"] as Array).size():
				near.append([WorldData.to_vec2(_spec["trees"][i]).distance_to(Vector2(-900, 700)), i])
			near.sort()
			_world._scenery.spec_tree(near[0][1]).set_felled_now()
			_world._scenery.spec_tree(near[1][1]).set_felled_now()
			_fall = _world._scenery.spec_tree(near[2][1])


func _peer_at(at: Vector2) -> void:
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.DOWN, "c": at + Vector2(90, 30), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "look": LOOK.duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.DOWN)
	pair["companion"].position = at + Vector2(90, 30)
	pair["companion"].set_remote_state(at + Vector2(90, 30), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/lanternfold_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
