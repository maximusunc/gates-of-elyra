extends WorldKitDirector
## THE BAZAAR'S LANE, a trial of the new Bazaar (docs/bazaar-revamp-design.md): one stretch of it, drawn as a clear-line comic.
## Everything standing here is a picture baked from 3D (tools/bazaar_lane/): the ground, the insides of the shops, their
## keepers, the shops' fronts, then whatever stands in the lane, which you walk round and behind. Day turns slowly to evening
## and back on the shared clock, and everyone is lit by where they stand (LaneLife decides; this draws).
##
## Cost: the light is worked out a few times a second and written to the pictures only when it has changed; the crowd
## (a handful) redraws only when a step or a turn does.

const ART := "res://assets/sprites/line/"
const LIGHT := preload("res://assets/line_light.gdshader")
const UNDER := ["ground", "back", "front"]          # what nobody can walk behind
const CELL := Vector2(44, 50)
const FOOT := 8.0
const TX := 3.0
const RELIGHT := 0.2      # s between looks at the clock
const STRIDE := 21.0      # px a walker covers in one round of the legs

var _cfg: Dictionary = {}
var _mats: Array[ShaderMaterial] = []
var _glow: Sprite2D
var _sun: Image            # the ground's light, to light people by
var _sun_rect := Rect2()
var _walkers: Array[Person] = []
var _keepers: Array[Person] = []
var _evening := -1.0
var _held := -1.0          # a fixed hour, for pictures: `-- --lane-hour=0.5`
var _wait := 0.0


## The flat shadow at anybody's feet.
class Shadow extends Node2D:
	static func cast(ci: CanvasItem, r: float) -> void:
		ci.draw_set_transform(Vector2(2, 0), 0.0, Vector2(1.0, 0.34))
		ci.draw_circle(Vector2.ZERO, r, Color(0.20, 0.08, 0.26, 0.30))

	func _draw() -> void:
		cast(self, 7.5)


