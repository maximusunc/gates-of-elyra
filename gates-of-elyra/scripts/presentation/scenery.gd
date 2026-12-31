class_name Scenery
extends Node2D
## The depth-sorted layer of the world. Its node has `y_sort_enabled = true`, so Godot
## draws its children back-to-front by their ground (Y) position. The Player and
## Companion live here (declared in world.tscn); `populate()` fills in one TreeView per
## tree, border tree, and landmark. Because everything anchors at its feet/base, the
## actors correctly slot in front of nearer trees and behind farther ones — letting you
## walk behind a tree's canopy. Ground, grass, flowers and props stay in WorldArt, which
## renders *underneath* this layer.

const TreeViewScript := preload("res://scripts/presentation/tree_view.gd")

# How far past the screen edge a tree still ticks/draws, so a tall canopy whose feet sit
# just off-screen doesn't pop in. Sized to the largest motif (a great tree's canopy).
const CULL_MARGIN := 200.0

var _time := 0.0
# The cull's grid: trees bucketed by CULL_CELL squares, so a frame visits only the cells on screen (a big wood has
# thousands of trees; walking them all each frame cost milliseconds on the web build). Rebuilt when _trees changes.
const CULL_CELL := 256.0
var _cells: Dictionary = {}        # Vector2i -> Array[TreeView]
var _cells_for := -1               # _trees.size() the grid was built for
var _shown: Array[TreeView] = []   # the trees made visible last frame
var _frame := 0
var _trees: Array[TreeView] = []  # cached so the per-frame cull doesn't re-walk get_children()
var _buildings: Array[BuildingView] = []  # Clickton's brick buildings (see add_buildings)
var _spec_trees: Array = []  # the spec's `trees`, in order: index i is tree "t<i>" (home building: felled / regrown)
var _rest := false               # whether this frame is one it sits out
var _since := 0.0
var _looked_at := Vector2.INF


## One shared clock for the whole grove: advance time once, find the on-screen rect once,
## then tick (sway + redraw) only the trees the camera can see and hide the rest. This
## replaces the old per-tree `_process`/`queue_redraw` — the dominant per-frame cost in a
## large world — and, because hidden CanvasItems drop out of the y-sort pass, it also shrinks
## the sort/draw set to what's visible. Hiding a tree only stops its cosmetic sway; trees hold
## no logic, so nothing breaks while they're off-screen, and the shared `_time` means they
## resume mid-sway (no pop) when they scroll back in.
func _process(delta: float) -> void:
	if _trees.is_empty() and _buildings.is_empty():
		return
	_time += delta
	var vis := ViewCull.visible_world_rect(self, CULL_MARGIN)
	var cull := vis.has_area()  # false in headless / before the camera exists → tick them all
	_tick_buildings(delta, vis, cull)
	# In a perspective world the visible ground is a long wedge, not a rect: the view culls and ticks the grove.
	if PerspectiveView.active != null:
		PerspectiveView.active.tick_trees(_trees, _time)
		_cells_for = -1   # the view sets visibility its own way; rebuild the grid when it's gone
		return
	if not cull:
		for tree in _trees:
			if not tree.visible:
				tree.visible = true
			tree.set_time(_time)
		_cells_for = -1
		return
	# Every other frame is enough: the margin round the screen is far wider than anyone walks in one, and a sway is drawn
	# in steps anyway. (Not when the view has jumped: an arrival, a cutscene.)
	_since += delta
	_rest = not _rest
	if _rest and _cells_for == _trees.size() and vis.position.distance_squared_to(_looked_at) < 60.0 * 60.0:
		return
	delta = _since
	_since = 0.0
	_looked_at = vis.position
	if _cells_for != _trees.size():
		_build_cells()
	_frame += 1
	var actors := _actor_feet()
	var shown: Array[TreeView] = []
	var c0 := Vector2i(floori(vis.position.x / CULL_CELL), floori(vis.position.y / CULL_CELL))
	var c1 := Vector2i(floori(vis.end.x / CULL_CELL), floori(vis.end.y / CULL_CELL))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var cell: Variant = _cells.get(Vector2i(cx, cy))
			if cell == null:
				continue
			for tree: TreeView in cell:
				if not vis.has_point(tree.position):
					continue
				if not tree.visible:
					tree.visible = true
				tree.cull_frame = _frame
				tree.set_time(_time)
				if tree.see_through:
					var veiled := false
					for a: Vector2 in actors:
						if absf(a.x - tree.position.x) < 90.0 and tree.hides(a):
							veiled = true
							break
					tree.set_veiled(veiled, delta)
				shown.append(tree)
	for tree in _shown:
		if tree.cull_frame != _frame and is_instance_valid(tree):
			tree.visible = false
	_shown = shown


