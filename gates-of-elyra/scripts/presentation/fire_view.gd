class_name FireView
extends Node2D
## THE HOLLOW FIRE (Dozewood), drawn: live pixel flames over the pit's sprite, sparks, a warm pool of light on
## the moss, smoke curling up, and, now and then, a companion's DREAM drifting up in the smoke as a small round
## picture. Pure presentation: HangoutDirector sets how warm it burns (`set_warmth`, from FireCircle) and hands it
## a picture to tell (`tell`); everything eases, so the fire builds and dies down rather than snapping.
##
## It stands in Scenery (y-sorted at the flames' foot), so someone sitting on the far log is behind the flames
## and someone on the near logs in front of them.
##
## DROWSE-TEA (issue #182): with `set_kettle(true)` a kettle hangs over the flames from a crook of three poles,
## breathing a thread of steam; `brew()` makes it sing (a few seconds of thicker steam from the spout and a rattle of
## the lid) when someone brews a cup.
##
## THE WORLD KIT (docs/world-kit.md, "A gathering fire"): `set_look(look)` re-skins it from the spec's
## `hangout.fire.look`: `colors` { core, mid, outer, tip, glow, smoke } ([r, g, b]), `flames` / `sparks` / `smoke`
## (false leaves that part out: a brazier of embers, a glowing stone with no smoke), `scale` (how big the flames
## burn, 1 = Dozewood's) and `glow_scale` (the pool of light). Unset, it's the Hollow Fire exactly.
##
## Cost: the flames are a few dozen 1-px rects, redrawn at FPS (a low frame rate suits pixel flames: they
## flicker rather than slide), and only while the fire is on screen (it hides and stops otherwise, ViewCull).

const FPS := 15.0
const SMOKE_TOP := 150.0       # px above the flames the smoke (and a dream) rises to
const DREAM_FROM := 86.0       # px above the flames a dream appears: over the heads of whoever sits behind the fire
const DREAM_LIFE := 9.0        # s a dream picture takes to rise and fade
const DREAM_R := 22.0          # its bubble's radius when fully grown
const MAX_DREAMS := 3

# the flame's colours, base to tip (warm, a little rosy, to sit in Dozewood's lilac dusk)
var CORE := Color(1.0, 0.95, 0.74)
var MID := Color(1.0, 0.76, 0.36)
var OUTER := Color(0.96, 0.46, 0.26)
var TIP := Color(0.78, 0.28, 0.32)
var GLOW := Color(1.0, 0.72, 0.42)
var SMOKE := Color(0.78, 0.74, 0.90)
var _flames_on := true
var _sparks_on := true
var _smoke_on := true
var _scale := 1.0
var _glow_scale := 1.0
var _sewn := false             # PillowWood's own flames and kettle stand here: ours is only the smoke, the steam and the dreams

var _target := 0.22
var _warmth := 0.22
var _time := 0.0
var _since_draw := 0.0
var _check := 0.0
var _rng := RandomNumberGenerator.new()
var _sparks: Array = []        # [{ p: Vector2, v: Vector2, age, life }]
var _spark_due := 0.0
var _dreams: Array = []        # [{ tex, age, sway }]
var _kettle := false
var _brew := 0.0               # s left of the kettle singing (a cup just brewed)
const KETTLE_Y := -16.0        # the kettle's belly, above the flames' foot
const KETTLE_TOP := -38.0      # where the poles meet
const IRON := Color(0.26, 0.24, 0.32)
const IRON_LIT := Color(0.52, 0.46, 0.54)
const POLE := Color(0.36, 0.27, 0.24)


func _ready() -> void:
	_rng.randomize()
	set_process(true)
	_sewn = Sewn.on() and Sewn.ground.fire.distance_to(position) < 24.0


