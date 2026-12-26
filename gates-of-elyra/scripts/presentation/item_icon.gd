class_name ItemIcon
## Little procedural pictures of items, for the hotbar, the use button and a catch popping up. Drawn with a
## CanvasItem's own draw calls, so there's no art to ship for them yet: a rod, a fish, a boot, a bit of
## sea-glass. `key` is the item's key from the server (Server.Fishing: "rod", "minnow", "old_boot", ...);
## `kind` is its category ("tool", "fish", "rare_fish", "material").

const INK := Color(0.16, 0.12, 0.10)


## Draw the icon for `key` centred at `c`, about `size` pixels across.
static func draw(ci: CanvasItem, key: String, kind: String, c: Vector2, size: float, tint := Color(0.8, 0.84, 0.88), alpha := 1.0) -> void:
	var s := size / 24.0
	if key == "rod":
		_draw_rod(ci, c, s, alpha)
	elif key == "lantern":
		draw_lantern(ci, c, s, alpha)
	elif key == "firefly":
		draw_firefly(ci, c, s, alpha)
	elif key == "axe":
		draw_axe(ci, c, s, alpha)
	elif key == "stone":
		draw_stone(ci, c, s, tint, alpha)
	elif key == "wood":
		draw_wood(ci, c, s, tint, alpha)
	elif key == "driftwood":
		draw_driftwood(ci, c, s, tint, alpha)
	elif key == "spark":
		draw_spark(ci, c, s, tint, alpha)
	elif key == "coin":
		draw_coin(ci, c, s, alpha)
	elif key == "seat":
		draw_seat(ci, c, s, alpha)
	elif key == "chimes":
		_draw_chimes(ci, c, s, alpha)
	elif key == "paper_lamp":
		_draw_paper_lamp(ci, c, s, alpha)
	elif key == "sprout":
		_draw_sprout(ci, c, s, alpha)
	elif key == "nook":
		_draw_nook(ci, c, s, alpha)
	elif key == "drowsy_blossom" or key == "moss_mint" or key == "sleepbud":
		draw_herb(ci, key, c, s, alpha)
	elif key == "drowse_tea":
		draw_cup(ci, c, s, tint, alpha)
	elif key == "bar_glass":
		draw_drink(ci, "ll_dusk_cordial", c, s, Color(0.86, 0.40, 0.52), alpha)   # the use button's "Order" (Lingerlong)
	elif key == "kettle":
		draw_kettle(ci, c, s, alpha)
	elif key == "offcut" or key == "kept_offcut":
		OffcutDraw.draw_chip(ci, c + Vector2(0, 6) * s, 1.5 * s, 0.0)   # Glintwold's secret, in the bag and the cabinet
	elif key == "old_boot":
		_draw_boot(ci, c, s, tint, alpha)
	elif key == "sea_glass":
		_draw_glass(ci, c, s, tint, alpha)
	elif kind == "drink":
		draw_drink(ci, key, c, s, tint, alpha)
	elif (kind == "fish" or kind == "rare_fish") and item_texture(key) == null:     # (a crab has its own picture)
		draw_fish(ci, c, s * 1.1, tint, kind == "rare_fish", alpha)
	else:
		var tex := item_texture(key)
		if tex != null:
			# THE WORLD KIT: a world's own item draws its picture, `res://assets/sprites/items/<key>.png`, scaled to fit.
			var k := size / maxf(tex.get_width(), tex.get_height())
			var sz := Vector2(tex.get_width(), tex.get_height()) * k
			ci.draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false, Color(1, 1, 1, alpha))
		else:
			ci.draw_circle(c, 6.0 * s, Color(tint, alpha))


const ITEM_SPRITES := "res://assets/sprites/items/%s.png"
static var _textures: Dictionary = {}   # key -> Texture2D, or null when there's none (looked up once)