## Where our player's and companion's feet are (the crowns they stand behind turn see-through). Not a companion that is
## hiding from you (L-14): the tree keeps its secret until you come round it.
func _actor_feet() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for n in ["Player", "Companion"]:
		var a := get_node_or_null(n) as Node2D
		if a != null and a.visible and not (a.has_method("is_hiding") and a.is_hiding()):
			out.append(a.position)
	return out


## Buckets every tree into the cull grid and hides them all; the next frame shows the ones on screen.
func _build_cells() -> void:
	_cells.clear()
	for tree in _trees:
		var k := Vector2i(floori(tree.position.x / CULL_CELL), floori(tree.position.y / CULL_CELL))
		if not _cells.has(k):
			_cells[k] = []
		(_cells[k] as Array).append(tree)
		tree.visible = false
	_shown.clear()
	_cells_for = _trees.size()


## Brick buildings: each one off screen is hidden; each on screen fades while our player or companion
## stands behind it (so a roof never swallows them) and animates its smoke, flags and clocks.
func _tick_buildings(delta: float, vis: Rect2, cull: bool) -> void:
	var actors := _actor_feet()
	for b in _buildings:
		if cull and not vis.intersects(b.cull_rect()):
			if b.visible:
				b.visible = false
			continue
		if not b.visible:
			b.visible = true
		var behind := false
		for p in actors:
			if b.occludes(p):
				behind = true
				break
		b.tick(delta, _time, behind)


## Stand the world's brick buildings in the depth-sorted layer (the spec's `buildings` list). Returns
## the views, so the controller can bind the secret brick to the building that holds it.
func add_buildings(list: Array, style: ArtStyle) -> Array:
	var out: Array = []
	for spec in list:
		# a spec's "view" picks a dressed-up kind of building (Steamhollow's painted bathhouses)
		var view := String(spec.get("view", ""))
		var bv: BuildingView = InkHouseView.new() if InkHouseView.wanted(spec, style) else (CliffView.new() if view == "cliff" else (ShadowScreenView.new() if view == "shadow_screen" else (HouseView.new() if view == "house" else (ArchView.new() if view == "arch" else (RuinLipView.new() if view == "ruin_lip" else BuildingView.new())))))
		bv.setup(spec, style)
		add_child(bv)
		_buildings.append(bv)
		out.append(bv)
	return out


## The building (an ArchView, a CliffView, ...) whose spec id is `id`, or null.
func building(id: String) -> BuildingView:
	for b in _buildings:
		if is_instance_valid(b) and String(b.spec.get("id", "")) == id:
			return b
	return null


## Stand a world's fountain (the spec's `fountain` block: Lingerlong's wishing fountain) in the depth-sorted
## layer, its node at the middle of the basin. Returned so the controller can keep it (and make it swell).
func add_fountain(spec: Dictionary, style: ArtStyle) -> FountainView:
	var fv := FountainView.new()
	fv.setup(WorldData.to_vec2(spec.get("center", [0, 0])), style)
	add_child(fv)
	return fv