## How warm it burns, 0..1 (eased).
## Re-skin it (the spec's `hangout.fire.look`; see the top of this file). Call before it's drawn.
func set_look(look: Dictionary) -> void:
	var c: Dictionary = look.get("colors", {}) if look.get("colors", {}) is Dictionary else {}
	if c.has("core"): CORE = WorldData.to_color(c["core"])
	if c.has("mid"): MID = WorldData.to_color(c["mid"])
	if c.has("outer"): OUTER = WorldData.to_color(c["outer"])
	if c.has("tip"): TIP = WorldData.to_color(c["tip"])
	if c.has("glow"): GLOW = WorldData.to_color(c["glow"])
	if c.has("smoke"): SMOKE = WorldData.to_color(c["smoke"])
	_flames_on = look.get("flames", true) != false
	_sparks_on = look.get("sparks", true) != false
	_smoke_on = look.get("smoke", true) != false
	_scale = clampf(float(look.get("scale", 1.0)), 0.3, 3.0)
	_glow_scale = clampf(float(look.get("glow_scale", 1.0)), 0.3, 3.0)
	queue_redraw()


func set_warmth(w: float) -> void:
	_target = clampf(w, 0.0, 1.0)


func warmth() -> float:
	return _warmth


## A companion's dream drifts up in the smoke.
func tell(tex: Texture2D) -> void:
	if tex == null:
		return
	if _dreams.size() >= MAX_DREAMS:
		_dreams.pop_front()
	_dreams.append({ "tex": tex, "age": 0.0, "sway": _rng.randf_range(-1.0, 1.0) })


func dreams_rising() -> int:
	return _dreams.size()


## DROWSE-TEA: hang the kettle over the fire (or take it down).
func set_kettle(on: bool) -> void:
	_kettle = on
	queue_redraw()


func has_kettle() -> bool:
	return _kettle


## DROWSE-TEA: someone brewed a cup: the kettle sings for a few seconds.
func brew() -> void:
	_brew = 3.0


func brewing() -> bool:
	return _brew > 0.0


func _process(delta: float) -> void:
	# Hide (and do nothing) while off screen; a headless run has no framing, so it always draws there.
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		var vis := ViewCull.visible_world_rect(self, 180.0)
		var on := not vis.has_area() or vis.has_point(global_position)
		if on != visible:
			visible = on
	if not visible:
		return
	_time += delta
	_brew = maxf(0.0, _brew - delta)
	_warmth += (_target - _warmth) * (1.0 - exp(-1.5 * delta))
	if _sewn and Sewn.on():
		Sewn.ground.warmth = _warmth
		Sewn.ground.brewing = _brew > 0.0
	if _sparks_on and not _sewn:
		_step_sparks(delta)
	for d in _dreams:
		d["age"] = float(d["age"]) + delta
	_dreams = _dreams.filter(func(d: Dictionary) -> bool: return float(d["age"]) < DREAM_LIFE)
	_since_draw += delta
	if _since_draw >= 1.0 / FPS:
		_since_draw = 0.0
		queue_redraw()


func _step_sparks(delta: float) -> void:
	_spark_due -= delta * (0.6 + 3.0 * _warmth)
	if _spark_due <= 0.0:
		_spark_due = 1.0
		_sparks.append({ "p": Vector2(_rng.randf_range(-6.0, 6.0), -4.0), "v": Vector2(_rng.randf_range(-4.0, 4.0), -_rng.randf_range(14.0, 26.0)),
			"age": 0.0, "life": _rng.randf_range(1.0, 2.0) })
	for s in _sparks:
		s["age"] = float(s["age"]) + delta
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta + Vector2(sin(_time * 3.0 + float(s["life"]) * 7.0) * 3.0 * delta, 0.0)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["age"]) < float(s["life"]))


func _draw() -> void:
	var w := _warmth
	if _sewn:
		for d in _dreams:
			_draw_dream(d)
		return
	# The pool of light on the moss round the fire, breathing with the flames.
	var breathe := 1.0 + 0.05 * sin(_time * 2.3) + 0.03 * sin(_time * 5.1)
	SoftGlow.draw(self, Vector2(0, 4), (44.0 + 64.0 * w) * breathe * _glow_scale, Color(GLOW, 0.20 + 0.36 * w), 0.55)
	SoftGlow.draw(self, Vector2(0, -6), (14.0 + 22.0 * w) * breathe * _glow_scale, Color(GLOW, 0.22 + 0.28 * w), 1.0)
	if _smoke_on:
		_draw_smoke(w)
	if _kettle:
		_draw_crook()
	if _flames_on:
		_draw_flames(w)
	if _kettle:
		_draw_kettle()
	for s in _sparks:
		var t := float(s["age"]) / float(s["life"])
		var p: Vector2 = (s["p"] as Vector2).round()
		draw_rect(Rect2(p, Vector2.ONE), Color(MID.lerp(TIP, t), 1.0 - t))
	for d in _dreams:
		_draw_dream(d)


