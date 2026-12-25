extends SceneTree
## Headless smoke test for FURNISHING YOUR HOUSE (Server.Furnish): the real World scene in an empty, newly built
## house (tests/world_fixtures/home_house_empty.json), playing the server's part. Checks only the fixtures are
## there; an empty spot offers "Arrange" and opens a sheet listing what in the bag fits; what the server says is
## put there is drawn, walls in, seats and lays its rug; taking it away undoes all of it; a great tank and the
## glass garden take their places. Run on its own:
##   godot --headless --path gates-of-elyra --script res://tests/smoke_furnish.gd

const OWNER := "owner-under-test"

var _world: Node
var _net: Node
var _frames := 0
var _wait := 0
var _step := 0
var _fails := 0
var _solids := 0


func _ok(cond: bool, label: String) -> void:
	print("  %s  %s" % ["PASS" if cond else "FAIL", label])
	if not cond:
		_fails += 1


func _build() -> void:
	var router := root.get_node("/root/WorldRouter")
	_net = root.get_node("/root/Net")
	var home_id: String = router.HOME_PREFIX + OWNER
	_net.prime_world_spec(home_id, WorldData.load_json("res://tests/world_fixtures/home_house_empty.json"))
	router.current_world = home_id
	router.arrival_portal_id = ""
	router.pending_transition = true
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_net._my_id = OWNER
	_net.emit_signal("world_spec_unchanged", home_id)
	_net.leave()
	paused = false


func _entry(spot: String) -> Dictionary:
	for e in _world._interactables:
		if String(e.get("furnish_spot", "")) == spot:
			return e
	return {}


func _says(placed: Dictionary, wings: Array = [], capacity := 3) -> void:
	var full := {}
	for spot in placed:
		full[spot] = { "key": placed[spot], "name": String(placed[spot]), "item_def_id": 1 }
	_net.emit_signal("item_event", "furnish", "furnished", { "owner": OWNER, "placed": full, "wings": wings, "tank_capacity": capacity, "tank": [] })


func _solid_at(p: Vector2) -> bool:
	var body = _world._player
	return Solids.resolve(p, body._body_radius, body._solids, body._bounds, body._margin).distance_to(p) > 4.0


