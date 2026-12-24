class_name ThreadGround
extends Node2D
## The floor and the hedges of an EMBROIDERED world (the Maze): tapestry weave, a madder-red panel at the heart, padded hedges worked in
## fishbone leaves, and past the last hedge the bare linen with the pattern still drawn on it (assets/thread_ground.gdshader over one
## quad). A world asks for it with a "ground" entity whose render is "thread"; WorldArt then puts this node under everything in
## place of its own floor and hedges.
##
## The hedges must stand on a square grid (the maze generator's do): the shader is told only which crossings a hedge runs between,
## and works out the rest, so there is nothing to bake however big the maze.
##
## Entity keys: "weave", "linen", "top", "face", "plants" (tools/gen_maze_thread.py), "heart" (a region's id: the red panel).
##
## Cost: one quad, and the little flowers in blocks that are drawn once and culled; nothing per frame. Pure presentation: the collision
## is the hedges', untouched.

const MARGIN := 900.0
const LIFT := 14.0
const PLANT := Vector2(24, 26)         # one plant's cell, px
const PLANT_FOOT := 23.0
const BLOCK := 480.0
const STEP := 23.0

var _rect := Rect2()


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "thread"


## shapes = { hedges: [{ a, b, t }], heart: Rect2, props: [{ position }], clear: [[x, y, r]] (no flowers there) }
func build(bounds: Rect2, style: ArtStyle, shapes: Dictionary) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var cfg := style.entity("ground")
	var g := grid_of(shapes.get("hedges", []))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/thread_ground.gdshader")
	for key in ["weave", "linen", "top", "face"]:
		mat.set_shader_parameter(key, load(String(cfg[key])))
	mat.set_shader_parameter("cells", ImageTexture.create_from_image(g["cells"]))
	mat.set_shader_parameter("origin", g["origin"])
	mat.set_shader_parameter("pitch", g["pitch"])
	mat.set_shader_parameter("lift", LIFT)
	var edge := Rect2(g["origin"], Vector2(g["cells"].get_size() - Vector2i.ONE) * float(g["pitch"])).grow(16.0)
	mat.set_shader_parameter("cloth", Vector4(edge.position.x, edge.position.y, edge.end.x, edge.end.y))
	var heart: Rect2 = shapes.get("heart", Rect2())
	mat.set_shader_parameter("heart", Vector4(heart.position.x, heart.position.y, heart.end.x, heart.end.y))
	material = mat
	queue_redraw()
	if cfg.has("plants"):
		_plant(edge, load(String(cfg["plants"])), g, shapes)


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)


## The hedges as a grid: { cells (an image: R a hedge runs right from this crossing, G down from it), origin, pitch }.
static func grid_of(hedges: Array) -> Dictionary:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var pitch := INF
	for h in hedges:
		for p in [h["a"], h["b"]]:
			lo = lo.min(p)
			hi = hi.max(p)
		var far := (h["a"] as Vector2).distance_to(h["b"])
		if far > 1.0:                      # (a few of the maze's hedges are only a corner, no length at all)
			pitch = minf(pitch, far)
	if pitch == INF:
		return { "cells": Image.create(1, 1, false, Image.FORMAT_RGB8), "origin": Vector2.ZERO, "pitch": 100.0 }
	var size := Vector2i(((hi - lo) / pitch).round()) + Vector2i.ONE
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for h in hedges:
		var a := Vector2i((((h["a"] as Vector2) - lo) / pitch).round())
		var b := Vector2i((((h["b"] as Vector2) - lo) / pitch).round())
		var step := (b - a).sign()
		var c := a if step.x + step.y > 0 else b
		for _i in maxi(absi(b.x - a.x), absi(b.y - a.y)):
			var was := img.get_pixelv(c)
			img.set_pixelv(c, Color(1, was.g, 0) if step.x != 0 else Color(was.r, 1, 0))
			c += step.abs()
	return { "cells": img, "origin": lo, "pitch": pitch }


## Whether a plant can stand with its foot at `p`: not on a hedge, nor just behind one (it would grow over its top).
static func clear(p: Vector2, g: Dictionary) -> bool:
	var img: Image = g["cells"]
	var q := (p - (g["origin"] as Vector2)) / float(g["pitch"])
	var n := Vector2i(q.round())
	var rel := (q - Vector2(n)) * float(g["pitch"])
	var has := func(c: Vector2i, right: bool) -> bool:
		if c.x < 0 or c.y < 0 or c.x >= img.get_width() or c.y >= img.get_height():
			return false
		var t := img.get_pixelv(c)
		return (t.r if right else t.g) > 0.5
	if (rel.x > -22 and has.call(n, true)) or (rel.x < 22 and has.call(n - Vector2i(1, 0), true)):
		if rel.y > -31.0 and rel.y < 18.0:
			return false
	if (rel.y > -31 and has.call(n, false)) or (rel.y < 18 and has.call(n - Vector2i(0, 1), false)):
		if absf(rel.x) < 23.0:
			return false
	return true


## The thousand flowers, thickest along the hedges, in culled blocks; the same every time.
func _plant(cloth: Rect2, tex: Texture2D, g: Dictionary, shapes: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1492
	var blocks := {}
	var y := cloth.position.y
	while y < cloth.end.y:
		var x := cloth.position.x
		while x < cloth.end.x:
			var at := Vector2(x + rng.randf() * STEP, y + rng.randf() * STEP)
			var roll := rng.randf()
			var pick := rng.randf()
			var kind := rng.randi_range(0, 7)
			var q := ((at - (g["origin"] as Vector2)) / float(g["pitch"])).posmod(1.0) - Vector2(0.5, 0.5)
			var wall := maxf(absf(q.x), absf(q.y))                 # 0 in the middle of a corridor, 0.5 at a hedge
			if roll < 0.30 + 1.1 * wall and clear(at, g):
				var near := false
				for p in shapes.get("props", []):
					near = near or WorldData.to_vec2(p["position"]).distance_squared_to(at) < 420.0
				for c in shapes.get("clear", []):
					near = near or Vector2(float(c[0]), float(c[1])).distance_to(at) < float(c[2])
				if not near:
					var key := Vector2i((at / BLOCK).floor())
					if not blocks.has(key):
						blocks[key] = []
					(blocks[key] as Array).append([at, kind if pick < 0.12 + 1.3 * wall else 8 + kind % 4])
			x += STEP
		y += STEP
	for key in blocks:
		var b := Bed.new()
		b.name = "Bed_%d_%d" % [key.x, key.y]
		b.tex = tex
		b.things = blocks[key]
		b.things.sort_custom(func(p: Array, r: Array) -> bool: return p[0].y < r[0].y)
		add_child(b)


## The flowers in one square of the ground, drawn once.
class Bed extends Node2D:
	var tex: Texture2D
	var things: Array = []             # [foot, which plant]

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		var cell := PLANT * 3.0
		for t in things:
			var k: int = t[1]
			draw_texture_rect_region(tex, Rect2((t[0] as Vector2) - Vector2(PLANT.x * 0.5, PLANT_FOOT), PLANT), Rect2(Vector2(k % 4, k / 4) * cell, cell))
