extends SceneTree
## Headless smoke test for NOCTHOLLOW, the night planet. Points WorldRouter at it as if we'd just come
## through the Vale's Gateway, loads the real World scene from the test fixture, and checks the things
## that make it another planet rather than a re-dressed meadow:
##   * the world is ALWAYS AGLOW (GlowGround, GlowWood): its growths are dressed in its own pictures, plants grow
##     between them, and our player + companion are lit by what's round them;
##   * STILLNESS: you and a friend stand still and it's bright; they walk about beside you and it dims, they stop and
##     it comes back; you walk and it goes dark round you. A touched bloom blazes all the same;
##   * its native creatures spawn, are examinable (reading their lore), and are NOT companion forms;
##   * touching a glow-plant flares it;
##   * it gets home to the Gateway like any catalog world.
## Run on its own:
##   godot --headless --path gates-of-elyra --fixed-fps 60 --script res://tests/smoke_nocthollow.gd

const NOCTHOLLOW_ID := "66666666-6666-6666-6666-666666666666"
const NATIVE := ["lumejelly", "glimmerhop", "stiltwhisk", "driftray", "lanternsnail"]

var _world: Node
var _frames := 0
var _fails := 0
var _was := 0.0
var _wood: Node
var _bloom: Dictionary = {}
const HERE := Vector2(-450, -196)


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		# Server-less: prime Net's cache from the fixture (a copy of server/priv/world_seeds/nocthollow.json,
		# both written by tools/gen_nocthollow_world.py) so the controller builds it as from a cached spec.
		net.prime_world_spec(NOCTHOLLOW_ID, WorldData.load_json("res://tests/world_fixtures/nocthollow.json"))
		router.current_world = NOCTHOLLOW_ID
		router.arrival_portal_id = ""
		var scene: PackedScene = load("res://scenes/world.tscn")
		_world = scene.instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", NOCTHOLLOW_ID)
		return false
	if _frames < 8:
		return false
	if _frames > 8:
		return _stillness()

	var fails := 0

	# The world re-skinned itself: night ground from its own palette, not the meadow green.
	var ground: Color = _world._style.color("ground_top")
	fails += _check(ground.v < 0.25, "the ground is night-dark (v=%.2f)" % ground.v)
	fails += _check(not _world._style.actor_look().is_empty(), "the world carries an actor_look")

	# Glowing growths of several kinds stand in the y-sorted scenery.
	var trees := 0
	var glowing := 0
	for c in _world._scenery.get_children():
		if c is TreeView:
			trees += 1
			if c.tex is AtlasTexture and c.material == _world._world_art.glow_ground().material_for("thing"):
				glowing += 1
	fails += _check(trees > 300, "the world is thick with growths (%d)" % trees)
	fails += _check(glowing == trees, "every growth is in its own light (%d of %d)" % [glowing, trees])

	# Our pair wears the planet's light: a palette-shift material and an aura behind each.
	fails += _check(_world._player.material is ShaderMaterial, "the player wears the planet's palette shift")
	fails += _check(_world._companion.material is ShaderMaterial, "the companion wears the planet's palette shift")
	fails += _check(_world._player.material == _world._world_art.glow_ground().material_for("people"), "the player is lit by what's round them")
	var portal: Node = _world._scenery.get_children().filter(func(c: Node) -> bool: return c is PortalView)[0]
	fails += _check(portal._frame_tex != null and portal._frame_tex.resource_path.contains("glow/"), "the way home is grown, not built")

	# The companion stays a familiar animal: no native creature is in the form pool.
	var native_forms := 0
	for f in PalView.available_forms():
		if NATIVE.has(String(f["species"])):
			native_forms += 1
	fails += _check(native_forms == 0, "no native creature is a companion form")
	fails += _check(not PalView.available_forms().is_empty(), "the familiar animal forms are still there")

	# Native creatures spawned and are examinable.
	var creatures: Array = []
	for e in _world._interactables:
		if String(e.get("kind", "")) == "creature":
			creatures.append(e)
	fails += _check(creatures.size() >= 50, "native creatures are examinable (%d)" % creatures.size())
	if not creatures.is_empty():
		var c: Dictionary = creatures[0]
		_world._player.position = c["pos"] + Vector2(10, 0)
		_world._invalidate_nearest()
		var idx: int = _world._nearest_interactable()
		fails += _check(idx >= 0 and String(_world._interactables[idx]["kind"]) == "creature", "standing by a creature, it's the thing to examine")
		if idx >= 0:
			_world._try_interact()
			fails += _check(_world._hint.text == String(_world._interactables[idx]["lore"]) and _world._hint.text != "", "examining a creature reads its lore")

	# Touching a glow-plant flares it.
	# Try glow-plants until one is the nearest thing when we stand on it (a creature may be wandering
	# right beside the first one we pick).
	var bi := -1
	var any_flare := false
	for i in _world._interactables.size():
		var e: Dictionary = _world._interactables[i]
		if not bool(e.get("flare", false)):
			continue
		any_flare = true
		_world._player.position = e["pos"] + Vector2(0, 4)
		_world._invalidate_nearest()
		if _world._nearest_interactable() == i:
			bi = i
			break
	fails += _check(any_flare, "the world has glow-plants that flare")
	if any_flare:
		if bi >= 0:
			_world._try_interact()
			var ri := int(_world._interactables[bi]["render_index"])
			fails += _check(float(_world._world_art._interactables[ri]["flare"]) > 0.9, "the touched glow-plant blazed up")
		else:
			fails += _check(false, "standing by a glow-plant, it's the thing to examine")

	# A catalog world with no Return of its own goes home to the hub's Gateway.
	var router := root.get_node("/root/WorldRouter")
	fails += _check(_world._return_world == router.HUB_ID and _world._return_portal == router.HUB_GATEWAY_ID, "the way home is the Vale's Gateway")

	_wood = _world.find_child("GlowWood", true, false)
	_fails = fails
	return false


