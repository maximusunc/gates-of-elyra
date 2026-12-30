class_name NookFireView
extends Node2D
## A COTTAGE'S FIRE PIT, burning (Your Nook, "Changes, 2026-11-30 (second pass)"): the pit itself is a prop (cold ash in
## a ring of stones, `dz_nook_pit`); while someone has made the cottage theirs, this draws a small fire over it: a few
## pixel flames, a warm pool of light on the moss, a spark now and then and a thread of smoke. NookView stands one in
## the Scenery on each pit (y-sorted at its foot, so someone behind the pit is behind the flames) and says lit or not
## (`set_lit`): it catches over about a second when a claim lands and dies down over a few seconds when it's freed.
##
## Cost: nothing at all while cold (no processing, nothing drawn). Lit, a dozen 1-px rects and two soft glows redrawn at
## FPS, and only while the pit is on screen (it hides and stops otherwise, ViewCull), like the Hollow Fire's FireView.

const FPS := 12.0
const CATCH := 1.1             # how fast it catches (its warmth, a second)
const DIE := 0.22              # how fast it goes out
const CORE := Color(1.0, 0.95, 0.74)
const MID := Color(1.0, 0.76, 0.36)
const OUTER := Color(0.96, 0.46, 0.26)
const TIP := Color(0.78, 0.28, 0.32)
const GLOW := Color(1.0, 0.72, 0.42)
const SMOKE := Color(0.78, 0.74, 0.90)
const EMBER := Color(1.0, 0.52, 0.28)

var _w := 0.0                  # 0 cold .. 1 burning
var _to := 0.0
var _time := 0.0
var _since_draw := 0.0
var _check := 0.0
var _rng := RandomNumberGenerator.new()
var _sparks: Array = []        # [{ p, v, age, life }]
var _spark_due := 0.5
var _flame: Sprite2D = null    # in a pillow wood: a felt flame, and the light it gives the duvet
var _light := -1
const FELT := 0.46             # (the Hollow Fire's flames, this much smaller)


func _ready() -> void:
	_rng.seed = int(absf(position.x) * 7.0 + absf(position.y) * 13.0)
	_time = _rng.randf_range(0.0, 10.0)   # (neighbouring fires don't flicker in step)
	set_process(_w != _to or _w > 0.0)
	if Sewn.on():
		_flame = Sewn.sprite("flame_00", Vector2(0, -1), 0.0, "own")
		_flame.visible = false
		add_child(_flame)
		_light = Sewn.ground.add_light(global_position, 0.0, 120.0)
		_show_flame()


## Lit (someone has made the cottage theirs) or cold; `now`: straight there, no catching (a world built with it lit).
func set_lit(on: bool, now := false) -> void:
	_to = 1.0 if on else 0.0
	if now:
		_w = _to
		if _w <= 0.0:
			_sparks.clear()
	set_process(_w > 0.0 or _to > 0.0)
	_show_flame()
	queue_redraw()


func lit() -> bool:
	return _to > 0.0


## How warm it burns now (0..1; tests).
func warmth() -> float:
	return _w


func _process(delta: float) -> void:
	_w = move_toward(_w, _to, delta * (CATCH if _to > _w else DIE))
	if _w <= 0.0 and _to <= 0.0:
		_sparks.clear()
		set_process(false)
		_show_flame()
		queue_redraw()
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		var vis := ViewCull.visible_world_rect(self, 120.0)
		var on := not vis.has_area() or vis.has_point(global_position)
		if on != visible:
			visible = on
	if not visible:
		return
	_time += delta
	_step_sparks(delta)
	_since_draw += delta
	if _since_draw >= 1.0 / FPS:
		_since_draw = 0.0
		_show_flame()
		queue_redraw()


## The felt flame, and how much light it gives.
func _show_flame() -> void:
	if _flame == null:
		return
	_flame.visible = _w > 0.02
	_flame.texture = Sewn.named("flame_%02d" % (int(_time * 9.0) % 12))
	_flame.scale = Vector2.ONE / Sewn.TX * FELT * Vector2(0.6 + 0.4 * _w, 0.25 + 0.75 * _w)
	if Sewn.on():
		Sewn.ground.set_light(_light, _w * 0.9)