## Somebody of the lane's own, drawn from one of its sheets.
class Person extends Node2D:
	var sheet: Texture2D
	var cell := Vector2i(-1, 0)
	var flip := false
	var route: Dictionary = {}

	func show_cell(c: Vector2i, f := false) -> void:
		if c != cell or f != flip:
			cell = c
			flip = f
			queue_redraw()

	func _draw() -> void:
		if cell.x < 0:
			return
		Shadow.cast(self, 9.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
		draw_texture_rect_region(sheet, Rect2(-CELL.x * 0.5, FOOT - CELL.y, CELL.x, CELL.y), Rect2(Vector2(cell) * CELL * TX, CELL * TX))


func configure(data: Dictionary) -> void:
	_cfg = data.get("lane", {})
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--lane-hour="):
			_held = float(String(a).substr(12))
	var layers: Dictionary = WorldData.load_json(ART + "lane.json").get("layers", {})
	var world: Node = kit.scenery.get_parent()
	var under := Node2D.new()
	under.name = "Lane"
	world.add_child(under)
	world.move_child(under, kit.scenery.get_index())
	for n: String in UNDER:
		if n == "front":
			_add_keepers(under)
		under.add_child(_picture(n, layers[n], Vector2.ZERO))
	for th: Dictionary in _cfg.get("things", []):
		var at := WorldData.to_vec2(th["at"])
		var off := WorldData.to_vec2(th.get("off", [0, 0]))      # (one picture, stood in several places)
		var node := Node2D.new()
		node.position = at
		node.add_child(_picture(String(th["art"]), layers[th["art"]], off - at))
		kit.scenery.add_child(node)
	_glow = Sprite2D.new()
	_glow.texture = load(ART + "glow.png")
	_glow.centered = false
	var view: Array = _cfg["view"]
	_glow.position = Vector2(view[0], view[1])
	_glow.scale = Vector2(view[2], view[3]) / _glow.texture.get_size()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	world.add_child(_glow)
	world.move_child(_glow, kit.scenery.get_index() + 1)
	_sun = (load(ART + "ground_light.png") as Texture2D).get_image()
	var r: Array = layers["ground"]
	_sun_rect = Rect2(r[0], r[1], r[2], r[3])
	for route: Dictionary in _cfg.get("walkers", []):
		var p := Person.new()
		p.sheet = load(ART + "crowd_%s.png" % route["who"])
		p.route = route
		p.scale = Vector2.ONE * float(_cfg.get("crowd", 1.0))
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		kit.scenery.add_child(p)
		_walkers.append(p)
	update(0.0)


func _add_keepers(under: Node2D) -> void:
	for at: Array in _cfg.get("keepers", []):
		var k := Person.new()
		k.sheet = load(ART + "keepers.png")
		k.position = WorldData.to_vec2(at)
		k.scale = Vector2.ONE * float(_cfg.get("crowd", 1.0))
		k.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		under.add_child(k)
		_keepers.append(k)


## One baked picture, where it belongs, with the light that falls on it.
func _picture(n: String, rect: Array, off: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + n + ".png")
	s.centered = false
	s.position = Vector2(rect[0], rect[1]) + off
	s.scale = Vector2(rect[2], rect[3]) / s.texture.get_size()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.set_shader_parameter("light", load(ART + n + "_light.png"))
	s.material = m
	_mats.append(m)
	return s


## How far toward evening it is (0 to 1).
func evening() -> float:
	return _evening


func _relight() -> void:
	var t := _held if _held >= 0.0 else LaneLife.evening(kit.now_ms(), _cfg.get("hours", {}))
	if absf(t - _evening) < 0.002:
		return
	_evening = t
	var g := LaneLife.gold(t)
	for m in _mats:
		m.set_shader_parameter("evening", t)
		m.set_shader_parameter("gold", Vector3(g.r, g.g, g.b))
	_glow.modulate = Color(t, t, t)
	for k in _keepers:
		k.modulate = LaneLife.on_someone(1.0, 1.0, t)


## The light where somebody stands.
func light_at(p: Vector2) -> Color:
	var q := (p - _sun_rect.position) / _sun_rect.size * Vector2(_sun.get_size())
	var c := _sun.get_pixel(clampi(int(q.x), 0, _sun.get_width() - 1), clampi(int(q.y), 0, _sun.get_height() - 1))
	return LaneLife.on_someone(smoothstep(0.42, 0.58, c.r), c.g, _evening)


func _light_someone(n: CanvasItem, p: Vector2, ease_by: float) -> void:
	var c := light_at(p)
	c.a = n.modulate.a
	n.modulate = n.modulate.lerp(c, ease_by)


## You, your companion and your friends stand as tall as the people who live here (they're drawn from nearer by than elsewhere).
func _size_up(n: Node2D) -> void:
	if n.scale == Vector2.ONE:
		n.scale = Vector2.ONE * float(_cfg.get("people", 1.0))
	if not n.has_node("LaneShadow"):
		var s := Shadow.new()
		s.name = "LaneShadow"
		s.show_behind_parent = true
		n.add_child(s)


func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = RELIGHT
		_relight()
	var ease_by := 1.0 if delta <= 0.0 else 1.0 - exp(-9.0 * delta)
	_size_up(kit.player)
	_size_up(kit.companion)
	_light_someone(kit.player, kit.player.position, ease_by)
	_light_someone(kit.companion, kit.companion.position, ease_by)
	for n in kit.presence.drawn_nodes():
		_size_up(n)
		_light_someone(n, n.position, ease_by)
	var ms := kit.now_ms()
	for w in _walkers:
		var s := LaneLife.walker_at(w.route, ms)
		w.position = s["pos"]
		var row := LaneLife.row_of(s["face"])
		var step := 1 + posmod(int(float(s["gone"]) / STRIDE * 8.0), 8) if s["moving"] else 0
		w.show_cell(Vector2i(step, row[0]), row[1])
		_light_someone(w, w.position, ease_by)
	for i in _keepers.size():      # each shifts about in their own time
		_keepers[i].show_cell(Vector2i(i, posmod(int(ms / 1000.0 / (3.7 + 0.6 * i) + i * 0.4), 2)))
