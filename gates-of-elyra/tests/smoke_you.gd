extends SceneTree
## Headless smoke test for the wiring of the companion's MODEL OF YOU (M-3): in the real World scene
## it reads how you seem, sees what you stop by and what you walk past, and learns from a pet.
## Checks:
##   * the model is on, and the debug readout carries it;
##   * the places the body hands the brain carry their tags (so a taste can be learned);
##   * a place you stand by has had your attention; one you go past has been walked past;
##   * sitting down reads as settled;
##   * a pet just after one of its own behaviours is a yes to that behaviour.
## The rules themselves are unit-tested in tests/test_player_model.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_you.gd

const LINGERLONG_ID := "18181818-1818-1818-1818-181818181818"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _place: Dictionary = {}
var _home := Vector2.ZERO


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		var router := root.get_node("/root/WorldRouter")
		var net := root.get_node("/root/Net")
		net.prime_world_spec(LINGERLONG_ID, WorldData.load_json(FIXTURE))
		router.current_world = LINGERLONG_ID
		router.arrival_portal_id = ""
		_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
		root.add_child(_world)
		net.emit_signal("world_spec_unchanged", LINGERLONG_ID)
		paused = false
		return false
	paused = false
	if _frames < 8:
		return false
	var c = _world._companion
	var p = _world._player
	var s: CompanionSelf = c._brain.get_self()
	var you: PlayerModel = s.you
	_step += 1
	if _step == 2:
		s.bond = 1.0
		s.met = true
		_home = p.position
		_check(you.enabled(), "the model of you is on")
		c._rebuild_places()
		var tagged := 0
		for pl in c._places:
			if pl.has("tags"):
				tagged += 1
			if _place.is_empty() and String(pl["kind"]) == "sit":
				_place = pl
		_check(tagged > 0 and not _place.is_empty(), "the places the brain is given carry their tags (%d of %d)" % [tagged, c._places.size()])
		# Stand by a seat.
		p.position = (_place["pos"] as Vector2) + Vector2(0, 40)
		c.position = p.position + Vector2(40, 0)
	elif _step == 400:
		var d: Dictionary = c.debug_state()
		_check(d.get("you", {}).has("seems") and d["you"].has("likes"), "the debug readout carries the model")
		_check(you.you_noticed(String(_place["id"])), "a place you stand by has had your attention")
		_check(you.taste(["rest"]) >= 1.0, "and lingering there counts toward a taste")
		# Now go a long way off in one step: you came close to it and went on.
		you._places[String(_place["id"])]["attended"] = false
		p.position = (_place["pos"] as Vector2) + Vector2(0, 700)
		c.position = p.position + Vector2(40, 0)
	elif _step == 470:
		_check(you.passed(String(_place["id"])), "a place you came close to and left without stopping is one you walked past")
		_check(you.regard(String(_place["id"])) > 1.0, "and that makes it worth showing you")
		# A pet just after a frisk.
		c._brain._like_key = "frisk"
		c._brain._like_age = 1.0
		c.issue_command("pet")
	elif _step == 476:
		_check(you.weight("frisk") > 0.0, "a pet just after one of its own behaviours is a yes to it (%.2f)" % you.weight("frisk"))
		you.update(0.1, { "speed": 0.0, "velocity": Vector2.ZERO, "busy": true, "taps": 0 })
		_check(you.seems == "settled" and you.stir() < 0.0, "sitting down reads as settled")
		return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL MODEL-OF-YOU SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("MODEL-OF-YOU SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