## A world's own item picture (docs/world-kit.md, "Items a world adds"), or null. Cached: a lookup per key, ever.
static func item_texture(key: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var path := ITEM_SPRITES % key
	var tex: Texture2D = load(path) if key != "" and ResourceLoader.exists(path) else null
	_textures[key] = tex
	return tex


## A paper lamp hanging from a crook of wood (the Use button's "Light", Dozewood's Lamp Round), glowing warm.
static func _draw_paper_lamp(ci: CanvasItem, c: Vector2, s: float, alpha: float) -> void:
	var wood := Color(0.52, 0.38, 0.30, alpha)
	ci.draw_line(c + Vector2(-8, 11) * s, c + Vector2(-8, -8) * s, wood, 2.2 * s, true)
	ci.draw_line(c + Vector2(-8, -8) * s, c + Vector2(2, -11) * s, wood, 2.2 * s, true)
	ci.draw_line(c + Vector2(2, -11) * s, c + Vector2(2, -6) * s, Color(0.9, 0.86, 0.80, 0.8 * alpha), 0.9 * s, true)
	ci.draw_circle(c + Vector2(2, 1) * s, 9.0 * s, Color(1.0, 0.74, 0.40, 0.22 * alpha))
	ci.draw_circle(c + Vector2(2, 1) * s, 5.6 * s, Color(1.0, 0.93, 0.78, alpha))
	ci.draw_circle(c + Vector2(2, 1.5) * s, 2.8 * s, Color(1.0, 0.76, 0.42, alpha))
	ci.draw_arc(c + Vector2(2, 1) * s, 5.6 * s, 0.0, TAU, 16, Color(0.62, 0.46, 0.36, alpha), 1.0 * s, true)


## A nook's crook with a little name tag tied on, over a dip of moss (the Use button's "Make it yours" and "Arrange",
## Dozewood's nooks).
static func _draw_nook(ci: CanvasItem, c: Vector2, s: float, alpha: float) -> void:
	# a little house in a tree (Dozewood's nook cottages): a round crown over a stout trunk with a lit round door
	var moss := Color(0.40, 0.60, 0.44, alpha)
	var wood := Color(0.56, 0.42, 0.34, alpha)
	var warm := Color(1.0, 0.82, 0.52, alpha)
	ci.draw_rect(Rect2(c + Vector2(-7, -2) * s, Vector2(14, 13) * s), wood)
	ci.draw_circle(c + Vector2(0, -5) * s, 9.0 * s, moss)
	ci.draw_circle(c + Vector2(-6, -1) * s, 5.0 * s, moss)
	ci.draw_circle(c + Vector2(6, -1) * s, 5.0 * s, moss)
	ci.draw_rect(Rect2(c + Vector2(-2.6, 6) * s, Vector2(5.2, 5) * s), warm)
	ci.draw_circle(c + Vector2(0, 6) * s, 2.6 * s, warm)


## A seedling coming up out of a little mound of soil (the Use button's "Plant", Dozewood's Night Garden).
static func _draw_sprout(ci: CanvasItem, c: Vector2, s: float, alpha: float) -> void:
	var soil := Color(0.36, 0.28, 0.30, alpha)
	var stem := Color(0.42, 0.68, 0.42, alpha)
	var leaf := Color(0.58, 0.84, 0.52, alpha)
	ci.draw_set_transform(c + Vector2(0, 8) * s, 0.0, Vector2(1.0, 0.45))
	ci.draw_circle(Vector2.ZERO, 9.0 * s, soil)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_line(c + Vector2(0, 8) * s, c + Vector2(0, -3) * s, stem, 2.0 * s, true)
	for side in [-1.0, 1.0]:
		ci.draw_set_transform(c + Vector2(side * 4.6, -5.0) * s, -side * 0.5, Vector2(1.0, 0.5))
		ci.draw_circle(Vector2.ZERO, 4.8 * s, leaf, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(c + Vector2(0, -4) * s, 1.6 * s, leaf, true, -1.0, true)


## DOZEWOOD's herbs for drowse-tea (issue #182): a drowsy blossom (pale lilac petals on a bent stem), a sprig of
## moss-mint (round green leaves in pairs) and a lilac sleepbud (a closed bud in its cup of sepals). Also drawn on
## the ground where they grow (HarvestDirector.PickupView).
static func draw_herb(ci: CanvasItem, key: String, c: Vector2, s: float, alpha := 1.0) -> void:
	var stem := Color(0.36, 0.52, 0.40, alpha)
	if key == "drowsy_blossom":
		ci.draw_line(c + Vector2(-1, 10) * s, c + Vector2(0, 0) * s, stem, 1.4 * s, true)
		ci.draw_line(c + Vector2(0, 0) * s, c + Vector2(3, -3) * s, stem, 1.2 * s, true)
		ci.draw_circle(c + Vector2(-3, 6) * s, 2.0 * s, Color(0.44, 0.62, 0.46, alpha))
		var head := c + Vector2(4, -5) * s
		for k in 5:
			var a := TAU * float(k) / 5.0 + 0.3
			ci.draw_circle(head + Vector2(cos(a), sin(a) * 0.8) * 3.6 * s, 2.6 * s, Color(0.86, 0.80, 1.0, alpha))
		ci.draw_circle(head, 1.6 * s, Color(1.0, 0.90, 0.62, alpha))
	elif key == "moss_mint":
		ci.draw_line(c + Vector2(0, 10) * s, c + Vector2(0, -8) * s, stem, 1.4 * s, true)
		var leaf := Color(0.52, 0.80, 0.62, alpha)
		var dark := Color(0.36, 0.62, 0.48, alpha)
		for k in 3:
			var y := 6.0 - 6.0 * float(k)
			var r := 3.4 - 0.6 * float(k)
			ci.draw_circle(c + Vector2(-3.4, y) * s, r * s, dark if k == 0 else leaf)
			ci.draw_circle(c + Vector2(3.4, y - 1.0) * s, r * s, leaf if k == 0 else dark)
		ci.draw_circle(c + Vector2(0, -9) * s, 1.8 * s, Color(0.70, 0.90, 0.74, alpha))
	else:
		ci.draw_line(c + Vector2(1, 10) * s, c + Vector2(0, -1) * s, stem, 1.4 * s, true)
		ci.draw_circle(c + Vector2(3, 5) * s, 1.8 * s, Color(0.44, 0.62, 0.46, alpha))
		var bud := PackedVector2Array([c + Vector2(0, -12) * s, c + Vector2(4, -6) * s, c + Vector2(3, -2) * s,
			c + Vector2(-3, -2) * s, c + Vector2(-4, -6) * s])
		ci.draw_colored_polygon(bud, Color(0.72, 0.58, 0.90, alpha))
		ci.draw_line(c + Vector2(0, -11) * s, c + Vector2(1, -4) * s, Color(0.88, 0.80, 1.0, alpha), 1.0 * s, true)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3) * s, c + Vector2(4, -3) * s, c + Vector2(0, 1) * s]), stem)


