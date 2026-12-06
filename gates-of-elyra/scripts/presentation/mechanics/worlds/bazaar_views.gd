extends RefCounted
## THE BAZAAR's views for living in the market (docs/worlds/bazaar.md), used by mechanics/worlds/bazaar.gd:
##   * Goods: what every plain stall has on its counter, today's fresh-in baskets and chalk boards, and the
##     travellers' pitches with what's set out on them. ONE node in the flat layer, drawn once and again only when the
##     day or a pitch changes (no per-frame drawing).
##   * Bubbles: the market's talk, little speech bubbles over whoever is speaking, on a canvas layer of their own
##     (screen-sized text, so they read at any zoom). A few at most; each follows its speaker only while it shows.


## The goods on display, the fresh-in baskets and the pitches: a flat drawing over the stalls, redrawn on change.
class Goods extends Node2D:
	var stalls: Array = []        # [{ at: Vector2, holder_at: Vector2, goods: String, plain: bool }]
	var looks: Dictionary = {}    # goods -> { shape, colors: [Color] }
	var heaps: Dictionary = {}    # goods -> [Color]
	var fresh: Array = []         # indices into stalls
	var pitches: Array = []       # [{ at: Vector2, items: [{ key, cat, color }], cloth: Color }]

	func _draw() -> void:
		for st in stalls:
			var look: Dictionary = looks.get(String(st["goods"]), {})
			if bool(st["plain"]) and not look.is_empty():
				_draw_goods(st["at"], String(look.get("shape", "")), look.get("colors", []), _seed_of(st["at"]))
		for i in fresh:
			if int(i) >= 0 and int(i) < stalls.size():
				var st: Dictionary = stalls[int(i)]
				_draw_fresh(st["at"], st["holder_at"], heaps.get(String(st["goods"]), []), _seed_of(st["at"]))
		for p in pitches:
			_draw_pitch(p)

	static func _seed_of(at: Vector2) -> int:
		return int(absf(at.x) * 7.0 + absf(at.y) * 13.0)

	func _draw_goods(p: Vector2, shape: String, colors: Array, seed: int) -> void:
		if colors.is_empty():
			return
		var top := p + Vector2(0, 6)   # the counter's top edge
		match shape:
			"pots":
				for k in 4:
					var c: Color = colors[(seed + k) % colors.size()]
					var x := -15.0 + k * 10.0
					var r := 3.0 + float((seed + k) % 2)
					draw_circle(top + Vector2(x, -r + 0.5), r, c)
					draw_rect(Rect2(top + Vector2(x - 1.5, -r * 2.0 - 1.0), Vector2(3, 2)), c.darkened(0.2))
					draw_rect(Rect2(top + Vector2(x - r * 0.5, -r - 0.5), Vector2(1, 1)), c.lightened(0.5))
			"bottles":
				for k in 6:
					var c: Color = colors[(seed + k) % colors.size()]
					var x := -16.0 + k * 6.4
					var h := 4.0 + float((seed + k * 3) % 3)
					draw_rect(Rect2(top + Vector2(x - 1.5, -h), Vector2(3, h)), Color(c, 0.9))
					draw_rect(Rect2(top + Vector2(x - 0.5, -h - 2.0), Vector2(1, 2)), c.darkened(0.3))
					draw_rect(Rect2(top + Vector2(x - 1.0, -h + 1.0), Vector2(1, 1)), Color(1, 1, 1, 0.6))
			"bolts":
				for k in 4:
					var c: Color = colors[(seed + k) % colors.size()]
					var x := -17.0 + k * 9.0
					draw_rect(Rect2(top + Vector2(x, -4), Vector2(8, 4)), c)
					draw_rect(Rect2(top + Vector2(x, -4), Vector2(8, 1)), c.lightened(0.3))
					draw_rect(Rect2(top + Vector2(x + 7, -4), Vector2(1, 4)), c.darkened(0.35))
				var c2: Color = colors[(seed + 2) % colors.size()]
				draw_rect(Rect2(top + Vector2(-12, -7), Vector2(9, 3)), c2.lightened(0.1))
				draw_rect(Rect2(top + Vector2(4, -7), Vector2(9, 3)), (colors[(seed + 3) % colors.size()] as Color).lightened(0.1))
			"rolls":
				for k in 3:
					var c: Color = colors[(seed + k) % colors.size()]
					var y := -3.0 - k * 2.5
					draw_rect(Rect2(top + Vector2(-16 + k * 2, y), Vector2(30 - k * 4, 3)), c)
					draw_rect(Rect2(top + Vector2(-16 + k * 2, y), Vector2(30 - k * 4, 1)), c.lightened(0.35))
					for fx in [-17 + k * 2, 14 - k * 2]:
						draw_rect(Rect2(top + Vector2(fx, y + 0.5), Vector2(1, 2)), Color(0.94, 0.88, 0.74))
			"lanterns":
				# hung from the awning's edge, and two set on the counter
				for k in 4:
					var c: Color = colors[(seed + k) % colors.size()]
					var x := -15.0 + k * 10.0
					var drop := 3.0 + float((seed + k) % 3)
					draw_line(p + Vector2(x, -10), p + Vector2(x, -10 + drop), Color(0.3, 0.24, 0.18), 1.0)
					draw_rect(Rect2(p + Vector2(x - 1.5, -10 + drop), Vector2(3, 4)), c)
					draw_rect(Rect2(p + Vector2(x - 0.5, -9 + drop), Vector2(1, 2)), Color(1.0, 0.94, 0.7))
				for k in 2:
					var c: Color = colors[(seed + k + 2) % colors.size()]
					draw_rect(Rect2(top + Vector2(-8 + k * 12, -5), Vector2(4, 5)), c)
					draw_rect(Rect2(top + Vector2(-7 + k * 12, -4), Vector2(2, 3)), Color(1.0, 0.92, 0.66))

	## A basket heaped with what's fresh in, on the ground at the stall's lane side, and a little chalk board.
	func _draw_fresh(stall_at: Vector2, holder_at: Vector2, colors: Array, seed: int) -> void:
		var d := holder_at - stall_at
		d = d.normalized() if d.length() > 0.01 else Vector2.DOWN
		var side := Vector2(-d.y, d.x)
		var base := stall_at + side * 30.0 + d * 8.0 + Vector2(0, 8)
		# the basket
		draw_circle(base + Vector2(0, 3), 7.0, Color(0, 0, 0, 0.18))
		draw_rect(Rect2(base + Vector2(-7, -3), Vector2(14, 6)), Color(0.60, 0.44, 0.24))
		for k in 3:
			draw_line(base + Vector2(-7, -2 + k * 2), base + Vector2(7, -2 + k * 2), Color(0.46, 0.32, 0.16), 1.0)
		# heaped over the rim
		if not colors.is_empty():
			var spots := [Vector2(-4, -4), Vector2(0, -5), Vector2(4, -4), Vector2(-2, -7), Vector2(2, -7), Vector2(0, -9)]
			for k in spots.size():
				var c: Color = colors[(seed + k) % colors.size()]
				draw_circle(base + spots[k], 2.2, c)
				draw_rect(Rect2(base + spots[k] + Vector2(-1, -1.5), Vector2(1, 1)), c.lightened(0.45))
		# the chalk board, on the other side of the stall's corner
		var b := stall_at - side * 30.0 + d * 8.0 + Vector2(0, 8)
		draw_line(b + Vector2(-4, 4), b + Vector2(-5, 7), Color(0.40, 0.28, 0.18), 1.0)
		draw_line(b + Vector2(4, 4), b + Vector2(5, 7), Color(0.40, 0.28, 0.18), 1.0)
		draw_rect(Rect2(b + Vector2(-6, -8), Vector2(12, 12)), Color(0.42, 0.30, 0.18))
		draw_rect(Rect2(b + Vector2(-5, -7), Vector2(10, 10)), Color(0.16, 0.18, 0.17))
		var chalk := Color(0.94, 0.92, 0.84, 0.9)
		draw_line(b + Vector2(-3, -5), b + Vector2(3, -5), chalk, 1.0)
		draw_line(b + Vector2(-3, -2), b + Vector2(1, -2), chalk, 1.0)
		draw_line(b + Vector2(-3, 1), b + Vector2(2, 1), chalk, 1.0)
		if not colors.is_empty():
			draw_rect(Rect2(b + Vector2(2, -3), Vector2(2, 2)), colors[0])

	func _draw_pitch(pt: Dictionary) -> void:
		var p: Vector2 = pt["at"]
		var top := p + Vector2(0, 6)
		var cloth: Color = pt.get("cloth", Color(0.6, 0.3, 0.3))
		var items: Array = pt.get("items", [])
		if items.is_empty():
			return
		# a cloth laid over the counter, hanging down its front
		draw_rect(Rect2(top + Vector2(-21, -1), Vector2(42, 8)), cloth)
		draw_rect(Rect2(top + Vector2(-21, -1), Vector2(42, 1)), cloth.lightened(0.3))
		draw_rect(Rect2(top + Vector2(-21, 5), Vector2(42, 1)), cloth.darkened(0.3))
		for fx in range(-20, 21, 4):
			draw_rect(Rect2(top + Vector2(fx, 7), Vector2(1, 1)), cloth.lightened(0.2))
		# what's set out, spaced along it
		var n := items.size()
		for k in n:
			var it: Dictionary = items[k]
			var x := (float(k) - float(n - 1) * 0.5) * 10.0
			var tint := WorldData.to_color(it.get("color", [0.8, 0.8, 0.8]))
			ItemIcon.draw(self, String(it.get("key", "")), String(it.get("cat", "")), top + Vector2(x, -3), 10.0, tint)
		# a little slate on the post with the holder's mark
		var s := p + Vector2(18, -6)
		draw_rect(Rect2(s + Vector2(-1, -1), Vector2(9, 7)), Color(0.42, 0.30, 0.18))
		draw_rect(Rect2(s, Vector2(7, 5)), Color(0.16, 0.18, 0.17))
		draw_line(s + Vector2(1, 2), s + Vector2(6, 2), Color(0.94, 0.92, 0.84, 0.9), 1.0)
		draw_rect(Rect2(s + Vector2(2, 3), Vector2(3, 1)), cloth.lightened(0.4))


