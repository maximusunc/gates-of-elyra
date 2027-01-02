extends RefCounted
## LOFTREACH's YOUR OWN KITE and PAPER BIRDS: what they look like (docs/worlds/loftreach.md). Presentation only; the
## runner (loftreach_kites.gd) decides where everything is.
##
##   * a kite in its chosen look, and a paper bird, are OilKites': the same in the sky and on the table's sheet;
##   * `Sky`: ONE node in the air (above everyone on the ground), drawing every kite flying now on its line from its
##     flier's hand, and every paper bird on the wind. It redraws only while something is up;
##   * `KiteSheet`: the kite-maker's table: step through the authored lists, see the kite, make it (or re-dress it), and
##     fold a paper bird from today's paper.


## The air over everyone: every flying kite on its line, and every paper bird on the wind.
class KiteSky extends Node2D:
	var kites: Array = []     # [{ hand, tip, size, look, t, alpha }]
	var birds: Array = []     # [{ pos, lift, look, flap, paper, scale, alpha, shadow }]

	func _ready() -> void:
		z_index = 2
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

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
			OilKites.draw_paper_bird(self, sp, b["look"], float(b["flap"]), b["paper"], float(b["scale"]), float(b["alpha"]))
		for k in kites:
			var hand: Vector2 = k["hand"]
			var tip: Vector2 = k["tip"]
			if cull and not vis.intersects(Rect2(hand, Vector2.ZERO).expand(tip).grow(30.0)):
				continue
			var t := float(k["t"])
			var a := float(k.get("alpha", 1.0))
			OilKites.draw_line(self, hand, tip, t, 12.0, a)
			OilKites.draw_kite(self, tip, float(k["size"]), k["look"], t, a)


## A kite drawn in a sheet (it swings while the sheet is open).
class KitePreview extends Control:
	var look: Dictionary = {}
	var _t := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(120, 104)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.46, 0.70, 0.96, 0.35), true)
		var tip := Vector2(size.x * 0.5, size.y * 0.36)
		OilKites.draw_line(self, Vector2(size.x * 0.2, size.y), tip, _t, 8.0)
		OilKites.draw_kite(self, tip, 20.0, look, _t)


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
		width = 640.0
		eyebrow("The kite-maker's table")
		heading("Your kite" if have else "Make a kite")
		var cols := CozySheet.columns(body)
		_preview = KitePreview.new()
		_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols[0].add_child(_preview)
		var cost := int(cfg.get("cost", 5))
		_make_button = CozySheet.pill("Re-dress it" if have else "Make it (%d coins)" % cost, _on_make, true)
		cols[0].add_child(_make_button)
		var lists := ["shapes", "colors", "tails"]
		var titles := ["Shape", "Colour", "Tail"]
		for k in 3:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 6)
			var back := CozySheet.arrow("‹", func() -> void: step(k, -1))
			var words := UiStyle.label("", UiStyle.BUTTON_TEXT, UiStyle.INK_SOFT, 600)
			words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var fwd := CozySheet.arrow("›", func() -> void: step(k, 1))
			r.add_child(back)
			r.add_child(words)
			r.add_child(fwd)
			cols[1].add_child(r)
			_rows.append([words, titles[k], lists[k]])
		section("A paper bird")
		var papers: Array = bird_cfg.get("papers", [])
		var pname := String((papers[paper] as Dictionary).get("name", "")) if paper >= 0 and paper < papers.size() else ""
		_fold_button = CozySheet.pill("Fold a paper bird", _on_fold, false)
		row("Today's paper is %s" % pname if pname != "" else "Fold a bird", [_fold_button], body, "Carry it, and let the wind have it. Free.")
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
