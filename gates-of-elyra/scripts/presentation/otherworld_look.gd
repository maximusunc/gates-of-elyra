class_name OtherworldLook
extends Node2D
## How the people in a re-skinned world are LIT — "you, on another planet". On a world whose art
## override carries an `actor_look` (Nocthollow), every player avatar and companion (our own pair and
## every remote pair) gets two things, and nothing else about it changes:
##
##   * a palette shift — a ShaderMaterial (assets/otherworld_actor.gdshader) on the actor node, which
##     recolours whatever it draws (any outfit, any daemon form) into the planet's light, and lights
##     up its outline;
##   * a glow — this node, added as a child drawn BEHIND the actor: a soft breathing aura, a pool of
##     light on the ground beneath it, and, only if the look asks for them (`motes`: Nocthollow), a few motes of
##     light orbiting it;
##   * OR, if the look carries a `brick` (Clickton), the actor is rebuilt out of studded bricks instead
##     (BrickLook) and nothing else changes;
##   * OR, if the look carries a `wire` (Ohmstead), the actor is redrawn as glowing linework instead
##     (assets/wire_actor.gdshader), a person in one colour and a companion in another;
##   * OR, if the look carries a `facet` (Glintwold), the actor is redrawn as flat-shaded triangles
##     (assets/facet_actor.gdshader), lit by the ground's turning light;
##   * OR, if the look carries a `glyph` (Glyphfall), the actor is redrawn as fine print: small dense letters
##     on solid blocks of its own colours (assets/glyph_actor.gdshader, one shared material);
##   * OR, if the look carries a `scratch` (Underroot), the actor is redrawn in scratchboard: its own shape and
##     colours in short cuts out of black, at three times the detail (ScratchLook);
##   * OR, if the look carries an `ink` (Steamhollow), the same in ink wash: loose washes of its own colours
##     and one brush line round them;
##   * OR, if the look carries a `bubble` (Bobbledown), a soap bubble round each of them instead of
##     the glow (VisitorBubble): you're just a visitor in a bubble world.
##
## Pure presentation: the actor's logic, look and save are untouched, and a world without an
## actor_look never calls this, so the meadow worlds look exactly as before.

const SHADER := preload("res://assets/otherworld_actor.gdshader")
const WIRE_SHADER := preload("res://assets/wire_actor.gdshader")
const FACET_SHADER := preload("res://assets/facet_actor.gdshader")
const FACET_FLOAT_KEYS := ["cell", "light_height", "shade", "steps", "tilt", "outline_cut", "outline_lift", "rim",
	"min_taps", "keep_eyes", "saturation"]
static var _facet_mat: ShaderMaterial = null   # shared by every faceted actor (see apply)
const GLYPH_SHADER := preload("res://assets/glyph_actor.gdshader")
static var _glyph_mat: ShaderMaterial = null   # shared by every visitor written as fine print
const COLOR_KEYS := ["shadow_mult", "light_mult", "cast", "line_glow"]
const FLOAT_KEYS := ["shadow_boost", "light_boost", "cast_amount", "saturation", "line_amount", "line_cut", "pulse_speed"]

var color := Color(0.5, 0.95, 1.0)
var radius := 26.0
var motes := 0
var strength := 1.0
var _time := 0.0