func _step_sparks(delta: float) -> void:
	_spark_due -= delta * _w
	if _spark_due <= 0.0:
		_spark_due = _rng.randf_range(0.5, 1.6)
		_sparks.append({ "p": Vector2(_rng.randf_range(-3.0, 3.0), -3.0), "v": Vector2(_rng.randf_range(-3.0, 3.0), -_rng.randf_range(10.0, 18.0)),
			"age": 0.0, "life": _rng.randf_range(0.8, 1.5) })
	for s in _sparks:
		s["age"] = float(s["age"]) + delta
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta + Vector2(sin(_time * 3.0 + float(s["life"]) * 7.0) * 2.0 * delta, 0.0)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["age"]) < float(s["life"]))


func _draw() -> void:
	var w := _w
	if w <= 0.0:
		return
	var breathe := 1.0 + 0.06 * sin(_time * 2.3) + 0.03 * sin(_time * 5.7)
	if _flame != null:   # (its light on things is the duvet's; here, only a little in the air)
		SoftGlow.draw(self, Vector2(0, -8), 26.0 * w * breathe, Color(GLOW, 0.20 * w), 1.0)
		return
	SoftGlow.draw(self, Vector2(0, 3), 58.0 * w * breathe, Color(GLOW, 0.55 * w), 0.5)
	SoftGlow.draw(self, Vector2(0, -5), 20.0 * w * breathe, Color(GLOW, 0.45 * w), 1.0)
	SoftGlow.draw(self, Vector2(0, 0), 9.0 * w, Color(EMBER, 0.55 * w), 0.45)   # the ash glowing under the flames
	# a thread of smoke
	for k in 3:
		var t := fposmod(_time * 0.11 + float(k) / 3.0, 1.0)
		var p := Vector2(sin(_time * 0.4 + float(k) * 1.9) * (1.0 + 5.0 * t) + t * 4.0, -6.0 - t * 46.0)
		SoftGlow.draw(self, p, 2.0 + 6.0 * t, Color(SMOKE, sin(t * PI) * 0.12 * w), 1.0)
	_draw_flames(w)
	# glowing embers in the ash as it dies down
	if w < 0.6:
		var a := 1.0 - w / 0.6
		for e in [Vector2(-2, 0), Vector2(2, 1), Vector2(-4, 1), Vector2(1, -1)]:
			draw_rect(Rect2(e as Vector2, Vector2.ONE), Color(EMBER, a * (0.6 + 0.4 * sin(_time * 3.0 + (e as Vector2).x))) * Color(1, 1, 1, minf(1.0, w * 6.0)))
	for s in _sparks:
		var t := float(s["age"]) / float(s["life"])
		draw_rect(Rect2((s["p"] as Vector2).round(), Vector2.ONE), Color(MID.lerp(TIP, t), 1.0 - t))


## Three small tongues of flame as stacked 1-px rows (the Hollow Fire's, smaller), each flickering on its own phase.
func _draw_flames(w: float) -> void:
	var max_h := 4.0 + 14.0 * w
	for i in 3:
		var u := float(i) - 1.0
		var ph := float(i) * 1.9
		var flick := 0.72 + 0.18 * sin(_time * 7.7 + ph) + 0.10 * sin(_time * 12.7 + ph * 2.0)
		var h := max_h * flick * (1.0 - 0.4 * u * u)
		var x0 := u * 3.4
		var lean := sin(_time * 2.1 + ph) * 1.4
		var base_w := 2.0 + 1.4 * w * (1.0 - 0.5 * absf(u))
		var rows := int(ceil(h))
		for r in rows:
			var t := float(r) / maxf(1.0, h)
			var half := base_w * (1.0 - t * t) + 0.5
			var cx := x0 + lean * t * t
			var col: Color
			if t < 0.4:
				col = MID.lerp(OUTER, t / 0.4 * 0.4)
			elif t < 0.75:
				col = MID.lerp(OUTER, (t - 0.4) / 0.35)
			else:
				col = OUTER.lerp(TIP, (t - 0.75) / 0.25)
			var y := -float(r) - 1.0
			draw_rect(Rect2(Vector2(round(cx - half), y), Vector2(maxf(1.0, round(half * 2.0)), 1.0)), col)
			if t < 0.45 and i == 1 and half > 1.2:
				draw_rect(Rect2(Vector2(round(cx - half * 0.4), y), Vector2(maxf(1.0, round(half * 0.8)), 1.0)), CORE)
