extends WorldKitDirector
## THE BAZAAR (docs/bazaar-revamp-design.md, docs/worlds/bazaar.md): three terraces of shops up a hillside,
## drawn as a clear-line comic. Everything standing here is a picture baked from 3D (tools/bazaar_lane/): the ground, then for each
## terrace the insides of its shops, their keepers, and their fronts, then whatever stands about, which you walk round and
## behind. Day turns slowly to evening and back on the shared clock, and everyone is lit by where they stand (LaneLife).
##
## THE KEEPERS stand behind their counters, and now and then one steps out (KeeperRounds, the same clock): they bend for their
## "back soon" board, stand it on the counter, come out past the end of it and walk off, and later come back and take it down.
## While they're inside they're drawn between the back of their shop and its front; outside, among everyone else.
##
## What they all say and do about you (talk, fresh goods, calling out, pitches, Nim the pedlar) is bazaar_market.gd, which this makes.
##
## Cost: the light is worked out a few times a second and written to the pictures only when it has changed. Whether a keeper is
## out is asked four times a second, and only those who are get looked at every frame; people off the screen are moved four times
## a second. A keeper's walking pictures are fetched when they first set off.

const Market := preload("res://scripts/presentation/mechanics/worlds/bazaar_market.gd")
const ART := "res://assets/sprites/line/"
const LIGHT := preload("res://assets/line_light.gdshader")
const CELL := Vector2(44, 50)
const FOOT := 8.0
const TX := 3.0
const RELIGHT := 0.2      # s between looks at the clock
const STRIDE := 21.0      # px a walker covers in one round of the legs
const LOOK := 0.25        # s between looks at who's out, and at people off the screen
const EDGE := 60.0        # px past the screen's edge that still counts as on it
const BOARD := Vector2(40, 22)      # a keeper's board, px; four to a row in boards.png, 6 texels a px
const BOARD_TX := 6.0
const SLATE := 0.84       # how far across a pitch's picture its slate begins

var market: Market

var _cfg: Dictionary = {}
var _things: Dictionary = {}    # picture -> the first thing standing here that wears it
var _named: Dictionary = {}     # shop id, "nim", "benedek", "ottoline" -> them
var _mats: Dictionary = {}      # picture -> its material (one for all that share it)
var _glow: Sprite2D
var _sun: Image            # the ground's light, to light people by
var _sun_rect := Rect2()
var _walkers: Array[Person] = []
var _keepers: Array[Keeper] = []
var _sat: Array[Person] = []
var _rounds: Dictionary = {}
var _look := 0.0
var _idle: Texture2D = preload("res://assets/sprites/line/keepers.png")
var _evening := -1.0
var _held := -1.0          # a fixed hour, for pictures: `-- --lane-hour=0.5`
var _wait := 0.0


## The flat shadow at anybody's feet.
class Shadow extends Node2D:
	static func cast(ci: CanvasItem, r: float) -> void:
		ci.draw_set_transform(Vector2(2, 0), 0.0, Vector2(1.0, 0.34))
		ci.draw_circle(Vector2.ZERO, r, Color(0.20, 0.08, 0.26, 0.30))

	func _draw() -> void:
		cast(self, 7.5)


