class_name PillowWood
extends Node2D
## DOZEWOOD sewn out of pillows: gives everything standing there its light (PillowGround's materials), sets the fire going, and has the duvet
## give under everyone's feet and keep their footprints. Presentation only.
##
## Its pictures are in assets/sprites/pillow/ (tools/softwood/): <name>@3x.png, and <name>_n.png, which way each bit of it faces.

const FLAMES := 12
const FLAME_FPS := 9.0
const PUFFS := 4
const LILIES := 5200.0            # px of water (its radius squared) to a lily pad

var kit: WorldKit
var _ground: PillowGround
var _alive: Array[Node2D] = []
var _look := 0.0
var _t := 0.0
var _beat := 0.0
var _prints := PillowPrints.new()
var _flame: Sprite2D
var _flames: Array[Texture2D] = []
var _puffs: Array[Sprite2D] = []
var _glow: Glow
var _lamps: Array[Dictionary] = []   # { at (its bulb), index (WorldArt's), light (the ground's), post, bulb, up (Sprite2D), level }
var _upside := false


## The light the lamps and the fire give the air.
class Glow extends Node2D:
	var at: Array = []            # [where, radius, colour], what's in view
	func _draw() -> void:
		for g: Array in at:
			SoftGlow.draw(self, g[0], g[1], g[2])


func setup(k: WorldKit, ground: PillowGround, data: Dictionary) -> void:
	name = "PillowWood"
	kit = k
	_ground = ground
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n)
		elif n is PortalView:
			n.light_frame(_ground.material_for("stands"))
	_glow = Glow.new()
	_glow.name = "Glow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_stand_props(data.get("props", []), kit.style.entity("props"))
	_dress_ponds(kit.world_art.pond_rings())
	if ground.fire != Vector2.INF:
		_light_fire(ground.fire)
	kit.scenery.get_parent().add_child(_glow)
	kit.scenery.get_parent().move_child(_glow, kit.scenery.get_index() + 1)
	add_child(_prints)
	update(0.0)


func _dress(tree: TreeView) -> void:
	var src := tree.trunk_tex if tree.trunk_tex != null else tree.tex
	if src == null or not src.resource_path.begins_with(Sewn.ART):
		return
	tree.material = _ground.material_for("stands")
	tree.foot = Sewn.foot(src.resource_path.get_file().trim_suffix("@3x.png"))
	tree.tex = Sewn.pair(tree.tex)
	tree.trunk_tex = Sewn.pair(tree.trunk_tex)
	tree.canopy_tex = Sewn.pair(tree.canopy_tex)
	tree.stump_tex = Sewn.pair(tree.stump_tex)
	tree.stuffing = Sewn.named("feather")
	tree.queue_redraw()


func _stand(n: String, at: Vector2, toward := 0.0, sort := "stands") -> Sprite2D:
	var flat: Dictionary = Sewn.index()["flat"]
	var s := Sewn.sprite(n, at, -float(flat[n]) if flat.has(n) else toward, sort)
	s.set_meta("understory", true)      # (cleared with the scenery on a rebuild)
	kit.scenery.add_child(s)
	return s


## The spec's props: WorldArt draws none of them here.
func _stand_props(props: Array, cfg: Dictionary) -> void:
	var bulb := WorldData.to_vec2(Sewn.index()["bulb"])
	for i in props.size():
		var p: Dictionary = props[i]
		var at := WorldData.to_vec2(p["position"])
		var n := PillowGround.picture_of(cfg, String(p.get("id", "")), String(p["type"]), at)
		if n == "" or not (Sewn.index()["feet"] as Dictionary).has(n):
			continue
		at += PillowGround.shift_of(cfg, String(p["type"]))
		var s := _stand(n, at, float((cfg.get("sort", {}) as Dictionary).get(String(p["type"]), 0.0)))
		s.name = String(p.get("id", n))
		if n == "lamp":
			_lamps.append({ "at": at + bulb, "foot": at, "index": i, "light": _lamps.size(), "post": s, "bulb": _stand("lamp_lit", at, 0.5, "own"), "up": null, "level": -1.0 })


