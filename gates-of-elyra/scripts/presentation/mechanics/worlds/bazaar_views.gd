extends RefCounted
## THE BAZAAR's views for living in the market (docs/worlds/bazaar.md), used by bazaar_market.gd:
##   * FreshIn: a basket heaped with what's fresh in and a chalk board, in front of a shop, drawn in the Bazaar's own ink line.
##   * Wares: what a traveller has set out on a pitch's rug.
##   * Bubbles: the market's talk, little speech bubbles over whoever is speaking, on a canvas layer of their own
##     (screen-sized text, so they read at any zoom). A few at most; each follows its speaker only while it shows.
##   * PedlarSheet: what's on Nim's barrow today.
## The first two are drawn once, and again only when what they show changes.

const LINE := Color(0.14, 0.08, 0.15)


## Shapes in the Bazaar's hand: flat colour, one ink line round it.
class Ink:
	static func inked(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
		ci.draw_colored_polygon(pts, c)
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, LINE, 0.9, true)


	static func ball(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
		ci.draw_circle(at, r + 0.8, LINE, true, -1.0, true)
		ci.draw_circle(at, r, c * Color(0.78, 0.72, 0.88), true, -1.0, true)
		ci.draw_circle(at + Vector2(-0.35, -0.4), r * 0.78, c, true, -1.0, true)


## What's fresh in at one shop. `side` is which way along the shop the board stands from the basket (-1 west, 1 east).
class FreshIn extends Node2D:
	var heap: Array = []        # colours
	var side := 1.0

	func _draw() -> void:
		draw_set_transform(Vector2(1, 0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 11.0, Color(0.20, 0.08, 0.26, 0.30))
		draw_circle(Vector2(side * 17.0, 0), 7.0, Color(0.20, 0.08, 0.26, 0.30))
		draw_set_transform(Vector2.ZERO)
		for k in 7:                  # (heaped behind the rim, the far ones first)
			var p: Vector2 = [Vector2(-3, -11.5), Vector2(3, -11.5), Vector2(-6.2, -9), Vector2(0, -9.4), Vector2(6.2, -9), Vector2(-3.2, -7.4), Vector2(3.4, -7.4)][k]
			if not heap.is_empty():
				inked_ball(p, heap[(k * 2 + int(absf(position.x))) % heap.size()])
		Ink.inked(self, PackedVector2Array([Vector2(-9, -7), Vector2(9, -7), Vector2(7, 0), Vector2(-7, 0)]), Color("c98f4a"))
		Ink.inked(self, PackedVector2Array([Vector2(-9.6, -8.4), Vector2(9.6, -8.4), Vector2(9.2, -6), Vector2(-9.2, -6)]), Color("e0b06a"))
		draw_line(Vector2(-7.6, -3.4), Vector2(7.6, -3.4), Color("8a5630"), 0.7, true)
		var b := Vector2(side * 17.0, 0)
		draw_line(b + Vector2(-4, -3), b + Vector2(-5.4, 0), LINE, 1.6, true)
		draw_line(b + Vector2(4, -3), b + Vector2(5.4, 0), LINE, 1.6, true)
		Ink.inked(self, PackedVector2Array([b + Vector2(-6, -16), b + Vector2(6, -16), b + Vector2(6.4, -2.6), b + Vector2(-6.4, -2.6)]), Color("b57a45"))
		Ink.inked(self, PackedVector2Array([b + Vector2(-4.6, -14.6), b + Vector2(4.6, -14.6), b + Vector2(4.9, -4), b + Vector2(-4.9, -4)]), Color("2f3a40"))
		for k in 3:
			draw_line(b + Vector2(-3, -12.4 + k * 2.9), b + Vector2([3.0, 1.0, 2.2][k], -12.4 + k * 2.9), Color("f6ecd2"), 0.8, true)

	func inked_ball(p: Vector2, c: Color) -> void:
		Ink.ball(self, p, 2.9, c)


## A traveller's things, laid along the rug (`items`: [{ key, cat, color }]), and their mark chalked on the slate.
class Wares extends Node2D:
	const STEP := 17.5
	var items: Array = []
	var mark := Color.WHITE

	func _draw() -> void:
		for k in items.size():
			var it: Dictionary = items[k]
			var at := Vector2((float(k) - float(items.size() - 1) * 0.5) * STEP, 0)
			draw_set_transform(at + Vector2(1, 2), 0.0, Vector2(1.0, 0.36))
			draw_circle(Vector2.ZERO, 7.0, Color(0.20, 0.08, 0.26, 0.30))
			draw_set_transform(Vector2.ZERO)
			ItemIcon.draw(self, String(it.get("key", "")), String(it.get("cat", "")), at + Vector2(0, -5), 14.0, WorldData.to_color(it.get("color", [0.8, 0.8, 0.8])))
		if not items.is_empty():
			for k in 3:
				draw_line(Vector2(39.5, -9.0 + k * 2.6), Vector2([46.0, 43.5, 45.0][k], -9.0 + k * 2.6), mark.lightened(0.35), 0.9, true)


## The market's talk: speech bubbles over whoever is speaking, on their own canvas layer.
class Bubbles extends CanvasLayer:
	const MAX := 3
	const LIFT := 40.0
	const BG := Color(0.98, 0.94, 0.84, 0.96)
	const EDGE := Color(0.14, 0.08, 0.15)
	const INK := Color(0.14, 0.08, 0.15)

	var _bubbles: Array = []   # [{ panel: Control, who: Node2D, at: Vector2, until: float }]
	var _t := 0.0

	func _ready() -> void:
		set_process(false)

	## Say `text` over `who` (a node, followed while it shows) or, if null, over the world point `at`, for `secs`.
	func say(who: Node2D, at: Vector2, text: String, secs: float) -> void:
		text = text.trim_prefix("“").trim_suffix("”")        # (a bubble says who's speaking already)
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
