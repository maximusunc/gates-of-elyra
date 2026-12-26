extends WorldKitDirector
## THE VALE (docs/worlds/vale.md): the hub, a homely forest valley drawn as a detailed painting. Everything standing here was
## modelled, lit and then laid down again in brush strokes (tools/vale_wood/), once by day and once by evening; assets/vale_light.gdshader
## turns the one into the other, with the sun and the lamps that reach each spot, on the shared clock the Bazaar keeps (LaneLife).
##
## This stands up what the trees and props of the spec don't: what lies flat on the ground, the lanterns in the boughs and the string of
## lights, the brook's bridge, the fire, the round door in the old oak (it leads to your own home), and the Gateway's stones.
##
## A NEWCOMER finds the Gateway asleep under its overgrowth, and the round door hidden behind ivy. Once they have their companion and the two
## of them walk up, it wakes (`wake`): the overgrowth draws back and it lights. That's on their own screen only; the world controller
## says when (`gate_asleep`), and everyone else sees it awake. Their first visit is always by day.
##
## Cost: the light is worked out five times a second, and written to the four materials everything shares only when it has changed.
## Nothing here is drawn again unless it looks different; people take their colour from where they stand.

const ART := "res://assets/sprites/vale/"
const LIGHT := preload("res://assets/vale_light.gdshader")
const TX := 3.0
const RELIGHT := 0.2         # s between looks at the clock
const COUNT := 1.0           # s between looks at who's about to be lit
const WAKE_NEAR := 54.0      # px from the Gateway at which it wakes for a newcomer and their companion
const WAKE_S := 3.4
const FLAME_FPS := 9.0
const DOOR_REACH := 34.0
const DUSK := Color(0.55, 0.61, 0.80)        # what someone is lit by in the evening, away from any lamp
const LAMPLIT := Color(1.08, 0.95, 0.78)
const SHADE := Color(0.80, 0.84, 0.92)       # ...and by day, under the trees

var _cfg: Dictionary = {}
var _rect := Rect2()
var _tall: ShaderMaterial        # what stands up over the trees' shade
var _low: ShaderMaterial         # what stands in it
var _flat: ShaderMaterial        # what lies in it
var _over: ShaderMaterial        # the overgrowth, which can draw back
var _mats: Array[ShaderMaterial] = []
var _lit := {}                   # picture -> it and its evening, as one texture
var _light: Image
var _evening := -1.0
var _held := -1.0                # a fixed hour, for pictures: `-- --lane-hour=0.5`
var _morning := false            # a newcomer's first visit
var _wait := 0.0
var _count := 0.0
var _alive: Array[Node2D] = []
var _gate: Node2D                # what the sleeping Gateway wears
var _ivy: Node2D
var _veil: Veil
var _door: Dictionary = {}       # the round door, as something to tap
var _covered := false
var _waking := false
var _flame: Sprite2D
var _flames: Array[Texture2D] = []
var _glow: Glow
var _air: AmbientLife


## The soft light round everything that shines: added over the scenery, stronger as the evening comes on.
class Glow extends Node2D:
	var at: Array = []           # [where, radius, colour]
	var t := 0.0

	func _draw() -> void:
		for g: Array in at:
			var c: Color = g[2]
			SoftGlow.draw(self, g[0], float(g[1]), Color(c.r, c.g, c.b, c.a * lerpf(0.16, 1.0, t)), 0.9)


## The light that hangs in the Gateway's arch: a warm mist, paler at its heart, turning slowly over.
class Veil extends Node2D:
	const N := 14
	var pts := PackedVector2Array()
	var turn := 0.0

	func _init() -> void:
		pts.append(Vector2(0, -30))
		pts.append(Vector2(17, -5))
		for i in N + 1:
			var a := PI * i / N
			pts.append(Vector2(17.0 * cos(a), -33.0 - 17.0 * sin(a)))
		pts.append(Vector2(-17, -5))
		pts.append(Vector2(17, -5))

	func _process(delta: float) -> void:
		turn += delta
		if turn > 0.1 and visible:
			turn = 0.0
			queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		for k in range(1, pts.size() - 1):
			var c := PackedColorArray([Color(1.0, 0.97, 0.88, 0.97)])
			for q: Vector2 in [pts[k], pts[k + 1]]:
				var w := 0.5 + 0.5 * sin(q.x * 0.13 + q.y * 0.17 + t * 0.7)
				c.append(Color(1.0, 0.80, 0.62, 0.80).lerp(Color(0.99, 0.72, 0.66, 0.80), w))
			draw_polygon(PackedVector2Array([pts[0], pts[k], pts[k + 1]]), c)