## A cup of DROWSE-TEA: a round pale cup on a saucer, the tea's colour (`tint`, the day's flavour) inside, a wisp of
## steam. `steam` 0 leaves the wisp off (the cup in a sipper's hands draws its own).
static func draw_cup(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha := 1.0, steam := 1.0) -> void:
	var china := Color(0.94, 0.92, 0.98, alpha)
	var shade := Color(0.72, 0.68, 0.84, alpha)
	ci.draw_set_transform(c + Vector2(0, 8) * s, 0.0, Vector2(1.0, 0.32))
	ci.draw_circle(Vector2.ZERO, 10.0 * s, shade)
	ci.draw_circle(Vector2(0, -1.5) * s, 9.0 * s, china)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var body := PackedVector2Array([c + Vector2(-7, -2) * s, c + Vector2(7, -2) * s, c + Vector2(5, 6) * s, c + Vector2(-5, 6) * s])
	ci.draw_colored_polygon(body, china)
	ci.draw_line(c + Vector2(-5, 6) * s, c + Vector2(5, 6) * s, shade, 1.0 * s, true)
	ci.draw_arc(c + Vector2(8.5, 1.5) * s, 2.6 * s, -PI * 0.5, PI * 0.5, 8, china, 1.4 * s, true)
	ci.draw_set_transform(c + Vector2(0, -2) * s, 0.0, Vector2(1.0, 0.36))
	ci.draw_circle(Vector2.ZERO, 7.0 * s, shade)
	ci.draw_circle(Vector2.ZERO, 6.0 * s, Color(tint, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if steam > 0.0:
		var w := Color(1, 1, 1, 0.55 * alpha * steam)
		ci.draw_line(c + Vector2(-2, -5) * s, c + Vector2(-3, -9) * s, w, 1.0 * s, true)
		ci.draw_line(c + Vector2(-3, -9) * s, c + Vector2(-1, -12) * s, w, 1.0 * s, true)
		ci.draw_line(c + Vector2(2, -5) * s, c + Vector2(3, -8) * s, w, 1.0 * s, true)


const DRINKS_PATH := "res://data/drinks.json"
static var _drinks: Dictionary = {}


## How a drink looks (data/drinks.json): { vessel, hot, fizz, sparkle, garnish }, {} for one it doesn't know.
static func drink_look(key: String) -> Dictionary:
	if _drinks.is_empty():
		_drinks = WorldData.load_json(DRINKS_PATH).get("drinks", {})
		if _drinks.is_empty():
			_drinks = { "": {} }
	return _drinks.get(key, {})


## A DRINK (Lingerlong's bar, docs/worlds/lingerlong.md): its vessel (data/drinks.json) in pale glass or warm
## china, the drink's colour inside, a garnish, and a wisp of steam for a hot one, bubbles for a fizzy one.
## `extra` 0 leaves the steam and bubbles off (a drink in a sipper's hand draws its own).
static func draw_drink(ci: CanvasItem, key: String, c: Vector2, s: float, tint: Color, alpha := 1.0, extra := 1.0) -> void:
	var look := drink_look(key)
	var vessel := String(look.get("vessel", "tumbler"))
	var glass := Color(0.88, 0.92, 1.0, 0.38 * alpha)
	var rim := Color(0.96, 0.98, 1.0, 0.85 * alpha)
	var drink := Color(tint, 0.92 * alpha)
	var top := Vector2.ZERO       # where the drink's surface is (the garnish and the steam sit there)
	match vessel:
		"flute":
			ci.draw_rect(Rect2(c + Vector2(-3.5, -9) * s, Vector2(7, 11) * s), glass)
			ci.draw_rect(Rect2(c + Vector2(-3, -6) * s, Vector2(6, 8) * s), drink)
			ci.draw_line(c + Vector2(0, 2) * s, c + Vector2(0, 8) * s, rim, 1.2 * s, true)
			ci.draw_line(c + Vector2(-4, 8.5) * s, c + Vector2(4, 8.5) * s, rim, 1.4 * s, true)
			ci.draw_line(c + Vector2(-3.5, -9) * s, c + Vector2(3.5, -9) * s, rim, 0.8 * s, true)
			top = c + Vector2(0, -6) * s
		"coupe":
			var bowl := PackedVector2Array([c + Vector2(-8, -5) * s, c + Vector2(8, -5) * s, c + Vector2(3, 1) * s, c + Vector2(-3, 1) * s])
			ci.draw_colored_polygon(bowl, glass)
			var fill := PackedVector2Array([c + Vector2(-6.6, -3.5) * s, c + Vector2(6.6, -3.5) * s, c + Vector2(3, 0.6) * s, c + Vector2(-3, 0.6) * s])
			ci.draw_colored_polygon(fill, drink)
			ci.draw_line(c + Vector2(0, 1) * s, c + Vector2(0, 8) * s, rim, 1.2 * s, true)
			ci.draw_line(c + Vector2(-4.5, 8.5) * s, c + Vector2(4.5, 8.5) * s, rim, 1.4 * s, true)
			ci.draw_line(c + Vector2(-8, -5) * s, c + Vector2(8, -5) * s, rim, 0.9 * s, true)
			top = c + Vector2(0, -3.5) * s
		"goblet":
			var gb := PackedVector2Array([c + Vector2(-6, -7) * s, c + Vector2(6, -7) * s, c + Vector2(5, 0) * s, c + Vector2(0, 2.5) * s, c + Vector2(-5, 0) * s])
			ci.draw_colored_polygon(gb, Color(0.86, 0.62, 0.32, 0.9 * alpha))
			var gf := PackedVector2Array([c + Vector2(-5, -6) * s, c + Vector2(5, -6) * s, c + Vector2(4.2, -1) * s, c + Vector2(-4.2, -1) * s])
			ci.draw_colored_polygon(gf, drink)
			ci.draw_line(c + Vector2(0, 2) * s, c + Vector2(0, 7.5) * s, Color(0.86, 0.62, 0.32, alpha), 1.6 * s, true)
			ci.draw_line(c + Vector2(-4, 8) * s, c + Vector2(4, 8) * s, Color(0.86, 0.62, 0.32, alpha), 1.6 * s, true)
			ci.draw_line(c + Vector2(-6, -7) * s, c + Vector2(6, -7) * s, Color(1.0, 0.86, 0.56, alpha), 0.9 * s, true)
			top = c + Vector2(0, -6) * s
		"mug":
			var china := Color(0.92, 0.86, 0.80, alpha)
			ci.draw_rect(Rect2(c + Vector2(-6, -6) * s, Vector2(12, 13) * s), china)
			ci.draw_arc(c + Vector2(7, 0.5) * s, 3.2 * s, -PI * 0.5, PI * 0.5, 8, china, 1.8 * s, true)
			ci.draw_set_transform(c + Vector2(0, -6) * s, 0.0, Vector2(1.0, 0.34))
			ci.draw_circle(Vector2.ZERO, 6.0 * s, Color(0.72, 0.64, 0.60, alpha))
			ci.draw_circle(Vector2.ZERO, 5.0 * s, drink)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ci.draw_line(c + Vector2(-6, 2) * s, c + Vector2(6, 2) * s, Color(0.74, 0.40, 0.46, alpha), 1.4 * s, true)
			top = c + Vector2(0, -6) * s
		_:   # a tumbler
			var tb := PackedVector2Array([c + Vector2(-6, -7) * s, c + Vector2(6, -7) * s, c + Vector2(5, 8) * s, c + Vector2(-5, 8) * s])
			ci.draw_colored_polygon(tb, glass)
			var tf := PackedVector2Array([c + Vector2(-5.6, -3) * s, c + Vector2(5.6, -3) * s, c + Vector2(4.6, 7) * s, c + Vector2(-4.6, 7) * s])
			ci.draw_colored_polygon(tf, drink)
			ci.draw_line(c + Vector2(-6, -7) * s, c + Vector2(6, -7) * s, rim, 0.9 * s, true)
			ci.draw_line(c + Vector2(-5, 8) * s, c + Vector2(5, 8) * s, rim, 1.2 * s, true)
			top = c + Vector2(0, -3) * s
	# a glint down the glass
	if vessel != "mug" and vessel != "goblet":
		ci.draw_line(c + Vector2(-2.4, -5) * s, c + Vector2(-2.4, -1) * s, Color(1, 1, 1, 0.55 * alpha), 0.8 * s, true)
	match String(look.get("garnish", "none")):
		"slice":
			ci.draw_arc(top + Vector2(4.5, -0.5) * s, 2.6 * s, PI * 0.9, PI * 2.1, 8, Color(0.98, 0.84, 0.40, alpha), 1.6 * s, true)
		"sprig":
			ci.draw_line(top + Vector2(2, 0) * s, top + Vector2(4, -6) * s, Color(0.40, 0.62, 0.40, alpha), 1.0 * s, true)
			ci.draw_circle(top + Vector2(4, -6.5) * s, 1.6 * s, Color(0.80, 0.66, 0.98, alpha))
			ci.draw_circle(top + Vector2(5.2, -4.6) * s, 1.2 * s, Color(0.86, 0.74, 1.0, alpha))
	if extra > 0.0:
		if bool(look.get("hot", false)):
			var w := Color(1, 1, 1, 0.55 * alpha * extra)
			ci.draw_line(top + Vector2(-2, -2) * s, top + Vector2(-3, -6) * s, w, 1.0 * s, true)
			ci.draw_line(top + Vector2(-3, -6) * s, top + Vector2(-1, -9) * s, w, 1.0 * s, true)
			ci.draw_line(top + Vector2(2, -2) * s, top + Vector2(3, -5) * s, w, 1.0 * s, true)
		if bool(look.get("fizz", false)):
			var b := Color(1, 1, 1, 0.7 * alpha * extra)
			for q in [Vector2(-1.5, 3), Vector2(1.2, 0.5), Vector2(0, 5), Vector2(1.8, 3.5)]:
				ci.draw_circle(top + q * s, 0.55 * s, b)


## A round kettle on its hook (the use button's "Brew"): a fat belly, a spout, a lid knob, a puff of steam.
static func draw_kettle(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0) -> void:
	var iron := Color(0.30, 0.30, 0.38, alpha)
	var shine := Color(0.56, 0.56, 0.68, alpha)
	ci.draw_arc(c + Vector2(0, -4) * s, 5.0 * s, PI, TAU, 10, iron, 1.4 * s, true)
	ci.draw_line(c + Vector2(4, 2) * s, c + Vector2(11, -3) * s, iron, 2.4 * s, true)
	ci.draw_set_transform(c + Vector2(0, 4) * s, 0.0, Vector2(1.0, 0.8))
	ci.draw_circle(Vector2.ZERO, 8.0 * s, iron)
	ci.draw_circle(Vector2(-3, -3) * s, 2.4 * s, shine)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(c + Vector2(0, -3) * s, 1.6 * s, shine)
	ci.draw_circle(c + Vector2(12, -7) * s, 2.4 * s, Color(1, 1, 1, 0.5 * alpha))
	ci.draw_circle(c + Vector2(10, -11) * s, 1.8 * s, Color(1, 1, 1, 0.35 * alpha))


## Hanging chimes (the Use button's "Ring", Dozewood): a bar and four tubes of falling length on threads.
static func _draw_chimes(ci: CanvasItem, c: Vector2, s: float, alpha: float) -> void:
	var wood := Color(0.46, 0.32, 0.22, alpha)
	var metal := Color(0.80, 0.82, 0.90, alpha)
	var dark := Color(0.40, 0.42, 0.52, alpha)
	ci.draw_line(c + Vector2(-9, -8) * s, c + Vector2(9, -8) * s, wood, 2.2 * s, true)
	for k in 4:
		var x := -6.0 + 4.0 * float(k)
		var top := c + Vector2(x, -8) * s
		var hang := top + Vector2(0, 3) * s
		ci.draw_line(top, hang, Color(0.9, 0.88, 0.84, 0.8 * alpha), 0.8 * s, true)
		var length := 11.0 - 2.0 * float(k)
		ci.draw_line(hang, hang + Vector2(0, length) * s, dark, 2.6 * s, true)
		ci.draw_line(hang + Vector2(-0.5, 0) * s, hang + Vector2(-0.5, length) * s, metal, 1.0 * s, true)


## A fishing rod laid corner to corner: a cane, a little reel, a line down to a hook.
static func _draw_rod(ci: CanvasItem, c: Vector2, s: float, alpha: float) -> void:
	var butt := c + Vector2(-8, 9) * s
	var tip := c + Vector2(9, -9) * s
	ci.draw_line(butt, tip, Color(0.46, 0.32, 0.18, alpha), 2.6 * s, true)
	ci.draw_line(butt, butt.lerp(tip, 0.28), Color(0.30, 0.20, 0.12, alpha), 3.2 * s, true)
	ci.draw_circle(butt.lerp(tip, 0.2) + Vector2(2, 2) * s, 2.4 * s, Color(0.72, 0.74, 0.78, alpha))
	ci.draw_line(tip, tip + Vector2(0, 12) * s, Color(0.94, 0.94, 0.90, 0.85 * alpha), 0.8 * s, true)
	ci.draw_arc(tip + Vector2(-1.6, 12) * s, 1.6 * s, 0.0, PI, 6, Color(0.80, 0.80, 0.84, alpha), 1.0 * s, true)


## A fish, side on, nose to the right. A rare one gets a soft glow and a sparkle.
static func draw_fish(ci: CanvasItem, c: Vector2, s: float, tint: Color, rare := false, alpha := 1.0) -> void:
	if rare:
		ci.draw_circle(c, 10.0 * s, Color(1.0, 0.95, 0.70, 0.22 * alpha))
	var body := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		body.append(c + Vector2(cos(a) * 7.0, sin(a) * 3.6) * s)
	var tail := PackedVector2Array([c + Vector2(-5.5, 0) * s, c + Vector2(-10.5, -4.2) * s, c + Vector2(-10.5, 4.2) * s])
	ci.draw_colored_polygon(tail, Color(tint.darkened(0.15), alpha))
	ci.draw_colored_polygon(body, Color(tint, alpha))
	ci.draw_line(c + Vector2(-2, -3.2) * s, c + Vector2(2, -3.4) * s, Color(tint.lightened(0.3), alpha), 1.0 * s, true)
	ci.draw_circle(c + Vector2(4.2, -0.8) * s, 0.9 * s, Color(INK, alpha))
	if rare:
		var sp := c + Vector2(6, -6) * s
		ci.draw_line(sp + Vector2(-2.5, 0) * s, sp + Vector2(2.5, 0) * s, Color(1, 1, 0.9, alpha), 1.0 * s)
		ci.draw_line(sp + Vector2(0, -2.5) * s, sp + Vector2(0, 2.5) * s, Color(1, 1, 0.9, alpha), 1.0 * s)


static func _draw_boot(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-5, -8) * s, c + Vector2(1, -8) * s, c + Vector2(1, 2) * s, c + Vector2(8, 3) * s,
		c + Vector2(8, 8) * s, c + Vector2(-5, 8) * s])
	ci.draw_colored_polygon(pts, Color(tint, alpha))
	ci.draw_line(c + Vector2(-5, 8) * s, c + Vector2(8, 8) * s, Color(tint.darkened(0.4), alpha), 1.6 * s)
	ci.draw_line(c + Vector2(-5, -6) * s, c + Vector2(1, -6) * s, Color(tint.lightened(0.2), alpha), 1.0 * s)


