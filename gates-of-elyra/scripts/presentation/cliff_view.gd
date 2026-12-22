class_name CliffView
extends BuildingView
## One CLIFF of Hollowsong, the echo canyon: a BuildingView (the same y-sorted, walk-behind,
## fade-when-hidden mass the brick city uses) drawn in pastel on sandpaper: banded red rock in blocks, a pale
## top, a mesa's steps. The whole mass is one quad and one shader (assets/grit_cliff.gdshader), so it costs one
## draw; its shadow is laid on the floor by GritGround. Chosen by a spec's `"view": "cliff"`
## (Scenery.add_buildings); the art direction's `building` entity gives the paper ("sheet", "grit").
## Extra spec keys read here:
##   tiers [{inset, h}]     smaller masses stepping up on top, like a mesa (two at most)
##   arch {x0, x1, h}       an ARCH: the mass has a round-topped opening from x0 to x1 (relative to the
##                          centre) `h` px high that you can walk through. Its collision is the spec's
##                          `solid_rects` (the two legs; see Solids.build), not the whole footprint.
##   cave {x, w, h}         a hidden CAVE in the face: a hairline fissure at x (relative to the centre)
##                          until `open_cave()` is called, then a crack that widens to w x h, violet chalk
##                          breathing in it. The echo canyon's secret (HowlDirector asks for it).
## Pure presentation; the footprint collision and the echoes' wall segments are built from the spec.

var _cave_target := 0.0
var _cave_open := 0.0
var _cave: Cave = null


func setup(s: Dictionary, style: ArtStyle) -> void:
	super.setup(s, style)
	var cfg := style.entity("building")
	if not cfg.has("sheet"):
		return   # (a world without the paper: nothing to draw it with)
	var face := Pastel.new()
	face.name = "Pastel"
	add_child(face)
	face.build(self, cfg)
	if s.has("cave"):
		_cave = Cave.new()
		_cave.name = "Cave"
		add_child(_cave)
		_cave.build(s["cave"], cfg)


## Open the hidden cave (the crack widens and begins to glow). A no-op for a cliff without one.
func open_cave() -> void:
	if spec.has("cave"):
		_cave_target = 1.0


## The cave is simply open (the secret was found on an earlier visit): no widening, no waiting.
func snap_open() -> void:
	if spec.has("cave"):
		_cave_target = 1.0
		_cave_open = 1.0
		if _cave != null:
			_cave.open_to(1.0)


func cave_open_amount() -> float:
	return _cave_open


func tick(delta: float, t: float, want_fade: bool) -> void:
	if not is_equal_approx(_cave_open, _cave_target):
		_cave_open = move_toward(_cave_open, _cave_target, delta * 0.55)
		if _cave != null:
			_cave.open_to(_cave_open)
	super.tick(delta, t, want_fade)


func _draw() -> void:
	pass   # its children do


## The cliff itself: one quad, drawn once.
class Pastel extends Node2D:
	var _box := Rect2()

	func build(c: CliffView, cfg: Dictionary) -> void:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/grit_cliff.gdshader")
		var sheet: Texture2D = load(String(cfg["sheet"]))
		mat.set_shader_parameter("sheet", sheet)
		mat.set_shader_parameter("grit", load(String(cfg["grit"])))
		var seed_ := float(absi(hash(String(c.spec.get("id", "cliff")))) % 997) / 31.0
		mat.set_shader_parameter("body", Vector4(c.hw, c.depth, c.wall_h, seed_))
		mat.set_shader_parameter("strata", _strata(seed_) + _strata(seed_ + 3.7) + _strata(seed_ + 8.1))
		var a: Dictionary = c.spec.get("arch", {})
		if not a.is_empty():
			mat.set_shader_parameter("arch", Vector3(float(a["x0"]), float(a["x1"]), float(a["h"])))
		var lift := c.wall_h
		var wide := c.hw
		var deep := c.depth
		var top := c.wall_h + c.depth
		var tiers: Array = c.spec.get("tiers", [])
		for i in mini(tiers.size(), 2):
			var inset := float(tiers[i].get("inset", 14))
			var th := float(tiers[i].get("h", 40))
			wide = maxf(10.0, wide - inset)
			deep = maxf(14.0, deep - inset * 1.4)
			var foot := -lift - inset * 0.7
			mat.set_shader_parameter("tier_a" if i == 0 else "tier_b", Vector4(wide, deep, foot, th))
			lift += th
			top = maxf(top, th + deep - foot)
		material = mat
		_box = Rect2(-c.hw - 2.0, -top - 2.0, c.hw * 2.0 + 4.0, top + 4.0)

	## Where a mass's sixteen bands start, px up it, thin ones among thick, and where the last ends.
	static func _strata(seed_: float) -> PackedFloat32Array:
		var out := PackedFloat32Array([0.0])
		for i in 16:
			var r := _rnd(float(i), seed_)
			out.append(out[i] + (3.5 + 4.0 * r if _rnd(float(i), seed_ + 1.0) < 0.4 else 14.0 + 22.0 * r))
		return out

	static func _rnd(a: float, b: float) -> float:   # (the shader's own)
		return fposmod(sin(a * 12.9898 + b * 78.233 + 0.37) * 4375.8545, 1.0)

	func _draw() -> void:
		draw_rect(_box, Color.WHITE)


## The cave in pastel, over the face: one quad whose shader does the opening and the breathing.
class Cave extends Node2D:
	var _box := Rect2()

	func build(cave: Dictionary, cfg: Dictionary) -> void:
		var w := float(cave.get("w", 54.0))
		var h := float(cave.get("h", 74.0))
		var x := float(cave.get("x", 0.0))
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/grit_cave.gdshader")
		mat.set_shader_parameter("grit", load(String(cfg["grit"])))
		mat.set_shader_parameter("cave", Vector3(x, w * 0.5, h))
		material = mat
		_box = Rect2(x - w * 0.5 - 34.0, -h - 30.0, w + 68.0, h + 44.0)

	func open_to(o: float) -> void:
		(material as ShaderMaterial).set_shader_parameter("open_", o)

	func _draw() -> void:
		draw_rect(_box, Color.WHITE)
