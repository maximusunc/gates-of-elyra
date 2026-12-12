extends SceneTree
## Dev tool: screenshots of the companion's animal in each small act, in a real world, to LOOK at it.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path gates-of-elyra --resolution 1280x720 \
##     --script res://tests/shot_poses.gd -- <out_dir> [fixture] [species] [variant]
## It stops the companion's mind, stands it beside you, and saves one picture per (act, facing):
## poses_<species>_<n>.png. tools/pixelart previews show the art alone; this shows it in the game.

const SHOTS := [
	["", Vector2.RIGHT], ["sit", Vector2.RIGHT], ["sniff", Vector2.RIGHT], ["stretch", Vector2.RIGHT], ["lie", Vector2.RIGHT],
	["", Vector2(1, 1)], ["sit", Vector2(1, 1)], ["sniff", Vector2(1, 1)], ["stretch", Vector2(1, 1)], ["lie", Vector2(1, 1)],
	["", Vector2.DOWN], ["sit", Vector2.DOWN], ["sniff", Vector2.DOWN], ["stretch", Vector2.DOWN], ["lie", Vector2.DOWN],
	["", Vector2(1, -1)], ["sit", Vector2(1, -1)], ["sniff", Vector2(1, -1)], ["stretch", Vector2(1, -1)], ["lie", Vector2(1, -1)],
	["", Vector2.UP], ["sit", Vector2.UP], ["sniff", Vector2.UP], ["stretch", Vector2.UP], ["lie", Vector2.UP],
	["", Vector2.LEFT], ["sit", Vector2.LEFT],
]

var _world: Node
var _frames := 0
var _out := "user://"
var _fixture := "vale"
var _species := "fox"
var _variant := 0
var _at := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			_out = args[0]
		if args.size() > 1:
			_fixture = args[1]
		if args.size() > 2:
			_species = args[2]
		if args.size() > 3:
			_variant = int(args[3])
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		var id := "5407e5ee-0000-4000-8000-000000000001"
		net.prime_world_spec(id, WorldData.load_json("res://tests/world_fixtures/%s.json" % _fixture))
		router.current_world = id
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", id)
		paused = false
		return false
	paused = false
	if _frames < 120:
		return false
	var c = _world._companion
	if _frames == 120:
		for n in ["UI", "DebugOverlay"]:
			var layer := _world.get_node_or_null(n) as CanvasLayer
			if layer != null:
				layer.visible = false
		c.mark_met(1.0)
		c.visible = true
		c.set_process(false)
		c.set_physics_process(false)
		c._set_form(_species, _variant)
		c.position = _world._player.position + Vector2(-34, 6)
		c.velocity = Vector2.ZERO
	var t := (_frames - 120) % 8
	if t == 0:
		_at += 1
		if _at >= SHOTS.size():
			quit(0)
			return true
		c._pose.pose = String(SHOTS[_at][0])
		c._pose.held = 0.6
		c._look_dir = (SHOTS[_at][1] as Vector2).normalized()
		c._rest_vis = 0.0
		c.queue_redraw()
	if t == 5:
		_shot()
	return false


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/poses_%s_%02d.png" % [_out, _species, _at]
	img.save_png(path)
	print("SHOT saved ", path)