## The market's talk: speech bubbles over whoever is speaking, on their own canvas layer.
class Bubbles extends CanvasLayer:
	const MAX := 3
	const LIFT := 34.0
	const BG := Color(0.98, 0.94, 0.84, 0.96)
	const EDGE := Color(0.44, 0.30, 0.18)
	const INK := Color(0.26, 0.16, 0.10)

	var _bubbles: Array = []   # [{ panel: Control, who: Node2D, at: Vector2, until: float }]
	var _t := 0.0

	func _ready() -> void:
		set_process(false)

	## Say `text` over `who` (a node, followed while it shows) or, if null, over the world point `at`, for `secs`.
	func say(who: Node2D, at: Vector2, text: String, secs: float) -> void:
		if text == "":
			return
		for b in _bubbles:
			if b["who"] == who and who != null:
				_drop(b)
				break
		while _bubbles.size() >= MAX:
			_drop(_bubbles[0])
		var root := _Tail.new()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = BG
		sb.border_color = EDGE
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 5
		sb.content_margin_right = 5
		sb.content_margin_top = 2
		sb.content_margin_bottom = 3
		panel.add_theme_stylebox_override("panel", sb)
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", UiFonts.grotesk(500))
		label.add_theme_font_size_override("font_size", 8)
		label.add_theme_color_override("font_color", INK)
		var width := clampf(float(text.length()) * 4.2 + 10.0, 40.0, 150.0)
		label.custom_minimum_size = Vector2(width, 0)
		panel.add_child(label)
		root.add_child(panel)
		root.panel = panel
		root.bg = BG
		root.edge = EDGE
		root.modulate.a = 0.0
		add_child(root)
		root.create_tween().tween_property(root, "modulate:a", 1.0, 0.25)
		_bubbles.append({ "panel": root, "who": who, "at": at, "until": _t + secs })
		_place(_bubbles[-1])
		set_process(true)

	func showing() -> int:
		return _bubbles.size()

	func texts() -> Array:
		var out: Array = []
		for b in _bubbles:
			var panel: PanelContainer = (b["panel"] as _Tail).panel
			out.append((panel.get_child(0) as Label).text)
		return out

	func _drop(b: Dictionary) -> void:
		_bubbles.erase(b)
		var root: Control = b["panel"]
		if is_instance_valid(root):
			var tw := root.create_tween()
			tw.tween_property(root, "modulate:a", 0.0, 0.3)
			tw.tween_callback(root.queue_free)

	func _process(delta: float) -> void:
		_t += delta
		for b in _bubbles.duplicate():
			if _t >= float(b["until"]) or (b["who"] != null and not is_instance_valid(b["who"])):
				_drop(b)
			else:
				_place(b)
		if _bubbles.is_empty():
			set_process(false)

	func _place(b: Dictionary) -> void:
		var root: _Tail = b["panel"]
		var who: Variant = b["who"]
		var at: Vector2 = (who as Node2D).global_position if who != null and is_instance_valid(who) else b["at"]
		var s := PerspectiveView.to_screen(root, at)
		var tip := Vector2(s.x, s.y) - Vector2(0, LIFT * s.z)
		var size := root.panel.get_combined_minimum_size()
		root.panel.size = size
		root.panel.position = Vector2(-size.x * 0.5, -size.y - 5.0)
		root.position = tip
		root.queue_redraw()


