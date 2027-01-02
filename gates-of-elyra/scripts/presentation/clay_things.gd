class_name ClayThings
extends Node2D
## Everything that stands, floats or can be turned over on the RIVERBANK in modelling clay (ClayGround has the land and the water): each a picture out of one sheet,
## three texels a game px, photographed in the same light as the floor. What never moves has its shadow in the floor already; what can go away (a tree, a rock, a
## stone you pick up) brings its own, a picture of the shadow alone. Trees are still TreeViews and pickups PickupViews: they are only told what to wear.
##
## Things move a picture at a time (StopMotion): 6 a second for what the river carries, 12 for a rock going over or a tail swinging. The world's own director
## (mechanics/worlds/riverbank.gd) says what is where; nothing is decided here. Presentation only: what's solid is the spec's own.

const PX := ClayGround.PX
const LEAF := { "round_2": "gold", "pine_0": "pine", "pine_1": "pine" }      # (what an axe shakes out of it; else "round")
const FINDS := { "glass": "glass", "feather": "feather", "snail": "snail", "button": "button", "fish": "fish", "beetle": "beetle" }      # what a find's name says -> its picture
const DRIFT := { "lily": "frog" }
const BROOD := [26.0, 42.0, 58.0]            # how far behind their mother the ducklings are
const BASKING := [Vector2(3, -3), Vector2(21, -6), Vector2(13, 1), Vector2(-2, 2)]       # where on a warm stone they lie


## Some number of sprites that come and go: ask for the next one, then put away the rest.
class Pool:
	var _make: Callable
	var _all: Array[Sprite2D] = []
	var _used := 0
	func _init(make: Callable) -> void:
		_make = make
	func next() -> Sprite2D:
		if _used == _all.size():
			_all.append(_make.call())
		_used += 1
		_all[_used - 1].visible = true
		return _all[_used - 1]
	func rest() -> void:
		for i in range(_used, _all.size()):
			_all[i].visible = false
		_used = 0
	func shown() -> Array:
		return _all.filter(func(s: Sprite2D) -> bool: return s.visible)


## One of the hunt's rocks.
class Rock:
	var sprite: Sprite2D
	var shade: Sprite2D = null
	var look := ""                 # "wet14"
	var render := 0                # WorldArt's number for it
	var since := -1                # pictures since somebody lifted it, or -1
	var hollow: Sprite2D = null
	var find: Sprite2D = null
	var tail := false              # what's in there has one


var kit: WorldKit
var _ground: ClayGround
var _prints := PillowPrints.new("res://assets/clay_print.gdshader", 0.5, 1.45)
var _trees: Array = []              # [TreeView, its shadow, its stump's]
var _rocks: Array[Rock] = []
var _stones: Array[Sprite2D] = []   # the sunning stones
var _warmth: Array[float] = []
var _elder: Sprite2D = null
var _elder_shade: Sprite2D = null
var _elder_entry := -1
var _portals: Dictionary = {}       # a PortalView -> true, once it has a shadow
var _afloat: Pool
var _wakes: Pool
var _sticks: Pool
var _lizards: Pool
var _wet_shades: Array = []         # the small shadows of what lies at the Wash
var _picture := -1
var _floats := -1
var _look := 0.0


func setup(k: WorldKit, ground: ClayGround) -> void:
	name = "ClayThings"
	kit = k
	_ground = ground
	add_child(_prints)
	var at := ground.index()
	for n in kit.scenery.get_children():
		if n is TreeView and (n as TreeView).picture != "":
			_dress(n)
	for p: Array in at["places"]:
		_place(String(p[0]), Vector2(p[1], p[2]))
	var bridge := WorldData.to_vec2(at["bridge"])
	ground.lay(_stand("deck", bridge))
	for side in { "rail_back": -20.0, "rail_front": 20.0 }:
		_put(_stand(side, bridge + Vector2(0, { "rail_back": -20.0, "rail_front": 20.0 }[side])))
	for e: Dictionary in kit.interactables:
		if String(e.get("kind", "")) == "rock":
			_set_rock(e)
	_afloat = Pool.new(_in_scenery)
	_wakes = Pool.new(_in_scenery)
	_lizards = Pool.new(_in_scenery)
	_sticks = Pool.new(func() -> Sprite2D:
		var s := _bare()
		ground.lay(s, true)
		return s)


