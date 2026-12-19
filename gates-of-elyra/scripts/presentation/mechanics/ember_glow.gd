class_name EmberGlow
extends Node2D
## The Cistern's light, drawn so the dark can't swallow it (docs/worlds/the-ruin.md, "The Cistern's light"). The
## chamber is darkened by the world's CanvasModulate; anything drawn UNSHADED ignores that, so the glow here stays
## bright however dark the room. Three parts: a soft halo (additive, unshaded), a bright core (the flame sprite,
## unshaded) and a real PointLight2D, which LIGHTS what is round it (the floor, the walls, the companion carrying it)
## rather than just laying colour over it. RuinController moves it and says how big it is; this only draws.
##
## Cost: three nodes, only while the light is out; one 2D light while shown. Nothing redraws per frame (sprites).
##
## A friend's companion carrying a light wears one as a child (PresenceDirector, from their identity's `carry`): set
## `auto` before it enters the tree and it breathes by itself, so nobody has to drive it.

## The two lights a companion carries in the Ruin, as they ride a player's identity.
const CARRY_KINDS := ["ember", "flame"]

const FLAME_TEX := "res://assets/sprites/items/ru_flame.png"

var _halo: Sprite2D
var _core: Sprite2D
var _light: PointLight2D
var _t := 0.0
var _halo_r := 30.0
var _core_scale := 0.55
var _fade := 1.0
var auto := false


const MOUTH := Vector2(0, 3)   # a carried light sits this far under the head's top (CharacterAnchors)


## A carried light of `kind` ("ember" or "flame"), sized for it, breathing by itself (a friend's companion's).
static func carried(kind: String) -> EmberGlow:
	var g := EmberGlow.new()
	g.name = "CarriedLight"
	g.auto = true
	g.position = Vector2(0, -14)   # until it has a parent to ask: then held at its mouth (_process)
	if kind == "flame":
		g.set_meta("shape", [26.0, 88.0, 0.5])
	else:
		g.set_meta("shape", [32.0, 104.0, 0.6])
	return g


func _ready() -> void:
	z_as_relative = false
	z_index = 4
	var tex := _glow_texture()
	_light = PointLight2D.new()
	_light.texture = tex
	_light.color = Color(1.0, 0.72, 0.42)
	_light.energy = 1.1
	add_child(_light)
	_halo = Sprite2D.new()
	_halo.texture = tex
	var hm := CanvasItemMaterial.new()
	hm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	hm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_halo.material = hm
	add_child(_halo)
	_core = Sprite2D.new()
	if ResourceLoader.exists(FLAME_TEX):
		_core.texture = load(FLAME_TEX)
	var cm := CanvasItemMaterial.new()
	cm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_core.material = cm
	add_child(_core)
	if has_meta("shape"):
		var sh: Array = get_meta("shape")
		shape(float(sh[0]), float(sh[1]), float(sh[2]))
	else:
		shape(_halo_r, 80.0, _core_scale)
	set_process(auto)
	if auto:
		breathe(0.0)


func _process(delta: float) -> void:
	if visible:
		breathe(delta)
		if auto:   # carried by a friend's companion: at its mouth, whatever animal it is right now
			position = CharacterAnchors.of(get_parent(), "top") + MOUTH


## How big it is: the halo's radius, how far its light reaches, and the flame's size (0 hides the flame).
func shape(halo_r: float, light_r: float, core_scale: float) -> void:
	_halo_r = halo_r
	_core_scale = core_scale
	if _halo == null:
		return
	_halo.scale = Vector2.ONE * (halo_r * 2.0 / 128.0)
	_light.texture_scale = light_r * 2.0 / 128.0
	_core.visible = core_scale > 0.0
	_core.scale = Vector2.ONE * core_scale


## 1 fully lit, 0 gone (the light easing into the brazier).
func set_fade(f: float) -> void:
	_fade = clampf(f, 0.0, 1.0)
	visible = _fade > 0.0


## Advance the flicker (call while shown): the flame bobs, the halo and the light breathe.
func breathe(dt: float) -> void:
	_t += dt
	_core.position = Vector2(sin(_t * 3.0) * 1.2, sin(_t * 5.0) * 1.0)
	var b := 0.88 + 0.08 * sin(_t * 9.0) + 0.04 * sin(_t * 23.0)
	_halo.modulate = Color(1.0, 0.8, 0.52, 0.8 * b * _fade)
	_light.energy = 1.1 * b * _fade
	_core.modulate.a = _fade


static var _glow: Texture2D

static func _glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.9, 0.68, 1.0))
		g.set_color(1, Color(1.0, 0.6, 0.3, 0.0))
		g.add_point(0.35, Color(1.0, 0.76, 0.44, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glow = t
	return _glow
