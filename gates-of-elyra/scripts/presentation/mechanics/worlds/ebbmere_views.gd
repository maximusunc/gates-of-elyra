extends RefCounted
## EBBMERE's own drawing for living on the flats (docs/worlds/ebbmere.md): small Node2D views the world's director
## (mechanics/worlds/ebbmere.gd) puts into WorldArt and feeds. They decide nothing: what stands, floats or swims where
## is the director's (over the pure EbbAlmanac and the shared tide). Every one redraws only when something changed or
## while something on screen is actually moving, and skips what is off screen (ViewCull).

## All of it is watercolour, three texels a px (tools/watercolor/ebbmere_things.py); so is anything that shines: HALO is
## colour let into wet paper, tinted.
const CASTLES_TEX := preload("res://assets/sprites/wash/castles@3x.png")
const PATCH_TEX := preload("res://assets/sprites/wash/patch@3x.png")
const MOAT_TEX := preload("res://assets/sprites/wash/moat@3x.png")
const MOAT_WET_TEX := preload("res://assets/sprites/wash/moat_wet@3x.png")
const POOL_TEX := preload("res://assets/sprites/wash/pool_life@3x.png")
const BOAT_TEX := preload("res://assets/sprites/wash/boat@3x.png")
const PRINTS_TEX := preload("res://assets/sprites/wash/prints@3x.png")
const HALO := preload("res://assets/sprites/wash/halo.png")
const K := 3.0                     # texels a px
const PRINT := Vector2(10, 8)
const CASTLE_W := 30
const CASTLE_H := 28
const CASTLE_FOOT := Vector2(15, 24)
const POOL_CELL := 16
const BOAT_FOOT := Vector2(8, 12)


class Brush:
	static func bloom(on: CanvasItem, at: Vector2, r: float, c: Color) -> void:
		on.draw_texture_rect(HALO, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, c)

	## A ring on the water, as the brush leaves it: two broken strokes of bare paper.
	static func ring(on: CanvasItem, at: Vector2, r: float, a: float) -> void:
		on.draw_set_transform(at, 0.0, Vector2(1.0, 0.4))
		for k in 2:
			on.draw_arc(Vector2.ZERO, r + k * 1.4, 0.3 + k * PI, 2.7 + k * PI, 11, Color(1.0, 1.0, 0.98, a), 1.2, true)
		on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## FOOTPRINTS THE TIDE TAKES (and, on a sea-sparkle day, their light). The director hands it walkers; it lays a print
