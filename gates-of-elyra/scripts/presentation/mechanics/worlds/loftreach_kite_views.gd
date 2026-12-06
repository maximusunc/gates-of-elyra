extends RefCounted
## LOFTREACH's YOUR OWN KITE and PAPER BIRDS: what they look like (docs/worlds/loftreach.md). Presentation only; the
## runner (loftreach_kites.gd) decides where everything is.
##
##   * `draw_kite`: a kite in its chosen look (shape, colours, tail), drawn with a handful of polygons and lines, the
##     same in the sky and in the table's sheet;
##   * `Sky`: ONE node in the air (above everyone on the ground), drawing every kite flying now on its line from its
##     flier's hand, and every paper bird on the wind. It redraws only while something is up;
##   * `KiteSheet`: the kite-maker's table: step through the authored lists, see the kite, make it (or re-dress it), and
##     fold a paper bird from today's paper.


## Drawing a kite and a paper bird (static, shared by the sky and the sheet).
class Draw extends RefCounted:
	## A kite at `tip`, `size` px, in `look` = { shape, main, accent, tail } (shape and tail are keys), swinging with `t`.
	static func draw_kite(ci: CanvasItem, tip: Vector2, size: float, look: Dictionary, t: float, alpha := 1.0) -> void:
		var main: Color = look.get("main", Color(0.94, 0.36, 0.30))
		var accent: Color = look.get("accent", Color(1.0, 0.86, 0.52))
		main.a = alpha
		accent.a = alpha
		var ink := main.darkened(0.5)
		ink.a = alpha
		var spar := Color(1, 1, 1, 0.5 * alpha)
		var tilt := 0.35 + 0.18 * sin(t * 1.3)
		var up := Vector2(sin(tilt), -cos(tilt))
		var right := up.orthogonal()
		var base := tip - up * size * 0.95
		match String(look.get("shape", "diamond")):
			"delta":
				var nose := tip + up * size * 1.15
				var l := tip - up * size * 0.55 - right * size * 1.25
				var r := tip - up * size * 0.55 + right * size * 1.25
				var keel := tip - up * size * 0.25
				ci.draw_colored_polygon(PackedVector2Array([nose, r, keel]), main)
				ci.draw_colored_polygon(PackedVector2Array([nose, keel, l]), main.darkened(0.18))
				ci.draw_colored_polygon(PackedVector2Array([nose, nose.lerp(r, 0.45), nose.lerp(keel, 0.6), nose.lerp(l, 0.45)]), accent)
				ci.draw_polyline(PackedVector2Array([nose, r, keel, l, nose]), ink, 1.0, true)
				ci.draw_line(nose, keel, spar, 1.0)
				base = keel
			"swallow":
				# a bird-shaped kite: a body down the middle and two swept wings, a forked tail-piece
				var head := tip + up * size * 1.2
				var neck := tip + up * size * 0.6
				var lw := tip - right * size * 1.5 + up * size * 0.5
				var rw := tip + right * size * 1.5 + up * size * 0.5
				var lw2 := tip - right * size * 1.1 - up * size * 0.2
				var rw2 := tip + right * size * 1.1 - up * size * 0.2
				var tail_l := tip - up * size * 0.95 - right * size * 0.4
				var tail_r := tip - up * size * 0.95 + right * size * 0.4
				var vent := tip - up * size * 0.55
				ci.draw_colored_polygon(PackedVector2Array([neck, lw, lw2, tip]), main)
				ci.draw_colored_polygon(PackedVector2Array([neck, tip, rw2, rw]), main.darkened(0.16))
				ci.draw_colored_polygon(PackedVector2Array([head, neck.lerp(lw, 0.15), vent, neck.lerp(rw, 0.15)]), accent)
				ci.draw_colored_polygon(PackedVector2Array([tip, tail_l, vent, tail_r]), accent.darkened(0.1))
				ci.draw_polyline(PackedVector2Array([head, neck.lerp(rw, 0.15), rw, rw2, tip, tail_r, vent, tail_l, tip, lw2, lw, neck.lerp(lw, 0.15), head]), ink, 1.0, true)
				ci.draw_line(lw, rw, spar, 1.0)
				base = vent
			"moon":
				var c := tip + up * size * 0.1
				var r := size * 0.95
				ci.draw_circle(c, r + 1.0, ink)
				ci.draw_circle(c, r, main)
				ci.draw_circle(c + right * r * 0.32 + up * r * 0.18, r * 0.62, accent)
				ci.draw_circle(c + right * r * 0.48 + up * r * 0.28, r * 0.5, main)
				ci.draw_line(c - up * r, c + up * r, spar, 1.0)
				ci.draw_line(c - right * r, c + right * r, spar, 1.0)
				base = c - up * r
			_:
				var top := tip + up * size * 1.25
				var bot := tip - up * size * 0.95
				var rr := tip + right * size * 0.8
				var ll := tip - right * size * 0.8
				ci.draw_colored_polygon(PackedVector2Array([top, rr, tip]), main)
				ci.draw_colored_polygon(PackedVector2Array([rr, bot, tip]), accent)
				ci.draw_colored_polygon(PackedVector2Array([bot, ll, tip]), main.darkened(0.22))
				ci.draw_colored_polygon(PackedVector2Array([ll, top, tip]), accent.lightened(0.1))
				ci.draw_polyline(PackedVector2Array([top, rr, bot, ll, top]), ink, 1.0, true)
				ci.draw_line(top, bot, spar, 1.0)
				ci.draw_line(ll, rr, spar, 1.0)
				base = bot
		_draw_tail(ci, base, size, String(look.get("tail", "bows")), main, accent, t, alpha)


	static func _draw_tail(ci: CanvasItem, base: Vector2, size: float, tail: String, main: Color, accent: Color, t: float, alpha: float) -> void:
		var string := Color(1, 1, 1, 0.6 * alpha)
		match tail:
			"ribbon":
				var pts := PackedVector2Array([base])
				for i in 1 + int(size / 2.2):
					var f := float(i)
					pts.append(base + Vector2(sin(t * 1.7 - f * 0.7) * (3.0 + f * 0.5), f * 4.5))
				ci.draw_polyline(pts, accent, 3.0, true)
				ci.draw_polyline(pts, main.lightened(0.25), 1.0, true)
			"streamers":
				for side in [-1.0, 1.0]:
					var pts := PackedVector2Array([base])
					for i in 1 + int(size / 2.6):
						var f := float(i)
						pts.append(base + Vector2(side * f * 1.2 + sin(t * 2.0 - f * 0.8 + side) * 3.0, f * 4.6))
					ci.draw_polyline(pts, main if side < 0.0 else accent, 1.6, true)
			"tassel":
				var end := base + Vector2(sin(t * 1.4) * 4.0, size * 1.4)
				ci.draw_line(base, end, string, 1.0)
				for k in 5:
					var a := -0.6 + float(k) * 0.3 + sin(t * 2.2 + float(k)) * 0.15
					ci.draw_line(end, end + Vector2(sin(a), cos(a)) * 6.0, accent if k % 2 else main, 1.5)
				ci.draw_circle(end, 1.8, main)
			_:
				var prev := base
				for i in 1 + int(size / 3.5):
					var f := float(i)
					var q := base + Vector2(sin(t * 1.6 - f * 0.9) * 6.0, f * 6.5)
					ci.draw_line(prev, q, string, 1.0)
					ci.draw_rect(Rect2(q + Vector2(-2.0, -1.0), Vector2(4.0, 2.0)), accent if i % 2 else main)
					prev = q


	## A paper bird at `p` (its screen spot), facing `look`, wings at `flap`, in `paper`.
	static func draw_paper_bird(ci: CanvasItem, p: Vector2, look: Vector2, flap: float, paper: Color, scale: float, alpha: float) -> void:
		var fwd := look.normalized() if look.length() > 0.01 else Vector2.RIGHT
		if absf(fwd.y) > 0.9:
			fwd = Vector2(signf(fwd.x) if fwd.x != 0.0 else 1.0, fwd.y * 0.4).normalized()
		var s := 5.0 * scale
		var dir := Vector2(signf(fwd.x) if absf(fwd.x) > 0.05 else 1.0, 0.0)
		var nose := p + dir * s * 1.4 + Vector2(0.0, fwd.y * s * 0.6)
		var tail := p - dir * s * 1.2
		var wing_up := Vector2(-dir.x * s * 0.3, -s * (0.6 + 0.6 * flap))
		var c1 := paper
		c1.a = alpha
		var c2 := paper.darkened(0.18)
		c2.a = alpha
		var c3 := paper.darkened(0.32)
		c3.a = alpha
		ci.draw_colored_polygon(PackedVector2Array([nose, tail + wing_up * 1.6, p]), c3)                   # far wing
		ci.draw_colored_polygon(PackedVector2Array([nose, p + Vector2(0, s * 0.55), tail]), c2)               # keel
		ci.draw_colored_polygon(PackedVector2Array([nose, tail + wing_up, tail + Vector2(0, s * 0.15)]), c1)  # near wing
		var ink := Color(0.35, 0.36, 0.42, 0.55 * alpha)
		ci.draw_line(nose, tail + wing_up, ink, 1.0)