## A little lantern: a driftwood frame and handle round a sea-glass window, a firefly glowing inside.
static func draw_lantern(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0, glow := 1.0) -> void:
	var wood := Color(0.56, 0.42, 0.28, alpha)
	ci.draw_circle(c + Vector2(0, 1) * s, 9.0 * s, Color(1.0, 0.82, 0.42, 0.18 * alpha * glow))
	ci.draw_arc(c + Vector2(0, -7) * s, 3.2 * s, PI, TAU, 8, wood, 1.4 * s, true)
	ci.draw_rect(Rect2(c + Vector2(-5, -5) * s, Vector2(10, 12) * s), Color(0.52, 0.80, 0.74, 0.55 * alpha))
	ci.draw_circle(c + Vector2(0, 1) * s, 2.6 * s, Color(1.0, 0.90, 0.52, alpha * (0.6 + 0.4 * glow)))
	ci.draw_rect(Rect2(c + Vector2(-6, -6) * s, Vector2(12, 2) * s), wood)
	ci.draw_rect(Rect2(c + Vector2(-6, 6) * s, Vector2(12, 2) * s), wood)
	ci.draw_line(c + Vector2(-5, -5) * s, c + Vector2(-5, 6) * s, wood, 1.0 * s)
	ci.draw_line(c + Vector2(5, -5) * s, c + Vector2(5, 6) * s, wood, 1.0 * s)


