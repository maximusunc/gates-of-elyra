class_name DreamBubble
extends Node2D
## What a dozing companion shows above its head (Dozewood): slow "z"s drifting up while it sleeps, and,
## once it dreams, a thought bubble holding a small picture of a place. Pure presentation: the
## DozeDirector tells it how asleep (`set_sleep`, 0..1) and how far into the dream (`set_dream`, 0..1) the
## companion is, and hands it the picture; every value eases, so the bubble swells and the z's thin out
## rather than popping.
##
## It is a child of the companion, drawn above everything (absolute z), in the companion's local space:
## three small circles trail up from the head to the bubble, which bobs very slowly. Inside the bubble the
## picture sits under a soft sheen, with a few pale motes turning round the rim. Dream pictures are baked
## little vignettes (tools/softwood/dreams.py), already hazed and round-edged, so they read as remembered.

const BUBBLE_R := 27.0
const BUBBLE_AT := Vector2(14.0, -78.0)
const TRAIL := [Vector2(3.0, -30.0), Vector2(7.0, -41.0), Vector2(10.0, -53.0)]
const TRAIL_R := [2.0, 3.0, 4.4]

## DOZEWOOD's UPSIDE-DOWN NIGHT (Odd Nights, issue #190): every dream picture is drawn the wrong way up (this bubble's, a
## shared dream's, the fire's smoke's). Set by the OddNightDirector for the world; read here and by FireView.
static var upside_down := false


## Draw a dream picture centred on `c`, `sz` big, on `ci`: flipped top to bottom on an upside-down night.
static func draw_picture(ci: CanvasItem, tex: Texture2D, c: Vector2, sz: Vector2, mod: Color) -> void:
	if not upside_down:
		ci.draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false, mod)
		return
	ci.draw_set_transform(c, 0.0, Vector2(1.0, -1.0))
	ci.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _sleep_target := 0.0
var _dream_target := 0.0
var _sleep := 0.0
var _dream := 0.0
var _picture: Texture2D = null
var _shared_target := 0.0
var _shared := 0.0          # eased 0..1: a SHARED dream (Shared Dreams): a bigger, moonlit bubble
var _share_to := Vector2.ZERO   # a shared dream's bubble floats between the dreamers: its offset (local) from ours
var _trail_only := false        # ...and only one of them draws it: the others just send their thought-trail to it
var _time := 0.0
var _wisps: Array = []     # [{ age, life, x }] one-off z's (a yawn)


func _ready() -> void:
	z_as_relative = false
	z_index = 40
	set_process(true)


func set_picture(tex: Texture2D) -> void:
	_picture = tex


func set_sleep(v: float) -> void:
	_sleep_target = clampf(v, 0.0, 1.0)


func set_dream(v: float) -> void:
	_dream_target = clampf(v, 0.0, 1.0)


## A SHARED dream (two companions asleep in one hollow, dreaming together): the bubble grows, its rim turns moon-silver
## and more motes turn round it. Eases in and out like everything else here.
func set_shared(on: bool) -> void:
	_shared_target = 1.0 if on else 0.0


func is_shared() -> bool:
	return _shared_target > 0.5


## Where a shared dream's ONE bubble floats, as an offset from where this companion's own would (the dreamers'
## middle), and whether this companion only sends its trail of thought-circles there (`trail_only`: another dreamer's
## bubble draws the dream itself, so two companions sharing a hollow show one bubble between them, not two).
func set_share_to(offset: Vector2, trail_only := false) -> void:
	_share_to = offset
	_trail_only = trail_only


## A single z drifting up (an ambient yawn, or the yawn before a nap).
func puff() -> void:
	_wisps.append({ "age": 0.0, "life": 3.2, "x": 6.0 })


func is_showing_dream() -> bool:
	return _dream > 0.05


func _process(delta: float) -> void:
	_time += delta
	_sleep += (_sleep_target - _sleep) * (1.0 - exp(-1.6 * delta))
	# The bubble swells slowly in, and pops down a little quicker than it grew.
	var rate := 1.3 if _dream_target > _dream else 3.2
	_dream += (_dream_target - _dream) * (1.0 - exp(-rate * delta))
	_shared += (_shared_target - _shared) * (1.0 - exp(-1.1 * delta))
	for w in _wisps:
		w["age"] = float(w["age"]) + delta
	_wisps = _wisps.filter(func(w: Dictionary) -> bool: return float(w["age"]) < float(w["life"]))
	visible = _sleep > 0.01 or _dream > 0.01 or not _wisps.is_empty()
	if visible:
		queue_redraw()