## The air over everyone: every flying kite on its line, and every paper bird on the wind.
class KiteSky extends Node2D:
	var kites: Array = []     # [{ hand, tip, size, look, t, alpha }]
	var birds: Array = []     # [{ pos, lift, look, flap, paper, scale, alpha, shadow }]

	func _ready() -> void:
		z_index = 2

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 80.0)
		var cull := vis.has_area()
		for b in birds:
			var gp: Vector2 = b["pos"]
			var lift := float(b["lift"])
			var sp := gp - Vector2(0.0, lift)
			if cull and not vis.has_point(sp):
				continue
			if bool(b.get("shadow", false)) and lift > 0.0:
				draw_circle(gp, 3.0, Color(0.1, 0.16, 0.3, 0.16 * float(b["alpha"])))
			Draw.draw_paper_bird(self, sp, b["look"], float(b["flap"]), b["paper"], float(b["scale"]), float(b["alpha"]))
		for k in kites:
			var hand: Vector2 = k["hand"]
			var tip: Vector2 = k["tip"]
			if cull and not vis.intersects(Rect2(hand, Vector2.ZERO).expand(tip).grow(30.0)):
				continue
			var t := float(k["t"])
			var a := float(k.get("alpha", 1.0))
			var pts := PackedVector2Array()
			for i in 9:
				var f := float(i) / 8.0
				var q := hand.lerp(tip, f)
				q += Vector2(sin(t + f * 3.0) * 3.0 * f, 12.0 * sin(PI * f) * (1.0 - f))
				pts.append(q)
			draw_polyline(pts, Color(1, 1, 1, 0.6 * a), 1.0, true)
			Draw.draw_kite(self, tip, float(k["size"]), k["look"], t, a)


