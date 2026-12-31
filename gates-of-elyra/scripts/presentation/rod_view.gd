class_name RodView
extends Node2D
## The fishing rod on a player, drawn on their avatar (a child node of the PlayerView, so it moves with
## them): slung across their back while they carry it, in their hand only while fishing; and while fishing
## the cast flying out, the line, the bobber bobbing on the water, the bite (it dips, ripples, and a "!"
## over your head), and a catch popping up out of the water. For YOUR avatar it also draws the timing ring
## round the bobber (FishingRing).
##
## Draw order: the rod, line and bobber sit at the avatar's own depth (z 0), so they're y-sorted with it
## and a tree you walk behind hides them too. The "!", the timing ring and the catch popping up are game
## feedback, so they're drawn on a small overlay (`_fx`, one z above the scenery) that nothing hides.
##
## Used for friends too (U-13): PresenceDirector feeds their relayed activity in through apply_remote, so a
## friend fishing beside you is seen casting, waiting and landing their catch. Pure presentation; what
## happens is decided elsewhere (FishingDirector for you, the friend's own game for them).

const CAST_SECONDS := 0.45
const POP_SECONDS := 1.6
const RING_RADIUS := 40.0
const BOBBER_WHITE := Color(0.97, 0.95, 0.90)
const LINE := Color(0.95, 0.95, 0.92, 0.75)

var key := RodStyle.STARTER      # which rod (RodStyle)
var _held := false
var _phase := ""            # "", "cast", "wait", "bite", "caught", "escaped"
var _bobber := Vector2.ZERO # in WORLD space (the water doesn't move with you)
var _cast_t := 1.0          # 0..1 through the cast's flight
var _ring: FishingRing = null
var _pop_t := -1.0          # seconds into a catch popping up, or -1
var _pop_color := Color.WHITE
var _pop_key := ""
var _pop_kind := ""
var _pop_from := Vector2.ZERO
var _friend := false        # a friend's rod (apply_remote), not yours
var _remote_n := -1         # the last catch number a friend's identity showed (so each pops once)
var _t := 0.0
var _pose := -1             # which way the avatar faced at the last draw (_pose_now), to redraw on a turn
var _fx: Node2D             # the overlay for the "!", the timing ring and the catch (drawn by _draw_fx)


func _ready() -> void:
	_fx = Node2D.new()
	_fx.name = "Fx"
	_fx.z_index = 1
	_fx.draw.connect(_draw_fx)
	add_child(_fx)


func _redraw() -> void:
	queue_redraw()
	if _fx != null:
		_fx.queue_redraw()


## Whether the rod is in hand at all.
func set_held(on: bool) -> void:
	if on != _held:
		_held = on
		if not on:
			clear_fishing()
			var parent := get_parent()
			if parent is PlayerView:
				(parent as PlayerView).set_holding(false)
		_redraw()


func is_held() -> bool:
	return _held


## Which rod it is (the colours and the shape follow).
func set_rod(rod_key: String) -> void:
	var k := rod_key if RodStyle.is_rod(rod_key) else RodStyle.STARTER
	if k != key:
		key = k
		_redraw()


## The night rod's firefly: lit while it's evening on the water.
func glows() -> bool:
	if not bool(RodStyle.look(key).get("firefly", false)) or not is_inside_tree():
		return false
	# (found by path: this script is compiled by tools that run before the autoloads have their names)
	var net := get_node_or_null("/root/Net")
	return net != null and WaterTools.is_evening(int(net.call("server_unix_ms")))


## Fishing at `bobber` (world space) in `phase`. Going from not fishing to fishing plays the cast.
func set_fishing(phase: String, bobber: Vector2) -> void:
	if _phase in ["", "escaped", "caught"] and phase in ["cast", "wait", "bite"]:
		_cast_t = 0.0
		sound("cast")
	elif phase == "bite" and _phase != "bite":
		# (the bell is for whoever's fish it is; a friend's is only a splash, or you'd reach for your own)
		sound("plip" if _friend else "bite", bobber)
	_phase = phase
	_bobber = bobber
	_redraw()


## One of the rod's sounds, from the rod or from out on the water; a friend's are softer than yours.
func sound(name: String, at: Variant = null) -> void:
	ActionSounds.play(self, name, at, ActionSounds.FRIEND_DB if _friend else 0.0)


## Reel the line in (nothing on the water any more).
func clear_fishing() -> void:
	if _phase in ["cast", "wait", "bite"]:
		sound("reel")
	_phase = ""
	_ring = null
	_redraw()


## The timing ring to draw round the bobber (yours only), or null.
func set_ring(ring: FishingRing) -> void:
	_ring = ring


