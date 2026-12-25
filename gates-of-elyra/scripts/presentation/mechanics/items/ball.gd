extends PlayItemDirector
## THE FELT BALL (server: Server.Items.Ball). Use throws it the way you're facing, a tap throws it where you tapped. Your
## companion goes after it, if it isn't busy with something you asked of it, and brings it back to your feet: a bird takes
## it out of the air, a cat keeps it to itself a while first. Thrown near a friend, their companion may get there first,
## and brings it to you all the same. Nothing is ever lost: left alone, it hops back to you by itself.

const FLIGHT := 0.8          # s in the air
const COME_BACK := 5.0       # s it lies unclaimed before it hops home
const GIVE_UP := 25.0        # s anything may take before it hops home regardless
const FRIEND_NEAR := 160.0   # a friend's throw that lands this near you is one your companion may chase
const RUN := 130.0
const FLY := 190.0
const CAT_KEEPS := Vector2(2.5, 5.0)

var _balls := {}             # "owner:n" -> Ball
var _n := 0
var _mine := ""              # the key of my ball that's out, or ""
var _chase := ""             # the key of the ball my companion is after or carrying
var _react := 0.0            # s before it sets off
var _keep := 0.0             # s a cat holds on to it


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	Net.item_event.connect(_on_event)


func always() -> bool:
	return true


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": _mine == "", "verb": "Throw" if _mine == "" else "It's out" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(_item: Dictionary) -> void:
	throw(null)


func on_tap(world: Vector2) -> bool:
	if _mine != "":
		return false
	throw(world)
	return true


## Throw it: at `tap`, or (null) the way you face.
func throw(tap: Variant) -> void:
	if _mine != "":
		return
	var from := kit.player.position
	var attrs: Dictionary = _attrs
	var to := PlayRules.landing(from, kit.player.facing(), tap, float(attrs.get("throw", 170)), float(attrs.get("reach", 240)))
	to = _open_spot(from, to)
	kit.player.look_toward(to - from)
	var view := items.held_view()
	if view != null:
		view.play("swing")
	_n += 1
	var key := "%s:%d" % [Net.local_id(), _n]
	_make(key, Net.local_id(), from, to)
	_mine = key
	Net.send_item("ball", "throw", { "n": _n, "to": [snappedf(to.x, 0.5), snappedf(to.y, 0.5)] })
	kit.companion.glance_toward(to)
	_maybe_chase(_mine)


var _attrs: Dictionary = {}


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}


## Where it can come down: short of anything solid (walls, trunks) and inside the world.
func _open_spot(from: Vector2, to: Vector2) -> Vector2:
	var p := to
	for i in 8:
		if not _blocked(p):
			return p
		p = from.lerp(to, 1.0 - float(i + 1) / 8.0)
	return from


func _blocked(p: Vector2) -> bool:
	var c := kit.companion
	var solids: Array = c.get("_solids")
	return Solids.resolve(p, 6.0, solids, c.get("_bounds"), float(c.get("_margin"))).distance_to(p) > 1.0


func _make(key: String, owner: String, from: Vector2, to: Vector2) -> void:
	_drop_ball(key)
	var b := Ball.new()
	b.name = "Ball"
	b.owner_id = owner
	b.from = from
	b.to = to
	b.position = from
	kit.scenery.add_child(b)
	_balls[key] = b


func _drop_ball(key: String) -> void:
	var b: Variant = _balls.get(key)
	if is_instance_valid(b):
		(b as Node).queue_free()
	_balls.erase(key)
	if _mine == key:
		_mine = ""
	if _chase == key:
		_chase = ""
		release_companion()


## Set my companion after it, if it has nothing better to do and isn't already after one.
func _maybe_chase(key: String) -> void:
	var b: Ball = _balls.get(key)
	if b == null or _chase != "" or not companion_free():
		return
	if b.owner_id != Net.local_id() and kit.player.position.distance_to(b.to) > FRIEND_NEAR:
		return
	_chase = key
	_react = 0.25 if b.owner_id == Net.local_id() else 0.45
	_keep = 0.0


func _owner_feet(owner: String) -> Variant:
	if owner == Net.local_id():
		return kit.player.position
	var a: Node2D = kit.presence.peer_avatar(owner) if kit.presence != null else null
	return a.position if a != null else null


func update(delta: float) -> void:
	var view := items.held_view()
	if view != null and view.key == "ball":
		view.visible = _mine == ""
	for key in _balls.keys():
		var b: Ball = _balls[key]
		if not is_instance_valid(b):
			_balls.erase(key)
			continue
		b.age += delta
		match b.phase:
			"fly":
				var u := b.age / FLIGHT
				b.position = b.from.lerp(b.to, minf(u, 1.0))
				b.lift(PlayRules.ball_height(u))
				if u >= 1.0 and not b.thumped:
					b.thumped = true
					sound("play_thump", b, -12.0)
				if u >= 1.45:
					b.phase = "lie"
					b.since = 0.0
			"lie":
				b.since += delta
				if b.owner_id == Net.local_id() and b.since > COME_BACK and _chase != key:
					_come_home(b)
			"back":
				b.since += delta
				var feet: Variant = _owner_feet(b.owner_id)
				var u2 := b.since / 0.7
				if u2 >= 1.0 or not (feet is Vector2):
					_drop_ball(key)
					continue
				b.position = b.from.lerp(feet, u2)
				b.lift(PlayRules.ball_height(u2 * 0.99) * 0.6)
			"carried":
				var who: Variant = b.carrier
				if not is_instance_valid(who):
					_come_home(b)
				else:
					var look: Vector2 = who.look_dir()
					b.position = who.position + Vector2(look.x * 8.0, maxf(look.y, 0.0) * 2.0 + 0.5)
					b.lift(-float((who as CompanionView).anchor("middle").y) * 0.8)
		if b.phase != "fly" and b.age > GIVE_UP:
			_come_home(b)
		# (it may come free a moment later: still after it, unless you've asked something else of it)
		if _chase == "" and not b.left and (b.phase == "fly" or b.phase == "lie"):
			_maybe_chase(key)
	if _chase != "":
		_fetch(delta)


