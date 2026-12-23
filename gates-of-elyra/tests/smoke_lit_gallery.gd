extends SceneTree
## Headless smoke test for the Ruin's Gallery PAINTED BY LIGHT (LitRoom), in the real world: it shows only while you're in there, its
## lights follow the world's sconces, torches, Rite and carried flames, everyone in it (a friend too, in any of the five animals) is
## drawn its way, and walking out or switching it off puts every single thing back as it was.
##   godot --headless --path gates-of-elyra --script res://tests/smoke_lit_gallery.gd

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
	print("smoke_lit_gallery: ", "PASS" if _fails == 0 else "FAIL (%d)" % _fails)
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
	_ok(ru != null and ru.lit_room() == null, "the pixel Ruin is what you get by default")
	_ok(ru.lit_label() != "", "developer mode offers it here")
	ru.show_lit(true)
	var lit: LitRoom = ru.lit_room()
	you.position = Vector2(200, 460)
	pet.position = Vector2(230, 470)
	_pass(lit, 1.0)
	_ok(not lit.shown and _world._world_art.visible, "outside the Gallery nothing changes")
	pet.instruct_form("fox", 0)
	you.position = Vector2(700, 480)
	pet.position = Vector2(740, 490)
	_pass(lit, 0.05)
	_ok(not lit.shown, "going in dips to dark first")
	_pass(lit, 1.0)
	_ok(lit.shown and lit.visible and not _world._world_art.visible, "then the room is shown, and the pixels under it aren't drawn")
	_ok(you.has_meta("lit_body") and you.z_index > LitRoom.Z, "you're drawn its way, over it")
	_ok(pet.has_meta("lit_body"), "so is your companion")
	_ok((_world.get_node("DayTint") as CanvasModulate).color == Color.WHITE, "the pixel gloom isn't laid over it")
	for sp in ["wolf", "cat", "rabbit", "bird", "fox"]:
		pet.instruct_form(sp, 0)
		(pet.get_meta("lit_body") as LitFigure).pose_animal(9, 2, false, Vector2.ZERO, 0.0)
		_ok((pet.get_meta("lit_body") as LitFigure).who == pet.current_form_species(), "it follows your companion's shape (%s)" % pet.current_form_species())

	var coal: Array = _world.pickup_views().filter(func(v): return v.has_meta("lit_body"))
	_ok(coal.size() == 2, "the charcoal lying here is drawn its way (%d)" % coal.size())
	coal[0].set_taken(true, false)
	coal[0]._draw_state()
	_ok(not (coal[0].get_meta("lit_body") as Node2D).visible, "and is gone once it's taken")
	coal[0].set_taken(false, false)
	coal[0]._draw_state()

	var at := {}
	for i in 8:
		at[lit.data["lights"][i]["name"]] = i
	_ok(lit._now[at["gal_torch_a"]] == 1.0 and lit._now[at["ru_sc_gal_n"]] == 0.0, "torches burn, a cold sconce doesn't")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_gal_n", "left_ms": 10800000, "by": "x" })
	_pass(lit, 1.5)
	_ok(lit._now[at["ru_sc_gal_n"]] == 1.0, "one lit by anyone lights up")
	_net.emit_signal("world_event", "sconce", { "id": "ru_sc_gal_n", "left_ms": 60000, "by": "x" })
	_pass(lit, 1.5)
	_ok(absf(lit._now[at["ru_sc_gal_n"]] - 0.55) < 0.01, "and burns low at the end")
	ru._rite_until = ru.local_ms() + 60000
	_pass(lit, 1.5)
	_ok(lit._now[at["rite"]] == 1.0, "the Rite glows once it's walked")
	_ok(lit._flame.w < 0.05, "nobody carries a flame")
	ru._errand = { "sconce": ru._by_id["ru_sc_gal_sw"], "fire": { "pos": Vector2(1056, 204), "name": "the torch" }, "phase": "carry", "t": 0.0, "visit": true }
	_pass(lit, 1.0)
	_ok(lit._flame.w > 0.7, "your companion's flame lights the room")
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
		a.position = Vector2(200, 460)
	_pass(lit, 0.2)
	_ok(not friends[0].has_meta("lit_body") and friends[0].z_index == 0, "gone from the room, they're as they were")

	you.position = Vector2(1200, 100)
	_pass(lit, 1.0)
	_ok(not lit.shown and _world._world_art.visible and not you.has_meta("lit_body") and you.z_index == 0 and pet.z_index == 0, "walking out puts everything back")
	you.position = Vector2(700, 480)
	_pass(lit, 1.0)
	_ok(lit.shown, "and in again shows it")
	ru.show_lit(false)
	_ok(ru.lit_room() == null and _world._world_art.visible and not you.has_meta("lit_body") and not pet.has_meta("lit_body") and not coal[0].has_meta("lit_body") and coal[0].z_index == 0 and pet.z_index == 0, "switched off, it's the pixel Ruin again")


func _pass(lit: LitRoom, seconds: float) -> void:
	for n in ceili(seconds / 0.05):
		lit._process(0.05)


func _ok(good: bool, what: String) -> void:
	print("  ", "ok   " if good else "FAIL ", what)
	_fails += 0 if good else 1