## A catch comes up out of the water and rises over your head. `key` / `kind` say what it is (the server's
## item key and category: a fish, a rare fish, an old boot).
func show_catch(key: String, kind: String, color: Color) -> void:
	_pop_t = 0.0
	_pop_color = color
	_pop_key = key
	_pop_kind = kind
	_pop_from = _bobber
	sound("rare" if kind == "rare_fish" else ("oddment" if kind == "material" else "land"), _bobber)
	_phase = "caught"
	_ring = null


## A friend's relayed activity (their identity's `held` + `fishing`): mirror it.
func apply_remote(held: String, fishing: Variant) -> void:
	_friend = true
	set_rod(held)
	set_held(RodStyle.is_rod(held))
	if not (fishing is Dictionary) or not _held:
		clear_fishing()
		return
	var f: Dictionary = fishing
	var b: Variant = f.get("b")
	var bob := Vector2(float(b[0]), float(b[1])) if b is Array and (b as Array).size() == 2 else _bobber
	var ph := String(f.get("ph", ""))
	var n := int(f.get("n", 0))
	if ph == "caught":
		_bobber = bob
		if n != _remote_n and _remote_n >= 0:
			var c: Variant = f.get("c")
			var col := Color(float(c[0]), float(c[1]), float(c[2])) if c is Array and (c as Array).size() == 3 else Color(0.8, 0.84, 0.88)
			show_catch(String(f.get("k", "")), String(f.get("r", "fish")), col)
		_remote_n = n
	elif ph in ["cast", "wait", "bite"]:
		if _remote_n < 0:
			_remote_n = n
		set_fishing(ph, bob)
	else:
		if _remote_n < 0:
			_remote_n = n
		clear_fishing()


func _process(delta: float) -> void:
	_t += delta
	var busy := false
	if _cast_t < 1.0:
		_cast_t = minf(_cast_t + delta / CAST_SECONDS, 1.0)
		if _cast_t >= 1.0 and _phase in ["cast", "wait", "bite"]:
			sound("plip", _bobber)
		busy = true
	if _pop_t >= 0.0:
		_pop_t += delta
		if _pop_t >= POP_SECONDS:
			_pop_t = -1.0
			if _phase == "caught":
				_phase = ""
		busy = true
	var pose := _pose_now()
	if busy or _phase in ["cast", "wait", "bite"] or pose != _pose:
		_pose = pose
		_redraw()
	# In your hand it's behind you while you face away; on your back it's behind you unless you face away
	# (then your back, and the rod on it, faces us).
	show_behind_parent = (pose == 1) == _in_hand()
	self_modulate.a = 0.0 if _put_by() else 1.0
	# Both hands up on the rod while the line is out (the holder's sheet's holding pose).
	var parent := get_parent()
	if parent is PlayerView:
		(parent as PlayerView).set_holding(_held and _in_hand())


## Which way the avatar faces, bucketed the way its sprite is (down 0, up 1, right 2, left 3): the rod is
## only redrawn when this changes, not every frame.
func _pose_now() -> int:
	var f := _facing()
	if f.y < -0.5:
		return 1
	if absf(f.x) > 0.35:
		return 2 if f.x > 0.0 else 3
	return 0


## The rod comes off your back only to fish (and stays out while a catch comes up).
func _in_hand() -> bool:
	return _phase in ["cast", "wait", "bite", "caught"]


## Sat or lying down with no line out, it's off your back and out of sight.
func _put_by() -> bool:
	var parent := get_parent()
	return parent is PlayerView and (parent as PlayerView).hands_free() and not _in_hand()


func _facing() -> Vector2:
	var parent := get_parent()
	if parent is PlayerView:
		return (parent as PlayerView).faces()
	return Vector2.DOWN


func _draw() -> void:
	if not _held or has_meta("solid_body"):   # (in a garden in real 3D it's in their hand there: AntGarden)
		return
	if _in_hand():
		_draw_rod_and_line()
	else:
		_draw_on_back()


## The overlay: the "!" and the timing ring while something's biting, and a catch popping up.
func _draw_fx() -> void:
	if _held and _phase == "bite" and _cast_t >= 1.0:
		_draw_alert(_fx)
		if _ring != null and not _ring.is_over():
			_draw_ring(_fx, PerspectiveView.local_of(self, _bobber))
	if _pop_t >= 0.0:
		_draw_pop(_fx)