## A firefly: a soft glow round a bright point, with a hint of wings.
static func draw_firefly(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0) -> void:
	ci.draw_circle(c, 7.0 * s, Color(1.0, 0.92, 0.5, 0.22 * alpha))
	ci.draw_circle(c, 3.5 * s, Color(1.0, 0.94, 0.6, 0.5 * alpha))
	ci.draw_circle(c, 1.8 * s, Color(1.0, 1.0, 0.85, alpha))
	ci.draw_line(c + Vector2(-1, -1.5) * s, c + Vector2(-4, -4) * s, Color(1, 1, 1, 0.5 * alpha), 0.8 * s, true)
	ci.draw_line(c + Vector2(1, -1.5) * s, c + Vector2(4, -4) * s, Color(1, 1, 1, 0.5 * alpha), 0.8 * s, true)


static func draw_driftwood(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha: float) -> void:
	ci.draw_line(c + Vector2(-8, 4) * s, c + Vector2(8, -3) * s, Color(tint, alpha), 4.0 * s, true)
	ci.draw_line(c + Vector2(2, -1) * s, c + Vector2(6, -7) * s, Color(tint.darkened(0.1), alpha), 2.0 * s, true)
	ci.draw_line(c + Vector2(-7, 3) * s, c + Vector2(7, -3) * s, Color(tint.lightened(0.25), alpha), 1.0 * s, true)