## It hops back to its owner's feet and into their bag.
func _come_home(b: Ball) -> void:
	if b.phase == "back":
		return
	b.phase = "back"
	b.since = 0.0
	b.from = b.position
	b.age = 0.0


func _fetch(delta: float) -> void:
	var key := _chase
	var b: Ball = _balls.get(key)
	if b == null:
		_chase = ""
		release_companion()
		return
	if not companion_ours() or kit.companion.is_resting() or kit.companion.is_perched():
		# You've asked something else of it: the ball waits, then hops home by itself.
		b.left = true
		_chase = ""
		release_companion()
		if b.phase == "carried":
			b.phase = "lie"
			b.since = 0.0
			b.lift(0.0)
		return
	if _react > 0.0:
		_react -= delta
		return
	var c := kit.companion
	var species := c.current_form_species()
	if b.phase != "carried":
		if b.phase == "back":
			_chase = ""
			release_companion()
			return
		var bird := species == "bird"
		var aim: Vector2 = b.to
		if bird and b.phase == "fly":
			aim = b.from.lerp(b.to, clampf(b.age / FLIGHT + 0.25, 0.0, 1.0))
		send_companion(aim, FLY if bird else RUN)
		if c.position.distance_to(b.position) < (18.0 if bird else 12.0) and (b.phase == "lie" or bird):
			_take(b, c)
			Net.send_item("ball", "grab", { "by": b.owner_id, "n": _number(key) })
			_keep = randf_range(CAT_KEEPS.x, CAT_KEEPS.y) if species == "cat" else 0.0
			if species == "cat":
				kit.hint("Your companion has the ball now. It will think about it.")
		return
	# bringing it back
	var feet: Variant = _owner_feet(b.owner_id)
	if not (feet is Vector2):
		_chase = ""
		release_companion()
		_come_home(b)
		return
	if _keep > 0.0:
		_keep -= delta
		send_companion(c.position, 0.0, true)
		return
	var spot: Vector2 = feet
	spot += (c.position - spot).normalized() * 17.0
	if c.position.distance_to(spot) > 8.0 and c.position.distance_to(feet) > 22.0:
		send_companion(spot, RUN)
		return
	_chase = ""
	release_companion()
	c.delight_at(feet)
	if b.owner_id != Net.local_id():
		Net.send_item("ball", "drop", { "by": b.owner_id, "n": _number(key) })
	b.position = c.position.lerp(feet, 0.5)
	_come_home(b)


func _take(b: Ball, who: Node2D) -> void:
	b.phase = "carried"
	b.carrier = who
	sound("play_thump", who, -16.0, 1.5)


func _number(key: String) -> int:
	return int(key.get_slice(":", 1))


func _on_event(use_name: String, event: String, payload: Dictionary) -> void:
	if use_name != "ball":
		return
	var by := String(payload.get("by", ""))
	var key := "%s:%d" % [by, int(payload.get("n", 0))]
	match event:
		"throw":
			var f: Variant = payload.get("from")
			var t: Variant = payload.get("to")
			if f is Array and t is Array:
				_make(key, by, Vector2(float(f[0]), float(f[1])), Vector2(float(t[0]), float(t[1])))
				_maybe_chase(key)
		"grab":
			var who := String(payload.get("who", ""))
			var b: Ball = _balls.get(key)
			if who == Net.local_id() or b == null:
				return
			if _chase == key:
				_chase = ""
				release_companion()
				kit.companion.glance_toward(b.position)
			var carrier: Node2D = kit.presence.peer_companion(who) if kit.presence != null else null
			if carrier != null:
				_take(b, carrier)
			else:
				b.phase = "lie"
				b.visible = false
				b.since = -GIVE_UP
		"gone":
			if _chase == key:
				_chase = ""
				release_companion()
		"dropped":
			var b: Ball = _balls.get(key)
			if b != null and b.phase != "back":
				b.visible = true
				_come_home(b)
		"refused":
			if _mine == "%s:%d" % [Net.local_id(), int(payload.get("n", 0))]:
				_drop_ball(_mine)


## The ball on the ground (its node stands on the spot under it, so it sorts with everything else), lifted to draw.
class Ball extends Node2D:
	const TEX := "res://assets/sprites/items/held/ball.png"
	var owner_id := ""
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var phase := "fly"
	var age := 0.0
	var since := 0.0
	var thumped := false
	var carrier: Node2D = null
	var left := false          # your companion was called off it
	var _up := 0.0
	var _spin := 0.0
	var _tex: Texture2D

	func _ready() -> void:
		_tex = load(TEX)
		set_meta("understory", true)

	func lift(h: float) -> void:
		if absf(h - _up) > 0.05 or phase == "fly":
			_up = h
			_spin = age * 9.0 if phase == "fly" else 0.0
			queue_redraw()

	func _draw() -> void:
		if phase != "carried":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.25))
		draw_set_transform(Vector2(0, -_up - 2.5), _spin)
		var sz := _tex.get_size() * 0.5
		draw_texture_rect(_tex, Rect2(-sz * 0.5, sz), false)
