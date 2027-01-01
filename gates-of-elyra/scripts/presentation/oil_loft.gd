class_name OilLoft
extends Node
## Everything that stands in LOFTREACH painted in oils (OilGround has the land, OilSky the bridges, OilAir what flies): trees under leaves that are single strokes,
## the things the spec puts there, the vanes' arrows, lamps, the nest; and it tells the paint who throws a shadow on it. Presentation only: what's solid is the spec's.
##
## Which picture is which: the art block's tree kinds name theirs (`picture`), and `props.pictures` has a list for each type of thing, one of them chosen by where it is.

const LEAF := { "fruit_0": "round", "great_apple": "round", "great_oak": "oak" }      # (what an axe shakes out of it; else its own name)
const TRUNK := { "birch": 12.0, "gold": 9.0, "pine": 5.0, "great_apple": 11.0, "great_oak": 11.0 }     # (px of it below the leaves; else 5)
const LAMP := Vector2(7, -31)                  # where a lamp's light is
const VANE := Vector2(0, -32)                  # where a vane's arrow turns

var kit: WorldKit
var _ground: OilGround
var _arrows: Array[Sprite2D] = []
var _folded: Dictionary = {}                   # a stake's id -> the kite lying by it
var _slings: Array = []                        # [the near edge of a hammock, where you lie in it]
var _nest: Sprite2D = null
var _nest_at := 0                              # (WorldArt's number for it)
var _glow: Glow
var _look := 0.0


## The lamps' light, by day: a little warmth in the air round each.
class Glow extends Node2D:
	var at := PackedVector2Array()
	func _draw() -> void:
		for p in at:
			SoftGlow.draw(self, p, 20.0, Color(1.0, 0.78, 0.36, 0.34))
			SoftGlow.draw(self, p, 7.0, Color(1.0, 0.92, 0.62, 0.5))


class Folded extends Node2D:
	var main := Color.WHITE
	var size := 14.0
	func _draw() -> void:
		OilKites.draw_folded(self, Vector2.ZERO, size, main, main.lerp(Color(1.0, 0.95, 0.80), 0.72))


func setup(k: WorldKit, ground: OilGround, data: Dictionary) -> void:
	name = "OilLoft"
	kit = k
	_ground = ground
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n)
	_glow = Glow.new()
	_glow.name = "LampLight"
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	var named: Dictionary = kit.style.entity("props").get("pictures", {})
	for p: Dictionary in data.get("props", []):
		_stand_prop(p, named.get(String(p["type"]), []))
	for e in kit.interactables:
		if String(e.get("kind", "")) == "secret" and named.has(String(e.get("type", "lr_nest"))):
			_nest = _stand("nest", e["pos"])
			_nest_at = int(e["render_index"])
	kit.scenery.get_parent().add_child(_glow)
	kit.scenery.get_parent().move_child(_glow, kit.scenery.get_index() + 1)
	for q: Dictionary in (data.get("sky", {}) as Dictionary).get("kites", []):
		if q.has("stake"):
			var f := Folded.new()
			f.position = WorldData.to_vec2(q["anchor"]) + Vector2(0, 6)
			f.main = WorldData.to_color(q["color"])
			f.size = float(q.get("size", 14.0))
			f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			f.set_meta("understory", true)
			kit.scenery.add_child(f)
			_folded[String(q["stake"])] = f
	var sky := kit.world_art.sky_layer() as OilSky
	if sky != null:
		sky.rope(kit.scenery)
	update(0.0)


