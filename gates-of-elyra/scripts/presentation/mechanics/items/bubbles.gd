extends PlayItemDirector
## THE BUBBLE PIPE. Each Use blows a few bubbles that drift off on the breeze, wobbling, and pop. Your companion leaps for
## the low ones. Friends see the same bubbles (they're a function of who blew and which puff). Nothing is kept or used up.

const REACH := 130.0          # your companion goes after bubbles this near
const CATCH := 14.0
const LOOK_EVERY := 0.25

var _puffs: Array = []        # [Puff]
var _n := 0
var _cool := 0.0
var _look := 0.0
var _after: Variant = null    # { puff, i } the bubble it's after
var _attrs: Dictionary = {}


func always() -> bool:
	return true


func set_held(item: Dictionary) -> void:
	if not item.is_empty():
		_attrs = item.get("attrs", {}) if item.get("attrs", {}) is Dictionary else {}
	else:
		items.show_using({})


func ready_to(_item: Dictionary) -> Dictionary:
	return { "ready": _cool <= 0.0, "verb": "Blow" }


func steps_aside(_item: Dictionary) -> bool:
	return not kit.player.is_sitting()


func use(_item: Dictionary) -> void:
	if _cool > 0.0:
		return
	_cool = float(_attrs.get("gap_ms", 1200)) / 1000.0
	_n += 1
	var view := items.held_view()
	if view != null:
		view.play("lift")
	blow(kit.player, Net.local_id(), _n, kit.player.facing())
	items.using("bubble_pipe", "blow", kit.player.position + kit.player.facing() * 30.0, _n)


## A puff from `who`: the same seed on every screen, so the same bubbles.
func blow(who: Node2D, id: String, n: int, dir: Vector2) -> void:
	var p := Puff.new()
	p.name = "Bubbles"
	p.seed_v = hash("%s:%d" % [id, n])
	p.count = int(_attrs.get("bubbles", 6))
	p.dir = dir
	p.position = who.position + Vector2(dir.x * 8.0, 2.0)
	kit.scenery.add_child(p)
	_puffs.append(p)
	sound("play_blow", who, -14.0)


func on_peer(peer_id: String, avatar: Node2D, using: Dictionary) -> void:
	if String(using.get("k", "")) != "bubble_pipe" or String(using.get("ph", "")) != "blow":
		return
	var at: Variant = using.get("at")
	var dir := Vector2(0, 1)
	if at is Array:
		dir = (Vector2(float(at[0]), float(at[1])) - avatar.position).normalized()
	blow(avatar, peer_id, int(using.get("n", 0)), dir)


func update(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	for p in _puffs.duplicate():
		if not is_instance_valid(p):
			_puffs.erase(p)
	if _puffs.is_empty():
		if _after != null:
			_after = null
			release_companion()
		return
	var c := kit.companion
	if _after != null:
		var puff: Variant = _after["puff"]
		if not is_instance_valid(puff) or not (puff as Puff).alive(_after["i"]):
			_after = null
			release_companion()
			return
		var ground: Vector2 = (puff as Puff).ground(_after["i"])
		if c.position.distance_to(ground) < CATCH:
			(puff as Puff).pop(_after["i"])
			sound("play_pop", c, -10.0, randf_range(0.85, 1.2))
			c.delight_at(ground)
			c.hop()
			_after = null
			release_companion()
		elif not send_companion(ground, 120.0):
			_after = null
			release_companion()
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	if not companion_free() or randf() > 0.6:
		return
	var best := REACH
	for p in _puffs:
		var puff: Puff = p
		for i in puff.count:
			if puff.alive(i) and puff.age > 0.5:
				var d := c.position.distance_to(puff.ground(i))
				if d < best:
					best = d
					_after = { "puff": puff, "i": i }


## One puff's bubbles, drawn by one node. Lightly: rings and a glint.
class Puff extends Node2D:
	var seed_v := 0
	var count := 6
	var dir := Vector2.RIGHT
	var age := 0.0
	var _popped := {}       # i -> the age it popped

	func _ready() -> void:
		z_index = 25

	func alive(i: int) -> bool:
		return not _popped.has(i) and age < float(PlayRules.bubble(seed_v, i, 0.0, dir)["life"])

	## Where bubble `i` floats over, on the ground (it floats a little above it).
	func ground(i: int) -> Vector2:
		return position + (PlayRules.bubble(seed_v, i, age, dir)["at"] as Vector2)

	func pop(i: int) -> void:
		_popped[i] = age
		queue_redraw()

	func _process(delta: float) -> void:
		age += delta
		if age > 7.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for i in count:
			var b := PlayRules.bubble(seed_v, i, age, dir)
			var at: Vector2 = (b["at"] as Vector2) + Vector2(0, -16.0)
			var r: float = b["r"]
			var gone: float = float(_popped.get(i, b["life"]))
			if age >= gone:
				var u := (age - gone) / 0.25
				if u < 1.0:
					for k in 5:
						var d := Vector2.RIGHT.rotated(TAU * k / 5.0)
						draw_line(at + d * (r + u * 3.0), at + d * (r + 1.5 + u * 5.0), Color(0.9, 0.97, 1.0, 1.0 - u), 0.7)
				continue
			draw_circle(at, r, Color(0.7, 0.88, 1.0, 0.16))
			draw_arc(at, r, 0.0, TAU, 20, Color(0.85, 0.95, 1.0, 0.85), 0.7, true)
			draw_arc(at, r * 0.8, -0.4, 1.0, 8, Color(1.0, 0.75, 0.92, 0.7), 0.6, true)
			draw_circle(at + Vector2(-r * 0.35, -r * 0.35), maxf(0.6, r * 0.2), Color(1, 1, 1, 0.95))