## Somebody of the lane's own, drawn from one of its sheets.
class Person extends Node2D:
	var sheet: Texture2D
	var lit := false          # (whether the light has found them yet)
	var cell := Vector2i(-1, 0)
	var flip := false
	var route: Dictionary = {}
	var who := ""             # their name in the spec's `bazaar.people`, if they have one

	func show_cell(c: Vector2i, f := false) -> void:
		if c != cell or f != flip:
			cell = c
			flip = f
			queue_redraw()

	func _draw() -> void:
		if cell.x < 0:
			return
		Shadow.cast(self, 9.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
		draw_texture_rect_region(sheet, Rect2(-CELL.x * 0.5, FOOT - CELL.y, CELL.x, CELL.y), Rect2(Vector2(cell) * CELL * TX, CELL * TX))


## A shopkeeper: where they belong, and their board.
class Keeper extends Person:
	var shop := ""
	var row := 0                  # in keepers.png and boards.png
	var home := Vector2.ZERO
	var inside: Node2D            # what they're drawn in while they're in
	var out_y := 0.0              # south of this they're out among everyone
	var walking: Texture2D
	var walks := true             # (false if their walking pictures never arrived: they stay in, with the board up)
	var board: Board
	var out := false
	var doing := "in"


## A "back soon" board: `up` is how far it has come up onto the counter, from below it to standing there.
class Board extends Node2D:
	var sheet: Texture2D
	var cell := Vector2.ZERO
	var up := 0.0
	var held := 0.0               # how high it's being held over where it stands, px

	func show_at(u: float, h: float) -> void:
		visible = u > 0.0
		if u != up or h != held:
			up = u
			held = h
			queue_redraw()

	func _draw() -> void:
		var part := BOARD * Vector2(1, up)        # (the counter hides the rest)
		draw_texture_rect_region(sheet, Rect2(-BOARD.x * 0.5, -part.y - held, part.x, part.y), Rect2(cell * BOARD * BOARD_TX, part * BOARD_TX))


func configure(data: Dictionary) -> void:
	_cfg = data.get("lane", {})
	_rounds = data.get("rounds", {})
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--lane-hour="):
			_held = float(String(a).substr(12))
	var layers: Dictionary = WorldData.load_json(ART + "lane.json").get("layers", {})
	var world: Node = kit.scenery.get_parent()
	var under := Node2D.new()
	under.name = "Lane"
	world.add_child(under)
	world.move_child(under, kit.scenery.get_index())
	under.add_child(_picture("ground", layers["ground"], Vector2.ZERO))
	for t in [2, 1, 0]:       # (the furthest up the hill first)
		under.add_child(_picture("back_%d" % t, layers["back_%d" % t], Vector2.ZERO))
		var inside := Node2D.new()
		under.add_child(inside)
		under.add_child(_picture("front_%d" % t, layers["front_%d" % t], Vector2.ZERO))
		_add_keepers(inside, under, t)
	for th: Dictionary in _cfg.get("things", []):
		var at := WorldData.to_vec2(th["at"])
		var off := WorldData.to_vec2(th.get("off", [0, 0]))      # (one picture, stood in several places)
		var node := Node2D.new()
		node.position = at
		node.add_child(_picture(String(th["art"]), layers[th["art"]], off - at))
		kit.scenery.add_child(node)
		if not _things.has(th["art"]):
			_things[th["art"]] = node
		if th["art"] == "pitch":      # (only the slate: the rest of the picture is somebody's wares)
			var slate := node.get_child(0) as Sprite2D
			var size := slate.texture.get_size()
			slate.region_enabled = true
			slate.region_rect = Rect2(size.x * SLATE, 0, size.x * (1.0 - SLATE), size.y)
			slate.position.x += size.x * SLATE * slate.scale.x
	_glow = Sprite2D.new()
	_glow.texture = load(ART + "glow.png")
	_glow.centered = false
	var view: Array = _cfg["view"]
	_glow.position = Vector2(view[0], view[1])
	_glow.scale = Vector2(view[2], view[3]) / _glow.texture.get_size()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	world.add_child(_glow)
	world.move_child(_glow, kit.scenery.get_index() + 1)
	_sun = (load(ART + "ground_light.png") as Texture2D).get_image()
	var r: Array = layers["ground"]
	_sun_rect = Rect2(r[0], r[1], r[2], r[3])
	for route: Dictionary in _cfg.get("walkers", []):
		var p := _person(Person.new(), "crowd_%s.png" % route["who"])
		p.route = route
		_name(p, route)
		kit.scenery.add_child(p)
		_walkers.append(p)
	for q: Dictionary in _cfg.get("sat", []):
		var p := _person(Person.new(), "sat.png")
		p.position = WorldData.to_vec2(q["at"]) + Vector2(0, 0.5)
		p.show_cell(Vector2i(int(q["cell"]), 0))
		_name(p, q)
		kit.scenery.add_child(p)
		_sat.append(p)
	market = Market.new()
	market.name = "Market"
	market.lane = self
	add_child(market)
	market.kit_setup(kit)
	market.configure(data)
	update(0.0)


func _name(p: Person, from: Dictionary) -> void:
	p.who = String(from.get("person", ""))
	if p.who != "":
		_named[p.who] = p


func on_entry(entry: Dictionary) -> bool:
	return market.on_entry(entry)


func place_action() -> Dictionary:
	return market.place_action()


func place_look() -> void:
	market.place_look()


func place_use() -> void:
	market.place_use()


## Everybody here who might say something: { node, who, doing }. `who` is "" for a face in the crowd; `doing` is "in" (where they
## belong), "sign", "out" or "back" for a keeper, "about" for the rest.
func people() -> Array:
	var out: Array = []
	for k in _keepers:
		out.append({ "node": k, "who": k.shop, "doing": k.doing })
	for p: Person in _walkers + _sat:
		if p.visible:
			out.append({ "node": p, "who": p.who, "doing": "about" })
	return out


## A keeper (by their shop's id), or somebody with a name.
func person(who: String) -> Node2D:
	return _named.get(who)


func keeper_out(shop: String) -> bool:
	return KeeperRounds.out(_rounds, shop, kit.now_ms())


## Which end of their counter a keeper comes out by (1 east, -1 west).
func side_of(shop: String) -> float:
	for c: Dictionary in _cfg.get("keepers", []):
		if c["shop"] == shop:
			return float(c["side"])
	return 1.0


## Show or hide something standing here, by its picture.
func show_thing(art: String, on: bool) -> void:
	(_things[art] as Node2D).visible = on


func new_person(sheet: String) -> Person:
	return _person(Person.new(), sheet)


func _person(p: Person, sheet: String) -> Person:
	p.sheet = load(ART + sheet)
	p.scale = Vector2.ONE * float(_cfg.get("crowd", 1.0))
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return p


func _add_keepers(inside: Node2D, over: Node2D, terrace: int) -> void:
	var all: Array = _cfg.get("keepers", [])
	for i in all.size():
		var c: Dictionary = all[i]
		if int(c["terrace"]) != terrace:
			continue
		var k := _person(Keeper.new(), "keepers.png") as Keeper
		k.shop = String(c["shop"])
		k.walks = ResourceLoader.exists(_walk_sheet(k))
		_named[k.shop] = k
		k.row = i
		k.home = WorldData.to_vec2(c["at"])
		k.out_y = float(c["out_y"])
		k.position = k.home
		k.inside = inside
		inside.add_child(k)
		k.board = Board.new()
		k.board.sheet = load(ART + "boards.png")
		@warning_ignore("integer_division")
		k.board.cell = Vector2(i % 4, i / 4)
		k.board.position = WorldData.to_vec2(c["board"])
		k.board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		k.board.visible = false
		over.add_child(k.board)
		_keepers.append(k)


## One baked picture, where it belongs, with the light that falls on it.
func _picture(n: String, rect: Array, off: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + n + ".png")
	s.centered = false
	s.position = Vector2(rect[0], rect[1]) + off
	s.scale = Vector2(rect[2], rect[3]) / s.texture.get_size()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not _mats.has(n):
		var m := ShaderMaterial.new()
		m.shader = LIGHT
		m.set_shader_parameter("light", load(ART + n + "_light.png"))
		_mats[n] = m
	s.material = _mats[n]
	return s


## How far toward evening it is (0 to 1).
func evening() -> float:
	return _evening


func _relight() -> void:
	var t := _held if _held >= 0.0 else LaneLife.evening(kit.now_ms(), _cfg.get("hours", {}))
	if absf(t - _evening) < 0.002:
		return
	_evening = t
	var g := LaneLife.gold(t)
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("evening", t)
		m.set_shader_parameter("gold", Vector3(g.r, g.g, g.b))
	_glow.modulate = Color(t, t, t)
	for k in _keepers:
		k.board.modulate = LaneLife.on_someone(1.0, 1.0, t)
		if not k.out:
			k.modulate = k.board.modulate
	for p in _sat:
		p.modulate = light_at(p.position)


## The light where somebody stands.
func light_at(p: Vector2) -> Color:
	var q := (p - _sun_rect.position) / _sun_rect.size * Vector2(_sun.get_size())
	var c := _sun.get_pixel(clampi(int(q.x), 0, _sun.get_width() - 1), clampi(int(q.y), 0, _sun.get_height() - 1))
	return LaneLife.on_someone(smoothstep(0.42, 0.58, c.r), c.g, _evening)


## Ease somebody's colour toward the light at `p`.
func light_someone(n: CanvasItem, p: Vector2, ease_by: float) -> void:
	var c := light_at(p)
	c.a = n.modulate.a
	n.modulate = n.modulate.lerp(c, ease_by)


## You, your companion and your friends stand as tall as the people who live here (they're drawn from nearer by than elsewhere).
func _size_up(n: Node2D) -> void:
	if n.scale == Vector2.ONE:
		n.scale = Vector2.ONE * float(_cfg.get("people", 1.0))
	if not n.has_node("LaneShadow"):
		var s := Shadow.new()
		s.name = "LaneShadow"
		s.show_behind_parent = true
		n.add_child(s)


func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = RELIGHT
		_relight()
	var ease_by := 1.0 if delta <= 0.0 else 1.0 - exp(-9.0 * delta)
	_size_up(kit.player)
	_size_up(kit.companion)
	light_someone(kit.player, kit.player.position, ease_by)
	light_someone(kit.companion, kit.companion.position, ease_by)
	for n in kit.presence.drawn_nodes():
		_size_up(n)
		light_someone(n, n.position, ease_by)
	var ms := kit.now_ms()
	_look -= delta
	var looking := _look <= 0.0
	if looking:
		_look = LOOK
	var screen := _on_screen()
	for w in _walkers:
		if not looking and not screen.has_point(w.position):
			continue
		var s := LaneLife.walker_at(w.route, ms)
		w.position = s["pos"]
		step(w, s)
		light_someone(w, w.position, ease_by if w.lit else 1.0)
		w.lit = true
	market.update(delta)
	for k in _keepers:
		if looking:
			k.out = KeeperRounds.out(_rounds, k.shop, ms)
		_keep(k, ms, ease_by)


func _on_screen() -> Rect2:
	var vp := kit.scenery.get_viewport()
	return (vp.canvas_transform.affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size)).grow(EDGE)


