class_name LitHalls
extends Node2D
## A WORLD PAINTED BY LIGHT (docs/world-mediums-design.md, "The Ruin, painted by light"): all its rooms (LitRoom), everyone in them and
## the pieces that move or change (LitFigure), drawn over the pixel world, which carries on underneath exactly as it was: its walls,
## taps, puzzles, server and friends. Only what is DRAWN changes.
##
## Each room is a picture with tall walls, so neighbours overlap. They're laid down in one order that never changes, each room over the
## one in front of it (so no wall hides a floor), and their floors blend halfway through the wall between them, always at the same place:
## a doorway looks the same from either side. The room you're in is laid down once more over that, for its back wall to stand up; as you
## walk through a doorway one room's wall goes and the next one's comes, by how far through you are (`share`), and the light on you too.
##
## The world's director says how brightly each light burns (`level_of`), who carries a flame, and what pieces there are.

const RUIN := ["gallery", "threshold", "entrance", "warren", "rockfall", "cistern", "grove", "paired_hall", "sanctum",
	"sp_thr", "sp_gal", "sp_warn", "sp_cis", "sp_grv", "wood", "wood_w", "wood_e"]
const Z := 40               # over everything of the pixel world
const Z_ROOM := Z + 1       # the room you're in, a second time over its neighbours; then reflections (figures less 2), flat pieces, figures
const Z_FLAT := Z + 3
const Z_WHO := Z + 4
const NEAR := Vector2(500, 340)            # px off (across, up or down) at which a room's pictures are sent for: before they're on the screen
const GONE := 1.35          # times that: they're let go
const WALL := 64.0          # px of wall between two rooms: how long a doorway is
const DIP := 0.25

var level_of: Callable = func(_room: String, _name: String) -> float: return 1.0
var actors: Callable = func() -> Array: return []           # everyone else about: [Node2D]
var things: Callable = func() -> Array: return []           # what's lying about to be picked up: [PickupView]
var flames_carried: Callable = func() -> Array: return []   # where a flame is: [[Vector2 world px, height px, strength]]
var pieces: Callable = func() -> Array: return []           # [{ id, sheet, pos, frame, sink, tall, flat, swirl }]
var beam_now: Callable = func() -> Vector4: return Vector4(0, 0, 0, 0)   # moving daylight: world px, radius in units, how bright
var rooms: Dictionary = {}
var focus: LitRoom
var shown := false

var _you: Node2D
var _fox: Node2D
var _scenery: Node
var _world_art: CanvasItem
var _tint: CanvasModulate
var _pixel_tint := Color.WHITE
var _figs: Dictionary = {}                 # actor instance id -> LitFigure
var _bits: Dictionary = {}                 # piece id -> LitFigure
var _laid: Dictionary = {}                 # pickup instance id -> LitFigure
var _black: ColorRect
var _dark: ColorRect
var _carried: ColorRect
var _shaft: ColorRect
var _lantern := false                      # ...and it's a lantern's, which draws itself
var _flame := Vector4(0, 0, 0, 0)          # the carried flame: world px, height px, strength
var _t := 0.0
var _dip := 1.0
var _wait := 0
var _about: Array = []      # the rooms on the screen


static func ready_for(some: Array) -> bool:
	return not some.is_empty() and ResourceLoader.exists(LitRoom.DIR + "room.gdshader") and LitFigure.has("fox") \
		and some.all(func(n: String) -> bool: return FileAccess.file_exists(LitRoom.DIR + n + ".json"))


func setup(names: Array, you: Node2D, fox: Node2D, scenery: Node, world_art: CanvasItem, tint: CanvasModulate) -> void:
	_you = you
	_fox = fox
	_scenery = scenery
	_world_art = world_art
	_tint = tint
	z_as_relative = false
	z_index = Z
	_black = LitRoom.rect(self, Rect2(-4000, -4000, 8000, 8000), null, -1)
	_black.color = Color(0.012, 0.016, 0.015)
	for n in names:
		if not FileAccess.file_exists(LitRoom.DIR + String(n) + ".json"):
			continue
		var r := LitRoom.new()
		r.setup(n)
		r.level_of = level_of
		rooms[n] = r
	var order: Array = rooms.values()
	order.sort_custom(func(a: LitRoom, b: LitRoom) -> bool: return a.area.position.y > b.area.position.y)      # the nearest to us first
	for r: LitRoom in order:
		add_child(r)
		r.neighbours(order)
	_carried = LitRoom.flame_rect(self, Vector2.ZERO, 0.17, LitRoom.flame_material(), 8)
	_shaft = LitRoom.shaft_rect(self, Vector2.ZERO, 1.25)
	visible = false


