extends SceneTree
## Dev tool: screenshots of Farmeadow's "living in the meadow" pieces (docs/worlds/farmeadow.md), in the real
## perspective view. Needs a real renderer (not --headless), e.g.:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_farmeadow.gd -- <out_dir> [scene ...]
## Scenes: kites kites_far mills mills_lull hay hay_found keep door. Default: all of them.

const FARMEADOW_ID := "15151515-1515-1515-1515-151515151515"

var _world: Node
var _net: Node
var _frames := 0
var _out := "user://"
var _scenes: Array = []
var _at := 0
var _scene_frame := 0
var _quit_at := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		_scenes = args.slice(1) if args.size() > 1 else ["kites", "kites_far", "mills", "mills_lull", "hay", "hay_found", "keep", "door"]
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(FARMEADOW_ID, WorldData.load_json("res://tests/world_fixtures/farmeadow.json"))
		router.current_world = FARMEADOW_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", FARMEADOW_ID)
		paused = false
		return false
	paused = false
	if _frames == _quit_at:
		quit(0)
		return true
	if _frames < 120 or _quit_at > 0:
		return false
	if _frames == 120:
		_hide_ui()
		if not _world._companion.is_met():
			_world._companion.mark_met(0.0)
		_world._companion._brain.get_self().bond = 1.0
		_net._my_id = "me"
		_fm().send_world = func(_e: String, _p: Dictionary) -> void: pass
		_scene_frame = 0
		return false
	if _at >= _scenes.size():
		_quit_at = _frames + 5
		return false
	_scene_frame += 1
	var done := _run(String(_scenes[_at]), _scene_frame)
	if done:
		_at += 1
		_scene_frame = 0
	return false


func _fm():
	for d in _world._kit_dirs:
		if d.has_method("posts"):
			return d
	return null


func _place(pos: Vector2, yaw_deg: float, comp := Vector2.INF) -> void:
	var p: Node2D = _world._player
	p.position = pos
	p.velocity = Vector2.ZERO
	_world._companion.position = comp if comp != Vector2.INF else pos + Vector2(-24, 20).rotated(deg_to_rad(yaw_deg))
	var pv: PerspectiveView = _world._perspective
	pv.set_magnet(false)
	pv.rig.yaw = deg_to_rad(yaw_deg)
	pv.proj.center = pos


func _kites_up(posts: Array) -> void:
	for i in posts:
		_fm()._on_world_event("kite", { "post": i, "left_ms": 600000, "by": "friend%d" % i, "name": "Friend %d" % i, "fresh": true })


## One scene, frame `f` of it. True when it's done.
func _run(scene: String, f: int) -> bool:
	match scene:
		"kites":
			if f == 1:
				_fm().debug_set_time_ms(1764932400000)
				_kites_up([0, 2, 3])
				_place(Vector2(1010, -300), 70.0)
			elif f == 90:
				_shot(scene)
				return true
		"kites_far":
			if f == 1:
				_kites_up([0, 1, 2, 3, 4])
				_place(Vector2(40, 1000), 37.0)
			elif f == 90:
				_shot(scene)
				return true
		"mills":
			if f == 1:
				_place(Vector2(760, -120), 36.0)
			elif f == 90:
				_shot(scene)
				return true
		"mills_lull":
			if f == 1:
				# the next lull on the shared clock
				var cfg: Dictionary = WorldData.load_json("res://tests/world_fixtures/farmeadow.json")["farmeadow"]["wind"]
				var t: int = _net.server_unix_ms()
				while HzMeadow.lull_factor(t, cfg) > 0.08:
					t += 5000
				_fm().debug_set_time_ms(t)
				_place(Vector2(1180, -460), 290.0)
			elif f == 90:
				_shot(scene)
				return true
		"hay":
			if f == 1:
				_place(Vector2(480, 640), 0.0)
			elif f == 10:
				_fm().start_hide()
			elif f == 300:
				_shot(scene)
				return true
		"hay_found":
			if f == 1:
				var spot: Vector2 = _fm().hide_target().get("spot", Vector2(480, 400))
				_place(spot + Vector2(-60, 50), rad_to_deg(atan2(60, -50)) - 0.0, _world._companion.position)
			elif f == 60:
				_shot(scene)
				return true
		"keep":
			if f == 1:
				var seats: SeatLogic = PlayerView.seats
				var i := seats.index_of("hz_keep_step_1")
				var s := seats.seat(i)
				_place(s["at"], 0.0, s["at"] + Vector2(20, 8))
				_world._player.sit(s["at"], s["off"])
			elif f == 240:
				_shot(scene)
				return true
		"door":
			if f == 1:
				_world._player.stand_up()
				_fm()._on_world_event("walked", { "by": "x", "name": "Quiet Fern", "names": ["Mossy Wren", "Quiet Fern"] })
				_place(Vector2(60, -1700), 350.0)
			elif f == 90:
				_shot(scene)
				return true
		_:
			return true
	return false


func _hide_ui() -> void:
	var ui := _world.get_node_or_null("UI") as CanvasLayer
	if ui != null:
		ui.visible = false
	var dbg := _world.get_node_or_null("DebugOverlay") as CanvasLayer
	if dbg != null:
		dbg.visible = false


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/farmeadow_%s.png" % [_out, tag]
	img.save_png(path)
	print("SHOT saved ", path, " wind ", _fm().wind())