## The long flat stones along the bank, which take it in turns to be warm.
func set_stones(at: Array) -> void:
	for p: Vector2 in at:
		var s := _over(_bare(), "sun_stone", p, p.y - 10.0)       # (flat: whoever sits on it is in front of all of it)
		_put(s)
		_stones.append(s)
		_warmth.append(0.0)


# ------------------------------------------------------------------------------------------- standing them up
func _bare() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.scale = Vector2.ONE / PX
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s


func _in_scenery() -> Sprite2D:
	var s := _bare()
	_put(s)
	return s


func _put(s: Node2D) -> void:
	s.set_meta("understory", true)         # (cleared with the scenery on a rebuild)
	kit.scenery.add_child(s)


func _wear(s: Sprite2D, n: String) -> void:
	var t := _ground.picture(n)
	if s.texture != t:
		s.texture = t
		s.offset = -(t.get_meta("foot") as Vector2)


func _stand(n: String, at: Vector2) -> Sprite2D:
	var s := _bare()
	s.name = n
	_wear(s, n)
	s.position = at
	return s


## Drawn with its foot at `at`, but among the others as if it stood at `row`.
func _over(s: Sprite2D, n: String, at: Vector2, row: float, size := 1.0) -> Sprite2D:
	s.texture = _ground.picture(n)
	s.scale = Vector2.ONE * size / PX
	s.position = Vector2(at.x, row)
	s.offset = -(s.texture.get_meta("foot") as Vector2) + Vector2(0, (at.y - row) * PX / size)
	return s


func _shade(n: String, at: Vector2) -> Sprite2D:
	var t := _ground.shade(n)
	var s := Sprite2D.new()
	s.name = "Shade"
	s.centered = false
	s.texture = t
	s.offset = -(t.get_meta("foot") as Vector2)
	s.scale = Vector2.ONE / 1.5
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground.lay(s)
	return s


func _place(n: String, at: Vector2) -> void:
	var s := _stand(n, at)
	match String(s.texture.get_meta("sort")):
		"float":
			_ground.lay(s)
			return
		"tuft":
			if not n.begins_with("pebble"):
				s.material = _ground.material_for("tuft")
		"reed":
			s.material = _ground.material_for("reed")
	_put(s)


func _dress(tree: TreeView) -> void:
	var t := _ground.picture(tree.picture)
	var size := t.get_size() / PX
	var foot: Vector2 = t.get_meta("foot") / PX
	tree.tex = t
	tree.tex_scale = 1.0 / PX
	tree.foot = size.y - foot.y
	tree.shift = size.x * 0.5 - foot.x
	tree.stump_tex = _ground.picture("stump")
	tree.shadow_r = 0.0
	tree.sway_gain = 0.0                 # (the shader leans it)
	tree.see_through = true
	tree.veil_to = 0.26
	tree.stays = 5.0 if tree.picture.begins_with("pine") else 14.0
	tree.stuffing = load(_ground.art() + "leaf_%s@3x.png" % LEAF.get(tree.picture, "round"))
	tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tree.material = _ground.material_for("tree")
	tree.queue_redraw()
	_trees.append([tree, _shade(tree.picture, tree.position), _shade("stump", tree.position)])


func _set_rock(e: Dictionary) -> void:
	var r := Rock.new()
	var at: Vector2 = e["pos"]
	for q: Array in _ground.index()["rocks"]:
		if absf(float(q[0]) - at.x) < 1.0 and absf(float(q[1]) - at.y) < 1.0:
			r.look = ("wet%d" if int(q[3]) == 1 else "dry%d") % int(q[2])
	if r.look == "":
		return
	r.render = int(e["render_index"])
	r.sprite = _stand("rock_%s_0" % r.look, at)
	_put(r.sprite)
	if r.look.begins_with("dry"):
		r.shade = _shade("rock_%s_0" % r.look, at)
	_rocks.append(r)