static func _draw_glass(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-6, -2) * s, c + Vector2(-1, -7) * s, c + Vector2(6, -4) * s, c + Vector2(5, 4) * s,
		c + Vector2(-2, 6) * s])
	ci.draw_colored_polygon(pts, Color(tint, 0.85 * alpha))
	ci.draw_line(c + Vector2(-3, -3) * s, c + Vector2(1, -5) * s, Color(1, 1, 1, 0.7 * alpha), 1.2 * s)


## An axe laid corner to corner: a driftwood haft, a knapped river-stone head lashed on near the top.
static func draw_axe(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0) -> void:
	var butt := c + Vector2(-7, 9) * s
	var top := c + Vector2(6, -8) * s
	ci.draw_line(butt, top, Color(0.56, 0.42, 0.28, alpha), 2.8 * s, true)
	ci.draw_line(butt, butt.lerp(top, 0.3), Color(0.44, 0.32, 0.20, alpha), 3.2 * s, true)
	var head := PackedVector2Array([
		c + Vector2(1, -9) * s, c + Vector2(9, -11) * s, c + Vector2(11, -5) * s, c + Vector2(8, 0) * s, c + Vector2(2, -3) * s])
	ci.draw_colored_polygon(head, Color(0.62, 0.64, 0.68, alpha))
	ci.draw_line(c + Vector2(9, -11) * s, c + Vector2(11, -5) * s, Color(0.88, 0.90, 0.94, alpha), 1.2 * s, true)   # the edge
	ci.draw_line(c + Vector2(2, -9) * s, c + Vector2(5, -4) * s, Color(0.78, 0.66, 0.44, alpha), 1.4 * s, true)    # the lashing


