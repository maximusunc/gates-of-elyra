class_name EffectsLayer
extends Node
## WHAT EVERYBODY HERE HAS EATEN, AS IT SHOWS (docs/shops-kit.md, food; data/effects.json; the server's side is
## Server.Effects). Made by the "eat" item's director, so it lives in every world and goes with it. The server says who has
## what and for how long (`who` on arriving, `fed` as it happens); here it is only shown and felt:
##
##   * yours: a small chip under the Menu button (how long is left; tap for what it does), gone when it ends;
##   * spring: you walk quicker and kick up petals and dust (friends' too);
##   * glow: a soft light about whoever has it, which pushes back fog and dark (less than a lantern; never both);
##   * keen: the world's pickups glint, and ones just off the screen twinkle at its edge;
##   * company: companions of those who have it romp round each other, by the shared clock.
##
## Cost: looked over four times a second; the little views animate only while somebody has something.

const LOOK := 0.25
const CFG := "res://data/effects.json"
const CHIP := Vector2(70, 24)

var holds := EffectRules.Holds.new()

var _kit: WorldKit
var _cfg: Dictionary = {}
var _chip: HudTile
var _edges: GlintEdges
var _fx: Dictionary = {}          # "id:kind" -> Node2D (dust, glow) on that avatar
var _glints: Dictionary = {}      # PickupView -> GlintFx
var _veil: MistVeil = null
var _t := LOOK
var _slot := -1


func setup(kit: WorldKit) -> void:
	_kit = kit
	_cfg = WorldData.load_json(CFG).get("kinds", {})
	var ui := kit.host.get_node_or_null("UI") if kit.host != null else null
	if ui == null:
		return
	_edges = GlintEdges.new()
	_edges.name = "GlintEdges"
	ui.add_child(_edges)
	_edges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip = HudTile.new()
	_chip.name = "EffectChip"
	_chip.icon_size = 14.0
	_chip.font_size = 10
	_chip.visible = false
	ui.add_child(_chip)
	_chip.position = Vector2(GearMenu.MARGIN, GearMenu.MARGIN + GearMenu.BUTTON + 6.0)
	_chip.size = CHIP
	_chip.pressed.connect(_say)
	# Under the menu's sheet and any panel: just after the walking stick's catcher.
	ui.move_child(_edges, 1)
	ui.move_child(_chip, 2)


func cfg(kind: String) -> Dictionary:
	return _cfg.get(kind, {})


## Somebody (`id`) has `kind` for `left_ms`. Returns the other kind it replaces, or "".
func start(id: String, kind: String, left_ms: int) -> String:
	var was := holds.start(id, kind, left_ms, Time.get_ticks_msec())
	if id == Net.local_id() and kind == "company":
		_slot = -1      # romp straight away
	_t = LOOK
	return was


func mine() -> String:
	return holds.kind_of(Net.local_id(), Time.get_ticks_msec())


func chip() -> HudTile:
	return _chip


func update(delta: float) -> void:
	_t += delta
	if _t < LOOK:
		return
	_t = 0.0
	var now := Time.get_ticks_msec()
	var kind := mine()
	_show_chip(kind, holds.left(Net.local_id(), now))
	_kit.player.pace = float(cfg("spring").get("pace", 1.0)) if kind == "spring" else 1.0
	_light(kind)
	_dress(now)
	_keen(kind == "keen")
	if kind == "company":
		_play(now)


func _show_chip(kind: String, left_ms: int) -> void:
	if _chip == null:
		return
	_chip.visible = kind != ""
	if kind == "":
		return
	var icon := "fx_" + kind
	var text := EffectRules.label(left_ms)
	if _chip.icon != icon or _chip.text != text:
		_chip.icon = icon
		_chip.text = text
		_chip.queue_redraw()


func _say() -> void:
	var kind := mine()
	if kind != "":
		_kit.hint("%s %s %s" % [String(cfg(kind).get("name", "")) + ".", String(cfg(kind).get("line", "")),
			EffectRules.about(holds.left(Net.local_id(), Time.get_ticks_msec()))])


# Our own glow opens the fog round us; friends' are pockets of it.
func _light(kind: String) -> void:
	if _veil == null:
		_veil = _kit.host.get_node_or_null("MistVeil") as MistVeil
		if _veil == null:
			return
		_veil.add_pockets(_pockets)
	_veil.set_glow(float(cfg("glow").get("lamp", 0.45)) if kind == "glow" else 0.0)


func _pockets() -> Array:
	var out: Array = []
	for key in _fx:
		var n: Node2D = _fx[key] if is_instance_valid(_fx[key]) else null
		if n is GlowFx and not String(key).begins_with(Net.local_id() + ":"):
			var avatar := n.get_parent() as Node2D
			var lantern := avatar.get_node_or_null("Lantern") as CanvasItem
			if lantern == null or not lantern.visible:
				out.append({ "pos": avatar.position + Vector2(0, -8), "radius": float(cfg("glow").get("friend_radius", 120.0)), "warm": 1.0 })
	return out