# ------------------------------------------------------------------------------------------- once a frame
## `who`: everyone alive.
func see(who: Array, delta: float, view: Rect2) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_round()
	if StopMotion.picture != _picture:
		_picture = StopMotion.picture
		_next_picture()
	var shades: Array = _wet_shades.duplicate()
	for n: Node2D in who:
		if n == null:
			continue
		if n.material == null or n.material is CanvasItemMaterial:
			n.material = _ground.material_for("people" if n is PlayerView else "walks")
		if not n.visible or not view.grow(60.0).has_point(n.position):
			continue
		var person := n is PlayerView
		if person and (n as PlayerView).is_sitting():
			continue
		var dry := n.position.y < ClayGround.bank(n.position.x) + 3.0
		shades.append([n.position, 10.0 if person else 12.0, 0.85 if dry else 0.45])
		if dry:
			_prints.walk(n.get_instance_id(), n.position + Vector2(0, 0.5), 5.0 if person else 3.6, 12.0 if person else 9.0)
	_ground.set_shades(shades)
	_ground.set_prints(_prints.get_texture(), _prints.update(delta, view))


## What comes and goes by itself, or was put here after us: what can be picked up, what a net is for, a second way home, the elder.
func _look_round() -> void:
	for n in kit.scenery.get_children():
		if "pictures" in n and n.pictures == null:
			n.pictures = load(_ground.art() + "butterfly@3x.png")
			n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		elif n is HarvestDirector.PickupView:
			var kind := "pickup_" + String((n as HarvestDirector.PickupView).kind)
			if (n as HarvestDirector.PickupView).undressed() and (_ground.index()["things"] as Dictionary).has(kind):
				(n as HarvestDirector.PickupView).wear(_ground.picture(kind), _ground.shade(kind), 1.0 / PX)
				(n as Node2D).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		elif n is PortalView and not _portals.has(n):
			_portals[n] = true
			if (n as Node2D).position.distance_to(WorldData.to_vec2(_ground.index()["gate"]["at"])) > 4.0:      # (the first one's is in the floor)
				_shade("gate", (n as Node2D).position)
	if _elder == null:
		for e: Dictionary in kit.interactables:
			if String(e.get("kind", "")) == "secret" and int(e.get("render_index", -1)) >= 0:
				_elder_entry = int(e["render_index"])
				_elder = _stand("elder_0", e["pos"])
				_elder_shade = _shade("elder_0", e["pos"])
				_put(_elder)
	if _elder != null:
		_elder.visible = not kit.world_art.is_interactable_gone(_elder_entry)
		_elder_shade.visible = _elder.visible


func _next_picture() -> void:
	for t: Array in _trees:
		var down: bool = (t[0] as TreeView).felled
		(t[1] as Sprite2D).visible = not down
		(t[2] as Sprite2D).visible = down
	for r in _rocks:
		if r.since < 0:
			if kit.world_art.interactable(r.render).get("examined", false):
				r.since = 0
		elif r.since < 8 or r.tail:
			r.since += 1
			_turn_over(r)
	if _elder != null and _elder.visible:
		_wear(_elder, "elder_%d" % _swing(_picture, 0))
	for i in _stones.size():
		_stones[i].self_modulate = Color(1, 1, 1).lerp(Color(1.14, 1.06, 0.88), _warmth[i]) * lerpf(0.94, 1.0, _warmth[i])
		_stones[i].self_modulate.a = 1.0


## A rock going over: up on its edge, then down on its side, and in the damp dent where it lay, whatever was there.
func _turn_over(r: Rock) -> void:
	var it := kit.world_art.interactable(r.render)
	var at := r.sprite.position
	if r.since == 1:
		_wear(r.sprite, "rock_%s_1" % r.look)
		r.hollow = _stand("hollow_" + r.look.left(3), at)
		_ground.lay(r.hollow)
		var n := ""
		match String(it["content"]):
			"salamander":
				n = "sal_0"
				r.tail = true
			"decoy":
				for w: String in FINDS:
					if String(it.get("what", "")).contains(w):
						n = "find_" + String(FINDS[w])
				n = "find_glass" if n == "" else n
		if n != "":
			r.find = _stand(n, at)
			r.find.modulate.a = 0.55 if bool(it["missed"]) else 1.0
			_put(r.find)
	elif r.since == 3:
		_wear(r.sprite, "rock_%s_2" % r.look)
	if r.shade != null and (r.since == 1 or r.since == 3):
		var t := _ground.shade("rock_%s_%d" % [r.look, 1 if r.since == 1 else 2])
		r.shade.texture = t
		r.shade.offset = -(t.get_meta("foot") as Vector2)
	if r.find != null:
		if r.tail:
			_wear(r.find, "sal_%d" % _swing(r.since, int(at.x)))
		r.find.position.y = at.y - [0.0, 0.0, 3.0, 5.0, 4.0, 2.0, 0.0][clampi(r.since, 0, 6)] * (0.0 if bool(it["missed"]) else 1.0)      # (a small hop: found)