## Spawn the world's trees as individually sortable nodes. `border_pts` is the same
## treeline the collision build uses — the server-generated ring from the spec's
## "border_trees" — so the drawn ring keeps matching its colliders.
func populate(data: Dictionary, border_pts: Array, style: ArtStyle) -> void:
	# Clear any trees from a previous populate (actors are kept — they're scene-defined).
	for child in get_children():
		if child is TreeView or child is PortalView or child is BuildingView or child is FountainView or child.has_meta("understory"):
			child.queue_free()
	_trees.clear()
	_cells_for = -1
	_buildings.clear()
	_spec_trees.clear()

	var atmo: Dictionary = data.get("atmosphere", {})
	var wind: Dictionary = atmo.get("wind", {})
	var wind_strength := float(wind.get("strength", 2.6))
	var wind_speed := float(wind.get("speed", 1.15))
	# Optional drop-in art per KIND, resolved once and cached. A plain tree is the "tree" entity and a
	# landmark the "great_tree" one; a world may name others — a tree entry [x, y, "crystal_spire"] or a
	# landmark { "type": "elder" } draws from that entity instead (Nocthollow's glowing growths), and
	# collides exactly like a tree / great tree. An unknown kind quietly falls back to the plain tree.
	var arts := {}

	# Hand-placed trees, then the procedural border ring that frames the world.
	for t in data.get("trees", []):
		var kind := String(t[2]) if (t is Array and t.size() > 2) else "tree"
		_spawn_tree(WorldData.to_vec2(t), false, _art_for(arts, style, kind, "tree"), style, wind_strength, wind_speed)
		var tv: TreeView = _trees[_trees.size() - 1]
		_spec_trees.append(tv)
		# An optional 4th entry: the bearing (degrees, 0 north, clockwise) its front faces (see TreeView.facing).
		if t is Array and t.size() > 3:
			tv.facing = deg_to_rad(float(t[3]))
		if tv.has_meta("card"):
			tv.set_meta("card", tv.facing)
	for p in border_pts:
		_spawn_tree(p, false, _art_for(arts, style, "tree", "tree"), style, wind_strength, wind_speed)

	# Landmarks: a few oversized, beckoning great trees you can see (and walk behind) from afar.
	for lm in data.get("landmarks", []):
		var kind := String(lm.get("type", "great_tree"))
		_spawn_tree(WorldData.to_vec2(lm["position"]), true, _art_for(arts, style, kind, "great_tree"), style, wind_strength, wind_speed)

	_add_upright_props(data, style, wind_strength, wind_speed)


## Props the spec marks "upright" (the Vale's signpost, bench, lantern...) STAND in the depth-sorted layer instead of
## lying in WorldArt's flat one: you walk behind them, and a perspective view stands them up. Each is its prop's own
## base sprite (the art direction's props prefix), feet on the ground 8 px below its point like a flat prop's.
## WorldArt still draws what is not the prop's body there (its light, the form-hint pool, the examine pulse).
## Only the spec's props: one revealed later (a find nosed up by the companion) is drawn flat, as before.
func _add_upright_props(data: Dictionary, style: ArtStyle, wind_strength: float, wind_speed: float) -> void:
	var pcfg := style.entity("props")
	var prefix := String(pcfg.get("prefix", "res://assets/sprites/prop_"))
	for it in data.get("props", []):
		if not (it is Dictionary and bool(it.get("upright", false))):
			continue
		var path := prefix + String(it.get("type", "")) + "_base.png"
		var hi := prefix + String(it.get("type", "")) + "@3x.png"      # smooth art, three texels a game px (the Vale's)
		if ResourceLoader.exists(hi):
			path = hi
		elif not ResourceLoader.exists(path):
			continue
		var art := {
			"variants": [{ "tex": load(path), "trunk": null, "canopy": null, "glow": Color(0, 0, 0, 0) }],
			"glow_radius": 0.0, "glow_y": -24.0, "sway": 0.0, "hd": 1.0 / 3.0 if path == hi else 0.0,
			"foot": float((pcfg.get("feet", {}) as Dictionary).get(String(it.get("type", "")), 8.0)), "float": {},
			"angles": [], "back": null, "tex_scale": 0.0, "card": false,
			"shadow": float(it.get("shadow", 11.0)),
		}
		_spawn_tree(WorldData.to_vec2(it["position"]), false, art, style, wind_strength, wind_speed)


