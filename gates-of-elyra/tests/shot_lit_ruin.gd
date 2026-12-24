extends SceneTree
## Pictures of the Ruin painted by light (LitHalls), in the real world with the real walls, sconces and
## companions. Needs a renderer:
##   xvfb-run -a godot --path gates-of-elyra --resolution 1920x1080 --script res://tests/shot_lit_ruin.gd -- <out dir> [scene ...]
## Scenes are the keys of SCENES. Add `--pixel` to see the same spots in the pixel Ruin.

const ID := "world:the-ruin"
const SETTLE := 26
## where you stand, where your companion stands, its animal, and what is going on
const SCENES := {
	"wall": [[742, 262], [790, 276], "cat", { "lit": ["ru_sc_gal_sw"] }],
	"carry": [[860, 330], [900, 350], "fox", { "carry": true }],
	"procession": [[900, 456], [880, 504], "fox", { "lit": ["ru_sc_gal_n", "ru_sc_gal_ne"], "glow": true }],
	"rite": [[1330, 262], [1300, 262], "rabbit", { "lit": ["ru_sc_gal_ne"], "rite": true }],
	"cast": [[900, 450], [900, 520], "fox", { "lit": ["ru_sc_gal_sw", "ru_sc_gal_n", "ru_sc_gal_ne"], "cast": ["tall_elf", "round_bear", "dino", "alien", "afro_glasses", "grandpa"] }],
	"cast_b": [[1130, 470], [1130, 540], "cat", { "cast": ["robot", "horned", "braids", "mohawk", "fox_kid", "tall_elf"], "run": true, "settle": 200 }],
	"bench": [[-1984, -302], [-1950, -270], "cat", { "lit": ["ru_sc_sanctum"], "face": [0, -1], "settle": 150 }],
	"daylight": [[1130, 470], [1180, 500], "wolf", {}],
	"friends": [[900, 470], [940, 488], "fox", { "lit": ["ru_sc_gal_sw", "ru_sc_gal_n", "ru_sc_gal_ne"], "friends": true }],
	"arch": [[1200, 210], [1170, 240], "cat", {}],
	"threshold": [[60, 420], [100, 436], "fox", { "lit": ["ru_sc_thr"] }],
	"gate": [[390, 470], [350, 484], "fox", {}],
	"gate_open": [[480, 470], [440, 484], "fox", { "open": ["threshold_gate"] }],
	"plate": [[260, 390], [224, 352], "fox", { "open": ["threshold_gate"] }],
	"entrance": [[0, 990], [40, 1000], "fox", {}],
	"entrance_n": [[0, 850], [40, 870], "fox", {}],
	"side_room": [[-520, 500], [-480, 510], "cat", {}],
	"warren": [[1000, -120], [1040, -100], "rabbit", { "lit": ["ru_sc_warren"] }],
	"nooks": [[560, -60], [600, -40], "rabbit", {}],
	"nook_open": [[560, -60], [600, -40], "rabbit", { "open": ["warren_passage"] }],
	"choked": [[976, -720], [1010, -700], "cat", { "lit": ["ru_sc_sp_warn"] }],
	"side_gallery": [[1584, 420], [1620, 440], "cat", { "lit": ["ru_sc_sp_gal"] }],
	"side_cistern": [[128, -1350], [160, -1330], "rabbit", { "lit": ["ru_sc_sp_cis"] }],
	"side_grove": [[-1600, -880], [-1560, -860], "bird", { "lit": ["ru_sc_sp_grv"] }],
	"rockfall": [[-60, -150], [-20, -130], "wolf", { "lit": ["ru_sc_rock"] }],
	"cistern": [[-60, -700], [-20, -680], "fox", {}],
	"ember": [[-216, -900], [-180, -890], "fox", { "lit": ["ru_sc_cis_w"] }],
	"mote": [[-120, -850], [-160, -870], "fox", { "carry": true }],
	"cistern_lit": [[-60, -700], [-20, -680], "fox", { "open": ["cistern_light"], "lit": ["ru_sc_cis_w", "ru_sc_cis_e"] }],
	"grove": [[-900, -760], [-860, -740], "fox", {}],
	"grove_n": [[-960, -960], [-920, -940], "rabbit", { "lit": ["ru_sc_grove"] }],
	"hall": [[-976, -190], [-930, -170], "wolf", { "lit": ["ru_sc_hall", "ru_sc_hall_n"] }],
	"wedge": [[-1080, 0], [-1040, 20], "wolf", { "plates": true }],
	"lantern": [[-1350, -140], [-1310, -120], "fox", { "open": ["paired_hall"], "lilies": true }],
	"sanctum": [[-1780, -140], [-1740, -120], "cat", { "open": ["paired_hall"] }],
	"tally": [[-1984, -270], [-1950, -250], "cat", { "lit": ["ru_sc_sanctum"] }],
	"wood": [[0, 1420], [40, 1430], "fox", {}],
	"wood_arch": [[0, 1230], [40, 1240], "wolf", {}],
	"wood_trees": [[-250, 1620], [-210, 1640], "fox", {}],
	"wood_west": [[-800, 1500], [-760, 1510], "bird", {}],
	"way_out": [[100, 1500], [60, 1510], "cat", {}],
	"all": [[-20, 480], [20, 496], "fox", { "lit": ["ru_sc_thr"], "all": true }],
}
const LOOK := { "skin": "#8a5a3c", "hair_color": "#2a1c18", "top_color": "#2f7f78", "bottom_color": "#584a6a", "shoes": "#3a2c28" }