## The rod slung corner to corner across your back (the grip by one hip, the tip up past the other shoulder).
## From the front it's behind you, peeking out at the hip and over the shoulder; from the side it lies along
## your back, close in, so it never hangs off you in the air; from behind it lies across your back on a sash.
## Every point comes from the holder's own anchors (PlayerView.anchor_y: feet at 0, the hand by the hip, the
## shoulders, the top of the head), so it sits the same on short and tall bodies.
func _draw_on_back() -> void:
	var st := RodStyle.look(key)
	var hip := _anchor("hand", -9.0) + 2.0     # the grip, just under where the hand hangs
	var top := _anchor("top", -23.0) - 5.0 - 9.0 * (float(st["length"]) - 1.0)     # the tip, a little over the head
	var butt := Vector2(-6, hip)
	var tip := Vector2(9, top)
	match _pose:
		1:  # facing away: we see the back it's slung on
			butt = Vector2(6, hip)
			tip = Vector2(-9, top)
		2:  # facing right: the back is to the left, the rod lies along it
			butt = Vector2(-2, hip)
			tip = Vector2(-8, top)
		3:
			butt = Vector2(2, hip)
			tip = Vector2(8, top)
	var grip := butt.lerp(tip, 0.22)
	_cane(butt, tip, st, 0.4)
	draw_line(butt, grip, st["grip"], 2.0, true)
	draw_circle(butt.lerp(tip, 0.16) + (tip - butt).orthogonal().normalized() * 1.4, 1.1, Color(0.72, 0.74, 0.78))
	if _pose == 1:
		# the sash from one shoulder down to the rod, holding it on
		draw_line(Vector2(5, _anchor("shoulder", -10.0)), butt.lerp(tip, 0.45), Color(0.36, 0.26, 0.18), 1.0, true)


## The cane from butt to tip, bowed by the rod's `bend`, and the night rod's little light at its tip.
func _cane(butt: Vector2, tip: Vector2, st: Dictionary, share: float) -> void:
	var bend := float(st["bend"]) * share
	if bend <= 0.0:
		draw_line(butt, tip, st["cane"], float(st["width"]), true)
	else:
		var side := (tip - butt).orthogonal().normalized()
		if side.y > 0.0:
			side = -side
		var mid := butt.lerp(tip, 0.6) + side * bend
		var pts := PackedVector2Array()
		for k in 9:
			var u := float(k) / 8.0
			pts.append(butt.lerp(mid, u).lerp(mid.lerp(tip, u), u))
		draw_polyline(pts, st["cane"], float(st["width"]), true)
	if bool(st.get("firefly", false)):
		var lit := glows()
		if lit:
			draw_circle(tip, 3.2, Color(0.95, 1.0, 0.55, 0.3))
		draw_circle(tip, 1.2, Color(0.95, 1.0, 0.55) if lit else Color(0.6, 0.62, 0.42))


## One of the holder's anchors (PlayerView.anchor_y), or `fallback` held by something else.
func _anchor(name: String, fallback: float) -> float:
	var p := get_parent()
	return (p as PlayerView).anchor_y(name) if p is PlayerView else fallback


## The rod in your hands, held out toward the water, its tip raised (ROD_OUT along the way to the bobber,
## ROD_SIDE out to the side from the front or behind, ROD_UP up). Standing still while fishing, the holder is
## drawn in its holding pose, both hands up on the grip (PlayerView.grip); otherwise (walking off, a
## look with no holding pose) it's held low in one hand.
const ROD_OUT := 21.0
const ROD_SIDE := 15.0
const ROD_UP := 19.0