func _draw() -> void:
	# Drifting z's: three in a stream, each a little bigger as it rises, while it sleeps.
	if _sleep > 0.02:
		for k in 3:
			var t := fposmod(_time * 0.22 + float(k) / 3.0, 1.0)
			var a := sin(t * PI) * _sleep * 0.9
			_draw_z(Vector2(8.0 + t * 12.0 + sin(_time * 0.8 + k) * 2.0, -22.0 - t * 30.0), 2.4 + 2.6 * t, a)
	for w in _wisps:
		var t := float(w["age"]) / float(w["life"])
		_draw_z(Vector2(float(w["x"]) + t * 8.0, -20.0 - t * 34.0), 2.6 + 2.2 * t, sin(t * PI) * 0.85)
	if _dream < 0.02:
		return
	var d := smoothstep(0.0, 1.0, _dream)
	var bob := Vector2(0.0, sin(_time * 0.9) * 1.6)
	var sh := smoothstep(0.0, 1.0, _shared)
	# a shared dream rides a little higher, between the dreamers, and grows by a third (the picture with it)
	var c := BUBBLE_AT + bob + (Vector2(2.0, -10.0) + _share_to) * sh
	# the little trail of thought-circles, appearing one after another (in a shared dream, leading off to its bubble)
	var head: Vector2 = TRAIL[0]
	var to_c := c - head
	var trail_r := to_c.length() - BUBBLE_R * (1.0 + 0.32 * sh) - 4.0
	for i in TRAIL.size():
		var f := clampf(d * 3.0 - float(i) * 0.7, 0.0, 1.0)
		if f > 0.0:
			var along := head + to_c.normalized() * maxf(0.0, trail_r) * (float(i) / float(TRAIL.size() - 1))
			var p: Vector2 = (TRAIL[i] as Vector2).lerp(along, sh)
			_disc(p + bob * 0.4, float(TRAIL_R[i]) * f, Color(1, 1, 1, 0.5 * f))
	if _trail_only and sh > 0.5:
		return
	var r := BUBBLE_R * d * (1.0 + 0.32 * sh) * (1.0 + 0.03 * sin(_time * 1.7))
	SoftGlow.draw(self, c, r * (1.7 + 0.4 * sh), Color(0.78, 0.82, 1.0, (0.22 + 0.16 * sh) * d), 1.0)
	draw_circle(c, r, Color(0.96, 0.95, 1.0, 0.62 * d), true, -1.0, true)
	if _picture != null:
		var sz := _picture.get_size() * Sewn.scale_of(_picture) * (r / BUBBLE_R)
		draw_picture(self, _picture, c, sz, Color(1, 1, 1, 0.92 * d))
	# a pale sheen on the upper left, and the rim (moon-silver, doubled, when shared)
	draw_arc(c, r - 1.0, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.85 * d), 1.6, true)
	draw_arc(c, r, 0.0, TAU, 40, Color(0.85, 0.88, 1.0, 0.8 * d).lerp(Color(0.95, 0.96, 1.0, 0.95 * d), sh), 1.2 + 0.6 * sh, true)
	if sh > 0.02:
		draw_arc(c, r + 3.0, 0.0, TAU, 44, Color(0.86, 0.90, 1.0, 0.35 * sh * d), 1.0, true)
	# motes turning slowly round the rim (twice as many, some of them stars, in a shared dream)
	var motes := 4 + int(round(4.0 * sh))
	for k in motes:
		var ang := _time * 0.35 + float(k) * TAU / float(motes)
		var mp := c + Vector2(cos(ang), sin(ang)) * (r + 4.0 + 2.0 * sh * sin(_time * 0.8 + k))
		if k % 2 == 1 and sh > 0.3:
			_star(mp, 1.8, Color(0.95, 0.96, 1.0, 0.85 * d * sh))
		else:
			draw_circle(mp, 1.1, Color(1, 1, 0.9, 0.75 * d), true, -1.0, true)


func _star(p: Vector2, s: float, col: Color) -> void:
	draw_line(p + Vector2(-s, 0), p + Vector2(s, 0), col, 1.0, true)
	draw_line(p + Vector2(0, -s), p + Vector2(0, s), col, 1.0, true)


func _disc(p: Vector2, r: float, col: Color) -> void:
	draw_circle(p, r, col, true, -1.0, true)
	draw_arc(p, r, 0.0, TAU, 14, Color(0.85, 0.88, 1.0, col.a * 0.9), 1.0, true)


## A "z": a top bar, a diagonal, a bottom bar, in the same flat language as the other emotes.
func _draw_z(p: Vector2, s: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var col := Color(0.92, 0.94, 1.0, alpha)
	var shade := Color(0.30, 0.34, 0.60, alpha * 0.8)
	var shade_pts := PackedVector2Array([p + Vector2(0, 0) + Vector2(-s + 1, -s + 1), p + Vector2(s + 1, -s + 1), p + Vector2(-s + 1, s + 1), p + Vector2(s + 1, s + 1)])
	var pts := PackedVector2Array([p + Vector2(-s, -s), p + Vector2(s, -s), p + Vector2(-s, s), p + Vector2(s, s)])
	draw_polyline(shade_pts, shade, 2.2, true)
	draw_polyline(pts, col, 1.6, true)