# The light and the dust on whoever has them and is drawn here.
func _dress(now: int) -> void:
	var want := {}
	for id in holds.all(now):
		var kind := holds.kind_of(id, now)
		if kind != "glow" and kind != "spring":
			continue
		var avatar: Node2D = _kit.player if id == Net.local_id() else (_kit.presence.peer_avatar(id) if _kit.presence != null else null)
		if avatar == null:
			continue
		var key := "%s:%s" % [id, kind]
		want[key] = true
		var have: Node = _fx[key] if _fx.has(key) and is_instance_valid(_fx[key]) else null
		if have == null or have.get_parent() != avatar:
			var n: Node2D = GlowFx.new() if kind == "glow" else DustFx.new()
			if n is DustFx:
				(n as DustFx).every = float(cfg("spring").get("dust_every", 0.09))
			avatar.add_child(n)
			_fx[key] = n
	for key in _fx.keys():
		if not want.has(key):
			if is_instance_valid(_fx[key]):
				(_fx[key] as Node).queue_free()
			_fx.erase(key)


func _keen(on: bool) -> void:
	var near: Array[Vector2] = []
	var reach := float(cfg("keen").get("reach", 620.0))
	var seen := {}
	if on:
		var things: Array = _kit.host.pickup_views() if _kit.host.has_method("pickup_views") else []
		things.append_array(get_tree().get_nodes_in_group(&"keen_glint"))   # anything else worth finding may join
		for v in things:
			var n := v as Node2D
			if n == null or not n.visible or _kit.player.position.distance_squared_to(n.position) > reach * reach:
				continue
			seen[n] = true
			near.append(n.position)
			if not _glints.has(n) or not is_instance_valid(_glints[n]):
				var g := GlintFx.new()
				n.add_child(g)
				_glints[n] = g
	for n in _glints.keys():
		if not seen.has(n):
			if is_instance_valid(_glints[n]):
				(_glints[n] as Node).queue_free()
			_glints.erase(n)
	if _edges != null:
		# (only where the screen is the world's own flat plan)
		var flat: bool = _kit.host.get("_perspective") == null
		near.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return _kit.player.position.distance_squared_to(a) < _kit.player.position.distance_squared_to(b))
		_edges.show_for(near if on and flat else ([] as Array[Vector2]), int(cfg("keen").get("edge", 4)))


func _play(now: int) -> void:
	var c := _kit.companion
	if not c.is_met() or c.on_an_order():
		return
	var every := float(cfg("company").get("every_s", 24.0))
	var slot := EffectRules.play_slot(_kit.now_ms(), every)
	if slot == _slot:
		return
	var first := _slot < 0
	_slot = slot
	var turn := EffectRules.play_turn(slot)
	var near := float(cfg("company").get("near", 240.0))
	var partner: Node2D = null
	for id in holds.ids("company", now):
		var other: Node2D = _kit.presence.peer_companion(id) if id != Net.local_id() and _kit.presence != null else null
		if other != null and other.position.distance_to(c.position) <= near \
				and (partner == null or other.position.distance_to(c.position) < partner.position.distance_to(c.position)):
			partner = other
	if partner != null:
		# both screens pick the same middle and the same way round, so the two chase each other
		c.play_with((c.position + partner.position) * 0.5, turn)
		c.glance_toward(partner.position)
	elif first or posmod(slot, 2) == 0:     # alone with it, a romp round you now and then
		c.play_with(_kit.player.position, turn)


## A soft warm light about somebody, with a few motes drifting up through it.
class GlowFx extends Node2D:
	var _t := randf() * 10.0
	var _drawn := 0.0

	func _ready() -> void:
		name = "FoodGlow"
		show_behind_parent = true

	func _process(delta: float) -> void:
		_t += delta
		_drawn += delta
		if _drawn >= 0.08:
			_drawn = 0.0
			queue_redraw()

	func _draw() -> void:
		var breathe := 0.8 + 0.2 * sin(_t * 1.8)
		var p := get_parent()
		# (where the world has a medium of its own, or is painted by light, there's no haze: the motes are the glow)
		if not (p != null and (p.has_meta("redrawn_in") or p.has_meta("lit_body"))):
			SoftGlow.draw(self, Vector2(0, -12), 30.0, Color(1.0, 0.72, 0.38, 0.30 * breathe), 0.8)
		for i in 6:
			var f := fposmod(_t * 0.28 + i / 6.0, 1.0)
			var at := Vector2(sin(_t * 0.9 + i * 2.1) * (8.0 + i % 3 * 3.0), -2.0 - f * 30.0)
			var a := sin(f * PI) * breathe
			draw_circle(at, 1.6, Color(1.0, 0.62, 0.22, 0.45 * a))
			draw_circle(at, 0.7, Color(1.0, 0.93, 0.70, a))