## The resolved art for one scenery kind (cached in `cache`): its colour VARIANTS, each a split
## trunk + canopy (only the canopy sways), a whole "sprite", or nothing (procedural circles) — plus an
## optional glow (a soft light the growth gives off) and per-kind sway/shadow. An entity may list
## "variants": [{ trunk, canopy, sprite, glow }, …] (one is picked per tree by its position, so a grove
## mixes colours) or give a single set at its top level, as the meadow trees do.
func _art_for(cache: Dictionary, style: ArtStyle, kind: String, fallback: String) -> Dictionary:
	if cache.has(kind):
		return cache[kind]
	var cfg := style.entity(kind)
	if cfg.is_empty() and kind != fallback:
		cfg = style.entity(fallback)
	var variants: Array = []
	var hd := 0.0   # smooth "@2x" or "@3x" art: world px a texel (see TreeView.tex_scale); 0 = pixel art
	var raw: Array = cfg.get("variants", [cfg])
	for v in raw:
		var vc: Dictionary = cfg.duplicate()
		vc.erase("variants")
		vc.merge(v, true)
		for key in ["sprite", "trunk", "canopy"]:
			var hs := HiArt.scale_of(String(vc.get(key, "")))
			if hs < 1.0:
				hd = hs
		variants.append({
			"tex": SpriteSlot.resolve(vc),
			"trunk": SpriteSlot.resolve(vc, "trunk"),
			"canopy": SpriteSlot.resolve(vc, "canopy"),
			"glow": WorldData.to_color(vc["glow"]) if vc.has("glow") else Color(0, 0, 0, 0),
			"picture": String(vc.get("picture", "")),
		})
	# Perspective worlds: a kind drawn from several bearings ("angles": [paths, frame 0 = its front, then
	# clockwise]), or a flat one foreshortened by the angle it's seen at ("card": true). See TreeView.facing.
	var angles: Array = []
	for path in cfg.get("angles", []):
		if ResourceLoader.exists(String(path)):
			angles.append(load(String(path)))
	var back_path := String(cfg.get("back", ""))
	var art := {
		"back": load(back_path) if back_path != "" and ResourceLoader.exists(back_path) else null,
		"tex_scale": float(cfg.get("tex_scale", 0.0)),  # world units per texel, when a kind's art isn't 1:1 (Farmeadow's boards)
		"angles": angles,
		"card": bool(cfg.get("card", false)),
		"variants": variants,
		"glow_radius": float(cfg.get("glow_radius", 0.0)),
		"glow_y": float(cfg.get("glow_y", -24.0)),
		"sway": float(cfg.get("sway", 1.0)),
		"hd": hd,
		"foot": float(cfg.get("foot", -1.0)),
		"float": cfg.get("float", {}),
		"shadow": float(cfg.get("shadow", -1.0)),
		"small": bool(cfg.get("small", false)),
		"see_through": bool(cfg.get("see_through", false)),
	}
	cache[kind] = art
	return art


