extends SceneTree
## Pictures of the Ruin's Gallery as a room painted by light (LitRoom), in the real world with the real walls, sconces and
## companions. Needs a renderer:
##   xvfb-run -a godot --path gates-of-elyra --resolution 1920x1080 --script res://tests/shot_lit_gallery.gd -- <out dir> --lit [scene ...]
## Scenes are the keys of SCENES. Leave out `--lit` to see the same spots in the pixel Ruin.

const ID := "world:the-ruin"
const SETTLE := 26
## where you stand, where your companion stands, its animal, and what is going on
const SCENES := {
	"arrive": [[520, 470], [556, 486], "fox", {}],
	"wall": [[742, 262], [790, 276], "cat", { "lit": ["ru_sc_gal_sw"] }],
	"nave": [[930, 470], [972, 486], "wolf", { "lit": ["ru_sc_gal_n"] }],
	"carry": [[860, 330], [900, 350], "fox", { "carry": true }],
	"procession": [[900, 456], [880, 504], "fox", { "lit": ["ru_sc_gal_n", "ru_sc_gal_ne"], "glow": true }],
	"rite": [[1330, 262], [1300, 262], "rabbit", { "lit": ["ru_sc_gal_ne"], "rite": true }],
	"south": [[830, 690], [870, 700], "bird", {}],
	"daylight": [[1130, 470], [1180, 500], "wolf", {}],
	"friends": [[900, 470], [940, 488], "fox", { "lit": ["ru_sc_gal_sw", "ru_sc_gal_n", "ru_sc_gal_ne"], "friends": true }],
	"charcoal": [[800, 250], [770, 262], "cat", {}],
	"arch": [[1200, 210], [1170, 240], "cat", {}],
	"east": [[1420, 470], [1380, 480], "fox", {}],
	"door": [[492, 470], [530, 470], "fox", {}],
	"all": [[976, 480], [1010, 496], "fox", { "lit": ["ru_sc_gal_sw", "ru_sc_gal_n", "ru_sc_gal_ne"], "all": true }],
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
	if _frames - _start == SETTLE:
		_shot(_todo[_at])
	elif _frames - _start == SETTLE + 4:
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
	for id in ["ru_sc_gal_sw", "ru_sc_gal_n", "ru_sc_gal_ne"]:
		_net.emit_signal("world_event", "sconce", { "id": id, "left_ms": 10800000 if how.get("lit", []).has(id) else 0, "by": "x" })
	ru._errand = { "sconce": ru._by_id["ru_sc_gal_sw"], "fire": { "id": "gal_torch_b", "pos": Vector2(1056, 204), "name": "the torch" },
		"phase": "carry", "t": 0.0, "visit": true } if how.has("carry") else {}
	ru._rite_until = ru.local_ms() + 60000 if how.has("rite") else 0
	_world._companion.instruct_form(s[2], 0)
	if how.has("friends"):
		var k := 0
		for f in [["wolf", 0, LOOK], ["bird", 3, { "skin": "#f0c8a8", "hair_color": "#d8a040", "top_color": "#5a62b0" }], ["rabbit", 1, { "top_color": "#c89a30" }]]:
			var id := "friend%d" % k
			_net.emit_signal("peer_joined", id)
			_net.emit_signal("identity_received", id, { "look": f[2], "companion_form": { "species": f[0], "variant": f[1] }, "carry": "flame" if k == 0 else "" })
			k += 1
	_hold()
	if ru.lit_room() != null:
		ru.lit_room().settle()
	_world._camera.zoom = Vector2(0.62, 0.62) if how.has("all") else Vector2.ONE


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
	if (s[3] as Dictionary).has("friends"):
		for k in 3:
			var p := Vector2([820, 990, 1060][k], [430, 540, 420][k])
			_net.emit_signal("state_received", "friend%d" % k, { "p": p, "pf": Vector2(1.0, 0.3), "c": p + Vector2(34, 16), "cl": Vector2(-1.0, 0.2) })


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [_out, tag]
	root.get_texture().get_image().save_png(path)
	print("SHOT saved ", path)
