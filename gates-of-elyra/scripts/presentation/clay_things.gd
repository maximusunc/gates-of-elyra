class_name ClayThings
extends Node2D
## What stands and floats in a world of modelling clay (ClayGround): each a picture out of one sheet (things.png, 3 texels a game px), photographed in the same light
## as the floor its shadow is on. Leaves and reeds lean with the wind and crowns thin over whoever is behind them (assets/clay_card.gdshader); a family of ducks goes
## down the river; everybody walking gets the clay's light, a small shadow and footprints. Presentation only: what's solid is the spec's own.

const PX := 3.0

static var _index: Dictionary = {}
static var _cut: Dictionary = {}

var _ground: ClayGround
var _crowns: Array = []             # [Sprite2D, its box in the world]
var _prints := PillowPrints.new("res://assets/clay_print.gdshader", 0.5, 1.45)
var _family: Array = []             # the ducks: [Sprite2D, how far behind, how far down, its own beat]
var _floats := -1


## One picture out of the sheet, with where its foot is ("foot", texels from its top left corner).
static func picture(art: String, n: String) -> AtlasTexture:
	if _index.is_empty():
		_index = WorldData.load_json(art + "things.json")
	if not _cut.has(n):
		var a: Array = _index[n]["at"]
		var t := AtlasTexture.new()
		t.atlas = load(art + "things.png")
		t.region = Rect2(a[0], a[1], a[2], a[3])
		t.set_meta("foot", Vector2(_index[n]["foot"][0], _index[n]["foot"][1]))
		_cut[n] = t
	return _cut[n]


## `data`: the spec; its `clay` block has "things" [[picture, x, y], ...] and "ducks" (how far down the river they swim).
func setup(scenery: Node2D, ground: ClayGround, style: ArtStyle, data: Dictionary) -> void:
	name = "ClayThings"
	_ground = ground
	var art := String(style.entity("ground")["tiles"])
	var clay: Dictionary = data["clay"]
	for t: Array in clay["things"]:
		var s := _stand(art, String(t[0]), Vector2(t[1], t[2]))
		match String(_index[t[0]]["sort"]):
			"deck":
				_ground.add_deck(s)
			"float":
				_ground.add_child(s)
			"tree":
				var box := Rect2(s.position + s.offset / PX, s.texture.get_size() / PX)
				_crowns.append([s, box.grow_individual(-9, -4, -9, -22)])
				scenery.add_child(s)
			_:
				scenery.add_child(s)
	for i in 4 if clay.has("ducks") else 0:
		var s := _stand(art, "duck" if i == 0 else "duckling", Vector2.ZERO)
		_family.append([s, [0.0, 34.0, 53.0, 72.0][i], float(clay["ducks"]) + [0.0, 3.0, -3.0, 2.0][i], i * 2.0])
		scenery.add_child(s)
	add_child(_prints)
	_float_by()


func _stand(art: String, n: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture = picture(art, n)
	s.centered = false
	s.offset = -(s.texture.get_meta("foot") as Vector2)
	s.scale = Vector2.ONE / PX
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sort := String(_index[n]["sort"])
	if sort in ["tree", "tuft", "reed"]:
		s.material = _ground.material_for(sort)
	return s


## Everyone alive, once a frame.
func see(who: Array, delta: float, view: Rect2) -> void:
	if int(_ground.seconds() * StopMotion.THINGS) != _floats:
		_floats = int(_ground.seconds() * StopMotion.THINGS)
		_float_by()
	var shades: Array = _family.map(func(d: Array) -> Array: return [d[0].position + Vector2(3, 1), 13.0 if d == _family[0] else 7.5, 0.5])
	for c: Array in _crowns:
		var hides := who.any(func(n: Node2D) -> bool: return n.position.y < c[0].position.y and (c[1] as Rect2).intersects(Rect2(n.position.x - 5, n.position.y - 26, 10, 24)))
		var want := 0.28 if hides else 1.0
		if c[0].modulate.a != want:
			c[0].modulate.a = move_toward(c[0].modulate.a, want, delta * 3.0)
	for n: Node2D in who:
		if n.material == null or n.material is CanvasItemMaterial:
			n.material = _ground.material_for("people" if n is PlayerView else "walks")
		if not n.visible or not view.grow(60.0).has_point(n.position):
			continue
		var person := n is PlayerView
		var dry := n.position.y < ClayGround.bank(n.position.x) + 3.0
		shades.append([n.position, 10.0 if person else 12.0, 0.85 if dry else 0.45])
		if dry:
			_prints.walk(n.get_instance_id(), n.position + Vector2(0, 0.5), 5.0 if person else 3.6, 12.0 if person else 9.0)
	_ground.set_shades(shades)
	_ground.set_prints(_prints.get_texture(), _prints.update(delta, view))


## The ducks, a step further down the river (a new picture of them 6 times a second, like the water they're on).
func _float_by() -> void:
	var t := floorf(_ground.seconds() * StopMotion.THINGS) / StopMotion.THINGS
	for d: Array in _family:
		var s: Sprite2D = d[0]
		var x := 1190.0 - fposmod(300.0 + 13.0 * t - float(d[1]), 800.0) + 2.0 * sin(t * 5.0 + float(d[3]))
		s.position = Vector2(x, ClayGround.rope(x, d[2], _ground.rocks()) + 1.2 * sin(t * 3.2 + float(d[3]))).round()
		s.rotation = 0.06 * sin(t * 3.2 + float(d[3]) + 1.0)