## The room a place is in, or nearest to: walls are shared halfway. A little sticky, so a step back and forth doesn't flicker.
func room_at(p: Vector2, stay: LitRoom = null) -> LitRoom:
	var best: LitRoom = null
	var d := INF
	for r: LitRoom in rooms.values():
		var q := LitHalls.off(p, r.area) - (6.0 if r == stay else 0.0)
		if q < d:
			d = q
			best = r
	return best


## How far a place is outside a rect (0 inside).
static func off(p: Vector2, r: Rect2) -> float:
	return p.distance_to(p.clamp(r.position, r.end))


## The same, and less than 0 inside: how deep.
static func deep(p: Vector2, r: Rect2) -> float:
	var d := (r.position - p).max(p - r.end)
	return d.max(Vector2.ZERO).length() + minf(maxf(d.x, d.y), 0.0)


## How far through the doorway from room `a` to `b` a place is: 0 in a, 1 in b.
static func through(p: Vector2, a: LitRoom, b: LitRoom) -> float:
	return smoothstep(0.0, 1.0, 0.5 + (deep(p, a.area) - deep(p, b.area)) / (WALL * 2.0))


## The next room to `r` from a place, and how much of the place is its: [LitRoom or null, 0 to 1].
func next_to(p: Vector2, r: LitRoom) -> Array:
	var best: LitRoom = null
	var much := 0.0
	for o: LitRoom in _about:
		if o != r and o.state == LitRoom.HERE and o.area.grow(WALL * 2.0).has_point(p):
			var t := LitHalls.through(p, r, o)
			if t > much:
				much = t
				best = o
	return [best, much]


## How far off a room is, in what of it can be on the screen: 1 is as far as its pictures are wanted from.
static func reach(p: Vector2, r: Rect2) -> float:
	var d := (p - p.clamp(r.position, r.end)).abs() / NEAR
	return maxf(d.x, d.y)


## Someone in another room, whose floor by our back wall is hidden behind that wall (it stands about 115 px up our picture).
static func behind(p: Vector2, r: LitRoom) -> float:
	if r.outside() or p.x < r.view.position.x + 14.0 or p.x > r.view.end.x - 14.0 or p.y > r.area.position.y:
		return 1.0
	return 1.0 - smoothstep(r.view.position.y + 8.0, r.view.position.y + 34.0, p.y)


func put_away() -> void:
	_put(false)
	queue_free()


## At once: everything you'd see fetched and settled (screenshots, tests).
func settle() -> void:
	var p := _you.position
	for r: LitRoom in rooms.values():
		if LitHalls.reach(p, r.area) < 1.0:
			r.finish()
			r.open = 1.0
	focus = room_at(p)
	_dip = 0.0
	_put(true)
	_tick(0.0)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_stream()
	var here := room_at(_you.position, focus)
	if here != focus and here.state == LitRoom.HERE:
		if focus == null:
			here.open = 1.0
		focus = here
	if focus == null:
		_darken()
		return
	if not shown:
		_put(true)
	_dip = maxf(0.0, _dip - delta / DIP)
	_darken()
	_tick(delta)


func _stream() -> void:
	var p := _you.position
	var next: LitRoom = null
	var d := INF
	for r: LitRoom in rooms.values():
		var q := LitHalls.reach(p, r.area)
		if q < 1.0:
			r.want()
		elif q > GONE and r != focus:
			r.forget()
		if r.state == LitRoom.COMING and q < d:                  # (the nearest first)
			d = q
			next = r
	_wait -= 1
	if next != null and (_wait <= 0 or focus == null):       # one picture every few frames: unpacking them all at once would be felt
		next.fetch()
		_wait = 4


func _darken() -> void:
	if _dip <= 0.0:
		if _dark != null:
			_dark.get_parent().visible = false
		return
	if _dark == null:
		var layer := CanvasLayer.new()     # over the world, under the HUD
		layer.layer = 0
		add_child(layer)
		_dark = ColorRect.new()
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_dark)
	_dark.get_parent().visible = true
	_dark.color = Color(0.012, 0.018, 0.016, smoothstep(0.0, 1.0, _dip))


func _put(on: bool) -> void:
	if on == shown:
		return
	shown = on
	visible = on
	if _world_art != null:
		_world_art.visible = not on      # (covered anyway: no need to draw it)
	if on:
		_pixel_tint = _tint.color
		return
	_tint.color = _pixel_tint
	for d: Dictionary in [_figs, _laid]:
		for id in d.keys():
			_release(d, id)
	for f in _bits.values():
		(f as LitFigure).get_parent().queue_free()
	_bits.clear()