## The soft shadow at somebody's feet.
class Shadow extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2(1.5, 0.5), 0.0, Vector2(1.0, 0.36))
		for i in 3:
			draw_circle(Vector2.ZERO, 8.0 - 1.8 * i, Color(0.10, 0.16, 0.16, 0.15))


func configure(data: Dictionary) -> void:
	_cfg = data.get("wood", {})
	_rect = WorldData.bounds_rect(data)
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--lane-hour="):
			_held = float(String(a).substr(12))
	var map: Texture2D = load(ART + "light.png")
	_light = map.get_image()
	if _light.is_compressed():
		_light.decompress()
	_tall = _material(map, 0.0, false)
	_low = _material(map, 1.0, false)
	_flat = _material(map, 1.0, true)
	_over = _material(map, 0.6, false)
	if kit.world_art.paint_ground() != null:
		_mats.append(kit.world_art.paint_ground().material as ShaderMaterial)
	for n in kit.scenery.get_children():
		if n is TreeView:
			_dress(n)
	var world: Node = kit.scenery.get_parent()
	var under := Node2D.new()
	under.name = "Flat"
	kit.world_art.add_child(under)      # (with the ground, so the inside view lays it down too)
	_lay(under, _cfg.get("flat", []))
	for h: Array in _cfg.get("hang", []):
		_stand("lantern", Vector2(h[0], h[1]), float(h[2]))
	_stand("string", WorldData.to_vec2(_cfg["oak"]), 0.0, 3.0)
	_stand("bridge_rail", WorldData.to_vec2(_cfg["bridge"]), 0.0, 8.5)
	var gate := WorldData.to_vec2(data["gateway"]["position"])
	_veil = Veil.new()
	_veil.name = "GateLight"
	_veil.position = gate - Vector2(0, 0.5)
	kit.scenery.add_child(_veil)
	_stand("gate", gate, 0.0, 0.0, _tall)
	_gate = _stand("gate_asleep", gate, 0.0, 0.5, _over)
	var door := WorldData.to_vec2(_cfg["door"])
	_ivy = _stand("door_ivy", WorldData.to_vec2(_cfg["oak"]), 0.0, 0.5, _over)
	_gate.visible = false
	_ivy.visible = false
	for i in 8:
		_flames.append(_picture("flame_%d" % i))
	var fire := WorldData.to_vec2(_cfg["hearth"])
	_flame = _stand("flame_0", fire, 2.0, 1.0)
	_glow = Glow.new()
	_glow.name = "Glow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.at.append([fire + Vector2(0, -8), 74.0, Color(1.0, 0.58, 0.24, 0.42)])
	_glow.at.append([gate + Vector2(0, -26), 52.0, Color(1.0, 0.86, 0.60, 0.24)])
	_glow.at.append([door + Vector2(12, -24), 22.0, Color(1.0, 0.78, 0.44, 0.36)])
	for h: Array in _cfg.get("hang", []):
		_glow.at.append([Vector2(h[0], h[1] - h[2] + 3.0), 20.0, Color(1.0, 0.76, 0.42, 0.46)])
	world.add_child(_glow)
	world.move_child(_glow, kit.scenery.get_index() + 1)
	_door = { "pos": door + Vector2(0, 8), "label": "the round door", "id": "home_door", "tags": ["made"], "kind": "prop",
		"render_index": -1, "lore": "", "affordances": {}, "form_effects": {}, "flare": false, "reach": DOOR_REACH, "prompt": "Go home" }
	kit.interactables.append(_door)
	update(0.0)