var _frames := 0
var _world: Node
var _net: Node
var _out := "."
var _todo: Array = []
var _at := -1
var _start := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var args := OS.get_cmdline_user_args()
		_out = args[0]
		for a in args.slice(1):
			if SCENES.has(a):
				_todo.append(a)
		if _todo.is_empty():
			_todo = SCENES.keys()
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/ruin.json"))
		router.current_world = ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		_net._my_id = "me"
		return false
	paused = false
	if _frames < 150:
		return false
	if _frames == 150:
		for n in ["UI", "DebugOverlay"]:
			(_world.get_node(n) as CanvasLayer).visible = false
		_world._companion._brain.get_self().bond = 1.0
		_net.emit_signal("world_event", "ruin", { "sconces": [], "burn_ms": 10800000, "lilies": [], "tally": { "n": 0, "two": 0 }, "rubbed": [] })
		_next()
		return false
	_hold()
	var settle: int = SCENES[_todo[_at]][3].get("settle", SETTLE)
	if _frames - _start == settle:
		_shot(_todo[_at])
	elif _frames - _start == settle + 4:
		if _at + 1 >= _todo.size():
			quit(0)
			return true
		_next()
	return false


func _ru() -> Node:
	for d in _world._kit_dirs:
		if d.has_method("show_lit"):
			return d
	return null


func _next() -> void:
	_at += 1
	_start = _frames
	var s: Array = SCENES[_todo[_at]]
	var how: Dictionary = s[3]
	var ru := _ru()
	for id in ru._by_id:
		_net.emit_signal("world_event", "sconce", { "id": id, "left_ms": 10800000 if how.get("lit", []).has(id) else 0, "by": "x" })
	ru._errand = { "sconce": ru._by_id["ru_sc_gal_sw"], "fire": { "id": "gal_torch_b", "pos": Vector2(1056, 204), "name": "the torch" },
		"phase": "carry", "t": 0.0, "visit": true } if how.has("carry") else {}
	ru._rite_until = ru.local_ms() + 60000 if how.has("rite") else 0
	var wards: Array = []
	for w in how.get("open", []):
		wards.append({ "id": w, "open": true, "found": true, "plates": { "a": true, "b": true } })
	if how.has("plates"):
		wards.append({ "id": "paired_hall", "open": false, "plates": { "a": true, "b": false } })
	_net.emit_signal("ward_state_received", wards)
	for n in _world._ruin.get_children():                   # (the great door opens with a flash of light: not in the pictures)
		if n is CanvasLayer:
			n.visible = false
	_net.emit_signal("world_event", "lilies", { "lilies": [{ "name": "a" }, { "name": "b" }, { "name": "c" }, { "name": "d" }] if how.has("lilies") else [] })
	_world._companion.instruct_form(s[2], 0)
	if how.has("friends"):
		var k := 0
		for f in [["wolf", 0, LOOK], ["bird", 3, { "skin": "#f0c8a8", "hair_color": "#d8a040", "top_color": "#5a62b0" }], ["rabbit", 1, { "top_color": "#c89a30" }]]:
			var id := "friend%d" % k
			_net.emit_signal("peer_joined", id)
			_net.emit_signal("identity_received", id, { "look": f[2], "companion_form": { "species": f[0], "variant": f[1] }, "carry": "flame" if k == 0 else "" })
			k += 1
	if how.has("cast"):
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig/cast.json"))["cast"]
		for i in 6:
			_net.emit_signal("peer_joined", "cast%d" % i)
			_net.emit_signal("identity_received", "cast%d" % i, { "look": all[how["cast"][i]], "companion_form": { "species": "bird", "variant": 0 },
				"held": ["", "rod", "lantern", "", "", ""][i] })
	_hold()
	if ru.lit_halls() != null:
		ru._sinks.clear()
		ru.lit_halls().settle()
	_world._camera.zoom = Vector2(0.45, 0.45) if how.has("all") else Vector2.ONE


func _hold() -> void:
	var s: Array = SCENES[_todo[_at]]
	_world._player.position = Vector2(s[0][0], s[0][1])
	_world._player.velocity = Vector2.ZERO
	_world._companion.position = Vector2(s[1][0], s[1][1])
	_world._camera.snap_to(_world._player.position)
	var ru := _ru()
	if (s[3] as Dictionary).has("glow"):
		for i in range(3, 12):
			for lane in 2:
				ru.stones().lit(i, lane, 1.0 if i >= 7 else 0.5)
		ru._light_columns(900.0, 1, 1.0)
	if (s[3] as Dictionary).has("cast"):
		for i in 6:
			var run := Vector2.ZERO if not s[3].has("run") else Vector2(1, 0).rotated(i * TAU / 6.0) * 70.0 * (_frames - _start - 180) / 60.0
			var at: Vector2 = _world._player.position + Vector2(-125 + i * 50, 50 if i % 2 == 0 else 20) + run
			_net.emit_signal("state_received", "cast%d" % i, { "p": at, "pf": Vector2(0, 1).rotated((i - 2) * 0.5) if run == Vector2.ZERO else run.normalized(), "c": at + Vector2(300, 0), "cl": Vector2.LEFT })
	if s[3].has("face"):
		_world._player._facing = Vector2(s[3]["face"][0], s[3]["face"][1])
		if not _world._player.is_sitting():
			_world._player.sit(_world._player.position, _world._player.position + Vector2(0, 20))
	if (s[3] as Dictionary).has("friends"):
		for k in 3:
			var p := Vector2([820, 990, 1060][k], [430, 540, 420][k])
			_net.emit_signal("state_received", "friend%d" % k, { "p": p, "pf": Vector2(1.0, 0.3), "c": p + Vector2(34, 16), "cl": Vector2(-1.0, 0.2) })


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [_out, tag]
	root.get_texture().get_image().save_png(path)
	print("SHOT saved ", path)