## Tongues of flame as stacked 1-px rows, quantised so they read as pixel art. Each tongue's height and lean
## flicker on their own phase; warmth sets how many there are and how tall.
func _draw_flames(w: float) -> void:
	var tongues := 3 + int(round(w * 3.0))
	var max_h := (5.0 + 17.0 * w) * _scale
	for i in tongues:
		var u := (float(i) / maxf(1.0, float(tongues - 1))) * 2.0 - 1.0   # -1..1 across the pit
		var ph := float(i) * 1.7
		var flick := 0.72 + 0.18 * sin(_time * 7.3 + ph) + 0.10 * sin(_time * 13.1 + ph * 2.0)
		var h := max_h * flick * (1.0 - 0.45 * u * u)
		var x0 := u * (5.0 + 3.0 * w) * _scale
		var lean := sin(_time * 2.1 + ph) * 2.0
		var base_w := (2.6 + 1.6 * w * (1.0 - 0.5 * absf(u))) * _scale
		var rows := int(ceil(h))
		for r in rows:
			var t := float(r) / maxf(1.0, h)          # 0 at the base, 1 at the tip
			var half := base_w * (1.0 - t * t) + 0.5
			var cx := x0 + lean * t * t
			var col: Color
			if t < 0.35:
				col = MID.lerp(OUTER, t / 0.35 * 0.4)
			elif t < 0.75:
				col = MID.lerp(OUTER, (t - 0.35) / 0.4)
			else:
				col = OUTER.lerp(TIP, (t - 0.75) / 0.25)
			var y := -float(r) - 1.0
			draw_rect(Rect2(Vector2(round(cx - half), y), Vector2(maxf(1.0, round(half * 2.0)), 1.0)), col)
			# a pale core in the lower half of the middle tongues
			if t < 0.5 and absf(u) < 0.6 and half > 1.4:
				draw_rect(Rect2(Vector2(round(cx - half * 0.4), y), Vector2(maxf(1.0, round(half * 0.8)), 1.0)), CORE)


## The crook: three thin poles leaning together over the fire (two seen, one behind), and the hook's chain.
func _draw_crook() -> void:
	var top := Vector2(0, KETTLE_TOP)
	for foot in [Vector2(-15, 3), Vector2(15, 3), Vector2(2, -6)]:
		var col := POLE if (foot as Vector2).y > 0.0 else POLE.darkened(0.3)
		var n := int(absf((foot as Vector2).y - top.y))
		for k in n + 1:
			var p := top.lerp(foot, float(k) / float(n))
			draw_rect(Rect2(p.round(), Vector2.ONE), col)
	draw_rect(Rect2(Vector2(-2, KETTLE_TOP - 1), Vector2(4, 2)), POLE.darkened(0.2))   # the lashing
	for y in range(int(KETTLE_TOP) + 1, int(KETTLE_Y) - 6):
		draw_rect(Rect2(Vector2(0 if y % 2 == 0 else -1, y), Vector2.ONE), IRON_LIT if y % 2 == 0 else IRON)