## A smooth river stone, lit from the upper left.
static func draw_stone(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		pts.append(c + Vector2(cos(a) * 8.0, sin(a) * 5.6 + 1.0) * s)
	ci.draw_colored_polygon(pts, Color(tint.darkened(0.15), alpha))
	ci.draw_circle(c + Vector2(-1, 0) * s, 5.2 * s, Color(tint, alpha))
	ci.draw_circle(c + Vector2(-3, -2) * s, 1.8 * s, Color(tint.lightened(0.35), alpha))


## A split log: bark round the outside, pale rings on its cut end.
static func draw_wood(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha := 1.0) -> void:
	ci.draw_rect(Rect2(c + Vector2(-9, -4) * s, Vector2(14, 9) * s), Color(tint.darkened(0.2), alpha))
	ci.draw_rect(Rect2(c + Vector2(-9, -4) * s, Vector2(14, 2) * s), Color(tint.lightened(0.1), alpha))
	ci.draw_circle(c + Vector2(5, 0.5) * s, 4.8 * s, Color(tint.darkened(0.3), alpha))
	ci.draw_circle(c + Vector2(5, 0.5) * s, 4.0 * s, Color(0.90, 0.76, 0.54, alpha))
	ci.draw_arc(c + Vector2(5, 0.5) * s, 2.2 * s, 0.0, TAU, 10, Color(0.70, 0.52, 0.32, alpha), 0.8 * s, true)


## A spark (Ohmstead's Arcade pays in them): a small four-pointed star with a white heart.
## LINGERLONG: a gold coin, a little tilted (the use button's "Toss a coin", and the coin flying to the fountain).
static func draw_coin(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0, squash := 1.0) -> void:
	var rx := 7.0 * s * maxf(0.15, absf(squash))
	var ry := 7.0 * s
	var rim := PackedVector2Array()
	var face := PackedVector2Array()
	for k in 18:
		var a := TAU * float(k) / 18.0
		rim.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		face.append(c + Vector2(cos(a) * rx * 0.72, sin(a) * ry * 0.72))
	ci.draw_colored_polygon(rim, Color(0.72, 0.52, 0.16, alpha))
	ci.draw_colored_polygon(face, Color(0.98, 0.80, 0.34, alpha))
	ci.draw_line(c + Vector2(-rx * 0.3, -ry * 0.35), c + Vector2(rx * 0.1, -ry * 0.45), Color(1, 0.97, 0.8, alpha), 1.2 * s, true)


## LINGERLONG: a little bench seen from the front (the use button's "Sit" / "Stand up").
static func draw_seat(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0) -> void:
	var wood := Color(0.95, 0.60, 0.71, alpha)
	var stone := Color(0.96, 0.94, 0.90, alpha)
	var shade := Color(0.72, 0.65, 0.84, alpha)
	ci.draw_rect(Rect2(c + Vector2(-9, -3) * s, Vector2(18, 4) * s), wood)
	ci.draw_rect(Rect2(c + Vector2(-10, 1) * s, Vector2(20, 3) * s), stone)
	ci.draw_rect(Rect2(c + Vector2(-10, 4) * s, Vector2(20, 1.2) * s), shade)
	ci.draw_rect(Rect2(c + Vector2(-8, 5) * s, Vector2(3.5, 5) * s), stone)
	ci.draw_rect(Rect2(c + Vector2(4.5, 5) * s, Vector2(3.5, 5) * s), stone)


static func draw_spark(ci: CanvasItem, c: Vector2, s: float, tint: Color, alpha: float) -> void:
	var long := 9.0 * s
	var short := 2.2 * s
	var col := Color(tint, alpha)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -long), c + Vector2(short, 0), c + Vector2(0, long), c + Vector2(-short, 0)]), INK * Color(1, 1, 1, alpha))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-long, 0), c + Vector2(0, -short), c + Vector2(long, 0), c + Vector2(0, short)]), INK * Color(1, 1, 1, alpha))
	var l2 := long - 1.6 * s
	var s2 := short - 0.8 * s
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -l2), c + Vector2(s2, 0), c + Vector2(0, l2), c + Vector2(-s2, 0)]), col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-l2, 0), c + Vector2(0, -s2), c + Vector2(l2, 0), c + Vector2(0, s2)]), col)
	ci.draw_circle(c, 1.6 * s, Color(1, 1, 1, alpha))