## Then, over about 26 seconds: standing still, a friend about, walking, a touch in the dark.
func _stillness() -> bool:
	paused = false
	var wood: Node = _wood
	var net := root.get_node("/root/Net")
	var t := (_frames - 9) / 60.0
	var me: Node2D = _world._player
	if _frames == 9:
		net.emit_signal("peer_joined", "friend")
		net.emit_signal("identity_received", "friend", { "look": {}, "companion_form": { "species": "fox", "variant": 2 } })
	if t < 16.0:
		me.position = HERE
		var them := HERE + Vector2(50, 0) + (Vector2(0, 40) * sin((t - 8.0) * 1.6) if t > 8.0 and t < 11.0 else Vector2.ZERO)
		net.emit_signal("state_received", "friend", { "p": them, "pf": Vector2.DOWN, "c": them + Vector2(20, 6), "cl": Vector2.DOWN })
	elif t < 18.0:
		me.position = HERE + Vector2(0, 70) * (t - 16.0)
	elif t < 21.2:
		me.position += Vector2(0, 1.2 * (1.0 if fposmod(t, 1.0) < 0.5 else -1.0))
	if _at(7.9):
		_was = wood.still_at(HERE)
		_fails += _check(_was > 0.85, "both still: bright (%.2f)" % _was)
		_fails += _check(wood._squares.size() >= 4, "plants are up (%d squares)" % wood._squares.size())
	if _at(10.9):
		_fails += _check(wood.still_at(HERE) < _was - 0.2, "a friend walks about beside you: it dims (%.2f)" % wood.still_at(HERE))
	if _at(15.9):
		_fails += _check(wood.still_at(HERE) > 0.85, "they stop: bright again (%.2f)" % wood.still_at(HERE))
		net.emit_signal("peer_left", "friend")
	if _at(17.9):
		_fails += _check(wood.still_at(me.position) < 0.15, "you walk: it dims (%.2f)" % wood.still_at(me.position))
		# a bloom in the dark round you, touched
		for e: Dictionary in wood._touchy:
			if e["kind"] == "bloom" and (_bloom.is_empty() or me.position.distance_to(e["at"]) < me.position.distance_to(_bloom["at"])):
				_bloom = e
		me.position = _bloom["at"] + Vector2(20, 10)
		_world._camera.snap_to(me.position)
	if _at(20.8):
		_fails += _check(_bloom["lit"] == 0.0 and _bloom["strip"] != null, "a bloom beside you, untouched")
		_world._world_art.flare_interactable(_bloom["i"])
	if _at(21.0):
		_fails += _check(_bloom["lit"] > 0.6, "touched, it blazes in the dark (%.2f)" % _bloom["lit"])
		_world._world_art.set_prop_warm(_bloom["i"], 1.0)
	if _at(24.0):
		var c: Color = wood._own_light(_bloom)
		_fails += _check(c.r > c.b * 2.0 and _bloom["lit"] > 0.7, "warm, it's gold (%s)" % c)
		_fails += _check(wood._creatures.size() == 60 and wood._creatures.all(func(q: Object) -> bool: return q.pal.bare), "every creature has its body of light")
		me.position = Vector2(1500, 1100)
	if not _at(26.0):
		return false
	_fails += _check(wood._squares.size() < 30, "what's far behind is let go (%d squares)" % wood._squares.size())
	print("ALL NOCTHOLLOW SMOKE CHECKS PASSED" if _fails == 0 else "NOCTHOLLOW SMOKE FAILED: %d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true


func _at(t: float) -> bool:
	return _frames - 9 == roundi(t * 60.0)


func _check(cond: bool, label: String) -> int:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	return 0 if cond else 1