## A kite drawn in a sheet (it swings while the sheet is open).
class KitePreview extends Control:
	var look: Dictionary = {}
	var _t := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(120, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.46, 0.70, 0.96, 0.35), true)
		var tip := Vector2(size.x * 0.5, size.y * 0.36)
		draw_line(Vector2(size.x * 0.2, size.y), tip, Color(1, 1, 1, 0.5), 1.0, true)
		Draw.draw_kite(self, tip, 20.0, look, _t)


## THE KITE-MAKER'S TABLE: step through the lists, see your kite, make it or re-dress it; fold a paper bird.
class KiteSheet extends CozySheet:
	var cfg: Dictionary = {}          # own_kite
	var bird_cfg: Dictionary = {}     # paper_bird
	var choice: Array = [0, 0, 0]
	var have := false
	var paper := -1
	var make: Callable                # (look: Array)
	var fold: Callable                # ()
	var _rows: Array = []
	var _preview: KitePreview
	var _make_button: Button
	var _fold_button: Button
	var _busy := false

	func _build() -> void:
		width = 320.0
		eyebrow("The kite-maker's table")
		heading("Your kite" if have else "Make a kite")
		_preview = KitePreview.new()
		_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(_preview)
		var lists := ["shapes", "colors", "tails"]
		var titles := ["Shape", "Colour", "Tail"]
		for k in 3:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 4)
			var back := CozySheet.pill("‹", func() -> void: step(k, -1), false, 10)
			var words := UiStyle.label("", 9, UiStyle.INK_SOFT, 600)
			words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var fwd := CozySheet.pill("›", func() -> void: step(k, 1), false, 10)
			r.add_child(back)
			r.add_child(words)
			r.add_child(fwd)
			body.add_child(r)
			_rows.append([words, titles[k], lists[k]])
		var buttons := HBoxContainer.new()
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		buttons.add_theme_constant_override("separation", 8)
		buttons.add_child(CozySheet.pill("Not now", close, false, 10))
		var cost := int(cfg.get("cost", 5))
		_make_button = CozySheet.pill("Re-dress it" if have else "Make it (%d coins)" % cost, _on_make, true, 10)
		buttons.add_child(_make_button)
		body.add_child(buttons)
		section("A paper bird")
		var papers: Array = bird_cfg.get("papers", [])
		var pname := String((papers[paper] as Dictionary).get("name", "")) if paper >= 0 and paper < papers.size() else ""
		note("Today's paper is %s. Fold one, carry it, and let the wind have it. Free." % pname if pname != "" else "Fold one, carry it, and let the wind have it. Free.")
		_fold_button = CozySheet.pill("Fold a paper bird", _on_fold, false, 10)
		_fold_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(_fold_button)
		_refresh()

	func step(k: int, by: int) -> void:
		var n := (cfg.get(String(_rows[k][2]), []) as Array).size()
		if n <= 0:
			return
		choice[k] = posmod(int(choice[k]) + by, n)
		_refresh()

	func look() -> Dictionary:
		return KiteLooks.resolve(cfg, choice)

	func _refresh() -> void:
		for k in _rows.size():
			var list: Array = cfg.get(String(_rows[k][2]), [])
			var i := int(choice[k])
			var nm := String((list[i] as Dictionary).get("name", "")) if i < list.size() else ""
			(_rows[k][0] as Label).text = "%s: %s" % [String(_rows[k][1]), nm]
		_preview.look = look()
		_make_button.disabled = _busy

	func _on_make() -> void:
		if _busy:
			return
		_busy = true
		_make_button.disabled = true
		if make.is_valid():
			make.call(choice.duplicate())

	func _on_fold() -> void:
		if fold.is_valid():
			fold.call()

	func unbusy() -> void:
		_busy = false
		if _make_button != null:
			_make_button.disabled = false


## A look's indices resolved into what draw_kite needs.
class KiteLooks extends RefCounted:
	static func resolve(cfg: Dictionary, look: Array) -> Dictionary:
		var shapes: Array = cfg.get("shapes", [])
		var colors: Array = cfg.get("colors", [])
		var tails: Array = cfg.get("tails", [])
		if look.size() != 3:
			return {}
		var s := clampi(int(look[0]), 0, maxi(0, shapes.size() - 1))
		var c := clampi(int(look[1]), 0, maxi(0, colors.size() - 1))
		var t := clampi(int(look[2]), 0, maxi(0, tails.size() - 1))
		var col: Dictionary = colors[c] if c < colors.size() else {}
		return {
			"shape": String((shapes[s] as Dictionary).get("key", "diamond")) if s < shapes.size() else "diamond",
			"tail": String((tails[t] as Dictionary).get("key", "bows")) if t < tails.size() else "bows",
			"main": WorldData.to_color(col.get("main", [0.94, 0.36, 0.30])),
			"accent": WorldData.to_color(col.get("accent", [1.0, 0.86, 0.52])),
		}