## every `spacing` px each one moves on sand above the water. A print on the tide's sand stays until the water reaches
## it; one up on the dunes fades in `dry_life` s. On a sparkle day a print on wet sand blooms blue-green first.
class Prints extends Node2D:
	var field: TideField
	var walkers: Callable
	var level := 0.5
	var sparkle := false
	var sparkle_band := 0.1
	var _spacing := 12.0
	var _max := 520
	var _dry_life := 16.0
	var _high := 0.79
	var _glow_life := 9.0
	var _glow := Color(0.46, 1.0, 0.86)
	var _prints: Array = []   # { pos, dir, size, age, tide: bool, elev, glow: bool }
	var _last := {}           # instance id -> { pos, foot }
	var _prune := 0.0
	var _redraw := 0.0
	var _dirty := false
	var _drawn := Rect2()      # the world rect the last draw covered (it culls)
	var made_on_tide_sand := 0   # (the director's first-time line)

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func setup(cfg: Dictionary, sparkle_cfg: Dictionary) -> void:
		_spacing = float(cfg.get("spacing", 12.0))
		_max = int(cfg.get("max", 520))
		_dry_life = float(cfg.get("dry_life", 16.0))
		_high = float(cfg.get("high", 0.79))
		_glow = WorldData.to_color(sparkle_cfg.get("color", [0.46, 1.0, 0.86]))
		_glow_life = float(sparkle_cfg.get("glow_life", 9.0))
		sparkle_band = float(sparkle_cfg.get("band", 0.1))

	func count() -> int:
		return _prints.size()

	func prints() -> Array:
		return _prints

	func _process(delta: float) -> void:
		if field == null or not walkers.is_valid():
			return
		var animating := false
		for pr in _prints:
			pr["age"] = float(pr["age"]) + delta
			if bool(pr["glow"]) and float(pr["age"]) < _glow_life:
				animating = true
			elif not bool(pr["tide"]):
				animating = true
		_step(walkers.call())
		_prune -= delta
		if _prune <= 0.0:
			_prune = 0.5
			for i in range(_prints.size() - 1, -1, -1):
				var pr: Dictionary = _prints[i]
				if (bool(pr["tide"]) and not EbbAlmanac.print_kept(float(pr["elev"]), level)) \
						or (not bool(pr["tide"]) and float(pr["age"]) >= _dry_life):
					_prints.remove_at(i)
					_dirty = true
		_redraw -= delta
		if _redraw <= 0.0 and not _dirty and not animating and _drawn.has_area():
			# the view has moved past what was drawn last (culled): draw again, so old prints show as you walk to them
			var vis := ViewCull.visible_world_rect(self, 0.0)
			_dirty = vis.has_area() and not _drawn.encloses(vis)
		if (_dirty or animating) and _redraw <= 0.0:
			_redraw = 0.1
			_dirty = false
			queue_redraw()

	## Lay prints for walkers that have moved a step (pure position, so a friend's prints appear as they walk here).
	func _step(list: Array) -> void:
		var seen := {}
		for w in list:
			if not is_instance_valid(w):
				continue
			var n := w as Node2D
			if n == null or not n.is_visible_in_tree():
				continue
			var id := n.get_instance_id()
			seen[id] = true
			var feet := n.position   # a character's feet stand on its origin (CharacterAnchors)
			if not _last.has(id):
				_last[id] = { "pos": feet, "foot": 0 }
				continue
			var rec: Dictionary = _last[id]
			var step: Vector2 = feet - rec["pos"]
			if step.length() < _spacing:
				continue
			rec["pos"] = feet
			if step.length() > _spacing * 6.0:
				continue
			var elev := field.elev_at(feet)
			if not EbbAlmanac.print_kept(elev, level):
				continue   # wading: the water keeps no prints
			var side := step.normalized().orthogonal() * (3.0 if int(rec["foot"]) == 0 else -3.0)
			rec["foot"] = 1 - int(rec["foot"])
			var tide := EbbAlmanac.tide_sand(elev, _high)
			_prints.append({ "pos": feet + side, "dir": step.normalized(), "size": 1.5 if n is CompanionView else 2.1,
				"age": 0.0, "tide": tide, "elev": elev,
				"glow": sparkle and EbbAlmanac.on_wet_sand(elev, level, sparkle_band) })
			if tide and n == list[0]:
				made_on_tide_sand += 1
			if _prints.size() > _max:
				_prints.remove_at(0)
			_dirty = true
		for id in _last.keys():
			if not seen.has(id):
				_last.erase(id)

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 160.0)
		_drawn = vis
		var cull := vis.has_area()
		for pr in _prints:
			var p: Vector2 = pr["pos"]
			if cull and not vis.has_point(p):
				continue
			var s: float = pr["size"]
			var age: float = pr["age"]
			var a := 1.0
			if not bool(pr["tide"]):
				a = 1.0 - smoothstep(_dry_life * 0.4, _dry_life, age)
			# pressed the way it was walking, lying flat: a shoe, or a paw
			var turn := Transform2D(Vector2(1.0, 0.0), Vector2(0.0, 0.8), p) * Transform2D((pr["dir"] as Vector2).angle(), Vector2.ZERO)
			var size := PRINT * (s / 2.1 if s > 2.0 else s / 2.0)
			draw_set_transform_matrix(turn)
			draw_texture_rect_region(PRINTS_TEX, Rect2(-size * 0.5, size), Rect2(Vector2(0.0 if s > 2.0 else PRINT.x, 0) * K, PRINT * K), Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if bool(pr["glow"]) and age < _glow_life:
				var t := age / _glow_life
				var g := (1.0 - t) * (1.0 - t) * minf(1.0, age * 8.0 + 0.4)
				Brush.bloom(self, p, s * 7.0, Color(_glow.r, _glow.g, _glow.b, 0.75 * g))
				Brush.bloom(self, p, s * 2.4, Color(_glow.r, _glow.g, _glow.b, g))


## SANDCASTLES on the Building Sands: a free spot shows as a patch of patted sand; a castle rises when built, slumps as
## the water laps at it, and sinks to a soft mound when the sea takes it. A moat round it fills as the water nears.
class Castles extends Node2D:
	var spots: Array = []       # [{ pos, elev }]
	var state: Dictionary = {}  # spot -> { design, moat, rise (0..1), slump (0..1), mound (s since washed, or -1) }
	var level := 0.5
	var _redraw := 0.0
	var _anim := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func changed(animating: bool) -> void:
		_anim = animating
		queue_redraw()

	func _process(delta: float) -> void:
		if not _anim:
			return
		_redraw -= delta
		if _redraw <= 0.0:
			_redraw = 0.08
			queue_redraw()

	func _draw() -> void:
		# twelve spots at most: no culling (and so nothing to redraw when the view moves)
		for i in spots.size():
			var p: Vector2 = spots[i]["pos"]
			var st: Dictionary = state.get(i, {})
			var under := level >= float(spots[i]["elev"])
			if st.is_empty():
				if not under:   # patted sand, waiting for someone
					draw_texture_rect(PATCH_TEX, Rect2(p - Vector2(17, 10), Vector2(34, 18)), false)
				continue
			var slump := float(st.get("slump", 0.0))
			var mound := float(st.get("mound", -1.0))
			if bool(st.get("moat", false)) and mound < 0.0:
				var water := clampf(slump * 1.6, 0.0, 1.0)
				var dug := float(st.get("dig", 1.0))
				var at := Rect2(p - Vector2(22, 13) * (0.8 + 0.2 * dug), Vector2(44, 24) * (0.8 + 0.2 * dug))
				draw_texture_rect(MOAT_TEX, at, false, Color(1, 1, 1, dug))
				if water > 0.0:   # it fills as the sea nears
					draw_texture_rect(MOAT_WET_TEX, at, false, Color(1, 1, 1, water))
			var stage := 0
			var alpha := 1.0
			if mound >= 0.0:
				stage = 3
				# it smooths away, and sooner the deeper the water over it
				alpha = (1.0 - smoothstep(6.0, 24.0, mound)) * (1.0 - smoothstep(0.0, 0.015, level - float(spots[i]["elev"])))
				if alpha <= 0.01:
					continue
			elif slump > 0.66:
				stage = 2
			elif slump > 0.2:
				stage = 1
			var rise := float(st.get("rise", 1.0))
			var src := Rect2(stage * CASTLE_W * K, int(st.get("design", 0)) * CASTLE_H * K, CASTLE_W * K, CASTLE_H * K)
			var h := CASTLE_H * rise
			var dst := Rect2(p.x - CASTLE_FOOT.x, p.y - CASTLE_FOOT.y * rise, CASTLE_W, h)
			draw_texture_rect_region(CASTLES_TEX, dst, src, Color(1, 1, 1, alpha))


## WHAT THE TIDE LEFT IN THE POOLS: the creatures in every pool on screen that the sea has cut off. Each drifts a little
## (a shrimp twitches, a fish noses about, an anemone sways), so it redraws at a calm 8 fps while any is on screen.
class PoolLife extends Node2D:
	var pools: Array = []       # [{ pos, r, things: [{ cell, off, phase, kind }], open: bool }]
	var _t := 0.0
	var _acc := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _process(delta: float) -> void:
		_t += delta
		_acc -= delta
		if _acc > 0.0:
			return
		_acc = 0.125
		var vis := ViewCull.visible_world_rect(self, 40.0)
		for p in pools:
			if bool(p["open"]) and not (p["things"] as Array).is_empty() and (not vis.has_area() or vis.has_point(p["pos"])):
				queue_redraw()
				return

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 40.0)
		var cull := vis.has_area()
		for p in pools:
			if not bool(p["open"]) or (cull and not vis.has_point(p["pos"])):
				continue
			for th in p["things"]:
				var ph: float = th["phase"]
				var still := bool(th.get("still", false))
				var wob := Vector2(sin(_t * 0.7 + ph) * 3.0, cos(_t * 0.5 + ph * 1.3) * 2.0) if not still else Vector2.ZERO
				var at: Vector2 = p["pos"] + (th["off"] as Vector2) + wob
				var src := Rect2(int(th["cell"]) * POOL_CELL * K, 0, POOL_CELL * K, POOL_CELL * K)
				if bool(th.get("rare", false)):
					Brush.bloom(self, at, 14.0, Color(1.0, 0.90, 0.62, 0.55 + 0.2 * sin(_t * 2.0 + ph)))
				draw_texture_rect_region(POOL_TEX, Rect2(at - Vector2(POOL_CELL, POOL_CELL) * 0.5, Vector2(POOL_CELL, POOL_CELL)), src,
					Color(0.94, 0.98, 1.0))