func _dress(tree: TreeView) -> void:
	if tree.picture == "":
		return
	var n := tree.picture
	var size := _ground.picture(n).get_size() / OilGround.PX
	var foot := _ground.foot(n) / OilGround.PX
	tree.tex = _ground.picture(n)
	tree.tex_scale = 1.0 / OilGround.PX
	tree.foot = size.y - foot.y
	tree.shift = size.x * 0.5 - foot.x
	tree.stump_tex = _ground.picture("stump")
	tree.shadow_r = 0.0
	tree.sway_gain = 0.0                 # (its leaves do that)
	tree.see_through = true
	tree.veil_to = 0.22
	tree.stays = float(TRUNK.get(n, TRUNK.get(n.get_slice("_", 0), 5.0)))
	tree.stuffing = _ground.picture("leaf_" + String(LEAF.get(n, n.get_slice("_", 0))))
	tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _ground.leaves(n) != null:
		tree.leafage = OilLeaves.new().setup(_ground, n)
		tree.add_child(tree.leafage)
	tree.queue_redraw()


func _stand(n: String, at: Vector2) -> Sprite2D:
	var s := _ground.stand(n, at)
	s.set_meta("understory", true)         # (cleared with the scenery on a rebuild)
	kit.scenery.add_child(s)
	return s


func _stand_prop(p: Dictionary, pictures: Array) -> void:
	if pictures.is_empty():
		return
	var at := WorldData.to_vec2(p["position"])
	var s := _stand(pictures[WorldData.variant_at(at, pictures.size())], at)
	s.name = String(p.get("id", s.name))
	match String(p["type"]):
		"lr_pennant":
			s.material = _ground.material_for("flag")
		"lr_lamp":
			_glow.at.append(at + LAMP)
		"lr_vane":
			var a := _ground.stand("arrow", VANE)
			a.scale = Vector2.ONE             # (its place on the vane is in the vane's own texels)
			a.position = VANE * OilGround.PX
			s.add_child(a)
			_arrows.append(a)
		"lr_hammock":
			# you lie IN it: the whole of it behind you, and its near edge over you
			s.position.y -= 8.0
			s.offset.y += 8.0 * OilGround.PX
			var front := _stand("hammock", at + Vector2(0, 2))
			var size := front.texture.get_size()
			front.region_enabled = true
			front.region_rect = Rect2(0, size.y * 0.56, size.x, size.y * 0.44)
			front.offset += Vector2(0, size.y * 0.56 - 2.0 * OilGround.PX)
			_slings.append([front, at])


## Vane `i` points `angle` (radians on the ground): an arrow lying flat, seen from in front of it and above.
func turn_vane(i: int, angle: float) -> void:
	if i < _arrows.size():
		var d := Vector2(cos(angle), sin(angle) * 0.5)
		_arrows[i].transform = Transform2D(d, Vector2(-d.y, d.x).normalized(), _arrows[i].position)


func fold(stake: String, lying: bool) -> void:
	if _folded.has(stake):
		(_folded[stake] as Node2D).visible = lying


func update(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_round()
	_shade()


func _look_round() -> void:
	for n in kit.scenery.get_children():       # (what a net catches comes and goes)
		if "painted" in n and not n.painted:
			n.painted = true
			n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for s in _slings:
		(s[0] as Node2D).visible = [kit.player, kit.companion].any(func(w: Node2D) -> bool: return w.position.distance_squared_to(s[1]) < 500.0) \
			or kit.presence.drawn_nodes().any(func(w: Node2D) -> bool: return w.position.distance_squared_to(s[1]) < 500.0)
	if _nest != null:
		_nest.visible = not kit.world_art.is_interactable_gone(_nest_at)


## Who throws a shadow on the grass just now: the nearest to the middle of the view first.
func _shade() -> void:
	var view := ViewCull.visible_world_rect(kit.scenery, 60.0)
	var folk: Array = []
	for w: Node2D in [kit.player, kit.companion] + kit.presence.drawn_nodes():
		if w == null or not w.visible or not (view.has_point(w.position) or not view.has_area()):
			continue
		if w is PlayerView:
			folk.append([w.position, 40.0 if not w.is_sitting() else 16.0, 6.5])
		else:
			folk.append([w.position, 15.0, 7.5])
	_ground.set_folk(folk)
