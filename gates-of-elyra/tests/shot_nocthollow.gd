extends SceneTree
## Dev tool: screenshots of LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md), to LOOK at it. Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_nocthollow.gd -- <out_dir> [stage ...]
## Saved at the game's own 640x360 (it draws at that size and scales up), so they stay small.
## Stages: "answer" (you touch a bloom in the meadow and a friend touches another; the answers run out and meet in
## gold), "far" (a friend's light far off, a glint at the edge of the view), "star_fall" (a star crossing the sky),
## "star" (the fallen star lying in the moss, your companion delighted by it), "remember" (standing still, the way you
## and your companion came lit up again), "bright" (a bright night on the Mere), "snails" (lanternsnails' shimmer).

const NOCTHOLLOW_ID := "66666666-6666-6666-6666-666666666666"
const PERIOD_MS := 360000
const LOOKS := [
	{ "equipped": { "outfit": "base:tank", "hair": "base:hair_long" }, "colors": { "top_color": "clay", "hair_color": "wheat", "skin_tone": "umber" } },
]

var _world: Node
var _frames := 0
var _out := "user://"
var _stages: Array = []
var _at := -1
var _start := 0
var _mark := -1.0      # the director's clock when this stage's moment began
var _shot_at := -1.0   # ...and how long after it to take the picture
var _taken := false
var _walk: Array = []


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		for i in range(1, args.size()):
			_stages.append(String(args[i]))
		if _stages.is_empty():
			_stages = ["answer", "far", "star_fall", "star", "remember", "bright", "snails"]
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(NOCTHOLLOW_ID, WorldData.load_json("res://tests/world_fixtures/nocthollow.json"))
		router.current_world = NOCTHOLLOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", NOCTHOLLOW_ID)
		paused = false
		return false
	paused = false
	var gate := _world.get_node_or_null("UI/Lobby") as CanvasItem
	if gate != null and gate.visible:
		gate.visible = false
	if _frames < 100:
		return false
	if _frames == 100:
		var layer := _world.get_node_or_null("DebugOverlay") as CanvasLayer
		if layer != null:
			layer.visible = false
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_own().send_world = func(_e: String, _p: Dictionary) -> void: pass
		_next()
		return false
	var t := _frames - _start
	var own = _own()
	var stage := String(_stages[_at])
	if t == 120:
		_begin(stage)
	if stage == "remember" and t < 120 and not _walk.is_empty():
		var k := clampi(t, 0, _walk.size() - 1)
		_world._player.position = _walk[k]
	if _mark >= 0.0 and not _taken and own._clock - _mark >= _shot_at:
		_taken = true
		_shot(stage)
	if _taken and own._clock - _mark >= _shot_at + 0.3:
		if _at + 1 >= _stages.size():
			quit(0)
			return true
		_next()
	return false


func _own():
	for d in _world._kit_dirs:
		if (d.get_script() as Script).resource_path.ends_with("mechanics/worlds/nocthollow.gd"):
			return d
	return null


func _next() -> void:
	_at += 1
	_start = _frames
	_mark = -1.0
	_taken = false
	_walk = []
	var net := root.get_node("/root/Net")
	net._my_id = "me"
	_world.show_hint("")
	for pid in _world._presence_dir._remote_pairs.keys():
		_world._presence_dir._on_peer_left(pid)
	var own = _own()
	var rp: NhRipples = own.ripples()
	match String(_stages[_at]):
		"answer", "snails":
			var b := _meadow_bloom()
			_world._player.position = rp.point(b) + Vector2(-6, 22)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = rp.point(b) + Vector2(-34, 26)
			if String(_stages[_at]) == "answer":
				_peer_at(rp.point(_partner(b)) + Vector2(10, 20))
		"far":
			_world._player.position = Vector2(60, 1060)
			_world._companion.position = Vector2(30, 1074)
		"star_fall", "star":
			var now: int = net.server_unix_ms()
			var next := (now / PERIOD_MS + 1) * PERIOD_MS
			net._clock_offset_ms += float(next - 1500 - now)   # the next star falls a moment from now
			var s := NhSky.star_at(next + 1000, _world._world_data["nh"]["starfall"])
			var at: Vector2 = s["pos"]
			if String(_stages[_at]) == "star":
				_world._player.position = at + Vector2(-46, 26)
				_world._companion.position = at + Vector2(-22, 34)
			else:
				_world._player.position = at + Vector2(-180, 150)
				_world._companion.position = at + Vector2(-206, 160)
		"remember":
			var from := Vector2(1080, 960)
			for k in 120:
				_walk.append(from + Vector2(-k * 4.0, sin(k * 0.06) * 60.0 - k * 1.2))
			_world._player.position = _walk[0]
			_world._companion.position = _walk[0] + Vector2(20, 14)
		"bright":
			own.set_bright(true)
			_world._player.position = Vector2(90, -250)
			_world._player.look_toward(Vector2.UP)
			_world._companion.position = Vector2(126, -268)