## LITTLE BOATS on the ebb: each at its place along the way (worked out by the director from its launch time and the
## clock), bobbing, its sail tinted, fading as it goes out to sea.
class Boats extends Node2D:
	var boats: Array = []       # [{ pos, dir, alpha, sail: Color }]
	var _t := 0.0
	var _acc := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _process(delta: float) -> void:
		_t += delta
		if boats.is_empty():
			return
		_acc -= delta
		if _acc <= 0.0:
			_acc = 0.066
			queue_redraw()

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 40.0)
		for b in boats:
			var p: Vector2 = b["pos"]
			if vis.has_area() and not vis.has_point(p):
				continue
			var a: float = b["alpha"]
			var bob := sin(_t * 2.2 + p.x * 0.05) * 0.8
			var rot := sin(_t * 1.7 + p.y * 0.04) * 0.08
			Brush.ring(self, p + Vector2(0, 0), 8.5 + sin(_t * 1.3), 0.7 * a)
			draw_set_transform(p + Vector2(0, bob), rot, Vector2.ONE)
			draw_texture_rect_region(BOAT_TEX, Rect2(-BOAT_FOOT, Vector2(16, 16)), Rect2(0, 0, 48, 48), Color(1, 1, 1, a))
			var sail: Color = b["sail"]
			draw_texture_rect_region(BOAT_TEX, Rect2(-BOAT_FOOT, Vector2(16, 16)), Rect2(48, 0, 48, 48), Color(sail.r, sail.g, sail.b, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## THE LIGHTHOUSE BEAM over the flats in your own evening on the bench: a long soft wedge of light turning slowly from
## the lamp, laid on the sand and the water (additive). Drawn only while the evening is down.
class Beam extends Node2D:
	var from := Vector2.ZERO
	var angle := 0.0
	var strength := 0.0
	var length := 1100.0
	var spread := 0.13
	var color := Color(1.0, 0.94, 0.74)
	var alpha := 0.26

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		if strength <= 0.001:
			return
		var a := alpha * strength
		var core := Color(color.r, color.g, color.b, a)
		var edge := Color(color.r, color.g, color.b, 0.0)
		var dir := Vector2(cos(angle), sin(angle) * 0.62)
		var l := from + Vector2(cos(angle - spread), sin(angle - spread) * 0.62) * length
		var r := from + Vector2(cos(angle + spread), sin(angle + spread) * 0.62) * length
		var mid := from + dir * length
		draw_polygon(PackedVector2Array([from, l, mid]), PackedColorArray([core, edge, Color(core.r, core.g, core.b, a * 0.25)]))
		draw_polygon(PackedVector2Array([from, mid, r]), PackedColorArray([core, Color(core.r, core.g, core.b, a * 0.25), edge]))
		Brush.bloom(self, from, 30.0, Color(color.r, color.g, color.b, 0.6 * strength))


## MESSAGE BOTTLES on the strandline and on the ebb (docs/worlds/ebbmere.md): the bottles this tide left lying in the
## wrack (each with a slow glint, so you notice one from a little way off), and the bottles players have just sent out,
## bobbing away seaward from where they were set on the water and fading. It decides nothing: the director says which
## lie where (EbbAlmanac.bottle_spots over the tide) and when one was sent. Redraws at a calm 6 fps while a bottle lying
## in the wrack is on screen, 15 while one is afloat, and not at all otherwise.
class Bottles extends Node2D:
	const TEX := preload("res://assets/sprites/wash/bottle@3x.png")
	const FOOT := Vector2(10, 12)
	const DRIFT_S := 26.0
	var lying: Array = []        # [Vector2]
	var afloat: Array = []       # [{ path: PackedVector2Array, t: float }]
	var _t := 0.0
	var _acc := 0.0

	## A bottle set on the water at path[0], carried away along `path` (down the seabed, worked out by the director).
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func launch(path: PackedVector2Array) -> void:
		if path.is_empty():
			return
		afloat.append({ "path": path, "t": 0.0 })
		queue_redraw()

	## Where the `k`th afloat bottle is now (tests, and the companion's gaze).
	func afloat_pos(k: int) -> Vector2:
		if k < 0 or k >= afloat.size():
			return Vector2.INF
		return _drift(afloat[k])

	func _drift(b: Dictionary) -> Vector2:
		var t := float(b["t"])
		var path: PackedVector2Array = b["path"]
		# eases off the edge, then rides away at a slow walk along the channel, swaying across the current
		var along := 34.0 * (1.0 - exp(-t * 0.6)) + 9.0 * t
		var p := path[0]
		var d := Vector2.UP
		for i in range(1, path.size()):
			var seg := path[i] - path[i - 1]
			var l := seg.length()
			if l <= 0.0:
				continue
			d = seg / l
			if along <= l:
				p = path[i - 1] + d * along
				along = -1.0
				break
			along -= l
			p = path[i]
		# past the end of the channel it idles there, swaying, while it fades
		return p + d.orthogonal() * sin(t * 0.9) * 5.0

	func _process(delta: float) -> void:
		_t += delta
		for i in range(afloat.size() - 1, -1, -1):
			afloat[i]["t"] = float(afloat[i]["t"]) + delta
			if float(afloat[i]["t"]) > DRIFT_S:
				afloat.remove_at(i)
				queue_redraw()
		if lying.is_empty() and afloat.is_empty():
			return
		_acc -= delta
		if _acc > 0.0:
			return
		_acc = 0.066 if not afloat.is_empty() else 0.16
		var vis := ViewCull.visible_world_rect(self, 40.0)
		if not afloat.is_empty() or not vis.has_area():
			queue_redraw()
			return
		for p in lying:
			if vis.has_point(p):
				queue_redraw()
				return

	func _draw() -> void:
		var vis := ViewCull.visible_world_rect(self, 40.0)
		var cull := vis.has_area()
		for p in lying:
			if cull and not vis.has_point(p):
				continue
			draw_texture_rect_region(TEX, Rect2(p - FOOT, Vector2(20, 16)), Rect2(0, 0, 60, 48))
			# a glint that comes and goes, slower than the sea-sparkle, so it reads as glass catching the light
			var g := pow(maxf(0.0, sin(_t * 1.3 + p.x * 0.07)), 8.0)
			if g > 0.02:
				Brush.bloom(self, p + Vector2(-2, -4), 9.0, Color(1.0, 0.98, 0.86, 0.9 * g))
				for d in [Vector2(3.2, 0), Vector2(0, 3.2)]:
					draw_line(p + Vector2(-2, -4) - d * g, p + Vector2(-2, -4) + d * g, Color(1, 1, 1, g), 0.7, true)
		for b in afloat:
			var p := _drift(b)
			if cull and not vis.has_point(p):
				continue
			var t := float(b["t"])
			var a := minf(1.0, t * 3.0) * (1.0 - smoothstep(DRIFT_S * 0.6, DRIFT_S, t))
			var bob := sin(t * 2.6) * 0.9
			Brush.ring(self, p, 6.5 + sin(t * 1.7) * 0.8, 0.65 * a)
			draw_set_transform(p + Vector2(0, bob), sin(t * 1.9) * 0.18, Vector2.ONE)
			draw_texture_rect_region(TEX, Rect2(-FOOT, Vector2(20, 16)), Rect2(60, 0, 60, 48), Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The paper a message is written on, and its drawings (shared by the two sheets below).
class Paper:
	const INK_NOTE := Color(0.26, 0.20, 0.16)
	const PAPER := Color(0.95, 0.91, 0.80)


	## A doodle (loose ink and a touch of colour), shown big.
	static func doodle_rect(i: int, size: float) -> TextureRect:
		var at := AtlasTexture.new()
		at.atlas = preload("res://assets/sprites/wash/doodles@3x.png")
		at.region = Rect2(maxi(0, i) * 48, 0, 48, 48)
		var r := TextureRect.new()
		r.texture = at
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(size, size)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return r


	## The little scroll of paper a message is written on: its lines in ink, its drawing, and who signed it.
	static func paper(words: Array, doodle: int, name: String, doodle_size := 40.0) -> PanelContainer:
		var p := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER
		box.set_border_width_all(2)
		box.border_color = Color(0.70, 0.62, 0.48)
		box.set_corner_radius_all(4)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		p.add_theme_stylebox_override("panel", box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)
		for w in words:
			var l := UiStyle.label(String(w), 11, INK_NOTE, 600)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		if doodle > 0:
			var d := doodle_rect(doodle, doodle_size)
			d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(d)
		if name != "":
			var s := UiStyle.label("— %s" % name, 10, INK_NOTE.lightened(0.15), 500)
			s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.add_child(s)
		return p


## WRITING A MESSAGE: no typing anywhere. One line from each authored list (step through them with the arrows), a
## little drawing if you like, signed with your own generated name, then "Send it out". The server checks every choice
## against the same lists.
class ComposeSheet extends CozySheet:
	var slots: Array = []          # [{ label, phrases: [String] }]
	var doodles := 6
	var doodle_names: Array = []
	var sign := ""
	var parts: Array = []
	var doodle := 0
	var send: Callable             # (parts: Array, doodle: int)
	var _rows: Array = []          # [Label]
	var _doodle_buttons: Array = []
	var _send_button: Button
	var _preview: Control
	var _preview_holder: VBoxContainer
	var _busy := false

	func _build() -> void:
		width = 330.0
		eyebrow("A message in a bottle")
		heading("What will you say?")
		if parts.size() != slots.size():
			parts = []
			for s in slots:
				parts.append(0)
		# one row per list: step through it with the arrows; the words themselves show on the paper below
		for k in slots.size():
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 4)
			var back := CozySheet.pill("‹", func() -> void: step(k, -1), false, 10)
			var words_label := UiStyle.label("", 8, UiStyle.INK_SOFT, 600)
			words_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			words_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			words_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words_label.custom_minimum_size = Vector2(180, 0)
			var fwd := CozySheet.pill("›", func() -> void: step(k, 1), false, 10)
			back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fwd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(back)
			r.add_child(words_label)
			r.add_child(fwd)
			body.add_child(r)
			_rows.append(words_label)
		section("A drawing")
		var dr := HBoxContainer.new()
		dr.alignment = BoxContainer.ALIGNMENT_CENTER
		dr.add_theme_constant_override("separation", 4)
		for i in doodles:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(30, 30)
			b.tooltip_text = String(doodle_names[i]) if i < doodle_names.size() else ""
			UiStyle.pill_button(b, 8, 600, 8, 2.0, 2.0)
			if i == 0:
				b.text = "–"
			else:
				var d := Paper.doodle_rect(i, 22.0)
				d.modulate = Color(0.92, 0.96, 0.95)
				d.position = Vector2(4, 4)
				d.size = Vector2(22, 22)
				b.add_child(d)
			b.pressed.connect(func() -> void: pick_doodle(i))
			dr.add_child(b)
			_doodle_buttons.append(b)
		body.add_child(dr)
		_preview_holder = VBoxContainer.new()
		body.add_child(_preview_holder)
		var buttons := HBoxContainer.new()
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		buttons.add_theme_constant_override("separation", 8)
		buttons.add_child(CozySheet.pill("Not now", close, false, 10))
		_send_button = CozySheet.pill("Send it out", _on_send, true, 10)
		buttons.add_child(_send_button)
		body.add_child(buttons)
		_refresh()

	func step(k: int, by: int) -> void:
		var n := (slots[k].get("phrases", []) as Array).size()
		if n <= 0:
			return
		parts[k] = posmod(int(parts[k]) + by, n)
		_refresh()

	func pick_doodle(i: int) -> void:
		doodle = clampi(i, 0, doodles - 1)
		_refresh()

	func words() -> Array:
		var lists: Array = []
		for s in slots:
			lists.append(s.get("phrases", []))
		return EbbAlmanac.bottle_words(parts, lists)

	func _refresh() -> void:
		var w := words()
		for k in _rows.size():
			var n := (slots[k].get("phrases", []) as Array).size()
			(_rows[k] as Label).text = "%s  ·  %d of %d" % [String(slots[k].get("label", "")), int(parts[k]) + 1, n]
		for i in _doodle_buttons.size():
			(_doodle_buttons[i] as Button).modulate = Color(1, 1, 1) if i == doodle else Color(1, 1, 1, 0.45)
		if _preview != null:
			_preview.queue_free()
		_preview = Paper.paper(w, doodle, sign, 28.0)
		_preview_holder.add_child(_preview)
		_send_button.disabled = _busy

	func _on_send() -> void:
		if _busy:
			return
		_busy = true
		_send_button.disabled = true
		if send.is_valid():
			send.call(parts.duplicate(), doodle)

	## The server said no (the tide turned, you walked off): you can try again.
	func unbusy() -> void:
		_busy = false
		if _send_button != null:
			_send_button.disabled = false


## READING A MESSAGE you found: the paper as it was written, and what became of the bottle.
class NoteSheet extends CozySheet:
	var words: Array = []
	var doodle := 0
	var sign := ""
	var after := ""

	func _build() -> void:
		width = 300.0
		eyebrow("A message in a bottle")
		body.add_child(Paper.paper(words, doodle, sign))
		if after != "":
			var n := note(after)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var done := CozySheet.pill("Done", close, false, 10)
		done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(done)
