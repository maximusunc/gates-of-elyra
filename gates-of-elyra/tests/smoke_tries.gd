extends SceneTree
## Headless smoke test for IT TRIES THINGS ON YOU (L-14) in the real World scene (the Vale). Checks:
##   * a companion from before there were any starts out knowing nothing of what you like;
##   * it waits for a moment you'd see: not while anything covers the world;
##   * it hides behind a real tree, and the tree doesn't go see-through and give it away; a felled one is no use to it;
##   * you go and find it, and it's delighted, and knows it next time (and after a save);
##   * pretending to be another animal: it changes out of sight, the portrait in the corner says nothing and a friend sees
##     what you see; then it's itself again;
##   * petted while it's dodging about, from further off than usual, it runs in for it;
##   * Developer mode's menu can ask for the next one.
## The rules themselves are unit-tested in tests/test_companion_tries.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_tries.gd

const VALE_ID := "5407e5ee-0000-4000-8000-000000000001"
const FIXTURE := "res://tests/world_fixtures/vale.json"
const GLADE := Vector2(-765, 327)
const OAK := Vector2(-893, 342)

var _world: Node
var _frames := 0
var _stage := ""
var _t := 0.0
var _began := 0.0
var _fails := 0
var _hid_t := 0.0
var _seen := {}
var _loved := false
var _far := 0.0


