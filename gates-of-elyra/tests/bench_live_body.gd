extends SceneTree
## Dev tool: what the companion drawn live (LiveBody) costs the CPU, in microseconds. Works headless; the drawing itself is
## the graphics chip's, a few dozen pixels a side.
##   godot --headless --path gates-of-elyra --script res://tests/bench_live_body.gd [-- <kind>]
## A pose is worked out 12 times a second (16 walking), whatever the frame rate; a new picture is only asked for when it
## has moved. The web build runs GDScript several times slower than a desktop: multiply by about five.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0] if args.size() > 0 else "fox"
	var cfg: Dictionary = WorldData.load_json("res://data/companion.json").get("live_body", {})
	var t := Time.get_ticks_usec()
	var rig := LiveRig.make(kind)
	var first := Time.get_ticks_usec() - t
	t = Time.get_ticks_usec()
	LiveRig.make(kind).free()
	print("%s: readied in %.1f ms the first time in a session, %.1f ms in every world after that" % [kind, first / 1000.0, (Time.get_ticks_usec() - t) / 1000.0])
	var pose := LivePose.new(cfg, 3)
	var walking := { "behavior": "follow", "velocity": Vector2(70, 20), "look": Vector2(10, 40), "you": Vector2(10, 40), "at_you": true, "mood": Vector3(0.1, 0.1, 0.0) }
	var standing := { "behavior": "want", "look": Vector2(10, 40), "you": Vector2(10, 40), "at_you": true, "mood": Vector3(0.1, 0.1, 0.0) }
	for facts: Dictionary in [walking, standing]:
		var dt := 1.0 / 16.0 if facts == walking else 1.0 / 12.0
		var think := 0
		var bones := 0
		var pictures := 0
		for i in 4000:
			t = Time.get_ticks_usec()
			var moved := pose.update(dt, facts)
			think += Time.get_ticks_usec() - t
			if moved:
				pictures += 1
				t = Time.get_ticks_usec()
				rig._pose(pose.dials, pose.stride, pose.frame)
				bones += Time.get_ticks_usec() - t
		print("%s: %.0f us to work out a pose, %.0f us to set its bones; %.1f new pictures a second" % ["walking" if facts == walking else "standing", think / 4000.0, bones / maxf(1.0, pictures), pictures / (4000.0 * dt)])
	rig.free()
	quit()