func _draw_rod_and_line() -> void:
	var f := _facing()
	var side_on := absf(f.x) > 0.35
	var side := signf(f.x) if side_on else 1.0
	var p := get_parent()
	var hand: Vector2 = (p as PlayerView).hand() if p is PlayerView else Vector2(5.0 * side, -9.0)
	var holding := p is PlayerView and (p as PlayerView).is_holding()
	if holding:
		hand = (p as PlayerView).grip()
	var fishing := _phase in ["cast", "wait", "bite"]
	var bob_local := PerspectiveView.local_of(self, _bobber)
	var out := Vector2(side, 0)
	if fishing and bob_local.distance_to(hand) > 1.0:
		out = (bob_local - hand).normalized()
	var st := RodStyle.look(key)
	var longer := float(st["length"])
	var tip: Vector2
	if side_on:
		out = Vector2(side, out.y * 0.4).normalized()   # out ahead, whatever the slant to the bobber
		tip = hand + (out * ROD_OUT + Vector2(0, -ROD_UP)) * longer
	else:
		# from the front or behind the rod points mostly toward or away from us: lean it out to the grip side
		tip = hand + (Vector2(ROD_SIDE, 0) + out * (ROD_OUT * 0.35) + Vector2(0, -ROD_UP)) * longer
	# the rod: a cane with a darker grip, its butt just behind the hands
	var back := hand + (hand - tip).normalized() * 4.0
	_cane(back, tip, st, 1.0)
	draw_line(back, hand + (tip - hand) * 0.18 / longer, st["grip"], 2.0, true)
	draw_circle(hand + (tip - hand) * 0.24 + (tip - hand).orthogonal().normalized() * 1.2, 1.0, Color(0.72, 0.74, 0.78))
	if holding and f.y >= -0.5:
		# the hands closed over the grip, one above the other (from behind, the body hides them)
		var skin := Color.html(String((p as PlayerView).look().get("skin", "#eec3a1")))
		var along := (tip - hand).normalized()
		for k in [-1.3, 1.3]:
			draw_circle(hand + along * k, 1.5, skin.darkened(0.45))
			draw_circle(hand + along * k, 1.0, skin)
	if not fishing:
		return
	# the line and the bobber
	var target := bob_local
	var bob := target
	if _cast_t < 1.0:
		var e := ease(_cast_t, 0.6)
		bob = tip.lerp(target, e) + Vector2(0, -26.0 * sin(PI * e))
	var dip := 0.0
	if _phase == "bite" and _cast_t >= 1.0:
		dip = 2.4 + 1.2 * sin(_t * 26.0)
	elif _cast_t >= 1.0:
		dip = 0.7 * sin(_t * 2.6)
	bob += Vector2(0, dip)
	var sag := Vector2(0, 8.0 if _cast_t >= 1.0 else 0.0)
	var mid := tip.lerp(bob, 0.5) + sag
	var pts := PackedVector2Array()
	for k in 9:
		var u := float(k) / 8.0
		pts.append(tip.lerp(mid, u).lerp(mid.lerp(bob, u), u))
	draw_polyline(pts, LINE, 0.8, true)
	if _cast_t >= 1.0:
		# rings on the water round the bobber; quick and many when something's biting
		var rate := 2.4 if _phase == "bite" else 0.6
		for k in 2:
			var ph := fposmod(_t * rate + float(k) * 0.5, 1.0)
			draw_arc(target + Vector2(0, 1.5), 3.0 + ph * 9.0, 0.0, TAU, 20, Color(0.9, 0.96, 1.0, 0.45 * (1.0 - ph)), 1.0, true)
	if glows():
		draw_circle(bob, 8.0, Color(0.95, 1.0, 0.55, 0.16))
		draw_circle(bob, 5.0, Color(0.95, 1.0, 0.55, 0.28))
	draw_circle(bob, 2.6, Color(0.95, 1.0, 0.55) if glows() else BOBBER_WHITE)
	draw_circle(bob + Vector2(0, 0.9), 2.0, st["float"])


## A "!" over your head: something's biting.
func _draw_alert(ci: CanvasItem) -> void:
	var p := Vector2(0, -34 + 1.5 * sin(_t * 10.0))
	ci.draw_circle(p, 5.5, Color(UiStyle.GEM_GOLD, 0.95))
	ci.draw_line(p + Vector2(0, -3), p + Vector2(0, 0.8), UiStyle.INK, 1.6)
	ci.draw_circle(p + Vector2(0, 2.6), 0.9, UiStyle.INK)


## The timing ring: a fixed target circle round the bobber, and a ring closing in on it that warms gold as
## it nears. Tap as they meet.
func _draw_ring(ci: CanvasItem, center: Vector2) -> void:
	var target_r := RING_RADIUS * FishingRing.target_scale()
	var warm := _ring.closeness()
	ci.draw_arc(center, target_r, 0.0, TAU, 32, Color(1.0, 0.98, 0.9, 0.85), 1.6, true)
	var r := RING_RADIUS * _ring.ring_scale()
	if r > 0.5:
		var col := Color(1.0, 0.98, 0.9).lerp(UiStyle.GEM_GOLD, warm)
		ci.draw_arc(center, r, 0.0, TAU, 40, Color(col, 0.55 + 0.45 * warm), 2.0 + warm, true)


## The catch rising out of the water to over your head, then fading.
func _draw_pop(ci: CanvasItem) -> void:
	var u := clampf(_pop_t / POP_SECONDS, 0.0, 1.0)
	var rise := ease(minf(u * 1.6, 1.0), 0.5)
	var from := PerspectiveView.local_of(self, _pop_from)
	var to := Vector2(0, -40)
	var p := from.lerp(to, rise) + Vector2(0, -14.0 * sin(PI * minf(u * 1.6, 1.0)))
	var alpha := 1.0 if u < 0.7 else 1.0 - (u - 0.7) / 0.3
	ItemIcon.draw(ci, _pop_key, _pop_kind, p, 25.0, _pop_color, alpha)