func _texts(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Label:
			out.append((c as Label).text)
		if c is Button:
			out.append((c as Button).text)
		_texts(c, out)
	return out


func _sheet() -> Node:
	var found: Node = null
	for c in _world.get_node("UI").get_children():
		var sc: Variant = c.get_script()
		if sc != null and String((sc as Script).resource_path).ends_with("furnish_panel.gd") and not c.is_queued_for_deletion():
			found = c
	return found


func _process(_delta: float) -> bool:
	_frames += 1
	if _world == null:
		_build()
		return false
	if _frames < 10:
		return false
	paused = false
	_wait -= 1
	if _wait > 0:
		return false
	var hd = _world._house_dir
	var view = hd.view()
	var fd = hd.furnish
	match _step:
		0:
			print("SmokeFurnish")
			_ok(view != null and view.built and view._spot_pieces.is_empty() and view._furniture.size() == 4, "a new house has only its fixtures")
			_ok(not _entry("bed").is_empty() and _entry("bed")["prompt"] == "Arrange", "the bed's place offers Arrange")
			_ok(bool(_entry("bed").get("_taken", false)), "but not from outside")
			_world._player.set_process(false)
			_world._player.position = _entry("bed")["pos"]
			_wait = 40
		1:
			_ok(not bool(_entry("bed").get("_taken", false)), "inside, it does")
			_ok(fd._outline != null and fd._outline.visible, "an empty spot shows its outline as you come near")
			_net._inventory = [{ "item_def_id": 2170.0, "key": "bed_oak", "name": "Carved Oak Bed", "category": "furniture", "color": [0.6, 0.4, 0.2], "quantity": 1.0, "attrs": { "fits": "bed" } },
				{ "item_def_id": 2173.0, "key": "couch_moss", "name": "Moss Couch", "category": "furniture", "color": [0.4, 0.6, 0.2], "quantity": 1.0, "attrs": { "fits": "couch" } }]
			_world._invalidate_nearest()
			_world._try_interact()
			_wait = 40
		2:
			var sheet := _sheet()
			_ok(sheet != null, "it opens a sheet")
			if sheet != null:
				var t := _texts(sheet)
				_ok(t.has("Carved Oak Bed") and not t.has("Moss Couch") and t.has("Put it here"), "listing what in the bag fits, and nothing else")
			_solids = _world._player._solids.size()
			_says({ "bed": "bed_oak", "living_couch": "couch_moss", "living_rug": "rug_stars", "garden_1": "birdbath" })
			_wait = 10
		3:
			_ok(view._spot_pieces.size() == 3, "the pieces are drawn (%d)" % view._spot_pieces.size())
			_ok(_world._player._solids.size() > _solids, "they wall in")
			var bed := FurnishRules.spot(view.house["spots"], "bed")
			_ok(_solid_at(WorldData.to_vec2(bed["pieces"][0]["at"]) + Vector2(-28, -30)), "you can't walk through the bed")
			var rugs: Array = _world._world_data["plates"].filter(func(p: Dictionary) -> bool: return String(p.get("kind", "")) == "rug")
			_ok(rugs.size() == 1 and rugs[0]["style"] == "rug_stars", "the rug is laid")
			var seats = _world._seat_dir.ensure_seats()
			var lie: int = seats.index_of("home_bed_0")
			_ok(lie >= 0 and seats.is_enabled(lie) and seats.seat(lie)["pose"] == "lie", "you can lie on the bed")
			_ok(seats.index_of("home_living_couch_1") >= 0, "and two can sit on the couch")
			_ok(_texts(_sheet()).has("Put it away"), "the sheet now offers to put it away")
			_sheet().close()
			_says({ "living_rug": "rug_stars" })
			_wait = 30
		4:
			_ok(view._spot_pieces.is_empty() and _world._player._solids.size() == _solids, "put away, the floor is clear again")
			var seats = _world._seat_dir.ensure_seats()
			_ok(not seats.is_enabled(seats.index_of("home_bed_0")), "and there's nothing to lie on")
			_says({ "tank": "tank_big", "glass_garden": "glass_garden" }, [{ "key": "wing_moonlace", "name": "Moonlace Wing", "color": [0.7, 0.8, 1.0], "item_def_id": 1 }], 6)
			_wait = 10
		5:
			var tank = _world.get_node("Scenery/FishTank")
			_ok(tank.great and tank.w > 56.0, "the great tank stands in the tank's place")
			_ok(view._spot_pieces.size() == 1 and view._spot_pieces[0].wings.size() == 1, "something flies in the glass garden")
			_world._player.position = _entry("glass_garden")["pos"]
			_world._invalidate_nearest()
			_wait = 10
		6:
			_world._try_interact()
			_wait = 40
		7:
			var sheet := _sheet()
			var t: Array = _texts(sheet) if sheet != null else []
			_ok(t.has("Moonlace Wing") and t.has("Take out") and not t.has("Put it away"), "its sheet lists who's inside, and keeps it there while they are")
			if sheet != null:
				sheet.close()
			fd.open_house()
			_wait = 30
		8:
			var sheet := _sheet()
			var t: Array = _texts(sheet) if sheet != null else []
			_ok(t.has("Every spot in the house") and t.count("Choose") == view.house["spots"].size(), "the whole house lists every spot")
			print("")
			print("ALL FURNISH SMOKE CHECKS PASSED" if _fails == 0 else "FURNISH SMOKE FAILED: %d" % _fails)
			quit(0 if _fails == 0 else 1)
			return true
	_step += 1
	return false