## Which way a tail is just now: three pictures, one way and back, lazily.
func _swing(k: int, whose: int) -> int:
	return [0, 1, 2, 1][((k + whose) / 4) % 4]


# ------------------------------------------------------------------------------------------- what the river's director says
## Whether the water has a new picture to make since it last asked (6 a second).
func floats_on() -> bool:
	var k := int(_ground.seconds() * StopMotion.THINGS)
	if k == _floats:
		return false
	_floats = k
	return true


## What the river carries just now, and what lies at the Wash: [{ key, pos, water, lit, seed }].
func float_by(items: Array) -> void:
	_wet_shades.clear()
	for it: Dictionary in items:
		var key := String(it["key"])
		var at: Vector2 = it["pos"]
		var beat := _floats * 0.55 + float(it["seed"])
		var on_water := bool(it["water"])
		if on_water:
			at = _ground.round_rocks(at)
		if key == "ducks":
			_bob(_afloat.next(), "duck", at, beat, it)
			for i in BROOD.size():
				var q: Vector2 = it["pos"] + Vector2(BROOD[i] + 2.0 * sin(beat + i * 2.0), [3.0, -3.0, 2.0][i])
				_bob(_afloat.next(), "duckling", _ground.round_rocks(q), beat * 1.3 + i * 2.0, it)
			continue
		var n := "drift_" + String(DRIFT.get(key, key))
		if key == "dragonfly":
			n += "_%d" % (_floats % 2)
		_bob(_afloat.next(), n, at, beat if on_water else 0.0, it)
		if not on_water:
			_wet_shades.append([at, 9.0, 0.6])
		elif key != "foam":
			var w := _wakes.next()
			_wear(w, "wake_%d" % (_floats % 3))
			w.position = at + Vector2(0, 0.5)
	_afloat.rest()
	_wakes.rest()


func _bob(s: Sprite2D, n: String, at: Vector2, beat: float, it: Dictionary) -> void:
	_wear(s, n)
	s.position = at + Vector2(0, 0.9 * sin(beat) * float(it["water"]) - (1.5 * float(_floats % 2) if it["lit"] else 0.0))
	s.rotation = 0.06 * sin(beat + 1.0) * float(it["water"])
	s.modulate = Color(1.16, 1.14, 1.08) if it["lit"] else Color.WHITE


## The sticks in the brook and out on the river: [{ pos, a (angle), mine, alpha, splash }].
func sticks(all: Array) -> void:
	for d: Dictionary in all:
		if float(d.get("splash", 0.0)) > 0.0:
			var r := _sticks.next()
			_wear(r, "wake_%d" % (_floats % 3))
			r.position = d["pos"]
			r.rotation = 0.0
			r.modulate = Color(1, 1, 1, d["splash"])
		var s := _sticks.next()
		_wear(s, "stick_mine" if bool(d.get("mine", false)) else "stick_theirs")
		s.position = d["pos"]
		s.rotation = float(d["a"])
		s.modulate = Color(1, 1, 1, float(d.get("alpha", 1.0)))
	_sticks.rest()


## Stone `warm` is the one in the sun, with `out` salamanders on it.
func sun(warm: int, out: int, delta: float) -> void:
	for i in _stones.size():
		_warmth[i] = move_toward(_warmth[i], 1.0 if i == warm else 0.0, delta * 0.5)
	if warm < 0 or warm >= _stones.size():
		return
	var at := _stones[warm].position + Vector2(0, 10.0)
	for i in mini(out, BASKING.size()):
		var s := _lizards.next()
		_over(s, "sal_%d" % _swing(_picture, i * 5), at + BASKING[i], at.y - 9.0 + i * 0.1, 0.56)
		s.flip_h = i % 2 == 0
		if s.flip_h:
			s.offset.x = (s.texture.get_meta("foot") as Vector2).x - s.texture.get_size().x
	_lizards.rest()


# ------------------------------------------------------------------------------------------- for the tests
func rock_state(i: int) -> Dictionary:
	var r := _rocks[i]
	return { "over": r.since >= 3, "find": r.find.texture if r.find != null else null, "picture": r.sprite.texture }


func afloat() -> Array:
	return _afloat.shown()


func lizards() -> Array:
	return _lizards.shown()


func prints() -> PillowPrints:
	return _prints