func _material(map: Texture2D, shaded: float, lies: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.set_shader_parameter("light_map", map)
	m.set_shader_parameter("map_rect", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))
	m.set_shader_parameter("shaded", shaded)
	m.set_shader_parameter("flat_down", lies)
	_mats.append(m)
	return m


## A picture with its evening beside it (the shader reads the second as the first's normal map, so one material does for all).
func _picture(n: String) -> Texture2D:
	return _paired(load(ART + n + "@3x.png"))


func _paired(t: Texture2D) -> Texture2D:
	if t == null or t is CanvasTexture:
		return t
	var path := t.resource_path
	if not _lit.has(path):
		var both := CanvasTexture.new()
		both.diffuse_texture = t
		var eve := path.replace("@3x.png", "_eve.png")
		if ResourceLoader.exists(eve):
			both.normal_texture = load(eve)
		_lit[path] = both
	return _lit[path]


## One of the spec's trees, plants or props.
func _dress(tree: TreeView) -> void:
	var src := tree.trunk_tex if tree.trunk_tex != null else tree.tex
	if src == null or not src.resource_path.begins_with(ART):
		return
	tree.material = _tall if tree.trunk_tex != null else _low
	tree.tex = _paired(tree.tex)
	tree.trunk_tex = _paired(tree.trunk_tex)
	tree.canopy_tex = _paired(tree.canopy_tex)
	tree.queue_redraw()