## Re-light `actor` per the world's `look` (ArtStyle.actor_look()). `size` sizes the aura (a companion
## is smaller than its person). A no-op for an empty look.
static func apply(actor: CanvasItem, look: Dictionary, size := 1.0) -> void:
	if look.is_empty() or actor == null:
		return
	CrispPixels.undress(actor)   # a world's own look takes the node's one material
	# Clickton: a `brick` look marks the actor so its sheets are drawn rebuilt out of bricks (BrickLook),
	# and changes nothing else.
	if look.has("brick"):
		var bcfg: Dictionary = look["brick"]
		actor.set_meta("brick_cell", int(bcfg.get("cell", 2)))
		actor.set_meta("brick_quantize", float(bcfg.get("quantize", 0.3)))
		if actor is CanvasItem:
			(actor as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # bricks are hard-edged
		actor.queue_redraw()
		return
	# Ohmstead: a `wire` look redraws the actor as glowing linework (assets/wire_actor.gdshader), a person in one
	# colour and a companion in another, with a small halo of that colour behind it and nothing else.
	if look.has("wire"):
		var wcfg: Dictionary = look["wire"]
		var who: Dictionary = wcfg.get("companion" if actor is CompanionView else "player", {})
		var wmat := ShaderMaterial.new()
		wmat.shader = WIRE_SHADER
		for key in ["line_color", "inner_color", "fill_color"]:
			if who.has(key):
				wmat.set_shader_parameter(key, WorldData.to_color(who[key]))
			elif wcfg.has(key):
				wmat.set_shader_parameter(key, WorldData.to_color(wcfg[key]))
		for key in ["line_cut", "edge", "keep", "pulse_speed"]:
			if wcfg.has(key):
				wmat.set_shader_parameter(key, float(wcfg[key]))
		actor.material = wmat
		var halo := OtherworldLook.new()
		halo.name = "OtherworldAura"
		halo.show_behind_parent = true
		halo.color = WorldData.to_color(who.get("line_color", [1.0, 0.55, 0.9]))
		halo.radius = float(wcfg.get("aura_radius", 16.0)) * size
		halo.motes = 0
		halo.strength = float(wcfg.get("aura_strength", 0.6))
		actor.add_child(halo)
		return
	# Underroot: a `scratch` look redraws the actor in scratchboard. The sheet drawers do it (ScratchLook): the
	# node only carries the mark. Smooth art, so it is filtered.
	# Steamhollow: an `ink` look does the same in ink wash.
	# Lanternfold: people are drawn as paper puppets from their own 3D model (PlayerStudio), not redrawn from a sheet.
	if look.has("paper") and actor is PlayerView:
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		(actor as PlayerView).set_sheet_style("paper")
		return
	# Dozewood: everyone is a pillow doll: people from their own 3D model (PlayerStudio), animals from a sheet of their own
	# (PillowPals). PillowWood gives them the light.
	if look.has("pillow"):
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		actor.set_meta("redrawn_in", "pillow")
		if actor is PlayerView:
			(actor as PlayerView).set_sheet_style("pillow")
		actor.queue_redraw()
		return
	# The Riverbank: everyone is modelling clay, by their own models' shapes (ClayThings gives them assets/clay_actor.gdshader; StopMotion, their poses).
	if look.has("clay"):
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		actor.set_meta("redrawn_in", "clay")
		if actor is PlayerView:
			(actor as PlayerView).set_sheet_style("aglow")
		actor.queue_redraw()
		return
	# A world always aglow: GlowWood gives everyone its light, people and animals by their own models' shapes (assets/glow_actor.gdshader, GlowPals).
	if look.has("glow"):
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		actor.set_meta("redrawn_in", "glow")
		if actor is PlayerView:
			(actor as PlayerView).set_sheet_style("aglow")
		actor.queue_redraw()
		return
	for medium in ScratchLook.MEDIUMS:
		if not look.has(medium):
			continue
		actor.set_meta("redrawn_in", medium)
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		actor.queue_redraw()
		return
	# Glintwold: a `facet` look redraws the actor as low-poly (assets/facet_actor.gdshader): flat triangles, each
	# one colour, shaded by the same turning light as the ground. Everyone shares ONE material, so the ground
	# (FacetGround) turns all their light with one write a frame. Nothing else changes.
	if look.has("facet"):
		actor.material = _facet_for(look["facet"])
		return
	# Glyphfall: a `glyph` look writes the actor as fine print (small letters on solid blocks of its own
	# colours), through one material shared by every visitor; GlyphPage keeps its settings.
	if look.has("glyph"):
		actor.material = glyph_material()
		# What it carries (a rod, a lantern, an axe) is written with it: a child draws with the same mark,
		# now and whenever one is added.
		var mark_child := func(n: Node) -> void:
			if n is CanvasItem:
				(n as CanvasItem).use_parent_material = true
		for ch in actor.get_children():
			mark_child.call(ch)
		actor.child_entered_tree.connect(mark_child)
		return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for key in COLOR_KEYS:
		if look.has(key):
			mat.set_shader_parameter(key, WorldData.to_color(look[key]))
	for key in FLOAT_KEYS:
		if look.has(key):
			mat.set_shader_parameter(key, float(look[key]))
	actor.material = mat
	if look.has("bubble"):
		VisitorBubble.attach(actor, look["bubble"], size)
		return
	var aura := OtherworldLook.new()
	aura.name = "OtherworldAura"
	aura.show_behind_parent = true
	aura.color = WorldData.to_color(look.get("aura", [0.5, 0.95, 1.0]))
	aura.radius = float(look.get("aura_radius", 26.0)) * size
	aura.motes = int(look.get("motes", 0))   # motes only where a world asks for them (Nocthollow)
	actor.add_child(aura)


## The shared fine-print material (made on first use; GlyphPage sets its atlas, letters and size).
static func glyph_material() -> ShaderMaterial:
	if _glyph_mat == null:
		_glyph_mat = ShaderMaterial.new()
		_glyph_mat.shader = GLYPH_SHADER
	return _glyph_mat


## The shared facet material, or null if no facet look has been applied yet (FacetGround writes its light).
static func facet_material() -> ShaderMaterial:
	return _facet_mat


static func _facet_for(cfg: Dictionary) -> ShaderMaterial:
	if _facet_mat == null:
		_facet_mat = ShaderMaterial.new()
		_facet_mat.shader = FACET_SHADER
	for key in FACET_FLOAT_KEYS:
		if cfg.has(key):
			_facet_mat.set_shader_parameter(key, float(cfg[key]))
	if cfg.has("outline_color"):
		_facet_mat.set_shader_parameter("outline_color", WorldData.to_color(cfg["outline_color"]))
	return _facet_mat


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var breathe := 0.86 + 0.14 * sin(_time * 1.4)
	# a pool of light on the ground under the feet, then the aura around the body
	SoftGlow.draw(self, CharacterAnchors.of(get_parent(), "ground"), radius * 0.8, Color(color.r, color.g, color.b, 0.32 * breathe * strength), 0.35)
	var middle := CharacterAnchors.of(get_parent(), "middle")
	SoftGlow.draw(self, middle, radius * breathe, Color(color.r, color.g, color.b, 0.20 * strength))
	# a few motes circling lazily, bobbing as they go
	for k in motes:
		var a := _time * (0.9 + 0.15 * float(k)) + float(k) * TAU / float(maxi(1, motes))
		var p := middle + Vector2(cos(a) * radius * 0.55, sin(a * 1.7) * radius * 0.25)
		draw_circle(p, 1.4, Color(color.r, color.g, color.b, 0.75))
		draw_circle(p, 0.7, Color(1, 1, 1, 0.9))