func _spawn_tree(pos: Vector2, is_great: bool, art: Dictionary, style: ArtStyle, wind_strength: float, wind_speed: float) -> void:
	var tree: TreeView = TreeViewScript.new()
	tree.position = pos
	tree.is_great = is_great
	var variants: Array = art["variants"]
	var v: Dictionary = variants[WorldData.variant_at(pos, variants.size())] if not variants.is_empty() else {}
	tree.tex = v.get("tex")
	tree.trunk_tex = v.get("trunk")
	tree.canopy_tex = v.get("canopy")
	tree.picture = v.get("picture", "")
	tree.glow_color = v.get("glow", Color(0, 0, 0, 0))
	tree.glow_radius = art["glow_radius"]
	# Crisp pixel art when the 640x360 view is scaled up to the window. A glowing growth (Nocthollow's)
	# keeps linear filtering, or its soft halo would turn blocky.
	# Smooth @2x art (Bobbledown's) is drawn at half size and stays linear too.
	if float(art.get("tex_scale", 0.0)) > 0.0:
		tree.tex_scale = float(art["tex_scale"])
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	elif float(art.get("hd", 0.0)) > 0.0:
		tree.tex_scale = float(art["hd"])
	elif float(art["glow_radius"]) <= 0.0:
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tree.glow_y = art["glow_y"]
	tree.sway_gain = art["sway"]
	tree.foot = float(art.get("foot", -1.0))
	tree.stump_tex = SpriteSlot.resolve(style.entity("tree"), "stump")
	tree.shadow_r = float(art.get("shadow", -1.0))
	if bool(art.get("small", false)):
		tree.small = true
		tree.set_meta("understory", true)   # the perspective view culls it like a bush
	tree.see_through = bool(art.get("see_through", false))
	tree.float_cfg = art.get("float", {})
	tree.style = style
	tree.wind_strength = wind_strength
	tree.wind_speed = wind_speed
	tree.phase = _phase_for(pos)
	tree.angle_frames = art.get("angles", [])
	tree.back_tex = art.get("back")
	if bool(art.get("card", false)):
		tree.set_meta("card", tree.facing)
	add_child(tree)
	_trees.append(tree)


## The view of the spec's tree number `index` (its `trees` list), or null.
func spec_tree(index: int) -> TreeView:
	return _spec_trees[index] if index >= 0 and index < _spec_trees.size() else null


## Whether the spec's tree `index` is up just now (not a stump): somewhere to hide behind (L-14). One off screen, which
## is only not being drawn, still stands.
func tree_stands(index: int) -> bool:
	var t := spec_tree(index)
	return t != null and is_instance_valid(t) and not t.felled


## Where every ordinary tree stands (not the great trees), for AmbientLife's falling leaves.
func tree_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for t in _trees:
		if not t.is_great:
			out.append(t.position)
	return out


## Plant the understory: bushes and stumps at the spots WorldArt picked on the pixel ground
## (spots = [{ pos: Vector2, type: String }]). Each is a plain Sprite2D under this y-sorted layer,
## feet at its position, so you walk in front of a bush below you and behind one above. Purely
## decorative (nothing collides). No-op if the art direction has no understory art.
func add_understory(spots: Array, style: ArtStyle) -> void:
	var cfg := style.entity("understory")
	if spots.is_empty() or String(cfg.get("render", "")) != "sprite":
		return
	var prefix := String(cfg.get("prefix", "res://assets/sprites/understory_"))
	var texs := {}
	var scales := {}
	for s in spots:
		var ty := String(s["type"])
		if not texs.has(ty):
			var suffix := HiArt.suffix(prefix + ty)
			texs[ty] = ResourceLoader.load(prefix + ty + suffix) if suffix != "" else null
			scales[ty] = HiArt.scale_of(suffix)
		var tex: Texture2D = texs[ty]
		if tex == null:
			continue
		var spr := Sprite2D.new()
		spr.texture = tex
		var sc: float = scales[ty]
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if sc == 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
		spr.scale = Vector2(sc, sc)
		spr.centered = false
		var sz := tex.get_size()
		spr.offset = Vector2(-roundf(sz.x * 0.5), 5.0 / sc - sz.y)  # feet on the ground, like the trees
		if Sewn.on() and prefix == Sewn.ART:
			spr.texture = Sewn.pair(tex)
			spr.offset.y = Sewn.foot(ty) / sc - sz.y
			Sewn.light(spr)
		spr.position = s["pos"]
		spr.set_meta("understory", true)
		add_child(spr)