func _begin(stage: String) -> void:
	var own = _own()
	_mark = own._clock
	var rp: NhRipples = own.ripples()
	match stage:
		"answer":
			var b := _meadow_bloom()
			_world._world_art.flare_interactable(own.bloom_render_index(b))
			own.answer_from(b)
			var c := _partner(b)
			own._on_prop_flared(_bloom_id(c))
			_world._world_art.flare_interactable(own.bloom_render_index(c))
			_shot_at = 1.35
		"far":
			own._far_at = -1000.0
			own._on_prop_flared("wood_ring")
			_shot_at = 0.9
		"star_fall":
			_shot_at = 1.9
		"star":
			_shot_at = 3.0
		"remember":
			own.remember_way()
			_shot_at = 1.2
		"bright":
			_shot_at = 2.0
		"snails":
			var b := _meadow_bloom()
			var base := rp.point(b) + Vector2(40, -20)
			for k in 40:
				own._snail_trails.note("a", base + Vector2(k * 3.0, sin(k * 0.2) * 10.0), own._clock - (40 - k) * 0.35)
				own._snail_trails.note("b", base + Vector2(-60 - k * 2.0, 40 + k * 2.0), own._clock - (40 - k) * 0.35)
			_shot_at = 0.6


func _meadow_bloom() -> int:
	var rp: NhRipples = _own().ripples()
	var best := -1
	var most := 0
	for b in rp.size():
		if rp.point(b).x < 700.0:
			continue
		var c := 0
		for j in rp.size():
			if rp.point(j).distance_to(rp.point(b)) < 190.0:
				c += 1
		if c > most:
			most = c
			best = b
	return best


## A bloom 150..190 px from `b`, for the friend.
func _partner(b: int) -> int:
	var rp: NhRipples = _own().ripples()
	for j in rp.size():
		var d := rp.point(j).distance_to(rp.point(b))
		if d > 150.0 and d < 190.0 and rp.point(j).x > rp.point(b).x:
			return j
	return b


func _bloom_id(b: int) -> String:
	for e in _world._interactables:
		if _own().bloom_of(String(e.get("id", ""))) == b:
			return String(e["id"])
	return ""


func _peer_at(at: Vector2) -> void:
	var pid := "peer-1"
	var pd = _world._presence_dir
	pd._on_peer_joined(pid)
	var net := root.get_node("/root/Net")
	net.emit_signal("state_received", pid, { "p": at, "pf": Vector2.UP, "c": at + Vector2(26, 12), "cl": Vector2.DOWN })
	pd.flush_puppets()
	pd._apply_remote_identity(pid, { "appearance": (LOOKS[0] as Dictionary).duplicate(true) })
	var pair: Dictionary = pd._remote_pairs[pid]
	pair["player"].position = at
	pair["player"].set_remote_state(at, Vector2.UP)
	var rc = pair.get("companion")
	if rc != null:
		rc.position = at + Vector2(26, 12)
		rc.set_remote_state(at + Vector2(26, 12), Vector2.DOWN)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path)
