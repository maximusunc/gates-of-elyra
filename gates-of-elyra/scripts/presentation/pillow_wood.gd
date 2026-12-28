class_name PillowWood
extends Node2D
## DOZEWOOD sewn out of pillows: gives everything standing there its light (PillowGround's materials), sets the fire going, and has the duvet
## give under everyone's feet and keep their footprints. Presentation only.
##
## Its pictures are in assets/sprites/pillow/ (tools/softwood/): <name>@3x.png, and <name>_n.png, which way each bit of it faces.

const ART := "res://assets/sprites/pillow/"
const TX := 3.0
const FLAMES := 12
const FLAME_FPS := 9.0
const PUFFS := 4

var kit: WorldKit
var _ground: PillowGround
var _index: Dictionary
var _paired: Dictionary = {}
var _alive: Array[Node2D] = []
var _look := 0.0
var _t := 0.0
var _beat := 0.0
var _prints := PillowPrints.new()
var _flame: Sprite2D
var _flames: Array[Texture2D] = []
var _puffs: Array[Sprite2D] = []
var _glow: Glow


## The light the lamps and the fire give the air.
class Glow extends Node2D:
	var at: Array = []            # [where, radius, colour]
	var flick := 1.0
	func _draw() -> void:
		for g: Array in at:
			SoftGlow.draw(self, g[0], float(g[1]) * (flick if g.size() > 3 else 1.0), g[2])


func setup(k: WorldKit, ground: PillowGround) -> void:
	name = "PillowWood"
	kit = k
	_ground = ground
	_index = WorldData.load_json("res://data/dz_pillow.json")
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n)
	_glow = Glow.new()
	_glow.name = "Glow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bulb := WorldData.to_vec2(_index["bulb"])
	for n in kit.scenery.get_children():
		if n is TreeView and (n as TreeView).tex != null and (n as TreeView).has_meta("pillow_lamp"):
			_glow.at.append([n.position + bulb, 34.0, Color(1.0, 0.76, 0.42, 0.34)])
	if ground.fire != Vector2.INF:
		_light_fire(ground.fire)
	kit.scenery.get_parent().add_child(_glow)
	kit.scenery.get_parent().move_child(_glow, kit.scenery.get_index() + 1)
	add_child(_prints)
	update(0.0)


func _picture(n: String) -> Texture2D:
	return _pair(load(ART + n + "@3x.png"))


## A picture with the way it faces beside it.
func _pair(t: Texture2D) -> Texture2D:
	if t == null or t is CanvasTexture:
		return t
	var path := t.resource_path
	if not _paired.has(path):
		var both := CanvasTexture.new()
		both.diffuse_texture = t
		var way := path.replace("@3x.png", "_n.png")
		if ResourceLoader.exists(way):
			both.normal_texture = load(way)
		_paired[path] = both
	return _paired[path]


func _dress(tree: TreeView) -> void:
	var src := tree.trunk_tex if tree.trunk_tex != null else tree.tex
	if src == null or not src.resource_path.begins_with(ART):
		return
	if src.resource_path.get_file().begins_with("lamp"):
		tree.set_meta("pillow_lamp", true)
	tree.material = _ground.material_for("stands")
	tree.tex = _pair(tree.tex)
	tree.trunk_tex = _pair(tree.trunk_tex)
	tree.canopy_tex = _pair(tree.canopy_tex)
	tree.queue_redraw()


func _stand(n: String, at: Vector2, toward := 0.0, sort := "stands", under: Node2D = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture = _picture(n)
	s.centered = false
	s.position = at + Vector2(0, toward)
	s.scale = Vector2.ONE / TX
	s.offset = Vector2(-s.texture.get_width() * 0.5, (float(_index["feet"][n]) - toward) * TX - s.texture.get_height())
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _ground.material_for(sort)
	(under if under != null else kit.scenery).add_child(s)
	return s


func _light_fire(at: Vector2) -> void:
	_stand("fire_rug", at, 0.0, "own", kit.world_art)
	_stand("fire_pit", at, 0.0, "own")
	for i in FLAMES:
		_flames.append(_picture("flame_%02d" % i))
	_flame = _stand("flame_00", at, 0.5, "own")
	for i in PUFFS:
		var p := _stand("puff", at, 1.0, "own")
		_puffs.append(p)
	_glow.at.append([at + Vector2(0, -16), 120.0, Color(1.0, 0.56, 0.24, 0.30), true])


func update(delta: float) -> void:
	_t += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_who()
	_beat -= delta
	if _beat <= 0.0:
		_beat = 1.0 / 12.0
		var k := 1.0 + 0.09 * sin(_t * 7.3) + 0.07 * sin(_t * 12.7 + 1.0) + 0.05 * sin(_t * 3.1)
		_ground.set_blaze(k)
		_glow.flick = k
		_glow.queue_redraw()
		if _flame != null:
			_flame.texture = _flames[int(_t * FLAME_FPS) % FLAMES]
	for i in _puffs.size():           # stuffing out of the kettle, for steam
		var u := fposmod(_t * 0.16 + float(i) / PUFFS, 1.0)
		var s := _puffs[i]
		var up := Vector2(13.0 + sin(u * 7.0 + i) * 4.0, -40.0 - u * 44.0)
		s.scale = Vector2.ONE / TX * (0.45 + 1.1 * u)
		s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height() * 0.5) + up * TX / (0.45 + 1.1 * u)
		s.modulate.a = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.55, 1.0, u)) * 0.9
	_press(delta)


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