## A prop's FRONT LIP (the hammock's sling edge): a small sprite of the prop's own nearest pixels, stood in the
## depth-sorted layer just in front of the prop's seat so whoever lies there is drawn IN it (props themselves are
## drawn flat under everyone by WorldArt). The art direction's `props.front` maps a prop type to how far below the
## prop's point the lip sorts (its seat's anchor plus a pixel); the art is `<prefix><type>_front.png`, the same size
## and placement as the prop's base, so on an empty prop it lands exactly on the prop's own pixels. Static: no
## per-frame work. Each starts HIDDEN: shown only while someone lies there (SeatDirector.bind_fronts), because
## the game's filtering blends a sprite's edge pixels, so the same edge drawn twice reads a shade darker.
## Returns { prop id: the sprite }.
func add_prop_fronts(props: Array, style: ArtStyle) -> Dictionary:
	var out := {}
	var cfg := style.entity("props")
	var fronts: Dictionary = cfg.get("front", {})
	if fronts.is_empty():
		return out
	var prefix := String(cfg.get("prefix", "res://assets/sprites/prop_"))
	var texs := {}
	for it in props:
		var ty := String(it.get("type", ""))
		if not fronts.has(ty) or not it.has("position"):
			continue
		if Sewn.on():
			var lip := Sewn.sprite(PillowGround.picture_of(cfg, "", ty, Vector2.ZERO) + "_front", WorldData.to_vec2(it["position"]), float(fronts[ty]))
			lip.set_meta("understory", true)
			lip.visible = false
			add_child(lip)
			lip.name = "Front_" + String(it.get("id", ty))
			out[String(it.get("id", ty))] = lip
			continue
		if not texs.has(ty):
			var path := prefix + ty + "_front.png"
			texs[ty] = ResourceLoader.load(path) if ResourceLoader.exists(path) else null
		var tex: Texture2D = texs[ty]
		if tex == null:
			continue
		var sort := float(fronts[ty])
		var spr := Sprite2D.new()
		spr.texture = tex   # (filtered like WorldArt, which draws the prop itself, so the two match pixel for pixel)
		spr.centered = false
		var sz := tex.get_size()
		# WorldArt._blit_prop_sprite puts the base's top-left at p + (-w/2, 8 - h): the same pixels, sorted at p.y + sort
		spr.offset = Vector2(-sz.x * 0.5, 8.0 - sz.y - sort)
		spr.position = WorldData.to_vec2(it["position"]) + Vector2(0, sort)
		spr.set_meta("understory", true)   # a small static thing (the perspective view culls it like a bush)
		spr.name = "Front_" + String(it.get("id", ty))
		spr.visible = false
		add_child(spr)
		out[String(it.get("id", ty))] = spr
	return out


## A stable pseudo-random wind phase derived from a world position, so each tree keeps
## the same sway offset every frame and across runs (mirrors WorldArt._phase_for).
func _phase_for(p: Vector2) -> float:
	return fposmod(p.x * 0.013 + p.y * 0.021, TAU)


## Stand a doorway between worlds in the depth-sorted layer: the small stone ring ("portal") or the
## Vale's arch ("gateway"), at its foot `pos`, glowing `color`. Returned so the caller can keep it.
## It animates itself (there are only ever a handful), and is cleared with the trees on populate().
func add_portal(pos: Vector2, kind: String, color: Color, style: ArtStyle) -> PortalView:
	var pv := PortalView.new()
	pv.setup(kind, color, style)
	pv.position = pos
	pv.name = "Portal_%d_%d" % [int(pos.x), int(pos.y)]
	add_child(pv)
	return pv