## Lily pads on the satin, and reeds in clumps along the edge.
func _dress_ponds(rings: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var wet := func(p: Vector2, but: int) -> bool:
		for i in rings.size():
			if i != but and Geometry2D.is_point_in_polygon(p, rings[i]):
				return true
		return false
	for i in rings.size():
		var ring: PackedVector2Array = rings[i]
		var c := Vector2.ZERO
		for p in ring:
			c += p
		c /= ring.size()
		var wide := c.distance_to(ring[0])
		for _k in ceili(wide * wide / LILIES):
			var p := c.lerp(ring[rng.randi() % ring.size()], rng.randf_range(0.35, 0.80))
			_stand(["lily_a", "lily_b"][rng.randi() % 2], p.round())
		for _k in ceili(wide / 26.0):
			var from := rng.randi() % ring.size()
			for j in rng.randi_range(1, 3):
				var p := ring[(from + j * 2) % ring.size()]
				p += (p - c).normalized() * rng.randf_range(1.0, 7.0)
				if not wet.call(p, i):
					_stand("reeds", p.round())


func _light_fire(at: Vector2) -> void:
	_stand("fire_rug", at, 0.0, "own")
	_stand("fire_pit", at, 0.0, "own")
	for i in FLAMES:
		_flames.append(Sewn.named("flame_%02d" % i))
	_flame = _stand("flame_00", at, 0.5, "own")
	for i in PUFFS:
		_puffs.append(_stand("puff", at, 1.0, "own"))


func update(delta: float) -> void:
	_t += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_who()
		if kit.world_art.is_upside_down("dz_hanging_lamp") != _upside:
			_turn_lamps()
	_beat -= delta
	if _beat <= 0.0:
		_beat = 1.0 / 12.0
		_flicker(1.0 / 12.0)
	if _flame != null and _puffs[0].get_viewport_rect().grow(200.0).has_point(_flame.get_global_transform_with_canvas().origin):
		_steam()
	_press(delta)


## The fire's flames, the lamps as they're lit and go dim again, and the light in the air (what's in view).
func _flicker(step: float) -> void:
	var view := ViewCull.visible_world_rect(kit.scenery, 60.0)
	_glow.at.clear()
	for l in _lamps:
		var want := kit.world_art.prop_glow(l["index"])
		var level: float = l["level"]
		level = want if level < 0.0 else move_toward(level, want, step * 0.8)
		if level != l["level"]:
			l["level"] = level
			_ground.set_light(l["light"], lerpf(PillowGround.LAMP_REST, 1.0, level))
			(l["bulb"] as Sprite2D).modulate.a = lerpf(0.30, 1.0, level)
			if l["up"] != null:
				(l["up"] as Sprite2D).modulate = Color.WHITE.lerp(Color(0.62, 0.60, 0.78), 1.0 - lerpf(0.4, 1.0, level))
		if view.has_point(l["at"]):
			var warm := lerpf(0.30, 1.0, level) * (1.0 + 0.05 * sin(_t * 5.3 + float(l["index"])))
			_glow.at.append([(l["at"] if not _upside else l["foot"] + Vector2(0, -34)), 34.0 * (0.8 + 0.2 * warm), Color(1.0, 0.76, 0.42, 0.34 * warm)])
	if _flame != null:
		var high := lerpf(0.72, 1.22, _ground.warmth)        # (more people round it, a bigger fire)
		var k := high * (1.0 + 0.09 * sin(_t * 7.3) + 0.07 * sin(_t * 12.7 + 1.0) + 0.05 * sin(_t * 3.1))
		_ground.set_blaze(k)
		if view.grow(120.0).has_point(_ground.fire):
			_glow.at.append([_ground.fire + Vector2(0, -16), 120.0 * k, Color(1.0, 0.56, 0.24, 0.30)])
			_flame.texture = _flames[int(_t * FLAME_FPS) % FLAMES]
			_flame.scale = Vector2(0.5 + 0.5 * high, high) / Sewn.TX
	_glow.queue_redraw()


## Stuffing out of the kettle, for steam: more of it while it sings.
func _steam() -> void:
	for i in _puffs.size():
		var u := fposmod(_t * (0.30 if _ground.brewing else 0.16) + float(i) / PUFFS, 1.0)
		var s := _puffs[i]
		var up := Vector2(13.0 + sin(u * 7.0 + i) * 4.0, -40.0 - u * 44.0)
		var big := (0.45 + 1.1 * u) * (1.35 if _ground.brewing else 1.0)
		s.scale = Vector2.ONE / Sewn.TX * big
		s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height() * 0.5) + up * Sewn.TX / big
		s.modulate.a = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.55, 1.0, u)) * 0.9


## An upside-down night: every lamp floats up on its string from a weight on the ground (or hangs from its post again).
func _turn_lamps() -> void:
	_upside = not _upside
	for l in _lamps:
		if _upside and l["up"] == null:
			l["up"] = _stand("lamp_up", l["foot"], 0.0, "own")
		for part in ["post", "bulb", "up"]:
			if l[part] != null:
				(l[part] as Sprite2D).visible = (part == "up") == _upside


func _look_who() -> void:
	_alive.clear()
	for n: Node2D in [kit.player, kit.companion] + kit.presence.drawn_nodes() + kit.host.creatures():
		if n != null:
			_alive.append(n)
			if n.material == null:
				n.material = _ground.material_for("walks")


## The duvet gives under everybody, and keeps their footprints for a good while (PillowPrints).
func _press(delta: float) -> void:
	var feet := PackedVector4Array()
	var view := ViewCull.visible_world_rect(kit.scenery, 0.0)
	var near := view.grow(60.0)
	for n in _alive:
		if not is_instance_valid(n) or not n.visible or not near.has_point(n.position):
			continue
		var person := n is PlayerView
		var p := n.position + Vector2(0, 1)
		if feet.size() < PillowGround.FEET:
			feet.append(Vector4(p.x, p.y, 10.0 if person else 11.0, 1.0))
		_prints.walk(n.get_instance_id(), p, 8.6 if person else 7.0, 13.0 if person else 10.0)
	_ground.set_feet(feet)
	_ground.set_prints(_prints.get_texture(), _prints.update(delta, view))
