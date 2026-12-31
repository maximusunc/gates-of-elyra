extends ItemDirector
## THE LITTLE SPADE (docs/shops-kit.md): there are things buried, in today's spots (LandSpots: the same for everyone), and your
## companion is the only guide. With the spade in your hand its nose turns toward one nearby, more eagerly the nearer you get,
## and at the spot it goes over and scratches. Then three unhurried strokes. Digging anywhere else is fine too: a hole, and it
## fills itself back in. The server decides what comes up (Server.Items.Spade).

const LOOK := 0.3

var _cfg: Dictionary = {}
var _world: Dictionary = {}          # LandSpots.spade_world ({} where the spade is off)
var _done: Dictionary = {}           # "day:cx:cy" -> true (already had it, or nothing there for us)
var _held := false
var _spot: Variant = null            # Vector2: the nearest buried one in smelling distance
var _spot_key := ""
var _look := 0.0
var _peek := 0.0
var _send := 0.0                     # s until your companion may be asked over again
var _strokes := 0
var _wait := 0.0
var _at := Vector2.ZERO
var _stand := Vector2.ZERO
var _digs := 0
var _empties := 0
var _peer_n: Dictionary = {}


func item_setup(k: WorldKit, all: ItemsDirector) -> void:
	super(k, all)
	_cfg = WorldData.load_json(LandSpots.DATA)
	Net.item_event.connect(_on_event)


func configure(data: Dictionary) -> void:
	_world = LandSpots.spade_world(_cfg, data)


func set_held(item: Dictionary) -> void:
	_held = not item.is_empty()
	_strokes = 0
	_spot = null
	_send = 0.0
	_look = 0.0


## The buried spot nearest you that you haven't had, within smelling distance: [Vector2 or null, its key].
func nearest_spot() -> Array:
	var best: Variant = null
	var key := ""
	if _world.is_empty():
		return [best, key]
	var c: Dictionary = _cfg["spade"]
	var p := kit.player.position
	var near := float(c["smell"])
	var cell := float(c["cell"])
	var day := kit.today()
	var hx := floori(p.x / cell)
	var hy := floori(p.y / cell)
	for cx in range(hx - 1, hx + 2):
		for cy in range(hy - 1, hy + 2):
			var k := "%d:%d:%d" % [day, cx, cy]
			if _done.has(k):
				continue
			var at := LandSpots.buried(_cfg, _world, day, cx, cy)
			if at.is_empty():
				continue
			var d := p.distance_to(Vector2(at[0], at[1]))
			if d <= near:
				near = d
				best = Vector2(at[0], at[1])
				key = k
	return [best, key]


func update(delta: float) -> void:
	if not _held:
		return
	if _strokes > 0:
		_dig_on(delta)
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		var n := nearest_spot()
		_spot = n[0]
		_spot_key = n[1]
	_guide(delta)


# Warmer, colder: all in how your companion carries itself.
func _guide(delta: float) -> void:
	var pal := kit.companion
	if _spot == null or pal == null or not pal.is_met():
		return
	var c: Dictionary = _cfg["spade"]
	var at: Vector2 = _spot
	var d := kit.player.position.distance_to(at)
	var warm := clampf(1.0 - d / float(c["smell"]), 0.0, 1.0)
	pal.listen_toward(at, 0.25 + 0.75 * warm)
	# close by, it goes over, and stays about the spot while you do
	_send -= delta
	if d < float(c["scratch"]) * 2.0 and _send <= 0.0 and pal.position.distance_to(at) > 14.0:
		_send = 1.5
		pal.issue_command("visit", at)
	_peek -= delta
	if _peek <= 0.0:
		var there := pal.position.distance_to(at) < 16.0
		_peek = 1.6 if there else lerpf(3.6, 1.1, warm)
		if there:
			pal.show_act("scratch")
		else:
			pal.glance_toward(at)


func ready_to(_item: Dictionary) -> Dictionary:
	if _world.is_empty():
		return { "ready": false, "verb": "Not here" }
	return { "ready": true, "verb": "Dig" }


func busy() -> bool:
	return _strokes > 0


func steps_aside(_item: Dictionary) -> bool:
	# (anywhere can be dug, so a seat or a shop keeps the button unless there's really something here)
	return _spot == null or kit.player.position.distance_to(_spot) > float(_cfg["spade"]["reach"])


func use(_item: Dictionary) -> void:
	if _strokes > 0:
		return
	if _world.is_empty():
		kit.hint("The ground here isn't for digging.")
		return
	var n := nearest_spot()
	_spot = n[0]
	_spot_key = n[1]
	_stand = kit.player.position
	_at = _stand + kit.player.facing() * 13.0
	if _spot != null and _stand.distance_to(_spot) <= float(_cfg["spade"]["reach"]):
		_at = _spot
		kit.player.look_toward(_at - _stand)
	_strokes = int(_cfg["spade"]["strokes"])
	_wait = 0.0
	_digs += 1
	items.using("spade", "dig", _at, _digs)


func _dig_on(delta: float) -> void:
	if kit.player.position.distance_to(_stand) > 12.0:
		_strokes = 0      # you walked off: no matter
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = float(_cfg["spade"]["stroke_s"])
	_strokes -= 1
	var view := items.held_view()
	if view != null:
		view.play("poke")
	LandFx.puff(kit.scenery, _at, Color(0.58, 0.42, 0.28), 7, 75.0)
	ActionSounds.play(kit.scenery, "dig", _at)
	if kit.companion != null and kit.companion.is_met():
		kit.companion.glance_toward(_at)
	if _strokes == 0:
		LandFx.hole(kit.scenery, _at, float(_cfg["spade"]["fill_s"]))
		Net.send_item("spade", "dig", {})


func on_peer(peer_id: String, avatar: Node2D, u: Dictionary) -> void:
	if String(u.get("k", "")) != "spade" or int(u.get("n", 0)) == int(_peer_n.get(peer_id, -1)):
		return
	_peer_n[peer_id] = int(u.get("n", 0))
	var view := items.view_of(avatar)
	if view != null:
		view.play("poke")
	var a: Variant = u.get("at")
	if a is Array and (a as Array).size() == 2:
		var at := WorldData.to_vec2(a)
		if kit.player.position.distance_to(at) < 480.0:
			LandFx.puff(kit.scenery, at, Color(0.58, 0.42, 0.28), 7, 75.0)
			ActionSounds.play(kit.scenery, "dig", at, ActionSounds.FRIEND_DB)
			LandFx.hole(kit.scenery, at, float(_cfg["spade"]["fill_s"]))


func _on_event(use_name: String, event: String, p: Dictionary) -> void:
	if use_name != "spade":
		return
	if String(p.get("spot", "")) != "":
		_done[String(p["spot"])] = true
		_spot = null
		_look = 0.0
	match event:
		"dug":
			for k in p.get("spots", []):
				_done[String(k)] = true
		"found":
			var n := int(p.get("n", 1))
			kit.hint("You dug up: %s%s." % [String(p.get("name", "something")), " x%d" % n if n > 1 else ""])
			LandFx.puff(kit.scenery, _at, Color(1.0, 0.94, 0.7), 8, 90.0)
			if kit.companion != null and kit.companion.is_met():
				kit.companion.delight_at(_at)
		"empty":
			# Kindly, and no more than now and then.
			_empties += 1
			if _empties % 4 == 1:
				kit.hint("Just soil, and a worm with things to do.")
		"enough":
			kit.hint("That's plenty for one day.")