func _process(delta: float) -> bool:
	_frames += 1
	_t += delta
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(VALE_ID, WorldData.load_json(FIXTURE))
		router.current_world = VALE_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", VALE_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	var c = _world._companion   # untyped: a class that names an autoload can't be named by a --script test
	var player = _world._player
	var tries: CompanionTries = c._brain.get_self().tries
	if _stage != "" and _stage != "gate":
		(_world.get_node("UI/Lobby") as Control).visible = false   # with no server there's a gate over the world
	match _stage:
		"":
			if c.available_form_species().is_empty():
				print("  (no animal art here: nothing to check)")
				return _finish()
			var older: Dictionary = JSON.parse_string(JSON.stringify(c.self_dict()))
			_check(older.has("tries"), "what it has tried on you is in its save")
			older.erase("tries")
			older["met"] = true
			older["bond"] = 1.0
			older["own"] = { "species": "fox", "born": "fox", "coats": {}, "told": true }
			c.replace_self(older)
			tries = c._brain.get_self().tries
			_check(tries.favourite() == "" and tries.times("hide") == 0 and tries.places != null and tries.places.size() > 50,
				"one from before there were any knows nothing of what you like, and has %d trees to hide behind" % tries.places.size())
			_put(player, c)
			var tree = _world._scenery.spec_tree(_tree_at(OAK))
			var oak := _place_at(tries.places, OAK)
			tree.felled = true
			_check(not tries.places.open(oak), "a felled tree is no use to it")
			tree.felled = false
			tree.visible = false
			_check(tries.places.open(oak), "one that's only off the screen still stands")
			tree.visible = true
			tries.ask_for("hide")
			Engine.time_scale = 3.0
			_go("gate")
		"gate":
			if _t - _began > 6.0:
				_check(not tries.running(), "it keeps it for when you could see it")
				_put(player, c)   # it has pottered about since, and the oak is the nearest from here
				_go("hide")
		"hide":
			_hid_t += delta if c.is_hiding() else 0.0
			if _hid_t > 1.0 or _t - _began > 20.0:
				_check(c.is_hiding() and c.behavior() == "try", "you stand about, and it goes and hides (after %.0f s)" % (_t - _began))
				_check(absf(c.position.x - OAK.x) < 40.0 and c.position.y < OAK.y - 8.0, "behind the oak (%s)" % str((c.position - OAK).round()))
				var feet: Array = _world._scenery._actor_feet()
				_check(not feet.has(c.position), "and the oak stays as it is, rather than show you what's behind it")
				c.point_at(player.position, 1.0)   # just now the world has a hint for you
				_check(c._point_t == 0.0, "nor does it point anything out: a \"!\" over the oak would give it away")
				_go("find")
		"find":
			_walk(c.position - player.position)
			if tries.yeses("hide") > 0 or _t - _began > 14.0:
				_walk(Vector2.ZERO)
				_check(tries.yeses("hide") == 1, "you go and look, and you've found it (after %.1f s)" % (_t - _began))
				_check(c._emotes.any(func(e): return e["kind"] == "delight"), "it's delighted")
				_check(tries.likes("hide") and int(c.self_dict()["tries"]["of"]["hide"]["y"]) == 1, "and will know it another time")
				_put(player, c)
				tries._again = 0
				tries._gap = 0.0
				tries.ask_for("guise")
				_go("guise")
		"guise":
			var worn: String = c.current_form_species()
			if worn != "fox" and not _seen.has(worn):
				_seen[worn] = true
				_check(c.is_hiding() or absf(c.position.x - OAK.x) < 12.0, "it changes out of sight, into a %s" % worn)
				_check(c.companion_form_payload()["species"] == worn, "a friend sees what you see")
			if worn != "fox":
				_check_quietly(c.portrait_form()["species"] == "fox", "the picture in the corner says nothing")
				_check_quietly(not (c._emotes.any(func(e): return e["kind"] == "delight")), "nor does it")
			if (not _seen.is_empty() and not tries.running()) or _t - _began > 45.0:
				_check(_seen.size() == 1 and worn == "fox", "then it's itself again %s" % str(_seen.keys()))
				_put(player, c)
				tries._on = ""
				tries._again = 0
				tries._gap = 0.0
				tries.ask_for("chase_me")
				_go("chase")
		"chase":
			var d: float = c.position.distance_to(player.position)
			if _far == 0.0 and tries.now() == "chase_me" and d > 95.0:
				_far = d
				_world._try_pet()
				_check(not String(_world._hint.text).contains("too far"), "petting it reaches it from %.0f px, while it's playing" % d)
			_loved = _loved or (_far > 0.0 and c._emotes.any(func(e): return e["kind"] == "love"))
			if _loved or _t - _began > 25.0:
				_check(_loved and d < 60.0, "and it runs in for it (%.0f px off)" % d)
				_go("after")
		"after":
			if tries.yeses("chase_me") > 0:
				tries._again = 0   # liked, so it would do it again straight away
			if (_t - _began > 1.0 and not c.is_playing()) or _t - _began > 25.0:
				_check(tries.yeses("chase_me") == 1, "that is as good a yes as any")
				player.position = c.position + Vector2(100, 0)
				_world._try_pet()
				_check(String(_world._hint.text).contains("too far"), "when it isn't playing you have to be beside it, as ever")
				c.point_at(player.position, 1.0)
				_check(c._point_t == 1.0, "and it points things out again")
				c.point_at(Vector2.ZERO, 0.0)
				_world._on_gear_item("try_one")
				_check(String(_world._hint.text).begins_with("Next: it "), "Developer mode can ask for the next: \"%s\"" % _world._hint.text)
				Engine.time_scale = 1.0
				return _finish()
	return false


# You in a glade with an oak near, it beside you, and nothing else on its mind.
func _put(player, c) -> void:
	_walk(Vector2.ZERO)
	player.position = GLADE
	c.position = GLADE + Vector2(-44, 12)
	c._emotes.clear()
	c._brain.get_self().ways.set_ways([])


func _walk(way: Vector2) -> void:
	for k in [["ui_right", way.x], ["ui_left", -way.x], ["ui_down", way.y], ["ui_up", -way.y]]:
		if way.length() > 20.0 and float(k[1]) > way.length() * 0.38:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])


func _tree_at(foot: Vector2) -> int:
	var trees: Array = WorldData.load_json(FIXTURE)["trees"]
	for i in trees.size():
		if WorldData.to_vec2(trees[i]) == foot:
			return i
	return -1


func _place_at(places: HidingPlaces, foot: Vector2) -> Dictionary:
	for h in places.near(foot, 80.0):
		if h["foot"] == foot:
			return h
	return {}


func _go(stage: String) -> void:
	_stage = stage
	_began = _t


func _finish() -> bool:
	if _fails == 0:
		print("ALL TRIES SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("TRIES SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1


func _check_quietly(cond: bool, label: String) -> void:
	if not cond:
		_check(false, label)
