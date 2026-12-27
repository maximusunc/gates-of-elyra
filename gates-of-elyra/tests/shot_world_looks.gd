extends SceneTree
## Dev tool: one player drawn as every world that redraws its visitors draws them, side by side, without loading the worlds:
## a row a world (its spec's art.actor_look), and across: standing five ways, running three, walking left, holding, sat facing
## us and to the side, lying across and lying seen from above; then someone much shorter in another look. At 3x. Needs a real
## renderer. With `animals` for the style, the five animals instead: each standing facing us and to the side, and moving:
##   xvfb-run -a -s "-screen 0 640x480x24" godot --path gates-of-elyra --script res://tests/shot_world_looks.gd -- <out_dir> [style | animals] [world,world...]

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ZOOM := 3.0
var worlds := ["", "clickton", "underroot", "steamhollow", "drifthallow", "stillglass", "ebbmere", "hollowsong", "ohmstead", "glintwold",
		"glyphfall", "nocthollow", "bobbledown", "lingerlong"]
const DARK := ["underroot", "ohmstead", "glyphfall", "nocthollow"]
const LOOK := {"glasses": "#2f2a2a", "scarf": "#d9a441"}
const OTHER := {"kind": "critter", "height": 0.85, "top": "overalls", "top_color": "#3f8c86"}
const ACROSS := 40
const DOWN := 52

var _out := "user://"
var _style := "soft"
var _vp: SubViewport
var _frames := 0
var _settle := 0
var _pals: Array[PalView] = []
var _players := []      # [player, at, what to do]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_style = args[1]
	if args.size() > 2:
		worlds = Array(args[2].split(","))
	var poses := []
	for f in [Vector2.DOWN, Vector2(1, 1), Vector2.RIGHT, Vector2(1, -1), Vector2.UP]:
		poses.append({"facing": f})
	for f in [Vector2.DOWN, Vector2(1, 1), Vector2.RIGHT]:
		poses.append({"facing": f, "speed": 100.0})
	poses.append({"facing": Vector2.LEFT, "speed": 25.0})
	poses.append({"facing": Vector2.DOWN, "hold": true})
	var spec := []
	for seat in [["sit", [0, 1]], ["sit", [1, 0]], ["lie", [1, 0]], ["lie", [0, -1]]]:
		poses.append({"seat": spec.size()})
		spec.append({"pose": seat[0], "face": seat[1]})
	poses.append({"facing": Vector2.DOWN, "look": OTHER})
	poses.append({"facing": Vector2.RIGHT, "speed": 100.0, "look": OTHER})
	_vp = SubViewport.new()
	_vp.size = Vector2i((16 if _style == "animals" else poses.size()) * ACROSS + 20, worlds.size() * DOWN) * int(ZOOM)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var world := Node2D.new()
	world.scale = Vector2(ZOOM, ZOOM)
	_vp.add_child(world)
	var all_seats := []
	for i in worlds.size():
		var bg := ColorRect.new()
		bg.color = Color(0.07, 0.07, 0.1) if worlds[i] in DARK else Color(0.72, 0.8, 0.66)
		bg.position = Vector2(0, i * DOWN)
		bg.size = Vector2(_vp.size.x, DOWN)
		world.add_child(bg)
		for s in spec.size():
			var one: Dictionary = spec[s].duplicate()
			var x := 0
			for j in poses.size():
				if poses[j].get("seat", -1) == s:
					x = j
			one["at"] = [24 + x * ACROSS, i * DOWN + 44]
			all_seats.append(one)
	PlayerView.seats = SeatLogic.new()
	for s in all_seats:
		PlayerView.seats.add(s)
	for i in worlds.size():
		var art := ArtStyle.load_style()
		if worlds[i] != "":
			art = ArtStyle.load_style("res://data/art.json", WorldData.load_json("res://tests/world_fixtures/%s.json" % worlds[i]).get("art", {}))
		if _style == "animals":
			_animals(art, world, i * DOWN + 44)
			continue
		for j in poses.size():
			var p := PLAYER_SCENE.instantiate() as PlayerView
			p.set_remote()
			var at := Vector2(24 + j * ACROSS, i * DOWN + 44)
			p.position = at
			p.set_remote_state(at, poses[j].get("facing", Vector2.DOWN))
			p.apply_look((poses[j].get("look", LOOK) as Dictionary).merged({"style": _style}))
			world.add_child(p)
			OtherworldLook.apply(p, art.actor_look())
			p.set_process(false)
			_players.append([p, poses[j]])


func _animals(art: ArtStyle, world: Node2D, down: float) -> void:
	var j := 0
	for sp in ["fox", "cat", "wolf", "rabbit", "bird"]:
		for pose in [[Vector2.DOWN, 0.0, 0], [Vector2(1, 1), 0.0, 1], [Vector2.RIGHT, 30.0, 0]]:
			var pal := PalView.new()
			pal.setup_species(sp, pose[2])
			pal.position = Vector2(24 + j * ACROSS, down)
			world.add_child(pal)
			OtherworldLook.apply(pal, art.actor_look())
			pal.set_process(false)
			pal._look = (pose[0] as Vector2).normalized()
			pal._speed = pose[1]
			_pals.append(pal)
			j += 1


func _process(_delta: float) -> bool:
	_frames += 1
	for pal in _pals:
		pal._time += 1.0 / 60.0
		pal.queue_redraw()
	for one in _players:
		var p: PlayerView = one[0]
		p._time += 1.0 / 60.0
		if not one[1].has("seat"):
			p._facing = (one[1]["facing"] as Vector2).normalized()
			p.velocity = p._facing * float(one[1].get("speed", 0.0))
			p._steady = p.velocity.length()
			p._holding = one[1].get("hold", false)
		p._redraw_if_pose_changed()
	if _frames < 10 or PlayerSheets.busy():
		return false
	_settle += 1
	if _settle < 60 or ScratchLook.busy():
		return false
	_vp.get_texture().get_image().save_png(_out.path_join("looks_%s%s.png" % [_style, "_" + worlds[0] if worlds.size() < 5 else ""]))
	print("SHOT saved ", _out.path_join("looks_%s%s.png" % [_style, "_" + worlds[0] if worlds.size() < 5 else ""]))
	return true
