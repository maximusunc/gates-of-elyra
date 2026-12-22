extends SceneTree
## Headless smoke test for ITS OWN ANIMAL (L-13) in the real World scene. Checks:
##   * the companion is its own animal, in its own coat, from the moment it appears;
##   * the save the server sends decides it, and it is worn at once;
##   * the row of shapes shows its own animal first, marked, and each shape in the coat it would wear;
##   * the first meeting ends with it settling as its own animal, and says which that is.
## The rules themselves are unit-tested in tests/test_own_animal.gd.
## Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_own_animal.gd

const VALE_ID := "11111111-1111-1111-1111-111111111111"
const FIXTURE := "res://tests/world_fixtures/lingerlong.json"

var _world: Node
var _frames := 0
var _step := 0
var _fails := 0
var _met_at := -1.0
var _t := 0.0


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
	var c = _world._companion   # untyped here and below: classes that name an autoload can't be named by a --script test
	_step += 1
	if _step == 2:
		if c.available_form_species().is_empty():
			print("  (no animal art here: nothing to check)")
			return _finish()
		_check(c.own_species() != "" and c.current_form_species() == c.own_species(), "it appears as its own animal (%s)" % c.own_species())
		_check(int(c.companion_form_payload()["variant"]) == c.coat_of(c.own_species()), "in its own coat")
		# The companion the server knows: a bird, whatever this body started as.
		var saved: Dictionary = c.self_dict()
		saved["met"] = true
		saved["own"] = { "species": "bird", "coats": { "cat": 2, "fox": 1, "rabbit": 0, "bird": 3, "wolf": 2 } }
		c.replace_self(JSON.parse_string(JSON.stringify(saved)))
		_check(c.current_form_species() == "bird" and int(c.companion_form_payload()["variant"]) == 3, "the companion the server sends is itself at once")
		_check(c.self_dict()["own"]["species"] == "bird", "and stays so in the next save")
	elif _step == 5:
		var radial = _world._radial
		var ids: Array = radial._shape_ids()
		_check(not ids.is_empty() and ids[0] == "form:bird" and ids.size() == c.available_form_species().size(), "its own animal comes first in the row of shapes %s" % str(ids))
		radial._open_row()
		var marked: Array = radial._shapes.get_children().filter(func(b): return not b.is_queued_for_deletion() and (b as HudTile).hearted)
		_check(marked.size() == 1 and String((marked[0] as HudTile).tooltip_text).begins_with("Bird"), "and is the one marked")
		_check(radial._sheets["cat"]["tex"] == PalView.sheet_info("cat", 2)["tex"], "each shape is shown in the coat this companion has as it")
		radial.close()
		c.instruct_form("cat")
		_check(c.current_form_species() == "cat" and int(c.companion_form_payload()["variant"]) == 2, "and that is the coat it takes when asked")
		# A new companion: the search begins.
		_world._encounter_dir.held = true
		c.reset()
		_world._encounter_dir._save_settled = true
		_world._encounter_dir.held = false
	elif _step == 8:
		var dir = _world._encounter_dir
		_check(dir.is_searching(), "the search for a new companion begins")
		for rec in dir._flock:
			if bool(rec["companion"]):
				rec["pal"].position = _world._player.position + Vector2(40, 0)
				dir.examine_pal(rec["entry"])
		_check(dir._ceremony, "the true one is found")
		Engine.time_scale = 8.0
		_met_at = _t
	elif _met_at >= 0.0:
		if not c.is_met():
			if _t > _met_at + 30.0:
				_check(false, "the meeting ends")
				return _finish()
			return false
		Engine.time_scale = 1.0
		_check(c.current_form_species() == c.own_species() and int(c.companion_form_payload()["variant"]) == c.coat_of(c.own_species()),
			"it settles as its own animal (%s)" % c.own_species())
		_check(String(_world._hint.text).contains("a " + c.own_species()), "and the words say so: \"%s\"" % _world._hint.text)
		return _finish()
	return false


func _finish() -> bool:
	if _fails == 0:
		print("ALL OWN ANIMAL SMOKE CHECKS PASSED")
		quit(0)
	else:
		print("OWN ANIMAL SMOKE FAILED: %d" % _fails)
		quit(1)
	return true


func _check(cond: bool, label: String) -> void:
	print("  %s  %s" % [("PASS" if cond else "FAIL"), label])
	if not cond:
		_fails += 1