## The kettle: a round iron belly lit warm from below by the flames, a lid and knob, a spout to the right, a bail
## handle; a thread of steam from the spout, thicker while it sings.
func _draw_kettle() -> void:
	var cy := KETTLE_Y
	var rattle := (1.0 if fmod(_time * 14.0, 2.0) < 1.0 else 0.0) if _brew > 0.0 else 0.0
	# the bail handle, up to the hook
	for k in 9:
		var a := PI + PI * float(k) / 8.0
		draw_rect(Rect2((Vector2(cos(a) * 5.0, cy - 5.0 + sin(a) * 4.0)).round(), Vector2.ONE), IRON)
	# belly: rows of an ellipse, 13 wide, 9 tall
	for r in 9:
		var t := (float(r) - 4.0) / 4.5
		var half := roundf(6.5 * sqrt(maxf(0.0, 1.0 - t * t)))
		var col := IRON
		if r >= 6:
			col = IRON.lerp(Color(0.62, 0.38, 0.30), 0.45 + 0.25 * _warmth)   # firelight on the underside
		draw_rect(Rect2(Vector2(-half, cy - 4.0 + float(r)), Vector2(half * 2.0, 1.0)), col)
	draw_rect(Rect2(Vector2(-4, cy - 3), Vector2(2, 2)), IRON_LIT)        # a glint
	draw_rect(Rect2(Vector2(-3, cy - 6 - rattle), Vector2(6, 1)), IRON_LIT)   # the lid
	draw_rect(Rect2(Vector2(-1, cy - 7 - rattle), Vector2(2, 1)), IRON_LIT)   # its knob
	# the spout, out and up to the right
	for k in 5:
		draw_rect(Rect2(Vector2(6 + k, cy + 1 - k), Vector2(1, 2 if k < 4 else 1)), IRON)
	# steam from the spout
	var tip := Vector2(11, cy - 4)
	var puffs := 5 if _brew > 0.0 else 2
	for k in puffs:
		var t := fposmod(_time * (0.5 if _brew > 0.0 else 0.25) + float(k) / float(puffs), 1.0)
		var p := tip + Vector2(sin(_time * 1.3 + float(k) * 2.0) * 2.0 + t * 5.0, -t * (26.0 if _brew > 0.0 else 16.0))
		var a := sin(t * PI) * (0.55 if _brew > 0.0 else 0.22)
		SoftGlow.draw(self, p, 1.5 + 3.5 * t, Color(0.96, 0.94, 1.0, a), 1.0)


## Soft puffs rising from the flames, swaying, thinning out: more of them, and darker, the lower it burns.
func _draw_smoke(w: float) -> void:
	var puffs := 7
	for k in puffs:
		var t := fposmod(_time * 0.07 + float(k) / float(puffs), 1.0)
		var y := -10.0 - t * SMOKE_TOP
		var x := sin(_time * 0.35 + float(k) * 1.3) * (2.0 + 10.0 * t) + t * 8.0
		var r := 3.0 + 11.0 * t
		var a := sin(t * PI) * (0.16 - 0.06 * w)
		SoftGlow.draw(self, Vector2(x, y), r, Color(SMOKE, a), 1.0)


## A dream rising in the smoke: a round picture in a faint bubble, growing as it lifts, swaying with the smoke,
## fading in and out.
func _draw_dream(d: Dictionary) -> void:
	var t := float(d["age"]) / DREAM_LIFE
	var a := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.7, 1.0, t))
	if a <= 0.01:
		return
	var y := -DREAM_FROM - t * (SMOKE_TOP + 20.0 - DREAM_FROM)
	var x := sin(_time * 0.5 + float(d["sway"]) * 3.0) * (3.0 + 6.0 * t) + t * 6.0 * float(d["sway"])
	var c := Vector2(x, y)
	var r := DREAM_R * (0.55 + 0.45 * smoothstep(0.0, 0.4, t))
	SoftGlow.draw(self, c, r * 1.8, Color(0.80, 0.80, 1.0, 0.20 * a), 1.0)
	draw_circle(c, r, Color(0.96, 0.95, 1.0, 0.28 * a), true, -1.0, true)
	var tex: Texture2D = d["tex"]
	var sz := tex.get_size() * (r / (tex.get_size().x * 0.5)) * 0.92
	DreamBubble.draw_picture(self, tex, c, sz, Color(1, 1, 1, 0.8 * a))
	draw_arc(c, r, 0.0, TAU, 36, Color(0.88, 0.88, 1.0, 0.7 * a), 1.0, true)
	draw_arc(c, r - 1.0, PI * 1.05, PI * 1.5, 8, Color(1, 1, 1, 0.7 * a), 1.4, true)