## Little puffs of dust and petals where quick feet have just been.
class DustFx extends Node2D:
	const LIFE := 0.55
	const PETALS := [Color(1.0, 0.72, 0.78), Color(1.0, 0.90, 0.62), Color(0.86, 0.95, 0.66)]
	var every := 0.09
	var _bits: Array = []       # [where in the world, age, drift, colour, petal?]
	var _was := Vector2.INF
	var _next := 0.0
	var _n := 0

	func _ready() -> void:
		name = "FoodDust"
		show_behind_parent = true

	func _process(delta: float) -> void:
		var at := (get_parent() as Node2D).position
		var moved := _was != Vector2.INF and at.distance_to(_was) > 40.0 * delta
		var dir := (at - _was).normalized() if moved else Vector2.ZERO
		_was = at
		_next -= delta
		if moved and _next <= 0.0:
			_next = every
			_n += 1
			var side := dir.orthogonal() * (3.0 if _n % 2 == 0 else -3.0)
			var petal := _n % 3 == 0
			var col: Color = PETALS[_n % PETALS.size()] if petal else Color(0.93, 0.86, 0.70)
			_bits.append([at + side - dir * 4.0, 0.0, -dir * 10.0 + side * 2.0 + Vector2(0, -9.0 if petal else -4.0), col, petal])
		if _bits.is_empty():
			return
		for b in _bits:
			b[1] += delta
		while not _bits.is_empty() and float(_bits[0][1]) >= LIFE:
			_bits.pop_front()
		queue_redraw()

	func _draw() -> void:
		var at := (get_parent() as Node2D).position
		for b in _bits:
			var f := float(b[1]) / LIFE
			var p: Vector2 = (b[0] as Vector2) - at + (b[2] as Vector2) * float(b[1])
			var col: Color = b[3]
			col.a = 1.0 - f
			if b[4]:
				draw_set_transform(p, f * 4.0, Vector2(1.0, 0.55))
				draw_circle(Vector2.ZERO, 2.0, col)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_circle(p, 1.2 + f * 2.2, Color(col, col.a * 0.7))


## A four-pointed twinkle over something you can pick up.
class GlintFx extends Node2D:
	var _t := 0.0
	var _drawn := 0.0

	func _ready() -> void:
		name = "Glint"
		z_index = 30        # over the crowns: that's the point
		_t = fposmod((get_parent() as Node2D).position.x * 0.037, 1.4)

	func _process(delta: float) -> void:
		_t += delta
		_drawn += delta
		if _drawn >= 0.06:
			_drawn = 0.0
			queue_redraw()

	func _draw() -> void:
		var f := fposmod(_t, 1.4) / 1.4
		var k := sin(clampf(f * 2.0, 0.0, 1.0) * PI)
		EffectsLayer.star(self, Vector2(3, -9), 2.0 + 5.0 * k, 0.35 + 0.65 * k)


static func star(ci: CanvasItem, at: Vector2, r: float, a: float) -> void:
	var t := r * 0.22
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r - 1), at + Vector2(t + 1, -t - 1), at + Vector2(r + 1, 0),
		at + Vector2(t + 1, t + 1), at + Vector2(0, r + 1), at + Vector2(-t - 1, t + 1), at + Vector2(-r - 1, 0), at + Vector2(-t - 1, -t - 1)]),
		Color(0.16, 0.2, 0.3, 0.55 * a))
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(t, -t), at + Vector2(r, 0), at + Vector2(t, t),
		at + Vector2(0, r), at + Vector2(-t, t), at + Vector2(-r, 0), at + Vector2(-t, -t)]), Color(1.0, 0.95, 0.66, a))


## Keen eyes: things just past the edge of the screen twinkle there, the nearest few.
class GlintEdges extends Control:
	const EDGE := 46.0
	var _at: Array[Vector2] = []     # in the world
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func show_for(places: Array[Vector2], most: int) -> void:
		_at = places.slice(0, most * 3)
		set_meta("most", most)
		set_process(not _at.is_empty())
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var view := get_viewport_rect()
		var to_screen := get_viewport().get_canvas_transform()
		var n := 0
		for p in _at:
			var s := to_screen * p
			if view.has_point(s):
				continue
			var q := s.clamp(Vector2(EDGE, EDGE), view.size - Vector2(EDGE, EDGE))
			var k := 0.5 + 0.5 * sin(_t * 3.0 + p.x * 0.05)
			EffectsLayer.star(self, q, 3.0 + 2.5 * k, 0.45 + 0.45 * k)
			n += 1
			if n >= int(get_meta("most", 4)):
				break