func _release(from: Dictionary, id: int) -> void:
	var f: Variant = from[id]
	from.erase(id)
	if is_instance_valid(f):
		var a := (f as LitFigure).get_parent() as Node2D
		if a != null:
			a.z_index = 0
		(f as LitFigure).undress()


## The room whose light falls on something at `p`: its own, or the one you're in while that has yet to come.
func _light_for(p: Vector2) -> LitRoom:
	var r := room_at(p)
	return r if r.state == LitRoom.HERE else focus


## Everyone near enough to be seen is drawn its way.
func _gather() -> Array:
	var here: Array = []
	var ids := {}
	for a: Variant in [_you, _fox] + (actors.call() as Array):
		if a == null or not is_instance_valid(a) or not (a as Node2D).visible or (a as Node2D).position.distance_to(_you.position) > 620.0:
			continue
		here.append(a)
		var id: int = (a as Node).get_instance_id()
		ids[id] = true
		(a as Node2D).z_index = Z_WHO
		if a is CompanionView and not LitFigure.has((a as CompanionView).current_form_species()):
			continue                       # no sheet of its own here: it stays as it was, over the pictures
		if not _figs.has(id):
			_figs[id] = LitFigure.dress(a)
		var f: LitFigure = _figs[id]
		var mine: bool = a == _you or a == _fox
		var r := focus if a == _you else room_at((a as Node2D).position)
		f.stand_in(r if r.state == LitRoom.HERE else focus)
		var too := next_to((a as Node2D).position, f.room)
		f.lit_too(too[0], too[1])
		f.fade(_seen((a as Node2D).position, r, too))
		# (in a doorway the wall over them is going, or has yet to come: LitRoom.stand)
		f.show_through(maxf(0.48 if mine and f.room.outside() else 0.0, smoothstep(0.0, 0.5, too[1])))
	for id in _figs.keys():
		if not ids.has(id):
			_release(_figs, id)
	return here


## How much of something at `p`, in room `r` (and as much as `too` says in the next), can be seen past the back walls that stand now.
func _seen(p: Vector2, r: LitRoom, too: Array) -> float:
	var v := 1.0
	for o: LitRoom in _about:
		if o.stand > 0.0 and o != r:
			v = minf(v, lerpf(1.0, maxf(LitHalls.behind(p, o), too[1] * 2.0 if too[0] == o else 0.0), o.stand))
	return v


## What's lying about to be picked up, for the kinds that have a sheet of their own.
func _things() -> void:
	for t: Node2D in things.call():
		if not is_instance_valid(t) or not LitFigure.has(t.kind):
			continue
		var id := t.get_instance_id()
		if _laid.has(id) and t.position.distance_to(_you.position) > 620.0:
			continue
		if not _laid.has(id):
			_laid[id] = LitFigure.dress(t)
			(_laid[id] as LitFigure).lie(t.kind)
			t.z_index = Z_WHO
		(_laid[id] as LitFigure).stand_in(_light_for(t.position))


func _pieces() -> void:
	var ids := {}
	for p: Dictionary in pieces.call():
		var at: Vector2 = p["pos"]
		if not LitFigure.has(p["sheet"]) or at.distance_to(_you.position) > 620.0:
			continue
		ids[p["id"]] = true
		if not _bits.has(p["id"]):
			var n := Node2D.new()
			n.name = "LitPiece"
			_scenery.add_child(n)
			_bits[p["id"]] = LitFigure.dress(n)
			(_bits[p["id"]] as LitFigure).lie(p["sheet"])
			if p.has("swirl"):
				n.add_child(_swirl(p["swirl"]))
		var f: LitFigure = _bits[p["id"]]
		var n := f.get_parent() as Node2D
		n.position = at
		n.z_index = Z_FLAT if bool(p.get("flat", false)) else Z_WHO
		var r := _light_for(at)
		f.stand_in(r)
		var too := next_to(at, r)
		f.lit_too(too[0], too[1])
		var own := room_at(at)
		f.be(int(p.get("frame", 0)), float(p.get("sink", 0.0)), float(p.get("tall", 99.0)))
		f.fade(_seen(at, own, too if own == r else next_to(at, own)))
	for id in _bits.keys():
		if not ids.has(id):
			(_bits[id] as LitFigure).get_parent().queue_free()
			_bits.erase(id)


