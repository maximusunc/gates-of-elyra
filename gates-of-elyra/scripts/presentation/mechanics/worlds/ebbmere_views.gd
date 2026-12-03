extends RefCounted
## EBBMERE's own drawing for living on the flats (docs/worlds/ebbmere.md): small Node2D views the world's director
## (mechanics/worlds/ebbmere.gd) puts into WorldArt and feeds. They decide nothing: what stands, floats or swims where
## is the director's (over the pure EbbAlmanac and the shared tide). Every one redraws only when something changed or
## while something on screen is actually moving, and skips what is off screen (ViewCull).

const CASTLES_TEX := preload("res://assets/sprites/eb_castles.png")
const POOL_TEX := preload("res://assets/sprites/eb_pool_life.png")
const BOAT_TEX := preload("res://assets/sprites/eb_boat.png")
const CASTLE_W := 30
const CASTLE_H := 28
const CASTLE_FOOT := Vector2(15, 24)
const POOL_CELL := 16
const BOAT_FOOT := Vector2(8, 12)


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
	var _color := Color(0.42, 0.36, 0.28)
	var _rim := Color(0.98, 0.95, 0.88)
	var _glow := Color(0.46, 1.0, 0.86)
	var _prints: Array = []   # { pos, dir, size, age, tide: bool, elev, glow: bool }
	var _last := {}           # instance id -> { pos, foot }
	var _prune := 0.0
	var _redraw := 0.0
	var _dirty := false
	var _drawn := Rect2()      # the world rect the last draw covered (it culls)
	var made_on_tide_sand := 0   # (the director's first-time line)

	func setup(cfg: Dictionary, sparkle_cfg: Dictionary) -> void:
		_spacing = float(cfg.get("spacing", 12.0))
		_max = int(cfg.get("max", 520))
		_dry_life = float(cfg.get("dry_life", 16.0))
		_high = float(cfg.get("high", 0.79))
		_color = WorldData.to_color(cfg.get("color", [0.42, 0.36, 0.28]))
		_rim = WorldData.to_color(cfg.get("rim", [0.98, 0.95, 0.88]))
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
			var feet := n.position + Vector2(0, 6)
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
			draw_set_transform(p, 0.0, Vector2(1.0, 0.62))
			draw_circle(Vector2(0.4, 0.6), s * 1.05, Color(_color.r, _color.g, _color.b, 0.55 * a))
			draw_circle(Vector2(-0.5, -0.7), s * 0.55, Color(_rim.r, _rim.g, _rim.b, 0.35 * a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if bool(pr["glow"]) and age < _glow_life:
				var t := age / _glow_life
				var g := (1.0 - t) * (1.0 - t) * minf(1.0, age * 8.0 + 0.4)
				SoftGlow.draw(self, p, s * 6.0, Color(_glow.r, _glow.g, _glow.b, 0.5 * g), 0.5)
				draw_set_transform(p, 0.0, Vector2(1.0, 0.62))
				draw_circle(Vector2.ZERO, s * 1.2, Color(_glow.r, _glow.g, _glow.b, 0.95 * g))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## SANDCASTLES on the Building Sands: a free spot shows as a patch of patted sand; a castle rises when built, slumps as
## the water laps at it, and sinks to a soft mound when the sea takes it. A moat round it fills as the water nears.
class Castles extends Node2D:
	var spots: Array = []       # [{ pos, elev }]
	var state: Dictionary = {}  # spot -> { design, moat, rise (0..1), slump (0..1), mound (s since washed, or -1) }
	var level := 0.5
	var _redraw := 0.0
	var _anim := false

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
					draw_set_transform(p + Vector2(0, -1), 0.0, Vector2(1.0, 0.45))
					draw_circle(Vector2.ZERO, 12.0, Color(0.93, 0.88, 0.76, 0.28))
					draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 20, Color(0.55, 0.48, 0.37, 0.22), 1.2)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				continue
			var slump := float(st.get("slump", 0.0))
			var mound := float(st.get("mound", -1.0))
			if bool(st.get("moat", false)) and mound < 0.0:
				var water := clampf(slump * 1.6, 0.0, 1.0)
				draw_set_transform(p + Vector2(0, -1), 0.0, Vector2(1.0, 0.46))
				var moat_c := Color(0.40, 0.34, 0.27, 0.75).lerp(Color(0.46, 0.66, 0.70, 0.85), water)
				draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 28, moat_c, 4.0 * float(st.get("dig", 1.0)))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
			var src := Rect2(stage * CASTLE_W, int(st.get("design", 0)) * CASTLE_H, CASTLE_W, CASTLE_H)
			var h := CASTLE_H * rise
			var dst := Rect2(p.x - CASTLE_FOOT.x, p.y - CASTLE_FOOT.y * rise, CASTLE_W, h)
			draw_texture_rect_region(CASTLES_TEX, dst, src, Color(1, 1, 1, alpha))


## WHAT THE TIDE LEFT IN THE POOLS: the creatures in every pool on screen that the sea has cut off. Each drifts a little
## (a shrimp twitches, a fish noses about, an anemone sways), so it redraws at a calm 8 fps while any is on screen.
class PoolLife extends Node2D:
	var pools: Array = []       # [{ pos, r, things: [{ cell, off, phase, kind }], open: bool }]
	var _t := 0.0
	var _acc := 0.0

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
				var src := Rect2(int(th["cell"]) * POOL_CELL, 0, POOL_CELL, POOL_CELL)
				if bool(th.get("rare", false)):
					SoftGlow.draw(self, at, 9.0, Color(1.0, 0.95, 0.8, 0.22 + 0.08 * sin(_t * 2.0 + ph)), 0.7)
				draw_texture_rect_region(POOL_TEX, Rect2(at - Vector2(POOL_CELL, POOL_CELL) * 0.5, Vector2(POOL_CELL, POOL_CELL)), src,
					Color(0.86, 0.96, 1.0, 0.9))


## LITTLE BOATS on the ebb: each at its place along the way (worked out by the director from its launch time and the
## clock), bobbing, its sail tinted, fading as it goes out to sea.
class Boats extends Node2D:
	var boats: Array = []       # [{ pos, dir, alpha, sail: Color }]
	var _t := 0.0
	var _acc := 0.0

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
			draw_set_transform(p + Vector2(0, -3), 0.0, Vector2(1.0, 0.4))
			draw_arc(Vector2.ZERO, 8.0 + sin(_t * 1.3) * 1.0, 0.0, TAU, 18, Color(0.96, 0.99, 0.98, 0.35 * a), 1.0)
			draw_set_transform(p + Vector2(0, bob), rot, Vector2.ONE)
			draw_texture_rect_region(BOAT_TEX, Rect2(-BOAT_FOOT, Vector2(16, 16)), Rect2(0, 0, 16, 16), Color(1, 1, 1, a))
			var sail: Color = b["sail"]
			draw_texture_rect_region(BOAT_TEX, Rect2(-BOAT_FOOT, Vector2(16, 16)), Rect2(16, 0, 16, 16), Color(sail.r, sail.g, sail.b, a))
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
		SoftGlow.draw(self, from, 26.0, Color(color.r, color.g, color.b, 0.5 * strength), 1.0)