## Somebody's legs and which way they face, from `moving`, `gone` (px) and `face`.
func step(p: Person, s: Dictionary) -> void:
	var row := LaneLife.row_of(s["face"])
	p.show_cell(Vector2i(1 + posmod(int(float(s["gone"]) / STRIDE * 8.0), 8) if s["moving"] else 0, row[0]), row[1])


## A keeper, at whatever they're doing.
func _keep(k: Keeper, ms: int, ease_by: float) -> void:
	if not k.out:
		k.doing = "in"
		_stand(k, posmod(int(ms / 1000.0 / (3.7 + 0.31 * k.row) + k.row * 0.4), 2))      # (each shifts about in their own time)
		k.board.show_at(0.0, 0.0)
		return
	var s := KeeperRounds.scene(_rounds, k.shop, ms)
	var along := float(s["along"])
	k.doing = { "in": "in", "sign": "sign", "back": "back", "unsign": "back" }.get(s["doing"], "out")
	match String(s["doing"]):
		"sign":        # a look round, down for the board, up with it, down onto the counter, and a nod at it
			if k.walking == null and along > 0.05:
				ResourceLoader.load_threaded_request(_walk_sheet(k))
			_stand(k, 0 if along < 0.14 else 2 if along < 0.42 else 3 if along < 0.82 else 1)
			k.board.show_at(smoothstep(0.42, 0.55, along), 7.0 * smoothstep(0.42, 0.55, along) * (1.0 - smoothstep(0.66, 0.78, along)))
		"unsign":
			_stand(k, 3 if along < 0.55 else 2 if along < 0.85 else 0)
			k.board.show_at(1.0 - smoothstep(0.42, 0.58, along), 7.0 * smoothstep(0.12, 0.3, along))
		"in":
			_stand(k, 0)
			k.board.show_at(0.0, 0.0)
		_:
			k.board.show_at(1.0, 0.0)
			if not k.walks:
				_stand(k, 0)
				return
			if k.walking == null:
				var path := _walk_sheet(k)
				var loading := ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS
				if loading:
					return
				k.walking = load(path)
			if k.sheet != k.walking:
				k.sheet = k.walking
				k.cell = Vector2i(-1, 0)
			k.position = s["pos"]
			var among := k.position.y > k.out_y
			if among != (k.get_parent() == kit.scenery):
				k.reparent(kit.scenery if among else k.inside, false)
			step(k, s)
			light_someone(k, k.position, ease_by)
			if not among:
				k.modulate = k.board.modulate


func _walk_sheet(k: Keeper) -> String:
	return ART + "keeper_%s.png" % k.shop


## Behind their counter, in pose `p` (0 and 1 two ways of standing, 2 bent down, 3 with both hands on the board).
func _stand(k: Keeper, p: int) -> void:
	if k.sheet != _idle:
		k.sheet = _idle
		k.cell = Vector2i(-1, 0)
	if k.position != k.home:
		k.position = k.home
	if k.get_parent() != k.inside:
		k.reparent(k.inside, false)
	@warning_ignore("integer_division")
	k.show_cell(Vector2i(4 * (k.row % 2) + p, k.row / 2))