## The pedlar's barrow, looked over: the stall windows' own shape (a CozySheet of BagPanel rows, like the tinker's and the
## fishmonger's), listing today's curios with their price and a Buy button. The sale is the server's: `buy` asks, and
## the director marks a row bought (or frees it again) when the answer comes.
class PedlarSheet extends CozySheet:
	var title := "the pedlar"
	var road := "the far road"
	var tale := ""
	var items: Array = []          # [{ key, name, cat, color, price, owned, line }]
	var balance := 0
	var buy: Callable
	var _list: VBoxContainer
	var _coins: Label
	var _busy := false

	func _build() -> void:
		width = 320.0
		eyebrow(title.substr(0, 1).to_upper() + title.substr(1))
		heading("Things from %s" % road)
		if tale != "":
			var t := note(tale)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_coins = note("", null, UiStyle.LABEL)
		_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list = VBoxContainer.new()
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_constant_override("separation", 6)
		body.add_child(_list)
		var done := CozySheet.pill("Done", close, false, 10)
		done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(done)
		_fill()

	func refresh(new_items: Array, new_balance: int) -> void:
		items = new_items
		balance = new_balance
		_busy = false
		_fill()

	func mark_owned(key: String, new_balance: int) -> void:
		balance = new_balance
		for it in items:
			if String(it.get("key", "")) == key:
				it["owned"] = true
		_busy = false
		_fill()

	func unbusy() -> void:
		_busy = false
		_fill()

	func row_count() -> int:
		return items.size()

	func _fill() -> void:
		if _list == null:
			return
		_coins.text = "You have %d coins." % balance
		for c in _list.get_children():
			c.queue_free()
		if items.is_empty():
			note("“Sold right out. Come and see me next time.”", _list)
			return
		for it in items:
			var key := String(it.get("key", ""))
			var price := int(it.get("price", 0))
			var owned := bool(it.get("owned", false))
			var b := CozySheet.pill("Yours" if owned else "Buy", func() -> void: _buy(key), not owned, 10)
			b.disabled = owned or _busy or balance < price
			var sub := ("%d coins" % price) + ("" if String(it.get("line", "")) == "" else "  ·  " + String(it.get("line", "")))
			var r := BagPanel.item_row({ "key": key, "category": it.get("cat", "trinket"), "color": it.get("color"),
				"name": it.get("name", "something"), "quantity": 1 }, [b], sub)
			_list.add_child(r)

	func _buy(key: String) -> void:
		if _busy or not buy.is_valid():
			return
		_busy = true
		buy.call(key)


## A bubble's root: draws the little tail from the bubble down to the speaker.
class _Tail extends Control:
	var panel: PanelContainer
	var bg := Color.WHITE
	var edge := Color.BLACK

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(-4, -6), Vector2(4, -6), Vector2(0, 0)])
		draw_colored_polygon(pts, bg)
		draw_line(Vector2(-4, -6), Vector2(0, 0), edge, 1.0)
		draw_line(Vector2(4, -6), Vector2(0, 0), edge, 1.0)
