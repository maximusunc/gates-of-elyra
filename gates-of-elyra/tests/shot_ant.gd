extends SceneTree
## A first look at Thimblewick as an ant would see it, before any of it goes in the world: the live fixture, patched here.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --resolution 1280x720 --script tests/shot_ant.gd -- <folder> <x> <y> [walk=dx,dy] [frames=N] [every=2] [noeye] [shot=name]
const ID := "13131313-1313-1313-1313-131313131313"
const ART := "res://assets/sprites/ant/"
var f := 0
var w: Node
var a: PackedStringArray
var opt := {}
var n := 0


static func patched() -> Dictionary:
	var spec: Dictionary = WorldData.load_json("res://tests/world_fixtures/thimblewick.json")
	var ents: Dictionary = spec["art"]["entities"]
	var kinds := { "tree": ["grass0", "grass1", "grass2"], "grass": ["grass0", "grass1", "grass2"], "clover": ["clover0", "clover1"], "daisy": ["daisy"], "poppy": ["poppy"], "cosmos": ["cosmos"],
		"dandelion": ["dandelion"], "foxglove": ["foxglove"], "bluebell": ["bluebell"], "great_tree": ["great_gold", "great_ember"], "picket": ["picket0", "picket1", "picket2", "picket0", "picket1", "picket_lean"], "cup": ["cup"], "dew": ["dew"] }
	for k in kinds:
		var e := { "render": "sprite", "sway": 0.0 if k in ["picket", "cup", "dew"] else 1.0, "foot": 7.0 if k in ["tree", "grass"] else 4.0, "mipmaps": true, "variants": [] }
		for v in kinds[k]:
			e["variants"].append({ "sprite": ART + v + "@3x.png" })
		if k == "cup":
			e["foot"] = 26.0
		ents[k] = e
	ents["ambient_life"] = { "butterflies": { "count": 0 } }
	ents["ground"] = { "render": "ant" }
	ents.erase("understory")
	ents["understory"] = { "density": 0.0 }
	spec["art"]["actor_look"] = { "ant": {} }
	var trees: Array = spec["trees"]
	for p in spec["props"]:
		if String(p["type"]) == "dewdrop":
			trees.append([p["position"][0], p["position"][1], "dew"])
	spec["props"] = []
	spec["pickups"] = []
	spec["trees"] = trees.filter(func(t: Array) -> bool: return not _open(WorldData.to_vec2(t)) or String(t[2]) == "picket")
	trees = spec["trees"]
	trees.append([0, 196, "cup"])
	# more grass: at this size it's a forest
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 900:
		var at := Vector2(r.randf_range(-1560, 1560), r.randf_range(-1160, 1160))
		if _open(at) or absf(at.y + 700.0) < 26.0 or AntGround.off_path(at, spec["paths"]) < 34.0:
			continue
		trees.append([at.x, at.y, ["grass", "grass", "grass", "clover", "dew"][r.randi() % 5]])
	spec["atmosphere"] = { "day_tint": [1, 1, 1], "vignette": { "strength": 0.0 }, "wind": { "strength": 2.2, "speed": 0.8 } }
	spec["view"] = { "projection": "perspective", "shader": "res://assets/ant_view.gdshader", "camera": { "height": 46, "back": 176, "pitch_deg": 0, "shift": 84, "far": 900 },
		"linger_camera": { "height": 40, "back": 160, "pitch_deg": 0, "shift": 88, "far": 900 }, "sky": {}, "backdrop": {}, "faded": 0.0, "near_fade": [2.1, 2.5] }
	return spec


## The two places looked at: open ground before the cup, and along the foot of the fence.
static func _open(p: Vector2) -> bool:
	return p.distance_to(Vector2(0, 150)) < 200.0 or (absf(p.x + 20.0) < 95.0 and p.y > 100.0 and p.y < 640.0) or (p.y < -610.0 and p.y > -700.0) or (absf(p.x - 150.0) < 70.0 and p.y < -480.0 and p.y > -700.0)


func _process(_d: float) -> bool:
	f += 1
	if w == null:
		a = OS.get_cmdline_user_args()
		for s in a.slice(3):
			var kv := s.split("=")
			opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
		var net := root.get_node("/root/Net")
		var router := root.get_node("/root/WorldRouter")
		net.prime_world_spec(ID, patched())
		router.current_world = ID
		router.arrival_portal_id = ""
		w = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(w)
		net.emit_signal("world_spec_unchanged", ID)
		return false
	paused = false
	if f == 50:
		for nm in ["UI", "DebugOverlay"]:
			(w.get_node(nm) as CanvasLayer).visible = false
		w._companion.mark_met(0.0)
		w._companion._brain.get_self().bond = 1.0
		w._player.position = Vector2(float(a[1]), float(a[2]))
		w._companion.position = w._player.position + Vector2(30, -14)
		w._camera.snap_to(w._player.position)
		AntGround.dress(w._perspective, patched())
		if not opt.has("noeye"):
			w.add_child(AntGround.eye())
			w.move_child(w.get_node("AntEye"), w.get_node("Vignette").get_index())
		var scent := ScentTrail.new()
		scent.view = w._perspective
		w._perspective.ground_layer().add_child(scent)
		scent.follow(w._player, Color(1.0, 0.45, 0.78))
		scent.follow(w._companion, Color(1.0, 0.80, 0.35))
	var from := 60
	var frames := int(opt.get("frames", "150"))
	var way := String(opt.get("walk", "")) if f == from else ""
	if opt.has("turn") and f == from + int(String(opt["turn"]).split(":")[0]):      # turn=<frame>:dx,dy
		way = String(opt["turn"]).split(":")[1]
	if way != "":
		var d: PackedStringArray = way.split(",")
		var v := Vector2(float(d[0]), float(d[1]))
		for k in [["ui_right", v.x], ["ui_left", -v.x], ["ui_down", v.y], ["ui_up", -v.y]]:
			Input.action_release(k[0])
			if k[1] > 0.0:
				Input.action_press(k[0], k[1])
	if opt.has("every") and f >= from + int(opt.get("skip", "60")) and (f - from) % int(opt["every"]) == 0:
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [a[0], n], 0.95)
		n += 1
	if f == from + 60 + frames:
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], opt.get("shot", "ant")])
		quit()
		return true
	return false
