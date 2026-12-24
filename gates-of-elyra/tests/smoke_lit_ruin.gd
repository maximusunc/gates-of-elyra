extends SceneTree
## Headless smoke test for the Ruin PAINTED BY LIGHT (LitHalls), in the real world: every room comes up as you reach it, its lights follow
## the world's sconces, torches, wards, Rite and carried flames, the pieces that move are drawn where the world has them, everyone in it
## (a friend too, in any of the five animals) is drawn its way, and switching it off puts every single thing back as it was.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lit_ruin.gd

const ID := "world:the-ruin"
var _world: Node
var _net: Node
var _frames := 0
var _fails := 0
var _done := false


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		_net = root.get_node("/root/Net")
		_net.prime_world_spec(ID, WorldData.load_json("res://tests/world_fixtures/ruin.json"))
		router.current_world = ID
		router.arrival_portal_id = "ruin_entry"
		router.pending_transition = true
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		_net.emit_signal("world_spec_unchanged", ID)
		return false
	if _frames < 8 or _done:
		return _done
	_done = true
	_run()
	print("smoke_lit_ruin: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
	quit(1 if _fails > 0 else 0)
	return true


func _run() -> void:
	_net._my_id = "me"
	_net.emit_signal("world_event", "ruin", { "sconces": [], "burn_ms": 10800000, "lilies": [], "tally": { "n": 0, "two": 0 }, "rubbed": [] })
	var ru: Node = null
	for d in _world._kit_dirs:
		if d.has_method("show_lit"):
			ru = d
	var you: PlayerView = _world._player
	var pet: CompanionView = _world._companion
	_ok(ru != null and ru.lit_halls() != null, "it's what everyone gets")
	_ok(ru.lit_label() != "", "developer mode offers the pixel one here")
	var lit: LitHalls = ru.lit_halls()
	pet.instruct_form("fox", 0)
	you.position = Vector2(700, 480)
	pet.position = Vector2(740, 490)
	_ok(not lit.shown, "it waits in the dark for its pictures")
	_until(lit, "gallery")
	_pass(lit, 0.5)
	_ok(lit.shown and lit.visible and not _world._world_art.visible, "then the room is shown, and the pixels under it aren't drawn")
	_ok(you.has_meta("lit_body") and you.z_index == LitHalls.Z_WHO, "you're drawn its way, over it")
	_ok(pet.has_meta("lit_body"), "so is your companion")
	_ok((_world.get_node("DayTint") as CanvasModulate).color == Color.WHITE, "the pixel gloom isn't laid over it")
	var me := you.get_meta("lit_body") as LitFigure
	you._process(0.016)
	me._process(0.016)
	for n in 400:
		PlayerSheets._node.next()
	me._process(0.016)
	_ok(me.who == "you" and me._sheet != null and me._sheet.plan.size_name == you.sheet_size(), "in your own look, from a sheet that holds what your usual one does")
	_ok(me._shown == you.reflection_pose()["shown"], "doing what you're doing")
	for sp in ["wolf", "cat", "rabbit", "bird", "fox"]:
		pet.instruct_form(sp, 0)
		(pet.get_meta("lit_body") as LitFigure).pose_animal(9, 2, false, Vector2.ZERO, 0.0)
		_ok((pet.get_meta("lit_body") as LitFigure).who == pet.current_form_species(), "it follows your companion's shape (%s)" % pet.current_form_species())

	var coal: Array = _world.pickup_views().filter(func(v): return v.has_meta("lit_body"))
	_ok(coal.size() == 8, "the charcoal lying about is drawn its way (%d)" % coal.size())
	coal[0].set_taken(true, false)
	coal[0]._draw_state()
	_ok(not (coal[0].get_meta("lit_body") as Node2D).visible, "and is gone once it's taken")
	coal[0].set_taken(false, false)
	coal[0]._draw_state()

	var gal: LitRoom = lit.rooms["gallery"]
	_ok(gal.light_named("gal_torch_a") == 1.0 and gal.light_named("ru_sc_gal_n") == 0.0, "torches burn, a cold sconce doesn't")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_gal_n", "left_ms": 10800000, "by": "x" })
	_pass(lit, 1.5)
	_ok(gal.light_named("ru_sc_gal_n") == 1.0, "one lit by anyone lights up")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_gal_n", "left_ms": 60000, "by": "x" })
	_pass(lit, 1.5)
	_ok(absf(gal.light_named("ru_sc_gal_n") - 0.55) < 0.01, "and burns low at the end")
	ru._rite_until = ru.local_ms() + 60000
	_pass(lit, 1.5)
	_ok(gal.light_named("rite") == 1.0, "the Rite glows once it's walked")
	_ok(lit._flame.w < 0.05, "nobody carries a flame")
	ru._errand = { "sconce": ru._by_id["ru_sc_gal_sw"], "fire": { "pos": Vector2(1056, 204), "name": "the torch" }, "phase": "carry", "t": 0.0, "visit": true }
	_pass(lit, 1.0)
	_ok(lit._flame.w > 0.7 and gal.flame.w > 0.7, "your companion's flame lights the room")
	ru._errand = {}
	_pass(lit, 1.0)

	_net.emit_signal("peer_joined", "f")
	_net.emit_signal("identity_received", "f", { "look": { "top_color": "#2f7f78" }, "companion_form": { "species": "wolf", "variant": 2 }, "carry": "flame" })
	_net.emit_signal("state_received", "f", { "p": Vector2(900, 460), "pf": Vector2.RIGHT, "c": Vector2(930, 470), "cl": Vector2.LEFT })
	var pd = _world._presence_dir
	for n in 40:
		pd._process(0.05)
	var friends: Array = pd.remote_actors()
	_pass(lit, 0.5)
	_ok(friends.size() == 2 and friends[0].has_meta("lit_body") and friends[1].has_meta("lit_body"), "a friend and their companion are drawn its way")
	_ok(lit._flame.w > 0.7, "and the flame theirs carries lights it too")
	for a in friends:
		a.position = Vector2(900, 110)
	_pass(lit, 0.2)
	_ok((friends[0].get_meta("lit_body") as LitFigure)._body.modulate.a < 0.05, "gone behind the back wall into the next room, they're hidden by it")
	for a in friends:
		a.position = Vector2(-900, -100)
	_pass(lit, 0.2)
	_ok(not friends[0].has_meta("lit_body") and friends[0].z_index == 0, "far off, they're as they were")

	_doorways(lit, you, pet)

	# every room, on foot
	for r: LitRoom in lit.rooms.values():
		you.position = r.area.get_center()
		pet.position = you.position + Vector2(40, 10)
		_until(lit, r.id)
		_ok(lit.focus == r and r.state == LitRoom.HERE and r.visible, "%s comes up when you're in it" % r.id)
	var far: LitRoom = lit.rooms["sanctum"]
	_ok(far.state == LitRoom.FAR and far.get_child_count() == 0 or far.get_children().all(func(c): return c.is_queued_for_deletion()), "a room far behind you lets its pictures go")
	_ok(lit.focus.id == "wood_e", "the last of them is the wood's east side")

	# the wards' pieces
	you.position = Vector2(400, 460)
	pet.position = Vector2(360, 470)
	_until(lit, "threshold")
	_pass(lit, 0.2)
	var door := _bit(lit, "door_threshold")
	_ok(door != null and (door.get_parent() as Node2D).position == Vector2(480, 512) and door._body.position.y == 0.0, "the ward's door stands in its passage")
	_ok(_bit(lit, "plate") == null, "its buried plate isn't given away")
	_net.emit_signal("ward_state_received", [{ "id": "threshold_gate", "found": true, "open": true }])
	_pass(lit, 0.2)
	ru._sinks[ru._sinks.keys()[0]] = 0.5
	for k in ru._sinks:
		ru._sinks[k] = 1.0
	_pass(lit, 0.1)
	_ok(_bit(lit, "plate") != null, "found, the plate is there")
	_ok(door._body.position.y > 25.0 and (door.get_parent() as Node2D).z_index == LitHalls.Z_FLAT, "open, the door has gone down into the floor, to be walked over")
	you.position = Vector2(-60, -700)
	_until(lit, "cistern")
	var cis: LitRoom = lit.rooms["cistern"]
	_pass(lit, 1.0)
	_ok(cis.light_named("brazier") == 0.0 and cis.light_named("sky") < 0.5, "the Cistern is dark")
	_net.emit_signal("ward_state_received", [{ "id": "cistern_light", "found": true, "open": true }])
	_pass(lit, 1.5)
	_ok(cis.light_named("brazier") == 1.0 and cis.light_named("sky") == 1.0, "until its brazier burns")
	you.position = Vector2(-900, -760)
	_until(lit, "grove")
	_pass(lit, 0.1)
	_ok((lit.rooms["grove"] as LitRoom).beam.w > 0.5 and _bit(lit, "lily") != null, "the light moves round the Grove, and its lilies are there")

	ru.show_lit(false)
	_ok(ru.lit_halls() == null and _world._world_art.visible and not you.has_meta("lit_body") and not pet.has_meta("lit_body") and not coal[0].has_meta("lit_body") and coal[0].z_index == 0
		and you.z_index == 0 and pet.z_index == 0, "switched off, it's the pixel Ruin again")
	var stray := 0
	for n in _world._scenery.get_children():
		stray += int(n is PortalView and n.z_index >= LitHalls.Z) + int(String(n.name).begins_with("LitPiece") and not n.is_queued_for_deletion())
	_ok(stray == 0, "with nothing left over")


## Through a doorway and back, a few steps at a time: nothing may blink, dim or change all at once.
func _doorways(lit: LitHalls, you: Node2D, pet: Node2D) -> void:
	for walk in [["gallery", "warren", Vector2(1200, 260), Vector2(1200, 60)], ["threshold", "gallery", Vector2(400, 464), Vector2(560, 464)], ["entrance", "wood", Vector2(0, 1040), Vector2(0, 1200)]]:
		var a: LitRoom = lit.rooms[walk[0]]
		var b: LitRoom = lit.rooms[walk[1]]
		you.position = walk[2]
		pet.position = you.position + Vector2(20, 10)
		_until(lit, a.id)
		for n in 400:
			lit._process(0.05)
			if b.state == LitRoom.HERE and b.open >= 1.0:
				break
			OS.delay_msec(4)
		_ok(a.stand == 1.0 and b.stand == 0.0 and b.open >= 1.0, "from %s, %s is all there already" % [a.id, b.id])
		var dimmest := 1.0
		var jump := 0.0
		var level_jump := 0.0
		var was := 0.0
		var lit_was := 0.0
		var steps := 60
		for n in steps * 2 + 1:
			var t := 1.0 - absf(float(n) / steps - 1.0)
			you.position = (walk[2] as Vector2).lerp(walk[3], t)
			lit._process(0.016)
			dimmest = minf(dimmest, minf(a.open, b.open))
			if n > 0:
				jump = maxf(jump, absf(b.stand - was))
			was = b.stand
			# how much of the light on you is the far room's
			var m := (you.get_meta("lit_body") as LitFigure).mat
			var also := float(m.get_shader_parameter("also")) if m.get_shader_parameter("also") != null else 0.0
			var far := 1.0 - also if lit.focus == b else also
			if n > 0:
				level_jump = maxf(level_jump, absf(far - lit_was))
			lit_was = far
			if n == steps:
				_ok(lit.focus == b and b.stand == 1.0 and a.stand == 0.0, "%s's wall has gone and %s's stands, once you're in it" % [a.id, b.id])
		_ok(dimmest >= 1.0, "neither ever dims on the way there and back")
		_ok(jump < 0.13 and level_jump < 0.13, "the walls and the light on you change a little at a step (%.2f, %.2f)" % [jump, level_jump])
		_ok(lit.focus == a and a.stand == 1.0, "and back in %s it's as it was" % a.id)
	var gal: LitRoom = lit.rooms["gallery"]
	you.position = Vector2(1200, 0)
	_until(lit, "warren")
	_pass(lit, 0.2)
	_ok(gal._flames.all(func(f: Array) -> bool: return not (lit.rooms["warren"] as LitRoom).view.grow(-12.0).has_point(f[3]) or not (f[0] as ColorRect).visible), "no flame hangs in the air where the wall it was on has gone")


func _bit(lit: LitHalls, sheet: String) -> LitFigure:
	for f in lit._bits.values():
		if (f as LitFigure).who == sheet:
			return f
	return null


## Walk on in place until that room is up (its pictures come a file at a time).
func _until(lit: LitHalls, room: String) -> void:
	for n in 400:
		lit._process(0.05)
		if lit.focus != null and lit.focus.id == room and lit.focus.open >= 1.0:
			return
		OS.delay_msec(4)


func _pass(lit: LitHalls, seconds: float) -> void:
	for n in ceili(seconds / 0.05):
		lit._process(0.05)


func _ok(good: bool, what: String) -> void:
	print("  ", "ok   " if good else "FAIL ", what)
	_fails += 0 if good else 1