## Stand something at `at`, `up` px off the ground, counting as `toward` px nearer you than it is.
func _stand(n: String, at: Vector2, up := 0.0, toward := 0.0, mat: ShaderMaterial = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture = _picture(n)
	s.centered = false
	s.position = at + Vector2(0, toward)
	s.scale = Vector2.ONE / TX
	s.offset = Vector2(-s.texture.get_width() * 0.5, (float(_cfg["sizes"][n][2]) - up - toward) * TX - s.texture.get_height())
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = mat if mat != null else _low
	kit.scenery.add_child(s)
	return s


## Everything that lies flat, as one mesh for each picture: hundreds of leaves and stones, drawn in a couple of dozen goes.
func _lay(under: Node2D, all: Array) -> void:
	var by := {}
	for f: Array in all:
		if not by.has(f[0]):
			by[f[0]] = [PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
		var q: Array = by[f[0]]
		var size: Array = _cfg["sizes"][f[0]]
		var a := Vector2(f[1] - size[0] * 0.5, f[2] + size[2] - size[1])
		var b := a + Vector2(size[0], size[1])
		var k: int = q[0].size()
		q[0].append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		q[1].append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		q[2].append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	for n: String in by:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = by[n][0]
		arrays[Mesh.ARRAY_TEX_UV] = by[n][1]
		arrays[Mesh.ARRAY_INDEX] = by[n][2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := MeshInstance2D.new()
		m.name = n
		m.mesh = mesh
		m.texture = _picture(n)
		m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		m.material = _flat
		under.add_child(m)


# ---------------------------------------------------------------- the light

## How far toward evening it is (0 to 1).
func evening() -> float:
	return _evening


func _relight() -> void:
	if kit.host.is_newcomer():
		_morning = true          # (and it stays so for the whole of that visit)
	var t := _held if _held >= 0.0 else 0.0 if _morning else LaneLife.evening(kit.now_ms(), _cfg.get("hours", {}))
	if absf(t - _evening) < 0.002:
		return
	_evening = t
	var g := LaneLife.gold(t)
	for m in _mats:
		m.set_shader_parameter("evening", t)
		m.set_shader_parameter("gold", Vector3(g.r, g.g, g.b))
	_glow.t = t
	_glow.queue_redraw()
	if _air != null:
		_air.set_dusk(t)


## The light where somebody stands.
func light_at(p: Vector2) -> Color:
	var q := (p - _rect.position) / _rect.size * Vector2(_light.get_size())
	var c := _light.get_pixel(clampi(int(q.x), 0, _light.get_width() - 1), clampi(int(q.y), 0, _light.get_height() - 1))
	var day := SHADE.lerp(Color.WHITE, smoothstep(0.1, 0.8, c.r))
	var out := day.lerp(DUSK.lerp(LAMPLIT, smoothstep(0.0, 0.42, c.g * c.g * 1.6)), _evening) * LaneLife.gold(_evening)
	out.a = 1.0
	return out


func _light_someone(n: Node2D, ease_by: float) -> void:
	var c := light_at(n.position)
	c.a = n.modulate.a
	n.modulate = n.modulate.lerp(c, ease_by)


## Whoever is about: us, friends, creatures. Asked now and then; each of them is given a shadow the first time.
func _look_who() -> void:
	_alive.clear()
	_alive.append(kit.player)
	_alive.append(kit.companion)
	_alive.append_array(kit.presence.drawn_nodes())
	_alive.append_array(kit.host.creatures())
	for n in _alive:
		if not n.has_node("ValeShadow"):
			var s := Shadow.new()
			s.name = "ValeShadow"
			s.show_behind_parent = true
			n.add_child(s)
			n.modulate = Color(light_at(n.position), n.modulate.a)


func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 or (not _morning and kit.host.is_newcomer()):      # (their morning comes at once, as the loading screen lifts)
		_wait = RELIGHT
		if _air == null:
			_air = kit.host.get_node_or_null("AmbientLife") as AmbientLife
			if _air != null:
				_air.set_dusk(maxf(_evening, 0.0))
		_relight()
		_sync_gate()
		_glow.visible = PerspectiveView.active == null
		_flame.visible = _on_screen(_flame.position)
	if _flame.visible:
		var k := posmod(int(kit.now_ms() * FLAME_FPS / 1000.0), _flames.size())
		if _flame.texture != _flames[k]:
			_flame.texture = _flames[k]
	_count -= delta
	if _count <= 0.0:
		_count = COUNT
		_look_who()
	var ease_by := 1.0 if delta <= 0.0 else 1.0 - exp(-7.0 * delta)
	for n in _alive:
		if is_instance_valid(n) and n.visible:
			_light_someone(n, ease_by)


func _on_screen(p: Vector2) -> bool:
	var vis := ViewCull.visible_world_rect(kit.scenery, 60.0)
	return not vis.has_area() or vis.has_point(p)


# ---------------------------------------------------------------- the Gateway, asleep and waking; the round door

func _sync_gate() -> void:
	var asleep: bool = kit.host.gate_asleep()
	if _waking:
		return
	if asleep != _covered:
		_cover(asleep)
	if asleep and not kit.host.is_newcomer() and kit.player.position.distance_to(_gate.position) < WAKE_NEAR:
		_wake()


func _cover(on: bool) -> void:
	_covered = on
	_over.set_shader_parameter("gone", 0.0)
	_gate.visible = on
	_veil.modulate.a = 0.0 if on else 1.0
	_ivy.visible = on
	_glow.at[1][2] = Color(1.0, 0.86, 0.60, 0.0 if on else 0.24)
	_glow.at[2][2] = Color(1.0, 0.78, 0.44, 0.0 if on else 0.36)
	_glow.queue_redraw()
	var i := kit.interactables.find(_door)
	if on and i >= 0:
		kit.interactables.remove_at(i)
	elif not on and i < 0:
		kit.interactables.append(_door)


## The two of them have walked up to it: the overgrowth draws back and it lights.
func _wake() -> void:
	_waking = true
	kit.host.gateway_waking()
	var tw := create_tween()
	tw.tween_method(_draw_back, 0.0, 1.0, WAKE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_waking = false
		_cover(false)
		kit.host.gateway_woken())


func _draw_back(t: float) -> void:
	_over.set_shader_parameter("gone", t)
	_veil.modulate.a = smoothstep(0.45, 0.9, t)
	var flare := smoothstep(0.35, 0.8, t) * (1.0 + 1.6 * sin(clampf((t - 0.35) / 0.65, 0.0, 1.0) * PI))
	_glow.at[1][2] = Color(1.0, 0.86, 0.60, 0.24 * flare / lerpf(0.4, 1.0, t))
	_glow.queue_redraw()


func on_entry(entry: Dictionary) -> bool:
	if String(entry.get("id", "")) != "home_door":
		return false
	kit.host.go_home_by("home_door", "You duck through the round door, and you're home.")
	return true