## What turns in a portal's ring, in its own colour.
func _swirl(tint: Color) -> ColorRect:
	var r := ColorRect.new()
	r.material = ShaderMaterial.new()
	(r.material as ShaderMaterial).shader = load(LitRoom.DIR + "swirl.gdshader")
	r.size = Vector2(64, 72)
	r.position = Vector2(-32, -62)        # its middle is the ring's (figures.py, portal)
	r.color = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The nearest flame to you: a companion's, one that stands by itself, or the light in someone's lantern (a softer one, so a flame
## near you comes first).
func _update_flame(delta: float) -> void:
	var best := INF
	var held: Array = []
	for f in flames_carried.call():
		var d := (f[0] as Vector2).distance_to(_you.position)
		if d < best:
			best = d
			held = f
	_lantern = false
	for who: Node2D in [_you] + actors.call():
		if who is PlayerView and who.position.distance_to(_you.position) + 120.0 < best:
			for c in who.get_children():
				if c is LanternView and (c as LanternView).visible:
					best = who.position.distance_to(_you.position) + 120.0
					held = [who.position, 9.0, 0.62]
					_lantern = true
	if held.is_empty():
		_flame.w = move_toward(_flame.w, 0.0, delta * 3.0)
		return
	var to := Vector3(held[0].x, held[0].y + 4.8, float(held[1]) + 1.4 * sin(_t * 2.1))
	var from := Vector3(_flame.x, _flame.y, _flame.z)
	var p := to if _flame.w <= 0.01 or delta <= 0.0 or from.distance_to(to) > 160.0 else from.lerp(to, 1.0 - exp(-14.0 * delta))
	var strong := LitRoom.flicker(_t, 9.0) * float(held[2])
	_flame = Vector4(p.x, p.y, p.z, move_toward(_flame.w, strong, delta * 4.0) if delta > 0.0 else strong)


func _tick(delta: float) -> void:
	_t += delta
	_tint.color = Color.WHITE
	_update_flame(delta)
	var day: Vector4 = beam_now.call()
	var p := _you.position
	_about.clear()
	for r: LitRoom in rooms.values():
		r.visible = r.state == LitRoom.HERE and (r == focus or r.view.grow(24.0).intersects(Rect2(p - Vector2(560, 360), Vector2(1120, 720))))
		if r.visible:
			_about.append(r)
	var too := next_to(p, focus)
	for r: LitRoom in rooms.values():
		if r.state == LitRoom.HERE:
			r.open = minf(1.0, r.open + delta / LitRoom.COME)
		r.stand = 1.0 - too[1] if r == focus else (too[1] if r == too[0] else 0.0)
		if not r.visible:
			continue
		var u := LitRoom.units(Vector2(_flame.x, _flame.y), r.centre)
		r.flame = Vector4(u.x, u.y, _flame.z / LitRoom.UNIT / LitRoom.LS, _flame.w)
		var b := LitRoom.units(Vector2(day.x, day.y), r.centre)
		r.beam = Vector4(b.x, b.y, day.z, day.w if day.w > 0.0 and r.view.has_point(Vector2(day.x, day.y)) else 0.0)
	var here := _gather()
	for r: LitRoom in rooms.values():
		if r.visible:
			var feet := PackedVector4Array()
			var shade := [Vector4(0, 99, 0.1, 0.1), Vector4(0, 99, 0.1, 0.1)]
			for a: Node2D in here:
				if feet.size() >= LitRoom.FEET or not r.view.has_point(a.position):
					continue
				var at := LitRoom.units(a.position, r.centre)
				feet.append(Vector4(at.x, at.y, 0.55 if a is PlayerView else 0.45, 0.33 if a is PlayerView else 0.41))
				if a == _you:
					shade[0] = Vector4(at.x, at.y, 0.20, 1.18)
				elif a == _fox:
					shade[1] = Vector4(at.x, at.y, 0.20, 0.55)
			feet.resize(LitRoom.FEET)
			r.tick(delta, feet, shade)
	_things()
	_pieces()
	for d: Dictionary in [_figs, _bits, _laid]:
		for f in d.values():
			if is_instance_valid(f):
				(f as LitFigure).relight()
	_carried.visible = _flame.w > 0.02 and not _lantern
	if _carried.visible:
		var side := LitRoom.flame_side(0.17)
		_carried.position = Vector2(_flame.x, _flame.y - _flame.z) - Vector2(side * 0.5, side * 0.62)
		_carried.color = Color(minf(_flame.w, 1.2), 0.37, 0)
	_shaft.visible = day.w > 0.0
	if _shaft.visible:
		_shaft.position = Vector2(day.x, day.y) + Vector2(-119, -330)
		_shaft.material.set_shader_parameter("level", day.w)
